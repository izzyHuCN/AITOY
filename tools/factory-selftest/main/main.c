/* 工厂自检固件（无喇叭版）
 * 目的：一块新焊好的 ESP-Spot 机芯，不接喇叭、不联网、不写入 NVS，
 *       也能判断"板子的每一项硬件功能是否正常"。
 *
 * 覆盖：PSRAM / 编解码器 / 功放使能脚 / 麦克风 / 8 灯环 / 两个按键
 * 输出：每一步都有固定的机器可读行，最后一行 SELFTEST_SUMMARY 汇总，
 *       方便上位脚本/AI 直接解析。
 *
 * 日志关键字（供解析）：
 *   SELFTEST_BEGIN
 *   STAGE_PSRAM   PSRAM_INIT=... PSRAM_SIZE_MB=... PSRAM_TEST=...
 *   STAGE_CODEC   CODEC_I2C=... CODEC_ID=83/11/01
 *   STAGE_PA      PA40_HIGH input=1 / PA40_LOW input=0
 *   STAGE_MIC     MIC_SAMPLE rms=... peak=... (连续打印)
 *   STAGE_LED     LED_RING color=red/green/blue/white/off (肉眼确认)
 *   BUTTON        KEY down/up, BOOT down/up
 *   SELFTEST_SUMMARY psram=PASS|FAIL codec=PASS|FAIL pa=PASS|FAIL mic=PASS|FAIL
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "driver/gpio.h"
#include "driver/i2c_master.h"
#include "driver/i2s_std.h"
#include "driver/rmt_tx.h"
#include "esp_log.h"
#include "esp_heap_caps.h"
#include "esp_psram.h"
#include "esp_private/esp_psram_extram.h"
#include "esp_codec_dev.h"
#include "esp_codec_dev_defaults.h"

static const char *TAG = "SELFTEST";

#define PIN_I2C_SDA   2
#define PIN_I2C_SCL   1
#define PIN_I2S_BCLK  16
#define PIN_I2S_WS    17
#define PIN_I2S_DOUT  18
#define PIN_I2S_DIN   15
#define PIN_PA        40
#define PIN_PWR4      4
#define PIN_PWR6      6
#define PIN_LED       8
#define LED_PIXELS    8
#define PIN_KEY       12
#define PIN_BOOT      0

static i2s_chan_handle_t s_tx = NULL, s_rx = NULL;
static esp_codec_dev_handle_t s_codec = NULL;
static rmt_channel_handle_t s_rmt = NULL;
static rmt_encoder_handle_t s_rmt_enc = NULL;

/* ------------------------------------------------------------------ 工具 */

static void force_high(gpio_num_t pin, const char *name)
{
    gpio_hold_dis(pin);
    gpio_config_t cfg = {.pin_bit_mask = 1ULL << pin,
                         .mode = GPIO_MODE_INPUT_OUTPUT,
                         .pull_up_en = GPIO_PULLUP_DISABLE,
                         .pull_down_en = GPIO_PULLDOWN_DISABLE,
                         .intr_type = GPIO_INTR_DISABLE};
    gpio_config(&cfg);
    gpio_set_level(pin, 1);
    vTaskDelay(pdMS_TO_TICKS(20));
    int level = gpio_get_level(pin);
    ESP_LOGI(TAG, "POWER %s(GPIO%d) requested=1 digital_readback=%d", name, pin, level);
    if (level == 1) {
        gpio_hold_en(pin);
    }
}

/* --------------------------------------------------------------- PSRAM */

