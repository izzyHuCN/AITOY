#pragma once
#include <cstdint>
#include <cstddef>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <algorithm>
#include <string>
#include <vector>
#define HIGH 1
#define LOW 0
#define OUTPUT 1
#define ADC_11db 3
#define constrain(x, l, h) ((x) < (l) ? (l) : ((x) > (h) ? (h) : (x)))
using byte = uint8_t;
inline uint32_t testNow = 0;
inline int testAnalog[4] = {1881, 2763, 2510, 3050};
inline uint32_t testReads = 0;
inline int testPins[64]{};
inline int testPWM[64]{};
inline bool testAttach = true;
inline uint32_t millis() {
  return testNow;
}
inline void pinMode(int, int) {}
inline void digitalWrite(int pin, int value) {
  testPins[pin] = value;
}
inline bool ledcAttachChannel(int, int, int, int) {
  return testAttach;
}
inline void ledcWrite(int pin, int value) {
  testPWM[pin] = value;
}
inline void analogReadResolution(int) {}
inline void analogSetAttenuation(int) {}
inline void analogSetPinAttenuation(int, int) {}
inline int analogRead(int pin) {
  ++testReads;
  return testAnalog[14 - pin];
}
inline void delay(uint32_t ms) {
  testNow += ms;
}
inline void yield() {}
using portMUX_TYPE = int;
#define portMUX_INITIALIZER_UNLOCKED 0
#define portENTER_CRITICAL(x) ((void)0)
#define portEXIT_CRITICAL(x) ((void)0)
class Print {
 public:
  virtual ~Print() = default;
  virtual size_t write(uint8_t) = 0;
  virtual int availableForWrite() {
    return 128;
  }
  size_t write(const uint8_t* p, size_t n) {
    for (size_t i = 0; i < n; ++i)
      write(p[i]);
    return n;
  }
  size_t print(const char* s) {
    return write((const uint8_t*)s, strlen(s));
  }
  size_t print(char* s) {
    return print((const char*)s);
  }
  size_t print(const std::string& s) {
    return print(s.c_str());
  }
  template <class T>
  size_t print(T x) {
    return print(std::to_string(x));
  }
  size_t println() {
    return print("\n");
  }
  template <class T>
  size_t println(T x) {
    auto n = print(x);
    return n + println();
  }
};
class TestSerial : public Print {
 public:
  size_t write(uint8_t) override {
    return 1;
  }
  using Print::write;
  template <class... T>
  void printf(const char*, T...) {}
  void begin(int) {}
  int availableForWrite() {
    return 128;
  }
  int available() {
    return 0;
  }
  int read() {
    return -1;
  }
};
inline TestSerial Serial;
