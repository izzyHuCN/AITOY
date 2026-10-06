/** TurnLeftAction：左转动作；参数值和阶段公式从 复位最终+左转最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class TurnLeftAction final : public ActionSupport {
 public:
  explicit TurnLeftAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "左转";
  }
  ActionType type() const override {
    return ActionType::TurnLeft;
  }
  uint8_t version() const override {
    return 1;
  }
  /** now=当前millis；公共复位已完成后进入轨迹，初始化本次缓存，无等待。 */
  void begin(uint32_t now) override {
    startLifecycle();
    rebuildTiming();
    travelledPhaseMs = 0;
    beginTurn(now);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t, uint32_t dt) override {
    if (finished)
      return;
    runTurn(dt);
    travelledPhaseMs += float(dt) * speedScale;
    if (ActionPolicy::GAIT_CYCLES > 0 && travelledPhaseMs >= cycleMs * ActionPolicy::GAIT_CYCLES)
      markFinished();
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    Console.printf("%s V1 scale=%.2f cycle=%.1fms pause=%lums\n", name(), speedScale, cycleMs,
                   (unsigned long)PAUSE_MS);
  }
  const char* phase() override {
    return "GAIT";
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    gaitClockMs = 0;
    travelledPhaseMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    rebuildTiming();
    return actionConfigurationValid();
  }
  void adjustSpeed(char c) override {
    float old = speedScale;
    if (c == '+' || c == '-')
      speedScale = std::max(
          ActionPolicy::MIN_SPEED_SCALE,
          std::min(ActionPolicy::MAX_SPEED_SCALE,
                   speedScale + (c == '+' ? ActionPolicy::SPEED_STEP : -ActionPolicy::SPEED_STEP)));
    else if (c >= '1' && c <= '3')
      speedScale = ActionPolicy::SPEED_PRESETS[c - '1'];
    if (!validate())
      speedScale = old;
    Console.printf("%s speedScale=%.2f\n", name(), speedScale);
  }

 private:
  // 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。
  const int HEAD_SIGN[4] = {+1, -1, +1, -1};
  // 四腿相位偏移，单位为一个步态周期的比例；保持原对角/同侧配合，不受幅度调参影响。
  const float PHASE_OFF[4] = {0.0f, 0.0f, 0.5f, 0.5f};
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const bool LEFT_SIDE[4] = {true, false, true, false};
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int LEFT_REAR_OFFSET_ADC[4] = {150, 0, 150, 0};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float LEFT_SWAY_AMPLITUDE_ADC[4] = {150.0f, 0.0f, 100.0f, 0.0f};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float TURN_FRONT_SPAN[4] = {0.0f, 300.0f, 0.0f, 300.0f};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float TURN_REAR_SPAN[4] = {0.0f, 100.0f, 0.0f, 100.0f};
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const float TO_CENTER_MS = 200.0f;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t PAUSE_MS = 100;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const float PUSH_MS = 150.0f;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 2.0f;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t GAIT_START_BLEND_MS = 0;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int GAIT_HOLD_FAST_PWM = 255;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int GAIT_HOLD_SLOW_PWM = 250;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int GAIT_HOLD_ZONE_FAST = 800;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int GAIT_HOLD_ZONE_MID = 300;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int GAIT_HOLD_ZONE_SLOW = 100;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float KP_TRACK = 1.35f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int MIN_PWM = 160;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 8;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_RESTART_DEADBAND = 16;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_DEADBAND = 12;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_RESTART_DEADBAND = 20;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float LEFT_MOVE_KP = 2.3f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LEFT_MOVE_MIN_PWM = 180;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LEFT_MOVE_MAX_PWM = 220;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int GAIT_PWM_SLEW_STEP = 255;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const uint8_t GAIT_REVERSE_BRAKE_TICKS = 2;
  // 阶段枚举；动作不调用公共复位。
  enum ResetState {
    ST_RELEASED,
    ST_POWER_WAIT,
    ST_HOMING,
    ST_FINAL_BRAKE,
    ST_CENTER_HOLD,
    ST_TURNING,
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 阶段枚举；动作不调用公共复位。
  enum Stage {
    RIGHT_RETURN = 0,
    RIGHT_TO_CENTER = 1,
    RIGHT_PAUSE = 2,
    RIGHT_PUSH = 3,
    LEFT_BACK = 4,
    LEFT_RETURN = 5,
    LEFT_HOLD = 6,
    LEFT_SWAY = 7
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  Stage stage[4] = {RIGHT_RETURN, RIGHT_RETURN, LEFT_HOLD, RIGHT_RETURN};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float gaitClockMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float halfCycleMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float cycleMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t turnStart = 0;

  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int gaitAppliedCommand[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool gaitTracking[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  uint8_t gaitReverseBrakeTicks[4] = {};
  ResetState state = ST_CENTER_HOLD;
  uint32_t stateStart = 0;
  float travelledPhaseMs = 0;  // 一段步态累计相位；0周期策略可恢复连续运行。
  /** clampf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampf(float value, float low, float high) {
    return fminf(high, fmaxf(low, value));
  }
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    halfCycleMs = TO_CENTER_MS + (float)PAUSE_MS + PUSH_MS;
    cycleMs = 2.0f * halfCycleMs;
  }
  /** smooth：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float smooth(float value) {
    value = clampf(value, 0.0f, 1.0f);
    return value * value * (3.0f - 2.0f * value);
  }
  /** startPoseTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int startPoseTarget(int i) {
    return LEFT_SIDE[i] ? CENTER[i] - HEAD_SIGN[i] * LEFT_REAR_OFFSET_ADC[i] : CENTER[i];
  }
  /** turnOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float turnOffset(int i, float timeMs, Stage& outStage) {
    timeMs = fmodf(timeMs, cycleMs);
    if (timeMs < 0.0f)
      timeMs += cycleMs;
    const float rear = TURN_REAR_SPAN[i];
    if (LEFT_SIDE[i]) {
      outStage = LEFT_HOLD;
      return -(float)LEFT_REAR_OFFSET_ADC[i];
    }
    const float front = TURN_FRONT_SPAN[i];
    if (timeMs < halfCycleMs) {
      outStage = RIGHT_RETURN;
      float p = smooth(timeMs / halfCycleMs);
      return -rear + (front + rear) * p;
    }
    float u = timeMs - halfCycleMs;
    if (u < TO_CENTER_MS) {
      outStage = RIGHT_TO_CENTER;
      float p = smooth(u / TO_CENTER_MS);
      return front * (1.0f - p);
    }
    u -= TO_CENTER_MS;
    if (u < (float)PAUSE_MS) {
      outStage = RIGHT_PAUSE;
      return 0.0f;
    }
    outStage = RIGHT_PUSH;
    float p = smooth((u - (float)PAUSE_MS) / PUSH_MS);
    return -rear * p;
  }
  /** setState：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void setState(ResetState next, uint32_t now) {
    state = next;
    stateStart = now;
  }
  /** stateName：原阶段/轨迹步骤；主循环调用，有限执行。 */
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
      case ST_TURNING:
        return "TURN_LEFT";
      case ST_MANUAL_BRAKE:
        return "MANUAL_BRAKE";
      default:
        return "FAULT";
    }
  }
  /** beginTurn：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginTurn(uint32_t now) {
    hw.motor.wake();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)CENTER[i];
      stage[i] = LEFT_SIDE[i] ? LEFT_HOLD : RIGHT_RETURN;
      gaitAppliedCommand[i] = 0;
      gaitTracking[i] = false;
      gaitReverseBrakeTicks[i] = 0;
      brakeLeg(i);
    }
    turnStart = now;
    gaitClockMs = 0.0f;

    setState(ST_TURNING, now);
    Console.println("LEFT TURN started: LF follows RF, LB follows RB");
  }
  /** gaitHoldPWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int gaitHoldPWM(int errorAbs) {
    if (errorAbs > GAIT_HOLD_ZONE_FAST)
      return GAIT_HOLD_FAST_PWM;
    if (errorAbs > GAIT_HOLD_ZONE_MID)
      return GAIT_HOLD_SLOW_PWM;
    if (errorAbs > GAIT_HOLD_ZONE_SLOW)
      return ActionPolicy::HOLD_MID_PWM;
    return ActionPolicy::HOLD_LOW_PWM;
  }
  /** stopGaitLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stopGaitLeg(int i) {
    gaitAppliedCommand[i] = 0;
    gaitTracking[i] = false;
    gaitReverseBrakeTicks[i] = 0;
    brakeLeg(i);
  }
  /** slewPwmMagnitude：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int slewPwmMagnitude(int current, int desired) {
    current = constrain(current, 0, MAX_PWM);
    desired = constrain(desired, 0, MAX_PWM);
    if (current < desired)
      return std::min(current + GAIT_PWM_SLEW_STEP, desired);
    if (current > desired)
      return std::max(current - GAIT_PWM_SLEW_STEP, desired);
    return current;
  }
  /** commandGaitTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void commandGaitTarget(int i, float goal, int desiredPWM, int stopDb, int restartDb) {
    target[i] = goal;
    float error = goal - (float)adc[i];
    int errorAbs = (int)fabsf(error);
    if (errorAbs <= stopDb) {
      stopGaitLeg(i);
      return;
    }
    if (!gaitTracking[i]) {
      if (errorAbs < restartDb) {
        brakeLeg(i);
        gaitAppliedCommand[i] = 0;
        gaitReverseBrakeTicks[i] = 0;
        return;
      }
      gaitTracking[i] = true;
    }
    if (gaitReverseBrakeTicks[i] > 0) {
      brakeLeg(i);
      gaitAppliedCommand[i] = 0;
      gaitReverseBrakeTicks[i]--;
      return;
    }
    int desiredSign = error > 0.0f ? +1 : -1;
    int currentSign = gaitAppliedCommand[i] > 0 ? +1 : gaitAppliedCommand[i] < 0 ? -1 : 0;
    if (currentSign != 0 && currentSign != desiredSign) {
      brakeLeg(i);
      gaitAppliedCommand[i] = 0;
      gaitReverseBrakeTicks[i] = GAIT_REVERSE_BRAKE_TICKS > 0 ? GAIT_REVERSE_BRAKE_TICKS - 1 : 0;
      return;
    }
    desiredPWM = constrain(desiredPWM, 0, MAX_PWM);
    int currentMagnitude = abs(gaitAppliedCommand[i]);
    int nextMagnitude = slewPwmMagnitude(currentMagnitude, desiredPWM);
    int command = desiredSign * nextMagnitude;
    gaitAppliedCommand[i] = command;
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** holdCenter：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdCenter(int i) {
    float goal = (float)CENTER[i];
    int errorAbs = (int)fabsf(goal - (float)adc[i]);
    int pwm = gaitHoldPWM(errorAbs);
    commandGaitTarget(i, goal, pwm, HOLD_DEADBAND, HOLD_RESTART_DEADBAND);
  }
  /** swayLeftPose：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void swayLeftPose(int i, float startBlend) {
    const int right = i + 1;
    Stage rightStage;
    float x = turnOffset(right, gaitClockMs + PHASE_OFF[right] * cycleMs, rightStage);
    float front = TURN_FRONT_SPAN[right];
    float rear = TURN_REAR_SPAN[right];
    float wave = x >= 0.0f ? x / front : x / rear;
    wave = clampf(wave, -1.0f, 1.0f);
    float amplitude = LEFT_SWAY_AMPLITUDE_ADC[i];
    float rawGoal = startPoseTarget(i) + HEAD_SIGN[i] * amplitude * wave;
    float goal = (float)CENTER[i] + (rawGoal - (float)CENTER[i]) * startBlend;
    target[i] = goal;
    stage[i] = LEFT_SWAY;
    if (rightStage == RIGHT_PAUSE || amplitude <= 0.0f) {
      stage[i] = LEFT_HOLD;
      stopGaitLeg(i);
      return;
    }
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    int pwm = constrain((int)(LEFT_MOVE_KP * errorAbs), LEFT_MOVE_MIN_PWM, LEFT_MOVE_MAX_PWM);
    commandGaitTarget(i, goal, pwm, MOVE_DEADBAND, MOVE_RESTART_DEADBAND);
  }
  /** trackMoving：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackMoving(int i, float goal) {
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    int pwm = constrain((int)(KP_TRACK * errorAbs), MIN_PWM, MAX_PWM);
    commandGaitTarget(i, goal, pwm, MOVE_DEADBAND, MOVE_RESTART_DEADBAND);
  }
  /** runTurn：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runTurn(uint32_t dt) {
    gaitClockMs = fmodf(gaitClockMs + (float)dt * speedScale, cycleMs);
    float startBlend = GAIT_START_BLEND_MS == 0
                           ? 1.0f
                           : smooth((float)(millis() - turnStart) / GAIT_START_BLEND_MS);
    for (int i = 0; i < 4; i++) {
      if (LEFT_SIDE[i]) {
        swayLeftPose(i, startBlend);
        continue;
      }
      float offset = turnOffset(i, gaitClockMs + PHASE_OFF[i] * cycleMs, stage[i]);
      if (stage[i] == RIGHT_PAUSE) {
        holdCenter(i);
      } else {
        trackMoving(i, CENTER[i] + HEAD_SIGN[i] * offset * startBlend);
      }
    }
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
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
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (LEFT_REAR_OFFSET_ADC[i] < 0)
        return false;
      if (!LEFT_SIDE[i] && LEFT_REAR_OFFSET_ADC[i] != 0)
        return false;
      if (!isfinite(LEFT_SWAY_AMPLITUDE_ADC[i]) || LEFT_SWAY_AMPLITUDE_ADC[i] < 0.0f)
        return false;
      int startGoal = startPoseTarget(i);
      if (startGoal < 0 || startGoal >= ADC_PERIOD)
        return false;
      if (LEFT_SIDE[i]) {
        if (TURN_FRONT_SPAN[i] != 0.0f || TURN_REAR_SPAN[i] != 0.0f)
          return false;
        float leftLow = startGoal - LEFT_SWAY_AMPLITUDE_ADC[i];
        float leftHigh = startGoal + LEFT_SWAY_AMPLITUDE_ADC[i];
        if (leftLow < 0.0f || leftHigh >= ADC_PERIOD)
          return false;
      } else {
        if (LEFT_SWAY_AMPLITUDE_ADC[i] != 0.0f)
          return false;
        if (TURN_FRONT_SPAN[i] <= 0.0f || TURN_REAR_SPAN[i] <= 0.0f)
          return false;
        float frontGoal = CENTER[i] + HEAD_SIGN[i] * TURN_FRONT_SPAN[i];
        float rearGoal = CENTER[i] - HEAD_SIGN[i] * TURN_REAR_SPAN[i];
        if (frontGoal < 0.0f || frontGoal >= ADC_PERIOD || rearGoal < 0.0f ||
            rearGoal >= ADC_PERIOD)
          return false;
      }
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
           CENTER_CROSS_MAX_SPAN < ADC_PERIOD && TO_CENTER_MS > 0.0f && PUSH_MS > 0.0f &&
           speedScale > 0.0f && cycleMs > 0.0f && MIN_PWM > 0 && MIN_PWM <= MAX_PWM &&
           MOVE_DEADBAND >= 0 && MOVE_RESTART_DEADBAND > MOVE_DEADBAND &&
           HOLD_DEADBAND >= MOVE_DEADBAND && HOLD_RESTART_DEADBAND > HOLD_DEADBAND &&
           LEFT_MOVE_KP > 0.0f && LEFT_MOVE_MIN_PWM > 0 && LEFT_MOVE_MIN_PWM <= LEFT_MOVE_MAX_PWM &&
           LEFT_MOVE_MAX_PWM <= MAX_PWM && GAIT_PWM_SLEW_STEP > 0 &&
           GAIT_PWM_SLEW_STEP <= MAX_PWM && GAIT_REVERSE_BRAKE_TICKS > 0;
  }
};
