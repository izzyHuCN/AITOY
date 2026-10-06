/** 上传输入隔离：丢弃上传期间积压的BLE指令；失败后30ms清空串口/网络缓冲。
 * 官方OTA同步handle返回后才继续主循环，不允许旧指令意外启动腿。纯时钟内核可主机测试。
 */
#pragma once
#include <cstdint>
class UploadInputGate {
 public:
  explicit UploadInputGate(uint32_t quietMs) : quiet(quietMs) {}
  void begin(uint32_t now) {
    active = true;
    start = now;
  }
  void end(uint32_t now) {
    if (active) {
      finish = now;
      intervalValid = true;
    }
    active = false;
    ended = now;
    quietValid = true;
  }
  bool blocks(uint32_t eventTime, uint32_t now) const {
    return active || (quietValid && now - ended < quiet) ||
           (intervalValid && eventTime - start <= finish - start);
  }

 private:
  uint32_t quiet, start = 0, finish = 0, ended = 0;
  bool active = false, intervalValid = false, quietValid = false;
};
