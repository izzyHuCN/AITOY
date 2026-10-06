/** ActionManager：静态版本注册、同键排队、异键立即取消。所有轨迹前后调用同一ResetService。
 * 相邻动作之间的一次AfterAction复位同时满足下一段的前置条件，避免无意义重复释放/归中。
 * RELEASE保持nSLEEP低；BRAKE保持满刹车；STOP取消后复位；OTA上传期间拒绝运动请求。
 */
#pragma once
#include "../actions/IAction.h"
#include "../hardware/Hardware.h"
#include "../hardware/NetworkConfig.h"
#include "../services/IResetControl.h"
#include "../services/IOtaControl.h"
#include "../services/FaultManager.h"
#include "../services/InputEvent.h"
#include "ActionPolicy.h"
enum class ManagerState : uint8_t {
  BootReset,
  Idle,
  WaitRadioOff,
  BeforeReset,
  Running,
  AfterReset,
  OtaMode,
  Fault,
  Released,
  ManualBrake
};
class ActionManager {
 public:
  ActionManager(Hardware& hardware, IResetControl& resetService, IOtaControl& otaService,
                FaultManager& faultService)
      : hw(hardware), reset(resetService), ota(otaService), faults(faultService) {}
  /** 静态实例注册，最多每种4版本，注册顺序即轮转顺序；版本号必须唯一。 */
  bool registerAction(IAction& action) {
    if (uint8_t(action.type()) >= uint8_t(ActionType::Count))
      return false;
    auto& row = registry[uint8_t(action.type())];
    if (row.count >= kVersions)
      return false;
    for (uint8_t i = 0; i < row.count; ++i)
      if (row.items[i]->version() == action.version())
        return false;
    row.items[row.count++] = &action;
    return true;
  }
  bool validateAll() {
    for (auto& row : registry)
      for (uint8_t i = 0; i < row.count; ++i)
        if (!row.items[i]->validate()) {
          Console.printf("ERROR invalid action=%s V%u\n", row.items[i]->name(),
                         row.items[i]->version());
          return false;
        }
    return true;
  }
  void boot(uint32_t now, bool valid) {
    if (!valid) {
      fail("PWM/configuration initialization failed", now);
      return;
    }
    hw.allowMotion(ota.isOff());
    if (!reset.requestReset({ResetReason::Boot, false, true}, now)) {
      fail("boot radio interlock", now);
      return;
    }
    setState(ManagerState::BootReset);
  }
  /** 主循环输入路径。取消/刹车在本调用立刻执行，复位和新动作随后10ms tick推进。 */
  void handle(const InputEvent& e) {
    uint32_t now = millis();
    Console.printf("INPUT src=%u button=%u press=%u time=%lu\n", unsigned(e.origin),
                   unsigned(e.button), unsigned(e.press), (unsigned long)e.timestamp);
    if (e.button == ButtonId::HELP) {
      help();
      return;
    }
    if (e.button == ButtonId::LOG) {
      verbose = !verbose;
      Console.printf("LOG=%u dropped=%lu\n", verbose, (unsigned long)Console.droppedCount());
      return;
    }
    if (ota.isUploading() || ota.blocksInput(e.timestamp)) {
      Console.println("WARN command rejected: OTA upload/buffer isolation; motors released");
      return;
    }
    switch (e.button) {
      case ButtonId::POSITION:
        printPosition();
        return;
      case ButtonId::NOISE:
        if (!ota.isOff()) {
          Console.println("NOISE unavailable with WiFi; close window using r or s, then n");
          return;
        }
        if (state != ManagerState::Released && state != ManagerState::ManualBrake &&
            state != ManagerState::Idle) {
          Console.println("NOISE needs idle/brake/release; use s then n");
          return;
        }
        noiseRemaining = kNoiseSamples;
        for (int i = 0; i < 4; ++i) {
          noiseMin[i] = 4095;
          noiseMax[i] = 0;
        }
        Console.println("NOISE bounded 100-tick diagnostic (BLE on); no trajectory change");
        return;
      case ButtonId::SPEED_UP:
      case ButtonId::SPEED_DOWN:
      case ButtonId::SPEED_1:
      case ButtonId::SPEED_2:
      case ButtonId::SPEED_3:
        if (current) {
          char c = e.button == ButtonId::SPEED_UP ? '+'
                   : e.button == ButtonId::SPEED_DOWN
                       ? '-'
                       : char('1' + uint8_t(e.button) - uint8_t(ButtonId::SPEED_1));
          current->adjustSpeed(c);
        } else
          Console.println("SPEED ignored: no active action");
        return;
      case ButtonId::RELEASE:
        stopCurrent();
        hw.motor.releaseAllHardware();
        ota.close("RELEASE");
        setState(ManagerState::Released);
        hw.data.state = ST_RELEASED;
        return;
      case ButtonId::BRAKE:
        stopCurrent();
        hw.motor.brakeAllHardware();
        ota.close("BRAKE");
        setState(ManagerState::ManualBrake);
        hw.data.state = ST_MANUAL_BRAKE;
        return;
      case ButtonId::OTA:
        stopCurrent();
        hw.motor.releaseAllHardware();
        ota.open(now, true);
        setState(ManagerState::OtaMode);
        return;
      case ButtonId::STOP:
        stopCurrent();
        requestBefore(nullptr, ResetReason::Interrupted, now);
        return;
      case ButtonId::RESET:
        stopCurrent();
        requestBefore(nullptr, ResetReason::User, now);
        return;
      default:
        break;
    }
    ActionType type = actionType(e.button);
    if (type == ActionType::Count)
      return;
    auto& row = registry[uint8_t(type)];
    if (!row.count) {
      Console.println("TODO DANCE: source missing; no trajectory registered");
      return;
    }
    bool same = (current && current->type() == type) || (pending && pending->type() == type);
    if (same && queueCount == ActionPolicy::QUEUE_CAPACITY) {
      Console.println("WARN same-button queue full; command rejected, version index unchanged");
      return;
    }
    IAction* selected = row.items[row.next];
    row.next = (row.next + 1) % row.count;
    Console.printf("SELECT action=%s V%u nextIndex=%u\n", selected->name(), selected->version(),
                   row.next);
    if (same) {
      queue[queueTail] = selected;
      queueTail = (queueTail + 1) % ActionPolicy::QUEUE_CAPACITY;
      ++queueCount;
      Console.printf("QUEUE count=%u\n", queueCount);
      return;
    }
    bool interrupted = current || pending || state == ManagerState::BootReset ||
                       state == ManagerState::BeforeReset || state == ManagerState::AfterReset;
    stopCurrent();
    requestBefore(selected, interrupted ? ResetReason::Interrupted : ResetReason::BeforeAction,
                  now);
  }
  /** 每10ms调用，dt是实际间隔；动作内部保留各自dt裁剪/速度时间语义。 */
  void update(uint32_t now, uint32_t dt) {
    if (ota.isUploading())
      return;
    if (ota.takeExpired()) {
      if (state == ManagerState::Fault || state == ManagerState::Released ||
          state == ManagerState::ManualBrake) {
        ota.open(now, true);
        return;
      }
      stopCurrent();
      expiredReset = true;
      requestBefore(nullptr, ResetReason::WindowExpired, now);
    }
    if (state == ManagerState::WaitRadioOff) {
      if (ota.isOff()) {
        hw.allowMotion(true);
        if (!reset.requestReset({reason, true, true}, now)) {
          fail("reset refused after WiFi OFF", now);
          return;
        }
        setState(ManagerState::BeforeReset);
      }
      return;
    }
    if (state == ManagerState::BootReset || state == ManagerState::BeforeReset ||
        state == ManagerState::AfterReset) {
      if (!ota.isOff()) {
        fail("radio unexpectedly on during reset", now);
        return;
      }
      hw.filter.sampleAll();
      reset.update(now);
      if (reset.isFault()) {
        fail("unified homing timeout", now);
        return;
      }
      if (!reset.isDone())
        return;
      if (state == ManagerState::AfterReset) {
        current = nullptr;
        if (queueCount) {
          pending = dequeue();
          startPending(now);
          return;
        }
      }
      if (pending) {
        startPending(now);
        return;
      }
      if (expiredReset && NetworkConfig::AUTO_ACTION_AFTER_WINDOW) {
        expiredReset = false;
        auto& row = registry[uint8_t(ActionType::Forward)];
        if (row.count) {
          pending = row.items[row.next];
          row.next = (row.next + 1) % row.count;
          startPending(now);
          return;
        }
      }
      expiredReset = false;
      enterIdle(now);
      return;
    }
    if (state == ManagerState::Running) {
      if (!ota.isOff() || !hw.data.motionAllowed) {
        fail("radio interlock while moving", now);
        return;
      }
      hw.filter.sampleAll();
      current->update(now, dt);
      if (current->isFault()) {
        fail("action reported fault", now);
        return;
      }
      if (current->isFinished()) {
        hw.motor.brakeAllHardware();
        if (!reset.requestReset({ResetReason::AfterAction, true, true}, now)) {
          fail("after-action reset refused", now);
          return;
        }
        setState(ManagerState::AfterReset);
      }
    } else if (state == ManagerState::Idle) {
      hw.motor.brakeAllHardware();
      if (now - idleSince >= NetworkConfig::IDLE_WINDOW_DELAY_MS) {
        ota.open(now, false);
        setState(ManagerState::OtaMode);
      }
    } else if (state == ManagerState::Released) {
      hw.motor.releaseAllHardware();
    } else if (state == ManagerState::ManualBrake) {
      hw.motor.brakeAllHardware();
    } else if (state == ManagerState::Fault) {
      hw.motor.releaseAllHardware();
      if (ota.isOff())
        ota.open(now, true);
    }
    if (noiseRemaining && ota.isOff() && hw.data.motionAllowed) {
      hw.filter.sampleAll();
      for (int i = 0; i < 4; ++i) {
        noiseMin[i] = std::min(noiseMin[i], hw.data.adcBatchCandidate[i]);
        noiseMax[i] = std::max(noiseMax[i], hw.data.adcBatchCandidate[i]);
      }
      if (--noiseRemaining == 0)
        for (int i = 0; i < 4; ++i)
          Console.printf(
              "NOISE leg=%d batchRange=%d..%d span=%d ADC (seam/motion need separate "
              "interpretation)\n",
              i, noiseMin[i], noiseMax[i], noiseMax[i] - noiseMin[i]);
    }
    if (verbose && now - lastLog >= ActionPolicy::LOG_MS) {
      lastLog = now;
      Console.printf("STATUS manager=%s action=%s V%u phase=%s reset=%s queue=%u\n", phase(),
                     current ? current->name() : "none", current ? current->version() : 0,
                     current ? current->phase() : "-", reset.phase(), queueCount);
      printPosition();
    }
  }
  const char* phase() const {
    return states[uint8_t(state)];
  }
  ManagerState getState() const {
    return state;
  }
  IAction* activeAction() const {
    return current;
  }
  uint8_t queuedCount() const {
    return queueCount;
  }
  void printPosition() {
    if (!ota.isOff()) {
      Console.println("ADC blocked: WiFi on; cached values only");
    }
    Console.printf("ADC=%d,%d,%d,%d PWM=%d,%d,%d,%d\n", hw.data.adc[0], hw.data.adc[1],
                   hw.data.adc[2], hw.data.adc[3], hw.data.electricalPWM[0],
                   hw.data.electricalPWM[1], hw.data.electricalPWM[2], hw.data.electricalPWM[3]);
  }
  void help() {
    Console.println(
        "r reset; w forward; x backward; l/d left/right; L/R side-roll; f/k front/back-roll; g "
        "greet; u pee; h handstand; j frog; t dance TODO; q STOP+reset; o OTA; b brake; s/space "
        "release; p cached ADC; v logs; n noise; +/-/123 active speed; ? help");
    if (current)
      current->printParameters();
  }

