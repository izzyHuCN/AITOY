/* ESP-Spot S3 only: official llm_touch_toy README + esp32_s3_spot board pins.
 * No Wi-Fi, cloud, NVS writes, ring, touch, or motion actions.
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "driver/gpio.h"
#include "driver/i2c_master.h"
#include "driver/i2s_std.h"
#include "esp_log.h"
#include "esp_codec_dev.h"
#include "esp_codec_dev_defaults.h"
#include "soc/gpio_reg.h"
#include "soc/soc.h"
#include "esp_rom_sys.h"

static const char *TAG="AUDIO_POWER_CHECK";
static i2s_chan_handle_t tx,rx;
static volatile bool tone_on;
static esp_codec_dev_handle_t codec;
static volatile bool replay_requested;

static void command_task(void *unused) {
    char command[24];
    while(1) {
        if(fgets(command,sizeof(command),stdin) && command[0]=='t') replay_requested=true;
        vTaskDelay(pdMS_TO_TICKS(20));
    }
}

static void pa_level(int level) {
    ESP_ERROR_CHECK(gpio_hold_dis(GPIO_NUM_40));
    gpio_config_t cfg={.pin_bit_mask=1ULL<<GPIO_NUM_40,.mode=GPIO_MODE_INPUT_OUTPUT};
    ESP_ERROR_CHECK(gpio_config(&cfg));
    ESP_ERROR_CHECK(gpio_set_level(GPIO_NUM_40,level));
    vTaskDelay(pdMS_TO_TICKS(10));
    ESP_LOGI(TAG,"PA40 commanded=%d output_latch=%u output_enable=%u input=%d",level,
        (unsigned)((REG_READ(GPIO_OUT1_REG)>>8)&1),(unsigned)((REG_READ(GPIO_ENABLE1_REG)>>8)&1),gpio_get_level(GPIO_NUM_40));
}

static bool power_sample(const char *stage) {
    unsigned high=0,agreement=0;
    for(int n=0;n<512;n++) {
        uint32_t pins=REG_READ(GPIO_IN_REG);
        high+=(pins>>6)&1;
        agreement+=((pins>>6)&1)==((pins>>17)&1);
        esp_rom_delay_us(37+n%7);
    }
    ESP_LOGI(TAG,"POWER_SAMPLE %s GPIO6_high=%u/512 GPIO6_GPIO17_agreement=%u/512 output_latch6=%u",
        stage,high,agreement,(unsigned)((REG_READ(GPIO_OUT_REG)>>6)&1));
    return high==512;
}

static void power_high(gpio_num_t pin) {
    ESP_ERROR_CHECK(gpio_hold_dis(pin));
    gpio_config_t cfg={.pin_bit_mask=1ULL<<pin,.mode=GPIO_MODE_INPUT_OUTPUT,
        .pull_up_en=GPIO_PULLUP_DISABLE,.pull_down_en=GPIO_PULLDOWN_DISABLE,
        .intr_type=GPIO_INTR_DISABLE};
    ESP_ERROR_CHECK(gpio_config(&cfg));
    ESP_ERROR_CHECK(gpio_set_level(pin,1));
    vTaskDelay(pdMS_TO_TICKS(20));
    int level=gpio_get_level(pin);
    ESP_LOGI(TAG,"POWER GPIO%d requested=1 digital_readback=%d",pin,level);
    ESP_ERROR_CHECK(level==1 ? ESP_OK : ESP_FAIL);
    ESP_ERROR_CHECK(gpio_hold_en(pin));
}

static void tx_task(void *unused) {
    int16_t samples[256]={0};
    unsigned phase=0;
    while(1) {
        for(int n=0;n<256;n++) {
            int16_t v=tone_on ? (int16_t)(5000.0*sin(2.0*M_PI*880.0*(phase++%16000)/16000.0)) : 0;
            samples[n]=v;
        }
        int err=esp_codec_dev_write(codec,samples,sizeof(samples));
        if(err) {ESP_LOGE(TAG,"WRITE rc=%d",err);vTaskDelay(pdMS_TO_TICKS(100));}
    }
}

static double measure(int ms,const char *label) {
    int16_t samples[256]={0};
    double squares=0,sum=0;
    int peak=0;
    size_t count=0,nonzero=0;
    for(int round=0;round<(ms+15)/16;round++) {
        int err=esp_codec_dev_read(codec,samples,sizeof(samples));
        if(err) {ESP_LOGE(TAG,"READ rc=%d",err);return -1;}
        if(round==0) ESP_LOGI(TAG,"RAW %s %04x %04x %04x %04x OUT6=%u IN6=%d",label,
            (unsigned)(uint16_t)samples[0],(unsigned)(uint16_t)samples[1],(unsigned)(uint16_t)samples[2],
            (unsigned)(uint16_t)samples[3],(unsigned)((REG_READ(GPIO_OUT_REG)>>6)&1),gpio_get_level(GPIO_NUM_6));
        for(int n=0;n<256;n++) {
            int v=samples[n]; int absval=abs(v);
            squares+=(double)v*v; sum+=v;
            if(absval>peak) peak=absval;
            if(v) nonzero++;
        }
        count+=256;
    }
    double mean=sum/count,rms=sqrt(squares/count),ac_rms=sqrt(fmax(0,squares/count-mean*mean));
    ESP_LOGI(TAG,"MONO_METER %s n=%u rms=%.2f ac_rms=%.2f mean=%.2f peak=%d nonzero=%u GPIO6=%d PA40=%d",
        label,(unsigned)count,rms,ac_rms,mean,peak,(unsigned)nonzero,gpio_get_level(GPIO_NUM_6),gpio_get_level(GPIO_NUM_40));
    return ac_rms;
}

void app_main(void) {
    vTaskDelay(pdMS_TO_TICKS(1500));
    ESP_LOGI(TAG,"REV6: standalone PA control and volume100; send t for timed replay");
    power_high(GPIO_NUM_4);
    power_high(GPIO_NUM_6);
    bool static_power_ok=power_sample("before_I2S");
    vTaskDelay(pdMS_TO_TICKS(200));
    gpio_config_t pa={.pin_bit_mask=1ULL<<GPIO_NUM_40,.mode=GPIO_MODE_INPUT_OUTPUT};
    ESP_ERROR_CHECK(gpio_config(&pa));
    ESP_ERROR_CHECK(gpio_set_level(GPIO_NUM_40,0));
    i2c_master_bus_handle_t bus;
    i2c_master_bus_config_t bus_cfg={.i2c_port=I2C_NUM_0,.sda_io_num=GPIO_NUM_2,
        .scl_io_num=GPIO_NUM_1,.clk_source=I2C_CLK_SRC_DEFAULT,.glitch_ignore_cnt=7,
        .flags.enable_internal_pullup=true};
    ESP_ERROR_CHECK(i2c_new_master_bus(&bus_cfg,&bus));
    esp_err_t probe=i2c_master_probe(bus,0x18,500);
    ESP_LOGI(TAG,"CODEC I2C address=0x18 probe=%s (not a voltage measurement)",esp_err_to_name(probe));
    ESP_ERROR_CHECK(probe);
    i2s_chan_config_t chan=I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_0,I2S_ROLE_MASTER);
    chan.auto_clear_after_cb=true;
    ESP_ERROR_CHECK(i2s_new_channel(&chan,&tx,&rx));
    i2s_std_config_t cfg={
        .clk_cfg=I2S_STD_CLK_DEFAULT_CONFIG(16000),
        .slot_cfg=I2S_STD_PHILIPS_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_16BIT,I2S_SLOT_MODE_STEREO),
        .gpio_cfg={.mclk=GPIO_NUM_NC,.bclk=GPIO_NUM_16,.ws=GPIO_NUM_17,.dout=GPIO_NUM_18,.din=GPIO_NUM_15}
    };
    ESP_ERROR_CHECK(i2s_channel_init_std_mode(tx,&cfg));
    ESP_ERROR_CHECK(i2s_channel_init_std_mode(rx,&cfg));
    audio_codec_i2s_cfg_t data_cfg={.port=I2S_NUM_0,.rx_handle=rx,.tx_handle=tx};
    const audio_codec_data_if_t *data=audio_codec_new_i2s_data(&data_cfg);
    audio_codec_i2c_cfg_t ctrl_cfg={.port=I2C_NUM_0,.addr=ES8311_CODEC_DEFAULT_ADDR,.bus_handle=bus};
    const audio_codec_ctrl_if_t *ctrl=audio_codec_new_i2c_ctrl(&ctrl_cfg);
    ESP_ERROR_CHECK(ctrl ? ESP_OK : ESP_FAIL);
    uint8_t warmup=0x08,check=0;
    int warmup_rc=-1;
    for(int retry=0;retry<3;retry++) {
        warmup_rc=ctrl->write_reg(ctrl,0x44,1,&warmup,1);
        if(!warmup_rc) warmup_rc=ctrl->read_reg(ctrl,0x44,1,&check,1);
        if(!warmup_rc && check==warmup) break;
        vTaskDelay(pdMS_TO_TICKS(100));
    }
    ESP_LOGI(TAG,"CODEC warmup rc=%d register44=%02x",warmup_rc,check);
    ESP_ERROR_CHECK(warmup_rc==0 && check==warmup ? ESP_OK : ESP_FAIL);
    const audio_codec_gpio_if_t *gpio=audio_codec_new_gpio();
    es8311_codec_cfg_t es={.ctrl_if=ctrl,.gpio_if=gpio,.codec_mode=ESP_CODEC_DEV_WORK_MODE_BOTH,
        .pa_pin=GPIO_NUM_40,.use_mclk=false,.hw_gain={.pa_voltage=5.0,.codec_dac_voltage=3.3}};
    const audio_codec_if_t *chip=es8311_codec_new(&es);
    esp_codec_dev_cfg_t dev_cfg={.dev_type=ESP_CODEC_DEV_TYPE_IN_OUT,.codec_if=chip,.data_if=data};
    codec=esp_codec_dev_new(&dev_cfg);
    ESP_ERROR_CHECK(codec ? ESP_OK : ESP_FAIL);
    esp_codec_dev_sample_info_t info={.bits_per_sample=16,.channel=1,.channel_mask=0,.sample_rate=16000};
    ESP_ERROR_CHECK(esp_codec_dev_open(codec,&info));
    ESP_ERROR_CHECK(esp_codec_dev_set_out_vol(codec,70));
    ESP_ERROR_CHECK(gpio_set_level(GPIO_NUM_40,0));
    ESP_ERROR_CHECK(gpio_input_enable(GPIO_NUM_40));
    ESP_LOGI(TAG,"POWER AFTER_CODEC GPIO6 latch=%u pin=%d PA40=%d",(unsigned)((REG_READ(GPIO_OUT_REG)>>6)&1),gpio_get_level(GPIO_NUM_6),gpio_get_level(GPIO_NUM_40));
    for(int reg=0xfd;reg<=0xff;reg++) {
        int value=0,err=esp_codec_dev_read_reg(codec,reg,&value);
        ESP_LOGI(TAG,"CODEC ID reg=%02x value=%02x rc=%d",reg,value,err);
    }
    gpio_dump_io_configuration(stdout,(1ULL<<6)|(1ULL<<15)|(1ULL<<16)|(1ULL<<17)|(1ULL<<18)|(1ULL<<40));
    const int registers[]={0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0a,0x0d,0x0e,0x10,0x11,0x12,0x13,0x14,0x15,0x16,0x17,0x31,0x32,0x44,0x45};
    for(int i=0;i<sizeof(registers)/sizeof(registers[0]);i++) {
        int value=0,err=esp_codec_dev_read_reg(codec,registers[i],&value);
        ESP_LOGI(TAG,"CODEC CONFIG reg=%02x value=%02x rc=%d",registers[i],value,err);
    }
    bool clocked_power_ok=power_sample("after_I2S");
    if(!static_power_ok || !clocked_power_ok) {
        ESP_LOGE(TAG,"POWER_GATE_FAILED: keeping PA muted; stopping I2S; not a chip damage verdict");
        esp_codec_dev_close(codec);
        ESP_ERROR_CHECK(gpio_set_level(GPIO_NUM_40,0));
        ESP_ERROR_CHECK(gpio_set_direction(GPIO_NUM_17,GPIO_MODE_INPUT));
        power_sample("after_WS_high_impedance");
        while(1) vTaskDelay(pdMS_TO_TICKS(1000));
    }
    ESP_ERROR_CHECK(xTaskCreate(tx_task,"tone_output",3072,NULL,5,NULL)==pdPASS?ESP_OK:ESP_FAIL);
    for(int gain=30;gain<=42;gain+=12) {
        ESP_ERROR_CHECK(esp_codec_dev_set_in_gain(codec,gain));
        tone_on=false; vTaskDelay(pdMS_TO_TICKS(200));
        measure(1000,"muted_PA");
    }
    ESP_ERROR_CHECK(esp_codec_dev_set_in_gain(codec,30));
    ESP_ERROR_CHECK(esp_codec_dev_set_out_vol(codec,100));
    double quiet=measure(1000,"before_tone");
    pa_level(1);
    tone_on=true;
    ESP_LOGI(TAG,"TONE_START 880Hz 1s");
    double signal=measure(1000,"speaker_tone");
    tone_on=false;
    pa_level(0);
    ESP_LOGI(TAG,"LOOPBACK quiet_ac=%.2f tone_ac=%.2f pickup_db=%.2f",quiet,signal,20.0*log10((signal+1)/(quiet+1)));
    ESP_LOGI(TAG,"LIVE_READY: speak near microphone; no button needed. No cloud calls.");
    ESP_ERROR_CHECK(xTaskCreate(command_task,"serial_commands",3072,NULL,4,NULL)==pdPASS?ESP_OK:ESP_FAIL);
    while(1) {
        if(replay_requested) {
            replay_requested=false;
            pa_level(1); tone_on=true;
            ESP_LOGI(TAG,"SERIAL_TONE_START 880Hz 2s volume100");
            measure(2000,"serial_tone");
            tone_on=false;pa_level(0);
            ESP_LOGI(TAG,"SERIAL_TONE_END_MUTED");
        }
        measure(1000,"live");
    }
}
