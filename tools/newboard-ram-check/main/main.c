// PSRAM probe (v5): 走公开 API，不猜映射地址。
// v4 的教训：esp_psram_init() 映射出来的虚拟地址不一定从 0x3C000000 开始，
// 直接往 0x3C000000 写会得到 "Dbus write to cache rejected"（这是地址没映射，
// 不是内存坏）。所以这里改用 heap：先 add_to_heap_allocator，再 malloc 一块
// 带 MALLOC_CAP_SPIRAM 的缓冲，拿到的指针一定落在真正映射过的区域里。
#include <stdint.h>
#include <stdbool.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "esp_log.h"
#include "esp_system.h"
#include "esp_chip_info.h"
#include "esp_psram.h"
#include "esp_private/esp_psram_extram.h"
#include "esp_heap_caps.h"

static const char *TAG = "PSRAM_PROBE";

// 分片写-读，每片 64KB 让出一次 CPU：
// 一次性刷 16MB 的 cache 操作本身就可能把看门狗喂爆，不能当成"内存坏"。
static uint32_t test_buf(uint8_t *base, uint32_t len)
{
    const uint32_t SLICE = 64 * 1024;
    uint32_t err = 0;
    for (uint32_t off = 0; off < len; off += SLICE) {
        uint32_t n = (len - off < SLICE) ? (len - off) : SLICE;
        volatile uint32_t *p = (volatile uint32_t *)(base + off);
        uint32_t words = n / 4;
        uint32_t seed = (uint32_t)(uintptr_t)(base + off) ^ 0xA5A5A5A5u;
        for (uint32_t i = 0; i < words; i++) {
            p[i] = (i * 2654435761u) ^ seed;
        }
        for (uint32_t i = 0; i < words; i++) {
            uint32_t exp = (i * 2654435761u) ^ seed;
            if (p[i] != exp) {
                err++;
            }
        }
        vTaskDelay(1);
    }
    return err;
}

// 每一级：malloc → 写读 → free。malloc 失败也不算坏，只说明没那么多可用。
static bool step_alloc(int step, uint32_t bytes, bool *corrupt)
{
    ESP_LOGW(TAG, "PSRAM_STEP_%d_BEGIN bytes=%u", step, (unsigned)bytes);
    uint8_t *buf = heap_caps_malloc(bytes, MALLOC_CAP_SPIRAM);
    if (buf == NULL) {
        ESP_LOGW(TAG, "PSRAM_STEP_%d_RESULT=NO_MEM", step);
        return true;   // 分配不到不算失败
    }
    uint32_t err = test_buf(buf, bytes);
    heap_caps_free(buf);
    ESP_LOGW(TAG, "PSRAM_STEP_%d_RESULT errors=%u", step, (unsigned)err);
    if (err) {
        *corrupt = true;
        return false;
    }
    return true;
}

void app_main(void)
{
    vTaskDelay(pdMS_TO_TICKS(1500));

    esp_chip_info_t chip;
    esp_chip_info(&chip);
    ESP_LOGW(TAG, "PSRAM_PROBE_BEGIN chip=esp32s3 cores=%d rev=%d", chip.cores, chip.revision);
    ESP_LOGW(TAG, "PROBE_CFG mode_oct=%d speed_mhz=%d", CONFIG_SPIRAM_MODE_OCT, CONFIG_SPIRAM_SPEED);

    bool pre = esp_psram_is_initialized();
    ESP_LOGW(TAG, "PSRAM_PREINIT=%d", (int)pre);

    esp_err_t err = ESP_OK;
    if (!pre) {
        ESP_LOGW(TAG, "PSRAM_INIT_BEGIN");
        vTaskDelay(pdMS_TO_TICKS(50));
        err = esp_psram_init();
        ESP_LOGW(TAG, "PSRAM_INIT_RESULT=%s", esp_err_to_name(err));
    }

    ESP_LOGW(TAG, "PSRAM_SIZE_REPORTED_MB=%u", (unsigned)(esp_psram_get_size() / (1024 * 1024)));

    if (err != ESP_OK) {
        ESP_LOGW(TAG, "PSRAM_VERDICT=INIT_FAILED");
        goto alive;
    }

    // 把外部内存接进 heap。这一步会真的往 PSRAM 里写 freertos 的块头，
    // 所以它本身也是一次"能不能碰"的检验；挂了会停在 BUILD_HEAP_BEGIN 之后。
    ESP_LOGW(TAG, "PSRAM_HEAP_BEGIN");
    esp_err_t hr = esp_psram_extram_add_to_heap_allocator();
    ESP_LOGW(TAG, "PSRAM_HEAP_RESULT=%s free_kb=%u", esp_err_to_name(hr),
             (unsigned)(heap_caps_get_free_size(MALLOC_CAP_SPIRAM) / 1024));

    {
        bool corrupt = false;
        if (!step_alloc(1, 4 * 1024, &corrupt) ||
            !step_alloc(2, 64 * 1024, &corrupt) ||
            !step_alloc(3, 1024 * 1024, &corrupt) ||
            !step_alloc(4, 4 * 1024 * 1024, &corrupt)) {
            ESP_LOGW(TAG, "PSRAM_VERDICT=USABLE_BUT_CORRUPT");
            goto alive;
        }
        ESP_LOGW(TAG, "PSRAM_VERDICT=USABLE");
    }

alive:
    ESP_LOGW(TAG, "PSRAM_PROBE_END");
    while (1) {
        ESP_LOGI(TAG, "ALIVE internal_free_kb=%u spiram_free_kb=%u",
                 (unsigned)(heap_caps_get_free_size(MALLOC_CAP_INTERNAL) / 1024),
                 (unsigned)(heap_caps_get_free_size(MALLOC_CAP_SPIRAM) / 1024));
        vTaskDelay(pdMS_TO_TICKS(3000));
    }
}