 private:
  static constexpr uint8_t kVersions = 4;
  static constexpr uint16_t kNoiseSamples = 100;
  struct Versions {
    IAction* items[kVersions]{};
    uint8_t count = 0, next = 0;
  };
  Hardware& hw;
  IResetControl& reset;
  IOtaControl& ota;
  FaultManager& faults;
  Versions registry[uint8_t(ActionType::Count)]{};
  IAction *current = nullptr, *pending = nullptr, *queue[ActionPolicy::QUEUE_CAPACITY]{};
  uint8_t queueHead = 0, queueTail = 0, queueCount = 0;
  ManagerState state = ManagerState::BootReset;
  ResetReason reason = ResetReason::User;
  uint32_t idleSince = 0, lastLog = 0;
  bool verbose = false, expiredReset = false;
  uint16_t noiseRemaining = 0;
  int noiseMin[4]{}, noiseMax[4]{};
  static constexpr const char* states[] = {
      "BOOT_RESET",  "IDLE",     "WAIT_WIFI_OFF", "RESET_BEFORE", "RUNNING",
      "RESET_AFTER", "OTA_MODE", "FAULT",         "RELEASED",     "MANUAL_BRAKE"};
  static ActionType actionType(ButtonId b) {
    switch (b) {
      case ButtonId::FORWARD:
        return ActionType::Forward;
      case ButtonId::BACKWARD:
        return ActionType::Backward;
      case ButtonId::TURN_LEFT:
        return ActionType::TurnLeft;
      case ButtonId::TURN_RIGHT:
        return ActionType::TurnRight;
      case ButtonId::ROLL_LEFT:
        return ActionType::RollLeft;
      case ButtonId::ROLL_RIGHT:
        return ActionType::RollRight;
      case ButtonId::FRONT_ROLL:
        return ActionType::FrontRoll;
      case ButtonId::BACK_ROLL:
        return ActionType::BackRoll;
      case ButtonId::GREET:
        return ActionType::Greet;
      case ButtonId::PEE:
        return ActionType::Pee;
      case ButtonId::HANDSTAND:
        return ActionType::Handstand;
      case ButtonId::FROG_JUMP:
        return ActionType::FrogJump;
      case ButtonId::DANCE:
        return ActionType::Dance;
      default:
        return ActionType::Count;
    }
  }
  void setState(ManagerState next) {
    if (next != state) {
      Console.printf("MANAGER %s -> %s\n", phase(), states[uint8_t(next)]);
      state = next;
    }
  }
  void stopCurrent() {
    if (current) {
      Console.printf("CANCEL action=%s V%u\n", current->name(), current->version());
      current->cancel();
    }
    current = pending = nullptr;
    queueHead = queueTail = queueCount = 0;
    noiseRemaining = 0;
    expiredReset = false;
    reset.abort();
    hw.motor.brakeAllHardware();
  }
  void requestBefore(IAction* action, ResetReason why, uint32_t now) {
    pending = action;
    reason = why;
    ota.close("motion/reset command");
    setState(ManagerState::WaitRadioOff);
    (void)now;
  }
  IAction* dequeue() {
    auto p = queue[queueHead];
    queueHead = (queueHead + 1) % ActionPolicy::QUEUE_CAPACITY;
    --queueCount;
    return p;
  }
  void startPending(uint32_t now) {
    current = pending;
    pending = nullptr;
    if (!current->validate()) {
      fail("selected action parameters invalid", now);
      return;
    }
    faults.clear();
    hw.data.state = ST_ACTION;
    current->begin(now);
    current->printParameters();
    setState(ManagerState::Running);
  }
  void enterIdle(uint32_t now) {
    current = pending = nullptr;
    faults.clear();
    idleSince = now;
    hw.motor.brakeAllHardware();
    setState(ManagerState::Idle);
  }
  void fail(const char* reasonText, uint32_t now) {
    if (current)
      current->cancel();
    current = pending = nullptr;
    queueHead = queueTail = queueCount = 0;
    reset.abort();
    hw.motor.releaseAllHardware();
    faults.raise(reasonText);
    setState(ManagerState::Fault);
    ota.open(now, true);
  }
};
