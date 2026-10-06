/** Reset按钮由管理器请求一次公共复位；此类作为注册表可扩展的无轨迹动作。 */
#pragma once
#include "IAction.h"
class ResetOnlyAction final : public IAction {
 public:
  const char* name() const override {
    return "复位";
  }
  ActionType type() const override {
    return ActionType::Reset;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {
    done = true;
  }
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return done;
  }
  void cancel() override {
    done = true;
  }
  void printParameters() override {}
  bool validate() override {
    return true;
  }

 private:
  bool done = true;
};
