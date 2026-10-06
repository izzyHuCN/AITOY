/** ResetService：唯一复位入口；控制算法与复位最终over(2).txt一致。
 * 开机保留1000ms释放等待，动作前/后/打断跳过；所有情况保留150ms惯性刹车。
 * update每10ms；nSLEEP唤醒2ms用截止时间实现，不阻塞输入。
 */
#pragma once
#include "../hardware/HardwareAccess.h"
#include "IResetControl.h"
class ResetService : public IResetControl, public HardwareAccess {
 public:
  explicit ResetService(Hardware& hardware)
      : HardwareAccess(hardware),
        state(hardware.data.state),
        stateStart(hardware.data.stateStart) {}
  /** 请求同一复位算法。返回false表示网络未关闭或PWM不可用。 */
  bool requestReset(ResetOptions options, uint32_t now) {
    if (!pwmReady || !configurationValid() || !hw.data.motionAllowed || hw.data.otaUploading ||
        WiFi.getMode() != WIFI_OFF)
      return false;
    opts = options;
    releaseAllHardware();
    resetAdcFilters();
    sampleAll();
    clearHomeControllers();
    setState(ST_POWER_WAIT, now);
    waitMs = opts.skipPowerWait ? 0 : POWER_ON_WAIT_MS;
    waking = false;
    Console.printf("RESET request reason=%u wait=%lu\n", unsigned(opts.reason),
                   (unsigned long)waitMs);
    return true;
  }
  /** 终止复位并刹车。不会隐式开启网络。 */
  void abort() {
    waking = false;
    brakeAllHardware();
    setState(ST_MANUAL_BRAKE, millis());
  }
  bool isDone() const {
    return state == ST_CENTER_HOLD;
  }
  bool isFault() const {
    return state == ST_FAULT;
  }
  const char* phase() {
    return stateName(state);
  }
  void printSettings() {
    printParameters();
  }
  bool valid() {
    return configurationValid();
  }
  void update(uint32_t now) {
    if (!hw.data.motionAllowed || WiFi.getMode() != WIFI_OFF)
      return;
    if (isDone()) {
      if (opts.holdBrake)
        brakeAllHardware();
      else
        releaseAllHardware();
      return;
    }
    if (waking) {
      if (now - wakeStart < kDriverWakeMs)
        return;
      waking = false;
      stateStart = now;
    }
    runReset(now);
    if (isDone() && !opts.holdBrake)
      releaseAllHardware();
  }