static bool stage_psram(void)
{
    ESP_LOGI(TAG, "STAGE_PSRAM_BEGIN");
    esp_err_t err = esp_psram_init();
    ESP_LOGI(TAG, "PSRAM_INIT=%s", esp_err_to_name(err));
    size_t size = esp_psram_get_size();
    ESP_LOGI(TAG, "PSRAM_SIZE_MB=%u", (unsigned)(size / (1024 * 1024)));

    esp_err_t add = esp_psram_extram_add_to_heap_allocator();
    ESP_LOGI(TAG, "PSRAM_HEAP_ADD=%s", esp_err_to_name(add));

    const size_t want = 2 * 1024 * 1024;
    uint32_t *buf = (uint32_t *)heap_caps_malloc(want, MALLOC_CAP_SPIRAM);
    if (buf == NULL) {
        ESP_LOGE(TAG, "PSRAM_TEST=FAIL reason=malloc");
        return false;
    }
    size_t words = want / sizeof(uint32_t);
    size_t errors = 0;
    const uint32_t seed = 0xA5C3F10Du;
    for (size_t i = 0; i < words; i++) {
        buf[i] = (uint32_t)((i * 2654435761u) ^ seed);
    }
    for (size_t i = 0; i < words; i++) {
        uint32_t expect = (uint32_t)((i * 2654435761u) ^ seed);
        if (buf[i] != expect) {
            if (errors < 5) {
                ESP_LOGE(TAG, "PSRAM_MISMATCH offset=%u got=%08x want=%08x",
                         (unsigned)i, (unsigned)buf[i], (unsigned)expect);
            }
            errors++;
        }
    }
    heap_caps_free(buf);
    ESP_LOGI(TAG, "PSRAM_TEST=%s errors=%u tested_kb=%u",
             errors == 0 ? "PASS" : "FAIL", (unsigned)errors, (unsigned)(want / 1024));
    return errors == 0;
}

/* --------------------------------------------------------------- CODEC */

