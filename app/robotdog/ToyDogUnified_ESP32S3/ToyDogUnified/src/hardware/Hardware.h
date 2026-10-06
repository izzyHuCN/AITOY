/** Hardware：共享硬件门面，ADC/电机/四个腿对象只初始化一次。 */
#pragma once
#include "AdcRingFilter.h"
#include "Leg.h"
class Hardware {
 public:
  ControlState data;
  AdcRingFilter filter{data};
  MotorDriver motor{data};
  Leg legs[4] = {{0, motor, data}, {1, motor, data}, {2, motor, data}, {3, motor, data}};
  bool begin() {
    analogReadResolution(12);
    for (int i = 0; i < 4; ++i)
      analogSetPinAttenuation(BoardConfig::POT[i], ADC_11db);
    return motor.begin();
  }
  void allowMotion(bool allow) {
    data.motionAllowed = allow;
  }
};
