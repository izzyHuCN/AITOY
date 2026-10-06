/** TODO：未提供跳舞源码。禁止凭文字编造运动阶段或参数；不注册为可执行动作。
 * 收到DANCE仅报告未实现。拿到已验证源码后实现begin/update/validate并注册。
 */
#pragma once
#include "IAction.h"
class DanceActionV1 final : public IAction {
 public:
  const char* name() const override {
    return "跳舞待实现";
  }
  ActionType type() const override {
    return ActionType::Dance;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {}
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return true;
  }
  void cancel() override {}
  void printParameters() override {}
  bool validate() override {
    return false;
  }
};
