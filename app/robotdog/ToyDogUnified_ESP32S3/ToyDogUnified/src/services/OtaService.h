/** OtaService：网络窗口独立状态机，唯一WiFi开关入口。
 * open先关运动闸；close直到确认WIFI_OFF才开运动闸。上传在ArduinoOTA主线程回调开始时释放。
 * 连接/上传暂停计时，失败给足5分钟；PWM/参数故障仍可发现设备。
 * ArduinoOTA.handle上传由官方库同步处理；上传时不运行运动/ADC，不声称运动指令能抢断上传。
 */
#pragma once
#include <WiFi.h>
#include <ArduinoOTA.h>
#include "../hardware/Hardware.h"
#include "../hardware/NetworkConfig.h"
#include "Logger.h"
#include "RemoteConsole.h"
#include "HttpControl.h"
#include "WindowTimer.h"
#include "UploadInputGate.h"
#include "IOtaControl.h"
enum class OtaState : uint8_t {
  Off,
  WifiConnecting,
  WifiConnected,
  OtaReady,
  OtaUploading,
  OtaError,
  Stopping,
  WindowExpired
};
class OtaService final : public IOtaControl {
 public:
  OtaService(Hardware& hardware, RemoteConsole& console, HttpControl& http)
      : hw(hardware), remote(console), web(http), timer(NetworkConfig::OTA_WINDOW_MS) {}
  bool isOff() const override {
    return state == OtaState::Off && WiFi.getMode() == WIFI_OFF;
  }
  bool isUploading() const override {
    return uploading;
  }
  bool blocksInput(uint32_t timestamp) const override {
    return inputGate.blocks(timestamp, millis());
  }
  const char* phase() const {
    return names[uint8_t(state)];
  }
  void open(uint32_t now, bool release) override {
    if (uploading)
      return;
    if (state != OtaState::Off) {
      timer.reset(now);
      timer.update(now, WiFi.status() == WL_CONNECTED, false);
      expired = false;
      Console.println("OTA window renewed");
      return;
    }
    hw.allowMotion(false);
    if (release)
      hw.motor.releaseAllHardware();
    else
      hw.motor.brakeAllHardware();
    timer.reset(now);
    expired = false;
    retryCount = 0;
    lastRetry = lastStatus = now;
    WiFi.setHostname(NetworkConfig::OTA_HOSTNAME);
    WiFi.mode(WIFI_STA);
    WiFi.setAutoReconnect(false);
    WiFi.setSleep(false);
    WiFi.begin(NetworkConfig::WIFI_SSID, NetworkConfig::WIFI_PASSWORD);
    setState(OtaState::WifiConnecting);
    Console.printf("WiFi begin ssid=%s hostname=%s\n", NetworkConfig::WIFI_SSID,
                   NetworkConfig::OTA_HOSTNAME);
  }
  void close(const char* reason) override {
    if (uploading) {
      Console.println("WARN OTA upload busy; window close rejected");
      return;
    }
    if (isOff())
      return;
    Console.printf("OTA close reason=%s\n", reason);
    hw.allowMotion(false);
    stopListeners();
    WiFi.disconnect(true);
    WiFi.mode(WIFI_OFF);
    stopStart = millis();
    stopWarned = false;
    setState(OtaState::Stopping);
    confirmOff();
  }
  bool takeExpired() override {
    bool value = expired;
    expired = false;
    return value;
  }
  void update(uint32_t now) {
    if (state == OtaState::Off)
      return;
    if (state == OtaState::Stopping) {
      confirmOff();
      if (state == OtaState::Stopping && !stopWarned &&
          now - stopStart >= NetworkConfig::WIFI_OFF_TIMEOUT_MS) {
        stopWarned = true;
        hw.motor.releaseAllHardware();
        Console.println("ERROR WiFi OFF unconfirmed: ADC/motion remain blocked");
      }
      return;
    }
    bool connected = WiFi.status() == WL_CONNECTED;
    timer.update(now, connected, uploading);
    if (connected && !listeners) {
      setState(OtaState::WifiConnected);
      Console.printf("WiFi IP=%s\n", WiFi.localIP().toString().c_str());
      startListeners();
    }
    if (!connected && listeners && !uploading) {
      stopListeners();
      setState(OtaState::WifiConnecting);
    }
    if (connected && listeners) {
      ArduinoOTA.handle();
      if (!uploading) {
        remote.update(now);
        web.update(now);
        if (state == OtaState::OtaError)
          setState(OtaState::OtaReady);
      }
    }
    if (!connected && !uploading) {
      uint32_t backoff =
          NetworkConfig::WIFI_RETRY_MS *
          std::min(uint32_t(retryCount + 1), uint32_t(NetworkConfig::RETRY_BACKOFF_MAX));
      if (now - lastRetry >= backoff) {
        lastRetry = now;
        ++retryCount;
        if (retryCount % NetworkConfig::RETRY_BEGIN_EVERY == 0) {
          WiFi.disconnect(false);
          WiFi.begin(NetworkConfig::WIFI_SSID, NetworkConfig::WIFI_PASSWORD);
          Console.printf("WiFi retry=%u begin\n", retryCount);
        } else {
          WiFi.reconnect();
          Console.printf("WiFi retry=%u reconnect\n", retryCount);
        }
      }
    }
    if (now - lastStatus >= NetworkConfig::WIFI_STATUS_LOG_MS) {
      lastStatus = now;
      Console.printf("NET state=%s status=%d IP=%s left=%lus upload=%u retry=%u\n", phase(),
                     int(WiFi.status()), WiFi.localIP().toString().c_str(),
                     (unsigned long)(timer.remaining() / 1000), uploading, retryCount);
    }
    if (timer.expired() && !uploading) {
      setState(OtaState::WindowExpired);
      expired = true;
      close("five connected minutes elapsed");
    }
  }

