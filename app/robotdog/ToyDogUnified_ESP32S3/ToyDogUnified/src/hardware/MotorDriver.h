/** MotorDriver：两个DRV8833的唯一GPIO/PWM入口；失败时保持nSLEEP低。 */
#pragma once
#include "ControlState.h"
#include "BoardConfig.h"
#include <WiFi.h>
class MotorDriver {
 public:
  explicit MotorDriver(ControlState& data) : s(data) {}
  /** 初始化八路20kHz/8bit PWM，任一失败不允许唤醒。 */
  bool begin() {
    pinMode(BoardConfig::SLEEP_PIN, OUTPUT);
    digitalWrite(BoardConfig::SLEEP_PIN, LOW);
    bool ok = true;
    for (int i = 0; i < 4; ++i)
      for (int j = 0; j < 2; ++j) {
        pinMode(BoardConfig::M[i][j], OUTPUT);
        digitalWrite(BoardConfig::M[i][j], LOW);
        bool attached = ledcAttachChannel(BoardConfig::M[i][j], BoardConfig::PWM_HZ,
                                          BoardConfig::PWM_BITS, 2 * i + j);
        ok = attached && ok;
      }
    s.pwmReady = ok;
    releaseAllHardware();
    return ok;
  }
  /** 唤醒硬件；调度器确认网络已关闭后调用。 */
  void wake() {
    if (s.pwmReady && s.motionAllowed && !s.otaUploading && WiFi.getMode() == WIFI_OFF)
      digitalWrite(BoardConfig::SLEEP_PIN, HIGH);
  }
  /** electric：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void electric(int i, int u) {
    if (!s.pwmReady ||
        (u != 0 && (!s.motionAllowed || s.otaUploading || WiFi.getMode() != WIFI_OFF)))
      return;
    u = constrain(u, -BoardConfig::MAX_PWM, BoardConfig::MAX_PWM);
    if (u > 0) {
      ledcWrite(BoardConfig::M[i][1], 0);
      ledcWrite(BoardConfig::M[i][0], u);
    } else if (u < 0) {
      ledcWrite(BoardConfig::M[i][0], 0);
      ledcWrite(BoardConfig::M[i][1], -u);
    } else {
      ledcWrite(BoardConfig::M[i][0], 0);
      ledcWrite(BoardConfig::M[i][1], 0);
    }
    s.electricalPWM[i] = u;
  }
  /** driveADC：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void driveADC(int i, int u) {
    electric(i, u * BoardConfig::SGN[i] * BoardConfig::motorDir[i]);
  }
  /** brakeLeg：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void brakeLeg(int i) {
    if (!s.pwmReady || s.otaUploading)
      return;
    ledcWrite(BoardConfig::M[i][0], 255);
    ledcWrite(BoardConfig::M[i][1], 255);
    s.adcCommand[i] = 0;
    s.electricalPWM[i] = 0;
  }
  /** brakeAllHardware：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void brakeAllHardware() {
    if (!s.pwmReady || s.otaUploading) {
      releaseAllHardware();
      return;
    }
    digitalWrite(BoardConfig::SLEEP_PIN, HIGH);
    for (int i = 0; i < 4; i++)
      brakeLeg(i);
  }
  /** releaseAllHardware：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void releaseAllHardware() {
    if (s.pwmReady) {
      for (int i = 0; i < 4; i++) {
        electric(i, 0);
        s.adcCommand[i] = 0;
      }
    }
    digitalWrite(BoardConfig::SLEEP_PIN, LOW);
  }

 private:
  ControlState& s;
};
