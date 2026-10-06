/** NetworkConfig：唯一网络配置入口；-D同名宏或LocalSecrets.h可覆盖。
 * OTA/Telnet密码必须非空。示例密码用于首次测试，请改成场地独立密码。
 * HOSTNAME同一局域网内必须唯一；保持固定才容易找到OTA端口。
 */
#pragma once
#include <Arduino.h>
#if __has_include("LocalSecrets.h")
#include "LocalSecrets.h"
#endif
#ifndef TOYDOG_WIFI_SSID
#define TOYDOG_WIFI_SSID "Symbo-Launchpad"
#endif
#ifndef TOYDOG_WIFI_PASSWORD
#define TOYDOG_WIFI_PASSWORD "CHANGE-ME-WIFI"
#endif
#ifndef TOYDOG_OTA_HOSTNAME
#define TOYDOG_OTA_HOSTNAME "toydog-reset"
#endif
#ifndef TOYDOG_OTA_PASSWORD
#define TOYDOG_OTA_PASSWORD "ChangeMe-OTA-2026"
#endif
#ifndef TOYDOG_TELNET_PASSWORD
#define TOYDOG_TELNET_PASSWORD "ChangeMe-Console-2026"
#endif
#ifndef TOYDOG_TELNET_PORT
#define TOYDOG_TELNET_PORT 23
#endif
#ifndef TOYDOG_OTA_WINDOW_MS
#define TOYDOG_OTA_WINDOW_MS 300000UL
#endif
#ifndef TOYDOG_WIFI_RETRY_MS
#define TOYDOG_WIFI_RETRY_MS 5000UL
#endif
#ifndef TOYDOG_WIFI_STATUS_LOG_MS
#define TOYDOG_WIFI_STATUS_LOG_MS 5000UL
#endif
#ifndef TOYDOG_AUTO_ACTION_AFTER_WINDOW
#define TOYDOG_AUTO_ACTION_AFTER_WINDOW 0
#endif
#ifndef TOYDOG_BLE_ENABLED
#define TOYDOG_BLE_ENABLED 1
#endif
struct NetworkConfig {
  static constexpr const char* WIFI_SSID = TOYDOG_WIFI_SSID;          // 2.4GHz场地SSID。
  static constexpr const char* WIFI_PASSWORD = TOYDOG_WIFI_PASSWORD;  // 路由器密码，不输出到日志。
  static constexpr const char* OTA_HOSTNAME =
      TOYDOG_OTA_HOSTNAME;  // mDNS名称，每台狗在场地内唯一且固定。
  static constexpr const char* OTA_PASSWORD = TOYDOG_OTA_PASSWORD;  // ArduinoOTA上传密码。
  static constexpr const char* TELNET_PASSWORD =
      TOYDOG_TELNET_PASSWORD;  // Telnet AUTH及HTTP Basic共用测试密码。
  static constexpr uint16_t TELNET_PORT = TOYDOG_TELNET_PORT, HTTP_PORT = 80, OTA_PORT = 3232;
  static constexpr uint32_t OTA_WINDOW_MS = TOYDOG_OTA_WINDOW_MS;  // 仅累计连接且未上传的毫秒。
  static constexpr uint32_t WIFI_RETRY_MS = TOYDOG_WIFI_RETRY_MS;  // 基础重连间隔，最多6倍退避。
  static constexpr uint32_t WIFI_STATUS_LOG_MS = TOYDOG_WIFI_STATUS_LOG_MS;
  static constexpr uint32_t IDLE_WINDOW_DELAY_MS = 3000, WIFI_OFF_TIMEOUT_MS = 3000,
                            AUTH_TIMEOUT_MS = 10000;
  static constexpr uint32_t INPUT_RESUME_MS = 30;  // 上传失败后的输入静默清缓冲时间，真实毫秒。
  static constexpr uint8_t RETRY_BEGIN_EVERY = 3, RETRY_BACKOFF_MAX = 6;
  static constexpr bool AUTO_ACTION_AFTER_WINDOW = TOYDOG_AUTO_ACTION_AFTER_WINDOW;
  static constexpr bool BLE_ENABLED = TOYDOG_BLE_ENABLED;
  static constexpr const char* BLE_NAME = "ToyDog-S3";
  static constexpr const char* BLE_SERVICE = "6E400001-B5A3-F393-E0A9-E50E24DCCA9E";
  static constexpr const char* BLE_RX = "6E400002-B5A3-F393-E0A9-E50E24DCCA9E";
  static constexpr const char* BLE_TX = "6E400003-B5A3-F393-E0A9-E50E24DCCA9E";
};
static_assert(sizeof(TOYDOG_OTA_PASSWORD) > 1 && sizeof(TOYDOG_TELNET_PASSWORD) > 1,
              "OTA/Telnet password cannot be empty");
static_assert(TOYDOG_TELNET_PORT > 0 && TOYDOG_TELNET_PORT <= 65535, "Invalid Telnet port");
static_assert(TOYDOG_OTA_WINDOW_MS > 0 && TOYDOG_WIFI_RETRY_MS > 0,
              "Network timing must be positive");
