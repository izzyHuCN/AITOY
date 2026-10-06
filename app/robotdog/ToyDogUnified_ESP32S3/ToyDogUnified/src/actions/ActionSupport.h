/** ActionSupport：迁移动作共用硬件门面与完成标记。
 * 旧动作命令通过sourceMotorDir转成基准命令，保证相同u的实际电气PWM不变。
 * 不包含任何复位函数；结束/取消只停止输出，由ActionManager调用ResetService。
 */
#pragma once
#include "IAction.h"
#include "../hardware/HardwareAccess.h"
#include <cmath>
#include <algorithm>
using std::isfinite;
class ActionSupport : public IAction, protected HardwareAccess {
 public:
  explicit ActionSupport(Hardware& hardware, bool oldDirection = false)
      : HardwareAccess(hardware), oldProfile(oldDirection) {}
  bool isFinished() const override {
    return finished;
  }
  bool isFault() const override {
    return fault;
  }
  void cancel() override {
    brakeAllHardware();
    finished = true;
    cancelled = true;
  }

 protected:
  bool finished = true, fault = false, cancelled = false;
  void startLifecycle() {
    finished = false;
    fault = false;
    cancelled = false;
  }
  void markFinished() {
    brakeAllHardware();
    finished = true;
  }
  void enterFault(const char* reason) {
    Console.printf("FAULT action=%s reason=%s\n", name(), reason);
    releaseAllHardware();
    fault = true;
    finished = true;
  }
  void driveADC(int i, int u) {
    const int sourceSign = oldProfile ? -1 : BoardConfig::motorDir[i];
    HardwareAccess::driveADC(i, u * sourceSign * BoardConfig::motorDir[i]);
  }

 private:
  bool oldProfile;
};
