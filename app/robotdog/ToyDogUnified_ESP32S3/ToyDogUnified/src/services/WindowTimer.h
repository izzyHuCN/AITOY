/** 纯时间内核：连接/上传状态在边界先结算前一段，再切换，uint32_t差值支持millis回绕。 */
#pragma once
#include <cstdint>
class WindowTimer {
 public:
  explicit WindowTimer(uint32_t limit) : limitMs(limit) {}
  void reset(uint32_t now) {
    used = 0;
    last = now;
    running = false;
  }
  void update(uint32_t now, bool connected, bool uploading) {
    if (running) {
      uint32_t dt = now - last;
      used = dt >= limitMs - used ? limitMs : used + dt;
    }
    last = now;
    running = connected && !uploading;
  }
  uint32_t remaining() const {
    return limitMs - used;
  }
  bool expired() const {
    return used >= limitMs;
  }

 private:
  uint32_t limitMs, used = 0, last = 0;
  bool running = false;
};
