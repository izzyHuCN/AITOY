/** TODO：厂内遥控器协议、接收器引脚、CRC/重传尚未提供，不能猜测。
 * 接收驱动校验完整帧后调用submit(button,press,time)，不要在ISR操作电机。
 * 如果接收器使用ESP-NOW，它需要WiFi，与当前ADC2严格互斥策略不兼容。
 */
#pragma once
#include "IInputSource.h"
class RemoteControllerInputSource final : public BufferedInput {
 public:
  RemoteControllerInputSource() : BufferedInput(InputOrigin::Remote) {}
  void submit(ButtonId id, PressType press, uint32_t now) {
    push({id, press, now, InputOrigin::Remote});
  }
  void poll(uint32_t) override { /* TODO：在此轮询真实接收驱动；保留非阻塞接口。 */ }
};
