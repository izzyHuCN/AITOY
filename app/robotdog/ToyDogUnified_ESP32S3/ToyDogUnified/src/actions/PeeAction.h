/** PeeAction：撒尿动作；参数值和阶段公式从 复位最终+撒尿1最终.txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class PeeAction final : public ActionSupport {
 public:
  explicit PeeAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "撒尿";
  }
  ActionType type() const override {
    return ActionType::Pee;
  }
  uint8_t version() const override {
    return 1;
  }
  /** now=当前millis；公共复位已完成后进入轨迹，初始化本次缓存，无等待。 */
  void begin(uint32_t now) override {
    startLifecycle();
    beginAction(now);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished)
      return;
    runAction(now, dt);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    printActionParameters();
  }
  const char* phase() override {
    return actionStageName();
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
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
  // 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。
  const uint32_t GAIT_DT_MAX_MS = 40;
  // 阶段枚举；动作不调用公共复位。
  enum ResetState {
    ST_RELEASED,
    ST_POWER_WAIT,
    ST_HOMING,
    ST_FINAL_BRAKE,
    ST_CENTER_HOLD,
    ST_ACTING,
    ST_ACTION_DONE,
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};

  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t actionStartWall = 0;
  // 阶段枚举；动作不调用公共复位。
  enum PeeStage {
    PEE_LUNGE,
    PEE_LIFT_PREP,
    PEE_LIFT,
    PEE_RB_REAR,
    PEE_LB_SHAKE,
    PEE_HOME,
    PEE_DONE
  };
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
  const int MIN_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 4;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_DEADBAND = 12;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int LOCK_DEADBAND = 6;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float LOCK_KP = 2.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MIN_PWM = 80;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MAX_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int SUPPORT_CAPTURE_DEADBAND = 20;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float SUPPORT_CAPTURE_KP = 1.5f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SUPPORT_CAPTURE_MIN_PWM = 80;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SUPPORT_CAPTURE_MAX_PWM = 200;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t ACTION_RUN_MS = 0;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 60;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4035;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int PEE_LUNGE_LF_AMP_ADC = 200;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int PEE_LUNGE_RF_AMP_ADC = 130;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int PEE_LUNGE_LB_AMP_ADC = 5;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int PEE_LUNGE_RB_AMP_ADC = 100;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int PEE_LUNGE_AMP_ADC[4] = {PEE_LUNGE_LF_AMP_ADC, PEE_LUNGE_RF_AMP_ADC,
                                    PEE_LUNGE_LB_AMP_ADC, PEE_LUNGE_RB_AMP_ADC};
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float LUNGE_KP = 2.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LUNGE_MIN_PWM = 190, LUNGE_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int LUNGE_DEADBAND = 18;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t LUNGE_MAX_MS = 800;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int liftFront = 500;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int liftRear = 1160;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int LIFT_REAR_HARD_MAX = 1500;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t LIFT_PREP_MS = 400;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t LIFT_PREP_MAX_MS = 1000;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int LIFT_ENTRY_DEADBAND = 15;
  // 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。
  const int PEE_SWING_CYCLES = 3;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  uint32_t swingCycleMs = 700;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t SWING_HALF_TIMEOUT_MARGIN_MS = 600;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float SWING_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SWING_MIN_PWM = 120, SWING_MAX_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int SWING_DEADBAND = 5;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int RB_REAR_SEAT_DB = 10;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t RB_REAR_MOVE_MS = 400;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t RB_REAR_MAX_MS = 1200;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t LB_SHAKE_DURATION_MS = 3000;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t LB_SHAKE_HALF_PERIOD_MS = 50;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t LB_SHAKE_BRAKE_MS = 10;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LB_SHAKE_PWM = 255;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int LB_SHAKE_HALF_AMPLITUDE_ADC = 25;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int LB_SHAKE_DEADBAND = 3;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float liftMid = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float liftHalfAmp = 0.0f;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool supportLocked[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool lungeLocked[4] = {};
  // 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。
  int8_t lungeApproachSign[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool swingToRear = true;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int swingCyclesDone = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float swingSegmentStart = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t swingSegmentWallStart = 0;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float lbShakeCenterADC = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rbUnwrappedADC = 0;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int rbPreviousADC = 0;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rbUnwrapReady = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float rbTransitionStart = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  PeeStage peeStage = PEE_DONE;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t peeStageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float peeStageMs = 0.0f;
  ResetState state = ST_CENTER_HOLD;
  uint32_t stateStart = 0;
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
      case ST_ACTING:
        return "ACTING";
      case ST_ACTION_DONE:
        return "ACTION_DONE";
      case ST_MANUAL_BRAKE:
        return "MANUAL_BRAKE";
      default:
        return "FAULT";
    }
  }
  /** clampf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampf(float value, float low, float high) {
    return fminf(high, fmaxf(low, value));
  }
  /** lerpf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float lerpf(float a, float b, float t) {
    return a + (b - a) * clampf(t, 0.0f, 1.0f);
  }
  /** smooth：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float smooth(float x) {
    x = clampf(x, 0.0f, 1.0f);
    return x * x * (3.0f - 2.0f * x);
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
  /** trackLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLeg(int i, float from, float to, float speedPerSec, float elapsedMs) {
    float span = fabsf(to - from);
    float durationMs = speedPerSec > 0.0f ? 1000.0f * span / speedPerSec : 0.0f;
    float t = durationMs > 0.0f ? elapsedMs / durationMs : 1.0f;
    trackMoving(i, lerpf(from, to, clampf(t, 0.0f, 1.0f)));
  }
  /** lockLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void lockLeg(int i, float goal) {
    target[i] = goal;
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** legError：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float legError(int i, float goal) {
    return goal - (float)adc[i];
  }
  /** legDistanceTo：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float legDistanceTo(int i, float goal) {
    return fabsf(legError(i, goal));
  }
  /** legAt：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool legAt(int i, float goal, int deadband) {
    return legDistanceTo(i, goal) <= (float)deadband;
  }
  /** allLegsNear：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool allLegsNear(const float goals[4], int deadband) {
    for (int i = 0; i < 4; i++) {
      if (!legAt(i, goals[i], deadband))
        return false;
    }
    return true;
  }
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    liftMid = 0.5f * (float)(liftFront + liftRear);
    liftHalfAmp = 0.5f * (float)(liftRear - liftFront);
  }
  /** clampGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampGoal(float goal) {
    return clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
  }
  /** lungeTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float lungeTarget(int i) {
    float signedAmp = i == 0 ? (float)PEE_LUNGE_AMP_ADC[i] : -(float)PEE_LUNGE_AMP_ADC[i];
    return (float)CENTER[i] + HEAD_SIGN[i] * signedAmp;
  }
  /** rbRearGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float rbRearGoal(float rearOff) {
    return (float)normalizeADC((int)lroundf((float)CENTER[3] + HEAD_SIGN[3] * (-rearOff)));
  }
  /** rbRearGoalContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float rbRearGoalContinuous(float rearOff) {
    return (float)CENTER[3] + HEAD_SIGN[3] * (-rearOff);
  }
  /** initRbUnwrap：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void initRbUnwrap() {
    rbUnwrappedADC = adc[3];
    rbPreviousADC = adc[3];
    rbUnwrapReady = true;
  }
  /** updateRbUnwrap：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateRbUnwrap() {
    if (!rbUnwrapReady) {
      initRbUnwrap();
      return;
    }
    rbUnwrappedADC += circularSignedDelta(adc[3], rbPreviousADC);
    rbPreviousADC = adc[3];
  }
  /** trackRbContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool trackRbContinuous(float continuousGoal, int deadband) {
    target[3] = (float)normalizeADC((int)lroundf(continuousGoal));
    float error = continuousGoal - (float)rbUnwrappedADC;
    if (fabsf(error) <= (float)deadband) {
      brakeLeg(3);
      return true;
    }
    int pwm = constrain((int)(SWING_KP * fabsf(error)), SWING_MIN_PWM, SWING_MAX_PWM);
    adcCommand[3] = error > 0.0f ? pwm : -pwm;
    driveADC(3, adcCommand[3]);
    return false;
  }
  /** holdSupportLatched：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdSupportLatched(int i, float goal) {
    target[i] = goal;
    if (supportLocked[i]) {
      brakeLeg(i);
      return;
    }
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)SUPPORT_CAPTURE_DEADBAND) {
      supportLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(SUPPORT_CAPTURE_KP * fabsf(error)), SUPPORT_CAPTURE_MIN_PWM,
                        SUPPORT_CAPTURE_MAX_PWM);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** peeStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* peeStageName(PeeStage s) {
    switch (s) {
      case PEE_LUNGE:
        return "STAGE1-LUNGE";
      case PEE_LIFT_PREP:
        return "STAGE2-PREP";
      case PEE_LIFT:
        return "STAGE2-LIFT";
      case PEE_RB_REAR:
        return "STAGE3-RB-REAR";
      case PEE_LB_SHAKE:
        return "STAGE3-LB-SHAKE";
      case PEE_HOME:
        return "STAGE4-HOME";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return peeStageName(peeStage);
  }
  /** printPeeLiftLimit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printPeeLiftLimit() {
    int capLow = SOFT_ADC_MAX - CENTER[3];
    int capHigh = ADC_PERIOD + SOFT_ADC_MIN - CENTER[3];
    int tgtFront = (int)lroundf(rbRearGoal((float)liftFront));
    int tgtRear = (int)lroundf(rbRearGoal((float)liftRear));
    Console.printf(
        "ACTION lift limit: liftRear=%d (可用 0~%d 或 %d~%d；目标环形归一化后=%d) | liftFront=%d "
        "(目标 %d) | halfAmp=%.1f\n",
        liftRear, capLow, capHigh, LIFT_REAR_HARD_MAX, tgtRear, liftFront, tgtFront, liftHalfAmp);
  }
  /** goalInsideSoftRange：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool goalInsideSoftRange(float goal) {
    return goal >= (float)SOFT_ADC_MIN && goal <= (float)SOFT_ADC_MAX;
  }
  /** printConfigRangeHints：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printConfigRangeHints() {
    Console.println("CONFIG FAIL: 有参数超出允许范围（括号内是允许区间，逐项对照）：");
    Console.printf(
        "  liftFront=%d (>=60)   liftRear=%d (>= liftFront+60, 硬上限 %d；可用 0~%d 或 %d~%d)\n",
        liftFront, liftRear, LIFT_REAR_HARD_MAX, SOFT_ADC_MAX - CENTER[3],
        ADC_PERIOD + SOFT_ADC_MIN - CENTER[3], LIFT_REAR_HARD_MAX);
    Console.printf("  RB端点：front=%d rear=%d（两者都必须在 %d~%d）\n",
                   (int)lroundf(rbRearGoal((float)liftFront)),
                   (int)lroundf(rbRearGoal((float)liftRear)), SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("  swingCycleMs=%lu (150~1200)   PEE_SWING_CYCLES=%d (1~10)\n",
                   (unsigned long)swingCycleMs, PEE_SWING_CYCLES);
    Console.printf(
        "  PEE_LUNGE_AMP_ADC LF/RF/LB/RB=%d/%d/%d/%d  目标=%d/%d/%d/%d（都要在 %d~%d 内）\n",
        PEE_LUNGE_AMP_ADC[0], PEE_LUNGE_AMP_ADC[1], PEE_LUNGE_AMP_ADC[2], PEE_LUNGE_AMP_ADC[3],
        (int)lroundf(lungeTarget(0)), (int)lroundf(lungeTarget(1)), (int)lroundf(lungeTarget(2)),
        (int)lroundf(lungeTarget(3)), SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("  LB抖动：center=%d range=%d..%d amp=%d deadband=%d（都要在 %d~%d 内）\n",
                   (int)lroundf(lungeTarget(2)),
                   (int)lroundf(lungeTarget(2) - LB_SHAKE_HALF_AMPLITUDE_ADC),
                   (int)lroundf(lungeTarget(2) + LB_SHAKE_HALF_AMPLITUDE_ADC),
                   LB_SHAKE_HALF_AMPLITUDE_ADC, LB_SHAKE_DEADBAND, SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("  SOFT_ADC_MIN/MAX=%d/%d（调 MAX 会同时放宽 liftRear 的实际上限）\n",
                   SOFT_ADC_MIN, SOFT_ADC_MAX);
  }
  /** actionConfigChecks：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigChecks() {
    rebuildTiming();
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (PEE_LUNGE_AMP_ADC[i] <= 0)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN + 60 || CENTER[i] > SOFT_ADC_MAX - 60)
        return false;
      float lungeGoal = lungeTarget(i);
      if (lungeGoal < (float)SOFT_ADC_MIN || lungeGoal > (float)SOFT_ADC_MAX)
        return false;
    }
    if (SOFT_ADC_MIN < 0 || SOFT_ADC_MAX >= ADC_PERIOD || SOFT_ADC_MIN >= SOFT_ADC_MAX)
      return false;
    if (liftFront < 60 || liftRear < liftFront + 60 || liftRear > LIFT_REAR_HARD_MAX)
      return false;
    float rbFrontGoal = rbRearGoal((float)liftFront);
    float rbBackGoal = rbRearGoal((float)liftRear);
    if (!goalInsideSoftRange(rbFrontGoal) || !goalInsideSoftRange(rbBackGoal))
      return false;
    if (PEE_SWING_CYCLES < 1 || PEE_SWING_CYCLES > 10)
      return false;
    if (swingCycleMs < 150 || swingCycleMs > 1200)
      return false;
    float lbShakeLow = lungeTarget(2) - (float)LB_SHAKE_HALF_AMPLITUDE_ADC;
    float lbShakeHigh = lungeTarget(2) + (float)LB_SHAKE_HALF_AMPLITUDE_ADC;
    if (!goalInsideSoftRange(lbShakeLow) || !goalInsideSoftRange(lbShakeHigh))
      return false;
    return LUNGE_KP > 0.0f && LUNGE_MIN_PWM > 0 && LUNGE_MIN_PWM <= LUNGE_MAX_PWM &&
           LUNGE_DEADBAND >= 0 && LUNGE_MAX_MS > 0 && SWING_KP > 0.0f && SWING_MIN_PWM > 0 &&
           SWING_MIN_PWM <= SWING_MAX_PWM && SWING_DEADBAND >= 0 && LIFT_PREP_MS > 0 &&
           LIFT_PREP_MS < LIFT_PREP_MAX_MS && LIFT_ENTRY_DEADBAND >= SWING_DEADBAND &&
           RB_REAR_SEAT_DB >= SWING_DEADBAND && RB_REAR_MOVE_MS > 0 &&
           RB_REAR_MOVE_MS < RB_REAR_MAX_MS && LB_SHAKE_DURATION_MS > 0 &&
           LB_SHAKE_HALF_PERIOD_MS > LB_SHAKE_BRAKE_MS && LB_SHAKE_BRAKE_MS >= TICK_MS &&
           LB_SHAKE_PWM > 0 && LB_SHAKE_PWM <= MAX_PWM &&
           LB_SHAKE_HALF_AMPLITUDE_ADC > LB_SHAKE_DEADBAND && LB_SHAKE_DEADBAND >= 0 &&
           SUPPORT_CAPTURE_DEADBAND > 0 && SUPPORT_CAPTURE_KP > 0.0f &&
           SUPPORT_CAPTURE_MIN_PWM > 0 && SUPPORT_CAPTURE_MIN_PWM <= SUPPORT_CAPTURE_MAX_PWM &&
           speedScale > 0.0f && isfinite(speedScale);
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    bool ok = actionConfigChecks();
    if (!ok)
      printConfigRangeHints();
    return ok;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION lunge: amp LF/RF/LB/RB=%d/%d/%d/%d kp=%.2f pwm=%d..%d captureDB=%d max=%lums\n",
        PEE_LUNGE_AMP_ADC[0], PEE_LUNGE_AMP_ADC[1], PEE_LUNGE_AMP_ADC[2], PEE_LUNGE_AMP_ADC[3],
        LUNGE_KP, LUNGE_MIN_PWM, LUNGE_MAX_PWM, LUNGE_DEADBAND, (unsigned long)LUNGE_MAX_MS);
    Console.printf("ACTION lunge targets: LF=%d RF=%d LB=%d RB=%d\n", (int)lroundf(lungeTarget(0)),
                   (int)lroundf(lungeTarget(1)), (int)lroundf(lungeTarget(2)),
                   (int)lroundf(lungeTarget(3)));
    Console.printf(
        "ACTION lift: front=%d rear=%d cycles=%d cycle=%lums (actual %.1fms, total %.1fms) kp=%.2f "
        "pwm=%d..%d db=%d\n",
        liftFront, liftRear, PEE_SWING_CYCLES, (unsigned long)swingCycleMs,
        (float)swingCycleMs / speedScale,
        (float)PEE_SWING_CYCLES * (float)swingCycleMs / speedScale, SWING_KP, SWING_MIN_PWM,
        SWING_MAX_PWM, SWING_DEADBAND);
    Console.printf(
        "ACTION lift RB: front goal=%d rear goal=%d ADC (mid=%.1f half=%.1f) seatDB=%d\n",
        (int)lroundf(rbRearGoal((float)liftFront)), (int)lroundf(rbRearGoal((float)liftRear)),
        liftMid, liftHalfAmp, RB_REAR_SEAT_DB);
    Console.printf("ACTION transitions: liftPrep=%lu/%lums liftEntryDB=%d rbRear=%lu/%lums\n",
                   (unsigned long)LIFT_PREP_MS, (unsigned long)LIFT_PREP_MAX_MS,
                   LIFT_ENTRY_DEADBAND, (unsigned long)RB_REAR_MOVE_MS,
                   (unsigned long)RB_REAR_MAX_MS);
    int lbShakeCenter = (int)lroundf(lungeTarget(2));
    Console.printf(
        "ACTION LB shake: center=%d range=%d..%d amp=%d db=%d pwm=%d halfPeriod=%lums brake=%lums "
        "duration=%lums (%.1fHz)\n",
        lbShakeCenter, lbShakeCenter - LB_SHAKE_HALF_AMPLITUDE_ADC,
        lbShakeCenter + LB_SHAKE_HALF_AMPLITUDE_ADC, LB_SHAKE_HALF_AMPLITUDE_ADC, LB_SHAKE_DEADBAND,
        LB_SHAKE_PWM, (unsigned long)LB_SHAKE_HALF_PERIOD_MS, (unsigned long)LB_SHAKE_BRAKE_MS,
        (unsigned long)LB_SHAKE_DURATION_MS, 500.0f / (float)LB_SHAKE_HALF_PERIOD_MS);
    Console.printf("ACTION support: captureDB=%d kp=%.2f pwm=%d..%d then full-brake soft=%d..%d\n",
                   SUPPORT_CAPTURE_DEADBAND, SUPPORT_CAPTURE_KP, SUPPORT_CAPTURE_MIN_PWM,
                   SUPPORT_CAPTURE_MAX_PWM, SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("ACTION limits: scale=%.2f runLimit=%lums dtLimit=%lums stage=%s\n", speedScale,
                   (unsigned long)ACTION_RUN_MS, (unsigned long)GAIT_DT_MAX_MS, actionStageName());
    printPeeLiftLimit();
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    rebuildTiming();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      supportLocked[i] = false;
      lungeLocked[i] = false;
      float error = clampGoal(lungeTarget(i)) - (float)adc[i];
      lungeApproachSign[i] = error >= 0.0f ? 1 : -1;
    }
    initRbUnwrap();
    swingToRear = true;
    swingCyclesDone = 0;
    swingSegmentStart = (float)rbUnwrappedADC;
    swingSegmentWallStart = now;
    peeStage = PEE_LUNGE;
    peeStageWallStart = now;
    peeStageMs = 0.0f;
    actionStartWall = now;
    setState(ST_ACTING, now);
    Console.printf(
        "ACTION start: pee lungeAmp=%d/%d/%d/%d lift=%d..%d cycles=%d cycle=%lums "
        "LBshake=%dPWM/%lums scale=%.2f\n",
        PEE_LUNGE_AMP_ADC[0], PEE_LUNGE_AMP_ADC[1], PEE_LUNGE_AMP_ADC[2], PEE_LUNGE_AMP_ADC[3],
        liftFront, liftRear, PEE_SWING_CYCLES, (unsigned long)swingCycleMs, LB_SHAKE_PWM,
        (unsigned long)LB_SHAKE_DURATION_MS, speedScale);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    peeStageMs += (float)limitedDt * speedScale;
    updateRbUnwrap();
    switch (peeStage) {
      case PEE_LUNGE: {
        bool allReached = true;
        for (int i = 0; i < 4; i++) {
          float finalGoal = clampGoal(lungeTarget(i));
          target[i] = finalGoal;
          int error = (int)lroundf(finalGoal) - adc[i];
          bool crossed =
              (error > 0 && lungeApproachSign[i] < 0) || (error < 0 && lungeApproachSign[i] > 0);
          if (!lungeLocked[i] && (abs(error) <= LUNGE_DEADBAND || crossed)) {
            lungeLocked[i] = true;
          }
          if (lungeLocked[i]) {
            brakeLeg(i);
            continue;
          }
          allReached = false;
          int pwm = constrain((int)(LUNGE_KP * (float)abs(error)), LUNGE_MIN_PWM, LUNGE_MAX_PWM);
          adcCommand[i] = error > 0 ? pwm : -pwm;
          driveADC(i, adcCommand[i]);
        }
        if (allReached) {
          for (int i = 0; i < 3; i++) {
            supportLocked[i] = true;
          }
          rbTransitionStart = (float)rbUnwrappedADC;
          Console.println("ACTION stage: LIFT-PREP (lunge reached)");
          peeStage = PEE_LIFT_PREP;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        } else if (now - peeStageWallStart >= LUNGE_MAX_MS) {
          brakeAllHardware();
          for (int i = 0; i < 3; i++) {
            supportLocked[i] = true;
          }
          rbTransitionStart = (float)rbUnwrappedADC;
          Console.println("WARN: LUNGE timeout; continue to LIFT-PREP");
          peeStage = PEE_LIFT_PREP;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LIFT_PREP: {
        for (int i = 0; i < 3; i++) {
          holdSupportLatched(i, clampGoal(lungeTarget(i)));
        }
        uint32_t elapsed = now - peeStageWallStart;
        float ratio = smooth((float)elapsed / (float)LIFT_PREP_MS);
        float frontGoal = rbRearGoalContinuous((float)liftFront);
        bool reached =
            trackRbContinuous(lerpf(rbTransitionStart, frontGoal, ratio), LIFT_ENTRY_DEADBAND);
        if (elapsed >= LIFT_PREP_MS && reached) {
          Console.println("ACTION stage: LIFT (RB front reached)");
          swingToRear = true;
          swingCyclesDone = 0;
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStage = PEE_LIFT;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        } else if (elapsed >= LIFT_PREP_MAX_MS) {
          Console.println("WARN: LIFT-PREP timeout; start swing");
          swingToRear = true;
          swingCyclesDone = 0;
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStage = PEE_LIFT;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LIFT: {
        for (int i = 0; i < 3; i++) {
          holdSupportLatched(i, clampGoal(lungeTarget(i)));
        }
        float halfMs = 0.5f * (float)swingCycleMs;
        float ratio = smooth(peeStageMs / halfMs);
        float endpoint = rbRearGoalContinuous(swingToRear ? (float)liftRear : (float)liftFront);
        bool reached = trackRbContinuous(lerpf(swingSegmentStart, endpoint, ratio), SWING_DEADBAND);
        bool halfDone = ratio >= 1.0f && reached;
        uint32_t halfTimeoutMs =
            (uint32_t)lroundf(halfMs / speedScale) + SWING_HALF_TIMEOUT_MARGIN_MS;
        bool halfTimeout = now - swingSegmentWallStart >= halfTimeoutMs;
        if (halfDone || halfTimeout) {
          if (halfTimeout && !reached) {
            Console.println("WARN: STAGE2 half-swing timeout; reverse anyway");
          }
          if (swingToRear) {
            swingToRear = false;
            Console.printf("ACTION STAGE2: rear reached, cycle %d/%d\n", swingCyclesDone + 1,
                           PEE_SWING_CYCLES);
          } else {
            swingCyclesDone++;
            if (swingCyclesDone >= PEE_SWING_CYCLES) {
              rbTransitionStart = (float)rbUnwrappedADC;
              Console.println("ACTION stage: STAGE3-RB-REAR");
              peeStage = PEE_RB_REAR;
              peeStageWallStart = now;
              peeStageMs = 0.0f;
              break;
            }
            swingToRear = true;
            Console.printf("ACTION STAGE2: cycle %d/%d complete\n", swingCyclesDone,
                           PEE_SWING_CYCLES);
          }
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_RB_REAR: {
        brakeLeg(0);
        brakeLeg(1);
        brakeLeg(2);
        uint32_t elapsed = now - peeStageWallStart;
        float ratio = smooth((float)elapsed / (float)RB_REAR_MOVE_MS);
        float rearGoal = rbRearGoalContinuous((float)liftRear);
        bool reached =
            trackRbContinuous(lerpf(rbTransitionStart, rearGoal, ratio), RB_REAR_SEAT_DB);
        if ((elapsed >= RB_REAR_MOVE_MS && reached) || elapsed >= RB_REAR_MAX_MS) {
          if (!reached)
            Console.println("WARN: RB-REAR timeout; brake RB");
          brakeLeg(3);
          lbShakeCenterADC = clampGoal(lungeTarget(2));
          target[2] = lbShakeCenterADC;
          Console.printf("ACTION stage: LB-SHAKE center=%d range=%d..%d (RB locked)\n",
                         (int)lroundf(lbShakeCenterADC),
                         (int)lroundf(lbShakeCenterADC - LB_SHAKE_HALF_AMPLITUDE_ADC),
                         (int)lroundf(lbShakeCenterADC + LB_SHAKE_HALF_AMPLITUDE_ADC));
          peeStage = PEE_LB_SHAKE;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LB_SHAKE: {
        brakeLeg(0);
        brakeLeg(1);
        brakeLeg(3);
        uint32_t elapsed = now - peeStageWallStart;
        if (elapsed >= LB_SHAKE_DURATION_MS) {
          brakeLeg(2);
          Console.println("ACTION stage: HOME (trailing reset)");
          peeStage = PEE_HOME;
          finishAction(true);
          break;
        }
        uint32_t halfPosition = elapsed % LB_SHAKE_HALF_PERIOD_MS;
        bool positiveHalf = ((elapsed / LB_SHAKE_HALF_PERIOD_MS) & 1U) == 0U;
        float shakeGoal = lbShakeCenterADC + (positiveHalf ? (float)LB_SHAKE_HALF_AMPLITUDE_ADC
                                                           : -(float)LB_SHAKE_HALF_AMPLITUDE_ADC);
        shakeGoal = clampGoal(shakeGoal);
        target[2] = shakeGoal;
        int shakeError = (int)lroundf(shakeGoal) - adc[2];
        if (halfPosition >= LB_SHAKE_HALF_PERIOD_MS - LB_SHAKE_BRAKE_MS ||
            abs(shakeError) <= LB_SHAKE_DEADBAND) {
          brakeLeg(2);
        } else {
          int shakeCommand = shakeError > 0 ? LB_SHAKE_PWM : -LB_SHAKE_PWM;
          adcCommand[2] = shakeCommand;
          driveADC(2, shakeCommand);
        }
        break;
      }
      case PEE_HOME:
        brakeAllHardware();
        break;
      case PEE_DONE:
        brakeAllHardware();
        break;
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    peeStage = PEE_DONE;
    rbUnwrapReady = false;
    if (trailingReset) {
      Console.println("ACTION done: trailing reset (skip 1s power wait)");
      markFinished();
      return;
    }
    brakeAllHardware();
    setState(ST_ACTION_DONE, millis());
    Console.println("ACTION done: full brake");
    printPosition("ACTION end");
    markFinished();
  }
};
