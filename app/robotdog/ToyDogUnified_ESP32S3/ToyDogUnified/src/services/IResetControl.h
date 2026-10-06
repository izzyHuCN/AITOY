/** 公共复位接口：所有复位原因使用同一个内核；只有释放等待和完成后保持选项不同。 */
#pragma once
#include <cstdint>
enum class ResetReason { Boot, BeforeAction, AfterAction, Interrupted, WindowExpired, User };
struct ResetOptions {
  ResetReason reason = ResetReason::User;
  bool skipPowerWait = true;
  bool holdBrake = true;
};
class IResetControl {
 public:
  virtual ~IResetControl() = default;
  virtual bool requestReset(ResetOptions, uint32_t) = 0;
  virtual void update(uint32_t) = 0;
  virtual bool isDone() const = 0;
  virtual bool isFault() const = 0;
  virtual void abort() = 0;
  virtual const char* phase() = 0;
};
