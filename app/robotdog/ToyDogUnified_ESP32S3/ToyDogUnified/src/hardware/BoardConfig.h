/** BoardConfig：唯一硬件/复位/ADC参数；以复位最终over(2).txt为准。
 * 单位：ADC=12位计数，PWM=0..255，MS=毫秒；所有数组顺序LF/RF/LB/RB。
 * GPIO19占用原生USB D-；使用UART桥，USB CDC On Boot关闭。
 */
#pragma once
#include <Arduino.h>
struct BoardConfig {
  // 两块DRV8833的IN1/IN2；顺序LF/RF/LB/RB。
  static inline constexpr uint8_t M[4][2] = {{4, 5}, {6, 7}, {15, 16}, {17, 18}};
  // 电位器GPIO11~14，ADC2；Wi-Fi关闭才采样。
  static inline constexpr uint8_t POT[4] = {14, 13, 12, 11};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t SLEEP_PIN = 19;
  // 当前实测中位ADC；所有动作以此为参考。
  static inline constexpr int CENTER[4] = {1881, 2763, 2510, 3050};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int SGN[4] = {-1, -1, -1, -1};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int motorDir[4] = {+1, -1, +1, -1};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_PERIOD = 4096;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SAMPLE_COUNT = 16;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_TRIM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SEAM_LOW = 450;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SEAM_HIGH = 3645;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_MAX_NORMAL_STEP = 300;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_MAX_WRAP_STEP = 1000;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t ADC_WRAP_CONFIRM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_RECOVERY_MAX_FROM_LAST = 1200;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_RECOVERY_MAX_STEP = 700;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t ADC_RECOVERY_CONFIRM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int RAW_CENTER_ARM_DISTANCE = 800;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int RAW_CENTER_CAPTURE_WINDOW = 120;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int HALF_TURN_TIE_SIGN[4] = {+1, +1, +1, +1};
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int FAST_PWM[4] = {255, 255, 255, 255};
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int NEAR_PWM[4] = {200, 200, 200, 200};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int NEAR_ZONE[4] = {300, 300, 300, 300};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int BASE_BRAKE_LEAD[4] = {40, 40, 40, 40};
  // 无量纲系数；保持复位基准。
  static inline constexpr float SPEED_BRAKE_GAIN[4] = {2.50f, 2.50f, 2.50f, 2.50f};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MIN_BRAKE_LEAD = 90;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MAX_BRAKE_LEAD = 230;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int START_ACCEPT_DB = 40;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int DIRECTION_CONFIRM_MIN_DELTA = 10;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t DIRECTION_REVERSE_BRAKE_TICKS = 1;
  // 无量纲系数；保持复位基准。
  static inline constexpr float SPEED_FILTER_ALPHA = 0.35f;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MAX_VALID_PROGRESS_PER_TICK = 180;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int CENTER_CROSS_MAX_SPAN = 1600;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int CENTER_APPROACH_TOLERANCE = 8;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t POWER_ON_WAIT_MS = 1000;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t FINAL_BRAKE_HOLD_MS = 150;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t HOME_MAX_MS = 5000;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t TICK_MS = 10;
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int MAX_PWM = 255;
  static inline constexpr uint32_t PWM_HZ = 20000;  // PWM载波Hz；源文件一致。
  static inline constexpr uint8_t PWM_BITS = 8;     // 8位占空比。
};
