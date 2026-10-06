/** InputManager：公平轮询输入源，30ms同源同键去抖；安全键不去抖。
 * 有界消费上限160条，足够清空所有5个固定32条缓冲。Up事件不执行动作。
 */
#pragma once
#include "IInputSource.h"
#include "../app/ActionPolicy.h"
class InputManager {
 public:
  void add(IInputSource& source) {
    if (count < kSources)
      sources[count++] = &source;
  }
  void poll(uint32_t now) {
    for (uint8_t i = 0; i < count; ++i)
      sources[i]->poll(now);
  }
  template <class Consumer>
  void dispatch(Consumer&& accept) {
    InputEvent batch[kSources * kSourceCapacity];
    size_t used = 0;
    InputEvent e;
    for (uint16_t round = 0; round < kSourceCapacity; ++round)
      for (uint8_t i = 0; i < count; ++i) {
        if (sources[i]->pop(e))
          batch[used++] = e;
      }
    // 有界插入排序；millis差值使用有符号比较，支持回绕附近的短时间输入。
    for (size_t i = 1; i < used; ++i) {
      InputEvent value = batch[i];
      size_t j = i;
      while (j > 0 && int32_t(batch[j - 1].timestamp - value.timestamp) > 0) {
        batch[j] = batch[j - 1];
        --j;
      }
      batch[j] = value;
    }
    for (size_t i = 0; i < used; ++i) {
      e = batch[i];
      if (e.press == PressType::Up)
        continue;
      auto origin = uint8_t(e.origin), button = uint8_t(e.button);
      if (origin >= uint8_t(InputOrigin::Count) || button >= uint8_t(ButtonId::Count))
        continue;
      if (!isUrgent(e.button) && seen[origin][button] &&
          e.timestamp - last[origin][button] < ActionPolicy::DEBOUNCE_MS)
        continue;
      seen[origin][button] = true;
      last[origin][button] = e.timestamp;
      accept(e);
    }
  }

 private:
  static constexpr uint8_t kSources = 5, kSourceCapacity = 32;
  IInputSource* sources[kSources]{};
  uint8_t count = 0;
  uint32_t last[uint8_t(InputOrigin::Count)][uint8_t(ButtonId::Count)]{};
  bool seen[uint8_t(InputOrigin::Count)][uint8_t(ButtonId::Count)]{};
};