static bool stage_codec(void)
{
    ESP_LOGI(TAG, "STAGE_CODEC_BEGIN");
    i2c_master_bus_handle_t bus = NULL;
    i2c_master_bus_config_t bus_cfg = {.i2c_port = I2C_NUM_0,
                                       .sda_io_num = PIN_I2C_SDA,
                                       .scl_io_num = PIN_I2C_SCL,
                                       .clk_source = I2C_CLK_SRC_DEFAULT,
                                       .glitch_ignore_cnt = 7,
                                       .flags.enable_internal_pullup = true};
    if (i2c_new_master_bus(&bus_cfg, &bus) != ESP_OK) {
        ESP_LOGE(TAG, "CODEC_I2C=FAIL reason=bus");
        return false;
    }
    esp_err_t probe = i2c_master_probe(bus, 0x18, 500);
    ESP_LOGI(TAG, "CODEC_I2C=%s (addr 0x18)", esp_err_to_name(probe));
    if (probe != ESP_OK) {
        return false;
    }

    i2s_chan_config_t chan = I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_0, I2S_ROLE_MASTER);
    chan.auto_clear_after_cb = true;
    if (i2s_new_channel(&chan, &s_tx, &s_rx) != ESP_OK) {
        ESP_LOGE(TAG, "CODEC_I2S=FAIL reason=channel");
        return false;
    }
    i2s_std_config_t cfg = {
        .clk_cfg = I2S_STD_CLK_DEFAULT_CONFIG(16000),
        .slot_cfg = I2S_STD_PHILIPS_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_16BIT, I2S_SLOT_MODE_STEREO),
        .gpio_cfg = {.mclk = GPIO_NUM_NC, .bclk = PIN_I2S_BCLK, .ws = PIN_I2S_WS,
                     .dout = PIN_I2S_DOUT, .din = PIN_I2S_DIN}};
    if (i2s_channel_init_std_mode(s_tx, &cfg) != ESP_OK ||
        i2s_channel_init_std_mode(s_rx, &cfg) != ESP_OK) {
        ESP_LOGE(TAG, "CODEC_I2S=FAIL reason=init");
        return false;
    }

    audio_codec_i2s_cfg_t data_cfg = {.port = I2S_NUM_0, .rx_handle = s_rx, .tx_handle = s_tx};
    const audio_codec_data_if_t *data = audio_codec_new_i2s_data(&data_cfg);
    audio_codec_i2c_cfg_t ctrl_cfg = {.port = I2C_NUM_0, .addr = ES8311_CODEC_DEFAULT_ADDR, .bus_handle = bus};
    const audio_codec_ctrl_if_t *ctrl = audio_codec_new_i2c_ctrl(&ctrl_cfg);
    if (ctrl == NULL || ctrl->write_reg(ctrl, 0x44, 1, (uint8_t[]){0x08}, 1) != 0) {
        ESP_LOGE(TAG, "CODEC_CTRL=FAIL");
        return false;
    }
    const audio_codec_gpio_if_t *io = audio_codec_new_gpio();
    es8311_codec_cfg_t es = {.ctrl_if = ctrl,
                             .gpio_if = io,
                             .codec_mode = ESP_CODEC_DEV_WORK_MODE_BOTH,
                             .pa_pin = PIN_PA,
                             .use_mclk = false,
                             .hw_gain = {.pa_voltage = 5.0, .codec_dac_voltage = 3.3}};
    const audio_codec_if_t *chip = es8311_codec_new(&es);
    esp_codec_dev_cfg_t dev_cfg = {.dev_type = ESP_CODEC_DEV_TYPE_IN_OUT, .codec_if = chip, .data_if = data};
    s_codec = esp_codec_dev_new(&dev_cfg);
    if (s_codec == NULL) {
        ESP_LOGE(TAG, "CODEC_DEV=FAIL");
        return false;
    }
    esp_codec_dev_sample_info_t info = {.bits_per_sample = 16, .channel = 1, .channel_mask = 0, .sample_rate = 16000};
    if (esp_codec_dev_open(s_codec, &info) != ESP_OK) {
        ESP_LOGE(TAG, "CODEC_OPEN=FAIL");
        s_codec = NULL;
        return false;
    }
    esp_codec_dev_set_in_gain(s_codec, 36);
    int fd = -1, fe = -1, ff = -1;
    esp_codec_dev_read_reg(s_codec, 0xfd, &fd);
    esp_codec_dev_read_reg(s_codec, 0xfe, &fe);
    esp_codec_dev_read_reg(s_codec, 0xff, &ff);
    ESP_LOGI(TAG, "CODEC_ID=%02x/%02x/%02x (expect 83/11/01)",
             (unsigned)(fd & 0xff), (unsigned)(fe & 0xff), (unsigned)(ff & 0xff));
    return true;
}

/* ------------------------------------------------------------------ PA */

static bool stage_pa(void)
{
    ESP_LOGI(TAG, "STAGE_PA_BEGIN");
    gpio_hold_dis(PIN_PA);
    gpio_config_t cfg = {.pin_bit_mask = 1ULL << PIN_PA, .mode = GPIO_MODE_INPUT_OUTPUT};
    gpio_config(&cfg);
    gpio_set_level(PIN_PA, 1);
    vTaskDelay(pdMS_TO_TICKS(10));
    int high = gpio_get_level(PIN_PA);
    ESP_LOGI(TAG, "PA40_HIGH input=%d", high);
    gpio_set_level(PIN_PA, 0);
    vTaskDelay(pdMS_TO_TICKS(10));
    int low = gpio_get_level(PIN_PA);
    ESP_LOGI(TAG, "PA40_LOW input=%d", low);
    /* 能跟随说明脚没被短路/虚焊；恒 0 通常就是板子问题 */
    bool ok = (high == 1) && (low == 0);
    ESP_LOGI(TAG, "PA40_TEST=%s", ok ? "PASS" : "FAIL");
    return ok;
}

/* ----------------------------------------------------------------- MIC */

