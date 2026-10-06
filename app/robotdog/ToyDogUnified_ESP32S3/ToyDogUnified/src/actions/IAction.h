/** IAction：非阻塞动作协议；begin仅在公共复位完成后调用。 */
#pragma once
#include <Arduino.h>
enum class ActionType : uint8_t {
  Reset,
  Forward,
  Backward,
  TurnLeft,
  TurnRight,
  RollLeft,
  RollRight,
  FrontRoll,
  BackRoll,
  Greet,
  Pee,
  Handstand,
  FrogJump,
  Dance,
  Count
};
class IAction {
 public:
  virtual ~IAction() = default;
  virtual const char* name() const = 0;
  virtual ActionType type() const = 0;
  virtual uint8_t version() const = 0;
  virtual void begin(uint32_t now) = 0;
  virtual void update(uint32_t now, uint32_t dt) = 0;
  virtual bool isFinished() const = 0;
  virtual void cancel() = 0;
  virtual void printParameters() = 0;
  virtual bool validate() = 0;
  virtual bool isFault() const {
    return false;
  }
  virtual bool isTestHold() const {
    return false;
  }
  virtual const char* phase() {
    return "RUN";
  }
  virtual void adjustSpeed(char) {}
};
