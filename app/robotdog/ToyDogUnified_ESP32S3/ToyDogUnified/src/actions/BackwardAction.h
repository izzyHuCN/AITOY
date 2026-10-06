/** BackwardAction：后退动作；参数值和阶段公式从 复位最终+后退最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class BackwardAction final : public ActionSupport {
 public:
  explicit BackwardAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "后退";
  }
  ActionType type() const override {
    return ActionType::Backward;
  }
  uint8_t version() const override {
    return 1;
  }
  /** now=当前millis；公共复位已完成后进入轨迹，初始化本次缓存，无等待。 */
  void begin(uint32_t now) override {
    startLifecycle();
    rebuildTiming();
    travelledPhaseMs = 0;
    beginBackward(now);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t, uint32_t dt) override {
    if (finished)
      return;
    runBackward(dt);
    travelledPhaseMs += float(std::min(dt, GAIT_DT_MAX_MS)) * speedScale;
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
  const float PHASE_OFF[4] = {0.0f, 0.5f, 0.5f, 0.0f};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int FRONT_ADD = 350;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int REAR_ADD = 200;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int END_MARGIN = 8;
  // 步态幅度比例0..1；乘到前/后行程，调大幅度增加，与速度倍率分开。
  const float SWING = 0.8f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float FRONT_SPAN = (FRONT_ADD - END_MARGIN) * SWING;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float REAR_SPAN = (REAR_ADD - END_MARGIN) * SWING;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FAST_SPEED = 1500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float PUSH_SPEED = 800.0f;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t PAUSE_MS = 150;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.9f;
  // 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。
  const uint32_t GAIT_DT_MAX_MS = 40;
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
  const int MIN_PWM = 200;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 4;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_DEADBAND = 12;
  // 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。
  const float LEG_SWING_GAIN[4] = {1.00f, 1.00f, 1.00f, 1.00f};
  // 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。
  const float GAIT_BACKWARD_BIAS[4] = {0.0f, 0.0f, 0.0f, 0.0f};
  // 阶段枚举；动作不调用公共复位。
  enum ResetState {
    ST_RELEASED,
    ST_POWER_WAIT,
    ST_HOMING,
    ST_FINAL_BRAKE,
    ST_CENTER_HOLD,
    ST_BACKWARD,
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 阶段枚举；动作不调用公共复位。
  enum Stage { RETURN_BACKWARD, REAR_TO_CENTER, CENTER_PAUSE, PUSH_FORWARD };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  Stage stage[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float gaitClockMs = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tReturn = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tRear = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tPushForward = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float cycleMs = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool backwardAfterResetRequested = false;
  ResetState state = ST_CENTER_HOLD;
  uint32_t stateStart = 0;
  float travelledPhaseMs = 0;  // 一段步态累计相位；0周期策略可恢复连续运行。
  /** clampf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampf(float value, float low, float high) {
    return fminf(high, fmaxf(low, value));
  }
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    tReturn = 1000.0f * (FRONT_SPAN + REAR_SPAN) / FAST_SPEED;
    tRear = 1000.0f * FRONT_SPAN / FAST_SPEED;
    tPushForward = 1000.0f * REAR_SPAN / PUSH_SPEED;
    cycleMs = tReturn + tRear + (float)PAUSE_MS + tPushForward;
  }
  /** backwardOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float backwardOffset(float timeMs, Stage& outStage) {
    timeMs = fmodf(timeMs, cycleMs);
    if (timeMs < 0.0f)
      timeMs += cycleMs;
    if (timeMs < tReturn) {
      outStage = RETURN_BACKWARD;
      return REAR_SPAN - (FRONT_SPAN + REAR_SPAN) * timeMs / tReturn;
    }
    timeMs -= tReturn;
    if (timeMs < tRear) {
      outStage = REAR_TO_CENTER;
      return -FRONT_SPAN * (1.0f - timeMs / tRear);
    }
    timeMs -= tRear;
    if (timeMs < (float)PAUSE_MS) {
      outStage = CENTER_PAUSE;
      return 0.0f;
    }
    timeMs -= (float)PAUSE_MS;
    outStage = PUSH_FORWARD;
    return REAR_SPAN * clampf(timeMs / tPushForward, 0.0f, 1.0f);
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
      case ST_BACKWARD:
        return "BACKWARD";
      case ST_MANUAL_BRAKE:
        return "MANUAL_BRAKE";
      default:
        return "FAULT";
    }
  }
  /** beginBackward：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginBackward(uint32_t now) {
    hw.motor.wake();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)CENTER[i];
      stage[i] = CENTER_PAUSE;
    }
    gaitClockMs = tReturn * REAR_SPAN / (FRONT_SPAN + REAR_SPAN);
    backwardAfterResetRequested = false;
    setState(ST_BACKWARD, now);
    Console.println("BACKWARD started: mirrored gait, full amplitude, no startup ramp");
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
  /** holdPosition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdPosition(int i, float goal) {
    target[i] = goal;
    float error = goal - (float)adc[i];
    int errorAbs = (int)fabsf(error);
    if (errorAbs <= HOLD_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = gaitHoldPWM(errorAbs);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** trackMoving：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackMoving(int i, float goal) {
    target[i] = goal;
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= MOVE_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(KP_TRACK * errorAbs), MIN_PWM, MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** runBackward：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runBackward(uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    for (int i = 0; i < 4; i++) {
      float offset = backwardOffset(gaitClockMs + PHASE_OFF[i] * cycleMs, stage[i]);
      float gaitCenter = CENTER[i] - HEAD_SIGN[i] * GAIT_BACKWARD_BIAS[i];
      if (stage[i] == CENTER_PAUSE) {
        holdPosition(i, gaitCenter);
      } else {
        trackMoving(i, gaitCenter + HEAD_SIGN[i] * offset * LEG_SWING_GAIN[i]);
      }
    }
    gaitClockMs = fmodf(gaitClockMs + (float)limitedDt * speedScale, cycleMs);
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
      if (LEG_SWING_GAIN[i] <= 0.0f)
        return false;
      float rearGoal =
          CENTER[i] - HEAD_SIGN[i] * (GAIT_BACKWARD_BIAS[i] + FRONT_SPAN * LEG_SWING_GAIN[i]);
      float frontGoal =
          CENTER[i] - HEAD_SIGN[i] * (GAIT_BACKWARD_BIAS[i] - REAR_SPAN * LEG_SWING_GAIN[i]);
      if (frontGoal < 0.0f || frontGoal >= ADC_PERIOD || rearGoal < 0.0f || rearGoal >= ADC_PERIOD)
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
           CENTER_CROSS_MAX_SPAN < ADC_PERIOD && FAST_SPEED > 0.0f && PUSH_SPEED > 0.0f &&
           speedScale > 0.0f && cycleMs > 0.0f && MIN_PWM > 0 && MIN_PWM <= MAX_PWM &&
           MOVE_DEADBAND >= 0 && HOLD_DEADBAND >= MOVE_DEADBAND;
  }
};
