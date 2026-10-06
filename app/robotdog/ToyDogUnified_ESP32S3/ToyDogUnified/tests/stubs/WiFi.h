#pragma once
#include "Arduino.h"
constexpr int WIFI_OFF = 0, WIFI_STA = 1;
class WiFiStub {
  int modeValue = 0;

 public:
  int getMode() const {
    return modeValue;
  }
  void mode(int x) {
    modeValue = x;
  }
};
inline WiFiStub WiFi;
