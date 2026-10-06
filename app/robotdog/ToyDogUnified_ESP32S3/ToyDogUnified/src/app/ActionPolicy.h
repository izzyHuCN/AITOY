/** 调度策略：新增的一段动作边界，不修改原轨迹幅度/速度公式。 */
#pragma once
#include <Arduino.h>
#ifndef TOYDOG_GAIT_CYCLES
#define TOYDOG_GAIT_CYCLES 1
#endif
struct ActionPolicy {
  static constexpr float MIN_SPEED_SCALE = 0.4f, MAX_SPEED_SCALE = 3.0f,
                         SPEED_STEP = 0.1f;  // 统一调速命令范围，原默认倍率各类独立。
  static constexpr float SPEED_PRESETS[3] = {0.7f, 1.0f, 1.3f};  // 1/2/3按钮设定当前实例。
  static constexpr int HOLD_MID_PWM = 120,
                       HOLD_LOW_PWM = 60;  // 原共用gaitHoldPWM两个近区力度，0..255。
  static constexpr uint16_t GAIT_CYCLES =
      TOYDOG_GAIT_CYCLES;  // 前进/后退/转弯每次完整周期数；0连续直到打断。
  static constexpr uint8_t QUEUE_CAPACITY =
      16;                                      // 固定同按钮队列；满时拒绝并记录，不丢失已排队动作。
  static constexpr uint32_t DEBOUNCE_MS = 30;  // 同输入源同键去抖；STOP/BRAKE/RELEASE不延迟。
  static constexpr uint32_t LOG_MS = 100;      // 运动诊断输出节流，避免堵塞串口。
};