 private:
  friend struct ResetKernelProbe;  // 主机差分测试访问内核，固件无额外执行路径。
  ResetState& state;
  uint32_t& stateStart;
  ResetOptions opts;
  uint32_t waitMs = 0, wakeStart = 0;
  bool waking = false;
  static constexpr uint32_t kDriverWakeMs = 2;  // 原delay(2)等价的非阻塞唤醒间隔。
  /** clearHomeControllers：基准复位步骤；有限执行，不等待腿到位。 */
  void clearHomeControllers() {
    for (int i = 0; i < 4; i++) {
      goalADC[i] = CENTER[i];
      homeLocked[i] = false;
      adcCommand[i] = 0;
      previousADC[i] = adc[i];
      previousCenterError[i] = circularCenterError(i, adc[i]);
      previousCenterDistance[i] = abs(previousCenterError[i]);
      homeDesiredAdcSign[i] = chooseNearestAdcSign(i, previousCenterError[i]);
      if (homeDesiredAdcSign[i] == 0) {
        homeDriveSign[i] = 0;
        homeDirectionConfirmed[i] = true;
      } else if (learnedAdcResponseSign[i] != 0) {
        homeDriveSign[i] = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
        homeDirectionConfirmed[i] = true;
      } else {
        homeDriveSign[i] = homeDesiredAdcSign[i];
        homeDirectionConfirmed[i] = false;
      }
      directionBrakeTicks[i] = 0;
      dynamicBrakeLead[i] = BASE_BRAKE_LEAD[i];
      filteredSpeed[i] = 0.0f;
    }
  }
  /** configurationValid：基准复位步骤；有限执行，不等待腿到位。 */
  bool configurationValid() {
    for (int i = 0; i < 4; i++) {
      if (CENTER[i] < 0 || CENTER[i] >= ADC_PERIOD)
        return false;
      if (HALF_TURN_TIE_SIGN[i] != 1 && HALF_TURN_TIE_SIGN[i] != -1)
        return false;
      if (FAST_PWM[i] <= 0 || FAST_PWM[i] > MAX_PWM)
        return false;
      if (NEAR_PWM[i] <= 0 || NEAR_PWM[i] > FAST_PWM[i])
        return false;
      if (NEAR_ZONE[i] <= MAX_BRAKE_LEAD || NEAR_ZONE[i] >= ADC_PERIOD / 2)
        return false;
      if (BASE_BRAKE_LEAD[i] < 0 || SPEED_BRAKE_GAIN[i] < 0.0f)
        return false;
    }
    return START_ACCEPT_DB >= 0 && MIN_BRAKE_LEAD > START_ACCEPT_DB &&
           MIN_BRAKE_LEAD <= MAX_BRAKE_LEAD && DIRECTION_CONFIRM_MIN_DELTA > 0 &&
           ADC_RECOVERY_MAX_FROM_LAST > ADC_MAX_NORMAL_STEP &&
           ADC_RECOVERY_MAX_FROM_LAST < ADC_PERIOD / 2 &&
           ADC_RECOVERY_MAX_STEP >= ADC_MAX_NORMAL_STEP && ADC_RECOVERY_CONFIRM_COUNT >= 2 &&
           RAW_CENTER_CAPTURE_WINDOW > START_ACCEPT_DB &&
           RAW_CENTER_ARM_DISTANCE > RAW_CENTER_CAPTURE_WINDOW &&
           RAW_CENTER_ARM_DISTANCE < ADC_PERIOD / 2 && ADC_SAMPLE_COUNT > 2 * ADC_TRIM_COUNT &&
           ADC_SEAM_LOW > 0 && ADC_SEAM_HIGH < ADC_PERIOD && ADC_SEAM_LOW < ADC_SEAM_HIGH &&
           ADC_MAX_NORMAL_STEP > 0 && ADC_MAX_WRAP_STEP >= ADC_MAX_NORMAL_STEP &&
           ADC_WRAP_CONFIRM_COUNT > 0 && CENTER_CROSS_MAX_SPAN > ADC_RECOVERY_MAX_FROM_LAST &&
           CENTER_CROSS_MAX_SPAN < ADC_PERIOD;
  }
  /** lockHomeLeg：基准复位步骤；有限执行，不等待腿到位。 */
  void lockHomeLeg(int i, int centerError, const char* reason) {
    homeLocked[i] = true;
    brakeLeg(i);
    Console.printf(
        "HOME lock leg=%d reason=%s adc=%d center=%d centerErr=%d distance=%d adcSign=%d "
        "driveSign=%d response=%d speed=%.1f lead=%d\n",
        i, reason, adc[i], CENTER[i], centerError, abs(centerError), homeDesiredAdcSign[i],
        homeDriveSign[i], learnedAdcResponseSign[i], filteredSpeed[i], dynamicBrakeLead[i]);
  }
  /** controlHomeLeg：基准复位步骤；有限执行，不等待腿到位。 */
  void controlHomeLeg(int i) {
    if (homeLocked[i]) {
      brakeLeg(i);
      return;
    }
    int centerError = circularCenterError(i, adc[i]);
    int centerDistance = abs(centerError);
    int delta = circularSignedDelta(adc[i], previousADC[i]);
    int movement = constrain(abs(delta), 0, MAX_VALID_PROGRESS_PER_TICK);
    filteredSpeed[i] =
        (1.0f - SPEED_FILTER_ALPHA) * filteredSpeed[i] + SPEED_FILTER_ALPHA * (float)movement;
    int calculatedLead = BASE_BRAKE_LEAD[i] + (int)(SPEED_BRAKE_GAIN[i] * filteredSpeed[i] + 0.5f);
    dynamicBrakeLead[i] = constrain(calculatedLead, MIN_BRAKE_LEAD, MAX_BRAKE_LEAD);
    bool directionConsistentCross = (previousCenterError[i] > 0 && centerError <= 0 && delta > 0) ||
                                    (previousCenterError[i] < 0 && centerError >= 0 && delta < 0);
    int crossSpan = abs(previousCenterError[i]) + centerDistance;
    bool crossedCenter =
        directionConsistentCross && crossSpan <= CENTER_CROSS_MAX_SPAN && filteredSpeed[i] >= 1.0f;
    bool approachingCenter =
        centerDistance <= previousCenterDistance[i] + CENTER_APPROACH_TOLERANCE;
    int rawCenterDistance = circularAbsoluteDistance(adcBatchCandidate[i], CENTER[i]);
    int rawFromLastGood = abs(circularSignedDelta(adcBatchCandidate[i], adcLastGood[i]));
    bool rawCenterCapture = !adcCandidateAcceptedThisTick[i] && adcLargeJumpRejectedThisTick[i] &&
                            previousCenterDistance[i] <= RAW_CENTER_ARM_DISTANCE &&
                            rawCenterDistance <= RAW_CENTER_CAPTURE_WINDOW &&
                            rawFromLastGood <= ADC_RECOVERY_MAX_FROM_LAST;
    if (homeDesiredAdcSign[i] == 0) {
      lockHomeLeg(i, centerError, "start-deadband");
    } else if (crossedCenter) {
      lockHomeLeg(i, centerError, "crossed-either-direction");
    } else if (centerDistance <= START_ACCEPT_DB) {
      lockHomeLeg(i, centerError, "at-center");
    } else if (rawCenterCapture) {
      hw.filter.acceptFilteredADC(i, adcBatchCandidate[i]);
      centerError = circularCenterError(i, adc[i]);
      centerDistance = abs(centerError);
      lockHomeLeg(i, centerError, "raw-center-capture");
    } else if (directionBrakeTicks[i] > 0) {
      brakeLeg(i);
      directionBrakeTicks[i]--;
    } else if (!homeDirectionConfirmed[i] && abs(delta) >= DIRECTION_CONFIRM_MIN_DELTA) {
      int observedAdcSign = delta > 0 ? +1 : -1;
      learnedAdcResponseSign[i] = observedAdcSign * homeDriveSign[i];
      int correctedDriveSign = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
      homeDirectionConfirmed[i] = true;
      if (correctedDriveSign != homeDriveSign[i]) {
        int oldDriveSign = homeDriveSign[i];
        homeDriveSign[i] = correctedDriveSign;
        directionBrakeTicks[i] = DIRECTION_REVERSE_BRAKE_TICKS;
        brakeLeg(i);
        Console.printf(
            "HOME direction corrected leg=%d adcDelta=%d desiredAdcSign=%d oldDrive=%d newDrive=%d "
            "response=%d\n",
            i, delta, homeDesiredAdcSign[i], oldDriveSign, homeDriveSign[i],
            learnedAdcResponseSign[i]);
      } else {
        Console.printf(
            "HOME direction confirmed leg=%d adcDelta=%d desiredAdcSign=%d driveSign=%d "
            "response=%d\n",
            i, delta, homeDesiredAdcSign[i], homeDriveSign[i], learnedAdcResponseSign[i]);
      }
    } else if (filteredSpeed[i] >= 1.0f && approachingCenter &&
               centerDistance <= dynamicBrakeLead[i]) {
      lockHomeLeg(i, centerError, "dynamic-brake");
    } else {
      int pwm = centerDistance > NEAR_ZONE[i] ? FAST_PWM[i] : NEAR_PWM[i];
      int command = homeDriveSign[i] * pwm;
      adcCommand[i] = command;
      driveADC(i, command);
    }
    previousADC[i] = adc[i];
    previousCenterError[i] = centerError;
    previousCenterDistance[i] = centerDistance;
  }
  /** allHomeLocked：基准复位步骤；有限执行，不等待腿到位。 */
  bool allHomeLocked() {
    for (int i = 0; i < 4; i++) {
      if (!homeLocked[i])
        return false;
    }
    return true;
  }
  /** setState：基准复位步骤；有限执行，不等待腿到位。 */
  void setState(ResetState next, uint32_t now) {
    if (state != next)
      Console.printf("RESET %s -> %s\n", stateName(state), stateName(next));
    state = next;
    stateStart = now;
  }
  /** stateName：基准复位步骤；有限执行，不等待腿到位。 */
  const char* stateName(ResetState s) {
    switch (s) {
      case ST_RELEASED:
        return "RELEASED";
      case ST_POWER_WAIT:
        return "POWER_WAIT";
      case ST_HOMING:
        return "HOMING";
      case ST_FINAL_BRAKE:
        return "FINAL_BRAKE";
      case ST_CENTER_HOLD:
        return "CENTER_HOLD";
      case ST_MANUAL_BRAKE:
        return "MANUAL_BRAKE";
      case ST_ACTION:
        return "ACTION";
      default:
        return "FAULT";
    }
  }
  /** enterFault：基准复位步骤；有限执行，不等待腿到位。 */
  void enterFault(const char* reason) {
    releaseAllHardware();
    setState(ST_FAULT, millis());
    Console.printf("FAULT: %s\n", reason);
    printPosition("FAULT position");
  }
  /** startHoming：基准复位步骤；有限执行，不等待腿到位。 */
  void startHoming(uint32_t now) {
    sampleAll();
    clearHomeControllers();
    hw.motor.wake();
    waking = true;
    wakeStart = now;
    setState(ST_HOMING, now);
    Console.printf(
        "RESET: nearest-path capture started adcSign=%d,%d,%d,%d driveSign=%d,%d,%d,%d "
        "response=%d,%d,%d,%d distance=%d,%d,%d,%d\n",
        homeDesiredAdcSign[0], homeDesiredAdcSign[1], homeDesiredAdcSign[2], homeDesiredAdcSign[3],
        homeDriveSign[0], homeDriveSign[1], homeDriveSign[2], homeDriveSign[3],
        learnedAdcResponseSign[0], learnedAdcResponseSign[1], learnedAdcResponseSign[2],
        learnedAdcResponseSign[3], previousCenterDistance[0], previousCenterDistance[1],
        previousCenterDistance[2], previousCenterDistance[3]);
  }
  /** startCenterHold：基准复位步骤；有限执行，不等待腿到位。 */
  void startCenterHold(uint32_t now) {
    brakeAllHardware();
    setState(ST_CENTER_HOLD, now);
    Console.println("HOME complete: continuous full brake; no active return");
    printPosition("HOLD start");
  }
  /** runReset：基准复位步骤；有限执行，不等待腿到位。 */
  void runReset(uint32_t now) {
    switch (state) {
      case ST_POWER_WAIT:
        if (now - stateStart >= waitMs)
          startHoming(now);
        break;
      case ST_HOMING:
        for (int i = 0; i < 4; i++)
          controlHomeLeg(i);
        if (allHomeLocked()) {
          brakeAllHardware();
          setState(ST_FINAL_BRAKE, now);
          Console.println("RESET: all legs captured; final electrical brake");
        } else if (now - stateStart >= HOME_MAX_MS) {
          enterFault("HOMING timeout");
        }
        break;
      case ST_FINAL_BRAKE:
        brakeAllHardware();
        if (now - stateStart >= FINAL_BRAKE_HOLD_MS) {
          sampleAll();
          startCenterHold(now);
        }
        break;
      case ST_CENTER_HOLD:
        brakeAllHardware();
        break;
      case ST_MANUAL_BRAKE:
        brakeAllHardware();
        break;
      case ST_FAULT:
        releaseAllHardware();
        break;
      case ST_ACTION:  // 调度器运行轨迹时不调用复位update；防误调用不输出。
      case ST_RELEASED:
        break;
    }
  }
  /** printParameters：基准复位步骤；有限执行，不等待腿到位。 */
  void printParameters() {
    Console.printf("CENTER=%d,%d,%d,%d\n", CENTER[0], CENTER[1], CENTER[2], CENTER[3]);
    Console.printf("HALF_TURN_TIE_SIGN=%d,%d,%d,%d FAST_PWM=%d,%d,%d,%d\n", HALF_TURN_TIE_SIGN[0],
                   HALF_TURN_TIE_SIGN[1], HALF_TURN_TIE_SIGN[2], HALF_TURN_TIE_SIGN[3], FAST_PWM[0],
                   FAST_PWM[1], FAST_PWM[2], FAST_PWM[3]);
    Console.printf("NEAR_PWM=%d,%d,%d,%d NEAR_ZONE=%d,%d,%d,%d\n", NEAR_PWM[0], NEAR_PWM[1],
                   NEAR_PWM[2], NEAR_PWM[3], NEAR_ZONE[0], NEAR_ZONE[1], NEAR_ZONE[2],
                   NEAR_ZONE[3]);
    Console.printf("BASE_BRAKE=%d,%d,%d,%d SPEED_GAIN=%.2f,%.2f,%.2f,%.2f\n", BASE_BRAKE_LEAD[0],
                   BASE_BRAKE_LEAD[1], BASE_BRAKE_LEAD[2], BASE_BRAKE_LEAD[3], SPEED_BRAKE_GAIN[0],
                   SPEED_BRAKE_GAIN[1], SPEED_BRAKE_GAIN[2], SPEED_BRAKE_GAIN[3]);
    Console.printf(
        "BRAKE_LIMIT=%d..%d START_ACCEPT=%d crossSpan=%d finalBrake=%lums timeout=%lums\n",
        MIN_BRAKE_LEAD, MAX_BRAKE_LEAD, START_ACCEPT_DB, CENTER_CROSS_MAX_SPAN,
        (unsigned long)FINAL_BRAKE_HOLD_MS, (unsigned long)HOME_MAX_MS);
    Console.printf(
        "DIRECTION_AUTO_CONFIRM minDelta=%d reverseBrakeTicks=%u learnedResponse=%d,%d,%d,%d\n",
        DIRECTION_CONFIRM_MIN_DELTA, DIRECTION_REVERSE_BRAKE_TICKS, learnedAdcResponseSign[0],
        learnedAdcResponseSign[1], learnedAdcResponseSign[2], learnedAdcResponseSign[3]);
    Console.println(
        "CENTER_HOLD=continuous full brake (IN1=255, IN2=255, nSLEEP=HIGH, activeReturn=OFF)");
    Console.printf(
        "ADC_FILTER seam=%d/%d normalStep=%d recoveryFromLast=%d recoveryStep=%d "
        "recoveryConfirm=%u wrapStep=%d wrapConfirm=%u samples=%d trim=%d rawCenter=%d/%d\n",
        ADC_SEAM_LOW, ADC_SEAM_HIGH, ADC_MAX_NORMAL_STEP, ADC_RECOVERY_MAX_FROM_LAST,
        ADC_RECOVERY_MAX_STEP, ADC_RECOVERY_CONFIRM_COUNT, ADC_MAX_WRAP_STEP,
        ADC_WRAP_CONFIRM_COUNT, ADC_SAMPLE_COUNT, ADC_TRIM_COUNT, RAW_CENTER_ARM_DISTANCE,
        RAW_CENTER_CAPTURE_WINDOW);
  }
};