 private:
  Hardware& hw;
  RemoteConsole& remote;
  HttpControl& web;
  WindowTimer timer;
  UploadInputGate inputGate{NetworkConfig::INPUT_RESUME_MS};
  OtaState state = OtaState::Off;
  bool uploading = false, listeners = false, expired = false, stopWarned = false;
  uint32_t lastRetry = 0, lastStatus = 0, stopStart = 0;
  uint16_t retryCount = 0;
  int lastProgress = -1;
  static constexpr const char* names[] = {"OTA_OFF",   "WIFI_CONNECTING", "WIFI_CONNECTED",
                                          "OTA_READY", "OTA_UPLOADING",   "OTA_ERROR",
                                          "STOPPING",  "WINDOW_EXPIRED"};
  void setState(OtaState next) {
    if (state != next) {
      Console.printf("NET %s -> %s\n", phase(), names[uint8_t(next)]);
      state = next;
    }
  }
  void confirmOff() {
    if (WiFi.getMode() == WIFI_OFF) {
      setState(OtaState::Off);
      hw.allowMotion(true);
    }
  }
  void stopListeners() {
    if (listeners) {
      remote.end();
      web.end();
      ArduinoOTA.end();
      listeners = false;
    }
  }
  void startListeners() {
    ArduinoOTA.setHostname(NetworkConfig::OTA_HOSTNAME);
    ArduinoOTA.setPort(NetworkConfig::OTA_PORT);
    ArduinoOTA.setPassword(NetworkConfig::OTA_PASSWORD);
    ArduinoOTA.setRebootOnSuccess(true);
    ArduinoOTA.onStart([this]() {
      uint32_t now = millis();
      timer.update(now, true, true);
      inputGate.begin(now);
      hw.allowMotion(false);
      hw.data.otaUploading = true;
      hw.motor.releaseAllHardware();
      uploading = true;
      lastProgress = -1;
      setState(OtaState::OtaUploading);
      Console.println("OTA START: motors released, ADC and all motion blocked");
    });
    ArduinoOTA.onProgress([this](unsigned int progress, unsigned int total) {
      int percent = total ? int(uint64_t(progress) * 100 / total) : 0;
      if (percent != lastProgress) {
        lastProgress = percent;
        Console.printf("OTA progress=%d%%\n", percent);
        Console.flushBudget();
      }
    });
    ArduinoOTA.onEnd([this]() {
      hw.motor.releaseAllHardware();
      Console.println("OTA END success; reboot pending");
      Console.flushBudget();
    });
    ArduinoOTA.onError([this](ota_error_t code) {
      hw.motor.releaseAllHardware();
      hw.data.otaUploading = false;
      inputGate.end(millis());
      uploading = false;
      timer.reset(millis());
      timer.update(millis(), WiFi.status() == WL_CONNECTED, false);
      setState(OtaState::OtaError);
      Console.printf(
          "OTA ERROR code=%u (0 auth,1 begin,2 connect,3 receive,4 end); full window restored\n",
          unsigned(code));
    });
    ArduinoOTA.begin();
    listeners = true;
    remote.begin();
    web.begin();
    setState(OtaState::OtaReady);
    Console.printf("OTA ready hostname=%s port=%u HTTP=%u\n", NetworkConfig::OTA_HOSTNAME,
                   NetworkConfig::OTA_PORT, NetworkConfig::HTTP_PORT);
  }
};
