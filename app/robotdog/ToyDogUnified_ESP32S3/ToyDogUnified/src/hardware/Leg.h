/** Leg：单腿接口；动作只通过此类/硬件门面访问驱动。 */
#pragma once
#include "MotorDriver.h"
class Leg {
 public:
  Leg(uint8_t index, MotorDriver& driver, ControlState& data) : i(index), motor(driver), s(data) {}
  int position() const {
    return s.adc[i];
  }  // 已确认ADC；不自行采样。
  void driveADC(int pwm) {
    motor.driveADC(i, pwm);
  }
  void electric(int pwm) {
    motor.electric(i, pwm);
  }
  void brake() {
    motor.brakeLeg(i);
  }
  void release() {
    motor.electric(i, 0);
  }

 private:
  uint8_t i;
  MotorDriver& motor;
  ControlState& s;
};
