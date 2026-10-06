/** UART兼容命令，每次最多读32字节，无等待。USB CDC需要单独避开GPIO19电机使能。 */
#pragma once
#include "IInputSource.h"
class SerialInputSource final : public BufferedInput {
 public:
  SerialInputSource() : BufferedInput(InputOrigin::Serial) {}
  void poll(uint32_t now) override {
    for (uint8_t i = 0; i < kReadBudget && Serial.available(); ++i)
      feed(uint8_t(Serial.read()), now);
  }

 private:
  static constexpr uint8_t kReadBudget = 32;
};
