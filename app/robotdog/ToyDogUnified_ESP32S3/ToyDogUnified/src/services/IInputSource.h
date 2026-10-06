/** 输入源只产事件。硬件运动只在主循环处理事件后执行。 */
#pragma once
#include "InputEvent.h"
class IInputSource {
 public:
  virtual ~IInputSource() = default;
  virtual void poll(uint32_t now) = 0;
  virtual bool pop(InputEvent& event) = 0;
};
/** 固定32事件缓冲。BLE任务与主循环间使用ESP32临界区；只复制小结构。
 * 队列满时保留最新事件，紧急键清空本源旧事件；不同按钮仲裁由ActionManager决定。
 */
class BufferedInput : public IInputSource {
 public:
  explicit BufferedInput(InputOrigin source) : origin(source) {}
  void poll(uint32_t) override {}
  void feed(uint8_t value, uint32_t now) {
    ButtonId b;
    if (decodeButton(value, b))
      push({b, PressType::Down, now, origin});
  }
  void push(InputEvent event) {
    event.origin = origin;
    portENTER_CRITICAL(&mux);
    if (isUrgent(event.button)) {
      head = tail = count = 0;
    }
    if (count == kCapacity) {
      head = (head + 1) % kCapacity;
      --count;
      ++overflows;
    }
    events[tail] = event;
    tail = (tail + 1) % kCapacity;
    ++count;
    portEXIT_CRITICAL(&mux);
  }
  bool pop(InputEvent& event) override {
    portENTER_CRITICAL(&mux);
    bool ok = count > 0;
    if (ok) {
      event = events[head];
      head = (head + 1) % kCapacity;
      --count;
    }
    portEXIT_CRITICAL(&mux);
    return ok;
  }
  uint32_t overflowCount() {
    portENTER_CRITICAL(&mux);
    auto n = overflows;
    portEXIT_CRITICAL(&mux);
    return n;
  }

 private:
  static constexpr uint8_t kCapacity = 32;
  InputOrigin origin;
  InputEvent events[kCapacity]{};
  uint8_t head = 0, tail = 0, count = 0;
  uint32_t overflows = 0;
  portMUX_TYPE mux = portMUX_INITIALIZER_UNLOCKED;
};
