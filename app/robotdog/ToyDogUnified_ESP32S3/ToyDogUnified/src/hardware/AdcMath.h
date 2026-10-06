/** 环形ADC数学工具：原基准公式，不改变符号或半圈边界。 */
#pragma once
#include "BoardConfig.h"
namespace AdcMath {
inline int normalizeADC(int value) {
  value %= BoardConfig::ADC_PERIOD;
  if (value < 0)
    value += BoardConfig::ADC_PERIOD;
  return value;
}
inline int circularSignedDelta(int current, int previous) {
  int delta = current - previous;
  if (delta > BoardConfig::ADC_PERIOD / 2)
    delta -= BoardConfig::ADC_PERIOD;
  if (delta < -BoardConfig::ADC_PERIOD / 2)
    delta += BoardConfig::ADC_PERIOD;
  return delta;
}
inline int circularAbsoluteDistance(int a, int b) {
  return abs(circularSignedDelta(a, b));
}
}  // namespace AdcMath