static int mic_meter(int ms, const char *label)
{
    int16_t samples[256];
    double squares = 0, sum = 0;
    int peak = 0;
    size_t count = 0;
    int rounds = (ms + 15) / 16;
    for (int r = 0; r < rounds; r++) {
        if (s_codec == NULL) {
            break;
        }
        if (esp_codec_dev_read(s_codec, samples, sizeof(samples)) != ESP_OK) {
            break;
        }
        for (int n = 0; n < 256; n++) {
            int v = samples[n];
            squares += (double)v * v;
            sum += v;
            if (abs(v) > peak) peak = abs(v);
        }
        count += 256;
    }
    if (count == 0) {
        ESP_LOGE(TAG, "MIC_SAMPLE %s rms=0 peak=0 (no data)", label);
        return 0;
    }
    double mean = sum / count;
    double rms = sqrt(squares / count);
    double ac = sqrt(fmax(0.0, squares / count - mean * mean));
    ESP_LOGI(TAG, "MIC_SAMPLE %s rms=%.1f ac_rms=%.1f peak=%d", label, rms, ac, peak);
    return peak;
}

/* ----------------------------------------------------------------- LED */

static bool led_init(void)
{
    rmt_tx_channel_config_t cfg = {
        .gpio_num = PIN_LED,
        .clk_src = RMT_CLK_SRC_DEFAULT,
        .resolution_hz = 40000000, /* 25ns/tick */
        .mem_block_symbols = 384,
        .trans_queue_depth = 4,
        .flags.with_dma = true,
    };
    if (rmt_new_tx_channel(&cfg, &s_rmt) != ESP_OK) {
        /* 没有 DMA 就用最小的内存块，灯环照样能点 */
        cfg.flags.with_dma = false;
        cfg.mem_block_symbols = 48;
        if (rmt_new_tx_channel(&cfg, &s_rmt) != ESP_OK) {
            return false;
        }
    }
    rmt_copy_encoder_config_t enc_cfg = {};
    if (rmt_new_copy_encoder(&enc_cfg, &s_rmt_enc) != ESP_OK) {
        return false;
    }
    return rmt_enable(s_rmt) == ESP_OK;
}

static void led_write(uint8_t r, uint8_t g, uint8_t b)
{
    static rmt_symbol_word_t sym[LED_PIXELS * 24 + 1];
    int idx = 0;
    const uint32_t T0H = 16, T0L = 34, T1H = 32, T1L = 18;
    for (int px = 0; px < LED_PIXELS; px++) {
        uint8_t grb[3] = {g, r, b}; /* WS2812 = GRB */
        for (int c = 0; c < 3; c++) {
            for (int bit = 7; bit >= 0; bit--) {
                bool one = (grb[c] >> bit) & 1;
                sym[idx].level0 = 1;
                sym[idx].duration0 = one ? T1H : T0H;
                sym[idx].level1 = 0;
                sym[idx].duration1 = one ? T1L : T0L;
                idx++;
            }
        }
    }
    sym[idx].level0 = 0;
    sym[idx].duration0 = 3000; /* 75us reset */
    sym[idx].level1 = 0;
    sym[idx].duration1 = 0;
    idx++;

    rmt_transmit_config_t tx = {.loop_count = 0};
    if (rmt_transmit(s_rmt, s_rmt_enc, sym, idx * sizeof(rmt_symbol_word_t), &tx) == ESP_OK) {
        rmt_tx_wait_all_done(s_rmt, 200);
    }
}

static void stage_led(void)
{
    ESP_LOGI(TAG, "STAGE_LED_BEGIN");
    if (!led_init()) {
        ESP_LOGE(TAG, "LED_RING=FAIL reason=rmt");
        return;
    }
    const struct {
        const char *name;
        uint8_t r, g, b;
    } colors[] = {{"red", 40, 0, 0}, {"green", 0, 40, 0}, {"blue", 0, 0, 40},
                  {"white", 40, 40, 40}, {"off", 0, 0, 0}};
    for (int i = 0; i < (int)(sizeof(colors) / sizeof(colors[0])); i++) {
        led_write(colors[i].r, colors[i].g, colors[i].b);
        ESP_LOGI(TAG, "LED_RING color=%s (look at the ring)", colors[i].name);
        vTaskDelay(pdMS_TO_TICKS(700));
    }
    ESP_LOGI(TAG, "LED_RING_DONE");
}

