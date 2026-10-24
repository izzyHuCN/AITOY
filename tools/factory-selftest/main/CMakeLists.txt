idf_component_register(SRCS "main.c" INCLUDE_DIRS "."
    REQUIRES esp_driver_gpio esp_driver_i2c esp_driver_i2s esp_driver_rmt esp_psram espressif__esp_codec_dev)