/* -------------------------------------------------------------- BUTTON */

static void button_scan(int last_key, int last_boot)
{
    int key = gpio_get_level(PIN_KEY);
    int boot = gpio_get_level(PIN_BOOT);
    if (key != last_key) ESP_LOGI(TAG, "BUTTON KEY %s", key ? "down" : "up");
    if (boot != last_boot) ESP_LOGI(TAG, "BUTTON BOOT %s", boot ? "up" : "down");
}

/* ---------------------------------------------------------------- main */

void app_main(void)
{
    vTaskDelay(pdMS_TO_TICKS(500));
    ESP_LOGI(TAG, "SELFTEST_BEGIN fw=factory_selftest_v1 board=esp-spot-s3");

    force_high(PIN_PWR4, "MCU_VCC_CTL");
    force_high(PIN_PWR6, "CODEC_3V3_EN");

    gpio_config_t key_cfg = {.pin_bit_mask = (1ULL << PIN_KEY), .mode = GPIO_MODE_INPUT,
                             .pull_up_en = GPIO_PULLUP_DISABLE, .pull_down_en = GPIO_PULLDOWN_ENABLE,
                             .intr_type = GPIO_INTR_DISABLE};
    gpio_config(&key_cfg);
    gpio_config_t boot_cfg = {.pin_bit_mask = (1ULL << PIN_BOOT), .mode = GPIO_MODE_INPUT,
                              .pull_up_en = GPIO_PULLUP_ENABLE, .pull_down_en = GPIO_PULLDOWN_DISABLE,
                              .intr_type = GPIO_INTR_DISABLE};
    gpio_config(&boot_cfg);

    bool psram_ok = stage_psram();
    bool codec_ok = stage_codec();
    bool pa_ok = stage_pa();

    bool mic_ok = false;
    if (codec_ok) {
        ESP_LOGI(TAG, "STAGE_MIC_BEGIN speak/tap near the microphone for 5s");
        int peak_max = 0;
        for (int i = 0; i < 10; i++) {
            int p = mic_meter(500, "live");
            if (p > peak_max) peak_max = p;
            vTaskDelay(pdMS_TO_TICKS(20));
        }
        mic_ok = peak_max >= 300;
        ESP_LOGI(TAG, "MIC_TEST=%s peak_max=%d (tap or speak during the 5s; <300 means very weak)",
                 mic_ok ? "PASS" : "WEAK", peak_max);
        ESP_LOGI(TAG, "STAGE_MIC_END");
    } else {
        ESP_LOGE(TAG, "STAGE_MIC_SKIPPED reason=codec");
    }
    stage_led();

    int last_key = gpio_get_level(PIN_KEY);
    int last_boot = gpio_get_level(PIN_BOOT);

    ESP_LOGI(TAG, "SELFTEST_SUMMARY psram=%s codec=%s pa=%s mic=%s led=MANUAL buttons=MANUAL",
             psram_ok ? "PASS" : "FAIL", codec_ok ? "PASS" : "FAIL", pa_ok ? "PASS" : "FAIL",
             mic_ok ? "PASS" : "WEAK");
    ESP_LOGI(TAG, "KEEPALIVE: mic meter every 1s, watch the ring and press buttons");

    int tick = 0;
    while (1) {
        if (s_codec != NULL) {
            mic_meter(300, "steady");
        }
        button_scan(last_key, last_boot);
        last_key = gpio_get_level(PIN_KEY);
        last_boot = gpio_get_level(PIN_BOOT);
        tick++;
        if (s_rmt != NULL) {
            /* 呼吸灯：证明灯环数据线一直可控 */
            uint8_t v = (uint8_t)(8 + (tick % 20));
            led_write(0, v, 0);
        }
        vTaskDelay(pdMS_TO_TICKS(1000));
    }
}
