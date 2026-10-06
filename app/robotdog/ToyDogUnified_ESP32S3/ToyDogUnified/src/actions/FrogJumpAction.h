/** FrogJumpAction：蛙跳动作；参数值和阶段公式从 复位最终+蛙跳1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class FrogJumpAction final : public ActionSupport {
 public:
  explicit FrogJumpAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "蛙跳";
  }
  ActionType type() const override {
    return ActionType::FrogJump;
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
    if (state == ST_MANUAL_BRAKE) {
      fault = true;
      finished = true;
    }
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    printActionParameters();
  }
  const char* phase() override {
    return state == ST_MANUAL_BRAKE ? "TIMEOUT-BRAKE" : actionStageName();
  }
  bool isTestHold() const override {
    return testHold || state == ST_MANUAL_BRAKE;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    fjStageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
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
  enum FjStage { FJ_SIT, FJ_S12_PAUSE, FJ_KICK, FJ_DONE };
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
  const float LOCK_KP = 3.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MIN_PWM = 120;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MAX_PWM = 255;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t ACTION_RUN_MS = 0;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 0;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4095;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 2000.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float MAX_SPEED_ADC_S = 100000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FJ_S1_REAR_SPAN_ADC = 610.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FJ_S1_SPEED = 5000.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S1_MIN_PWM = 230, FJ_S1_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FJ_S1_DEADBAND = 60;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int FJ_S1_STALL_MIN_TRAVEL_ADC = 500;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FJ_S1_STALL_MAX_GOAL_ERROR_ADC = 350;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FJ_S1_MAX_MS = 1500;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t FJ_S12_PAUSE_MS = 80;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int FJ_S2_REAR_TARGET_TRAVEL_ADC = 1200;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int FJ_S2_FRONT_TARGET_TRAVEL_ADC = 1300;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FJ_S2_KICK_DEADBAND = 35;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FJ_S2_WRONG_WAY_LIMIT_ADC = 120;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S2_REAR_KP = 0.45f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_REAR_MIN_PWM = 150;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_REAR_PWM = 240;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S2_FRONT_KP = 0.50f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_FRONT_MIN_PWM = 140;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  int FJ_S2_FRONT_PWM = 230;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FJ_S2_REAR_MS = 1000;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t FJ_S2_FRONT_MS = 800;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t FJ_S2_FRONT_DELAY_MS = 30;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t FJ_S2_REAR_HOLD_MS = 480;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FJ_TOTAL_MAX_MS = 4500;
  // 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。
  const bool FJ_TIMEOUT_ABORT = false;
  // 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。
  const bool FJ_STALL_ABORT = false;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t STALL_WINDOW_MS = 220;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int STALL_MOVE_MIN = 12;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int STALL_CHECK_PWM = 200;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE1_ON = true;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE2_ON = true;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  FjStage fjStage = FJ_DONE;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool testHold = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjStageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float fjStageMs = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int fjMoveStartADC[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float fjMoveDurMs[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjMoveGoal[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool fjArrived[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjLockGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjHoldGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int fjKickLastRawADC[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int32_t fjKickTravelADC[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool fjKickLegDone[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjKickLegStartWall[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  bool fjFrontTravelStarted = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjKickAllDoneWall = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjStallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int fjStallAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool fjStallFlag[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool fjStallThisTick[4] = {};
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
  /** clampGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampGoal(float goal) {
    return clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
  }
  /** sitGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float sitGoal(int i) {
    return clampGoal((float)CENTER[i] + HEAD_SIGN[i] * FJ_S1_REAR_SPAN_ADC);
  }
  /** trackLegSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegSit(int i, float goal) {
    goal = clampGoal(goal);
    target[i] = goal;
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)FJ_S1_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(FJ_S1_KP * fabsf(error)), FJ_S1_MIN_PWM, FJ_S1_MAX_PWM);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** fjStallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void fjStallReset() {
    for (int i = 0; i < 4; i++) {
      fjStallT0[i] = 0;
      fjStallAdc[i] = 0;
      fjStallFlag[i] = false;
      fjStallThisTick[i] = false;
    }
  }
  /** checkFjStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkFjStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
      return false;
    }
    if (fjStallT0[i] == 0) {
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
      return false;
    }
    if (now - fjStallT0[i] >= STALL_WINDOW_MS) {
      if (abs(adc[i] - fjStallAdc[i]) < STALL_MOVE_MIN)
        return true;
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
    }
    return false;
  }
  /** fjStallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void fjStallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      fjStallThisTick[i] = checkFjStall(i, now);
      if (fjStallThisTick[i] && !fjStallFlag[i]) {
        fjStallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d adc=%d)\n", i, electricalPWM[i], adc[i]);
      }
    }
  }
  /** enterFjSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterFjSit(uint32_t now) {
    fjStage = FJ_SIT;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    for (int i = 0; i < 4; i++) {
      fjMoveStartADC[i] = adc[i];
      fjMoveGoal[i] = (float)adc[i];
      fjMoveDurMs[i] = 0.0f;
      fjArrived[i] = false;
      fjLockGoal[i] = (float)adc[i];
    }
    for (int i = 2; i < 4; i++) {
      fjMoveGoal[i] = sitGoal(i);
      float span = fabsf(fjMoveGoal[i] - (float)fjMoveStartADC[i]);
      fjMoveDurMs[i] = FJ_S1_SPEED > 0.0f ? 1000.0f * span / FJ_S1_SPEED : 0.0f;
    }
    Console.printf(
        "ACTION stage: SIT rear legs head-side span=%.0f ADC, front legs lock at center\n",
        FJ_S1_REAR_SPAN_ADC);
    Console.printf("SIT goals: LB=%d RB=%d speed=%.0f(ADC/s) dur=%.0fms(base) wallMax=%lums\n",
                   (int)fjMoveGoal[2], (int)fjMoveGoal[3], FJ_S1_SPEED, fjMoveDurMs[2],
                   (unsigned long)FJ_S1_MAX_MS);
  }
  /** enterFjPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterFjPause(uint32_t now) {
    fjStage = FJ_S12_PAUSE;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    for (int i = 2; i < 4; i++) {
      if (!fjArrived[i])
        fjLockGoal[i] = (float)adc[i];
    }
    for (int i = 0; i < 2; i++) {
      fjLockGoal[i] = (float)CENTER[i];
    }
    brakeAllHardware();
    Console.printf("ACTION stage: PAUSE %lums (four legs locked, wall clock)\n",
                   (unsigned long)FJ_S12_PAUSE_MS);
  }
  /** beginKick：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginKick(uint32_t now) {
    fjStage = FJ_KICK;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    fjFrontTravelStarted = false;
    fjKickAllDoneWall = 0;
    for (int i = 0; i < 4; i++) {
      fjKickLastRawADC[i] = adcBatchCandidate[i];
      fjKickTravelADC[i] = 0;
      fjKickLegDone[i] = false;
      fjKickLegStartWall[i] = (i < 2) ? 0 : now;
    }
    brakeAllHardware();
    Console.printf(
        "ACTION stage: KICK ADC closed-loop rear target=%d db=%d pwm=%d..%d max=%lums | front "
        "target=%d delay=%lums pwm=%d..%d max=%lums\n",
        FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_KICK_DEADBAND, FJ_S2_REAR_MIN_PWM, FJ_S2_REAR_PWM,
        (unsigned long)FJ_S2_REAR_MS, FJ_S2_FRONT_TARGET_TRAVEL_ADC,
        (unsigned long)FJ_S2_FRONT_DELAY_MS, FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM,
        (unsigned long)FJ_S2_FRONT_MS);
  }
  /** kickAdcDir：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int kickAdcDir(int i) {
    return (i < 2) ? HEAD_SIGN[i] : -HEAD_SIGN[i];
  }
  /** updateKickContinuousTravel：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateKickContinuousTravel() {
    for (int i = 0; i < 4; i++) {
      if (i < 2 && !fjFrontTravelStarted)
        continue;
      int raw = adcBatchCandidate[i];
      int delta = circularSignedDelta(raw, fjKickLastRawADC[i]);
      fjKickLastRawADC[i] = raw;
      if (abs(delta) <= ADC_RECOVERY_MAX_STEP) {
        fjKickTravelADC[i] += (int32_t)(kickAdcDir(i) * delta);
      }
    }
  }
  /** controlKickLegClosedLoop：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void controlKickLegClosedLoop(int i, int targetTravel, float kp, int minPwm, int maxPwm,
                                uint32_t maxMs, uint32_t now, const char* tag) {
    if (fjKickLegDone[i]) {
      brakeLeg(i);
      return;
    }
    int32_t travel = fjKickTravelADC[i];
    int32_t remaining = (int32_t)targetTravel - travel;
    if (travel <= -(int32_t)FJ_S2_WRONG_WAY_LIMIT_ADC) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("WARN: KICK %s ch%d wrong-way travel=%ld, hard brake\n", tag, i, (long)travel);
      return;
    }
    if (remaining <= (int32_t)FJ_S2_KICK_DEADBAND) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("KICK %s ch%d arrived travel=%ld target=%d remain=%ld @%lums\n", tag, i,
                     (long)travel, targetTravel, (long)remaining,
                     (unsigned long)(now - fjStageWallStart));
      return;
    }
    if (now - fjKickLegStartWall[i] >= maxMs) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("WARN: KICK %s ch%d ADC target timeout travel=%ld target=%d, hard brake\n",
                     tag, i, (long)travel, targetTravel);
      return;
    }
    int pwm = constrain((int)lroundf(kp * (float)remaining), minPwm, maxPwm);
    driveADC(i, kickAdcDir(i) * pwm);
  }
  /** stopSitForTest：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stopSitForTest(uint32_t now) {
    testHold = true;
    fjStage = FJ_DONE;
    fjStageWallStart = now;
    fjStallReset();
    fjHoldGoal[0] = (float)CENTER[0];
    fjHoldGoal[1] = (float)CENTER[1];
    fjHoldGoal[2] = fjArrived[2] ? fjLockGoal[2] : (float)adc[2];
    fjHoldGoal[3] = fjArrived[3] ? fjLockGoal[3] : (float)adc[3];
    brakeAllHardware();
    Console.println(
        "TEST STOP: switch 2 is off; hold sit pose (p reads ADC, send same action after cancelling "
        "to retry)");
    printPosition("TEST STOP");
  }
  /** runSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSit(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    for (int i = 2; i < 4; i++) {
      if (fjArrived[i]) {
        brakeLeg(i);
        continue;
      }
      int traveled = std::max(0, HEAD_SIGN[i] * circularSignedDelta(adc[i], fjMoveStartADC[i]));
      int goalError = (int)fabsf(fjMoveGoal[i] - (float)adc[i]);
      if (fjStallThisTick[i] && traveled >= FJ_S1_STALL_MIN_TRAVEL_ADC &&
          goalError <= FJ_S1_STALL_MAX_GOAL_ERROR_ADC) {
        fjArrived[i] = true;
        fjLockGoal[i] = (float)adc[i];
        brakeLeg(i);
        Console.printf("SIT ch%d knee grounded: travel=%d goalErr=%d @%lums\n", i, traveled,
                       goalError, (unsigned long)(now - fjStageWallStart));
        continue;
      }
      float t = fjMoveDurMs[i] > 0.0f ? clampf(fjStageMs / fjMoveDurMs[i], 0.0f, 1.0f) : 1.0f;
      float goal = (float)fjMoveStartADC[i] + (fjMoveGoal[i] - (float)fjMoveStartADC[i]) * t;
      trackLegSit(i, goal);
      if ((int)fabsf(fjMoveGoal[i] - (float)adc[i]) <= FJ_S1_DEADBAND) {
        fjArrived[i] = true;
        fjLockGoal[i] = fjMoveGoal[i];
        brakeLeg(i);
        Console.printf("SIT arrived ch%d goal=%d t=%lums\n", i, (int)fjMoveGoal[i],
                       (unsigned long)(now - fjStageWallStart));
      }
    }
    if (fjArrived[2] && fjArrived[3]) {
      if (!STAGE2_ON) {
        stopSitForTest(now);
        return;
      }
      Console.println("SIT done: rear legs seated, go PAUSE in the same tick");
      enterFjPause(now);
      return;
    }
    if (now - fjStageWallStart >= FJ_S1_MAX_MS) {
      if (FJ_TIMEOUT_ABORT) {
        enterFault("SIT ADC target timeout");
        return;
      }
      if (!STAGE2_ON) {
        stopSitForTest(now);
        return;
      }
      Console.println("WARN: SIT timeout, force PAUSE");
      enterFjPause(now);
    }
  }
  /** runPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPause(uint32_t now) {
    brakeAllHardware();
    if (now - fjStageWallStart >= FJ_S12_PAUSE_MS) {
      beginKick(now);
      Console.println("PAUSE done: rear kick starts now; front starts after configured delay");
    }
  }
  /** runKick：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runKick(uint32_t now) {
    uint32_t t = now - fjStageWallStart;
    if (!fjFrontTravelStarted && t >= FJ_S2_FRONT_DELAY_MS) {
      fjFrontTravelStarted = true;
      for (int i = 0; i < 2; i++) {
        fjKickLastRawADC[i] = adcBatchCandidate[i];
        fjKickTravelADC[i] = 0;
        fjKickLegStartWall[i] = now;
      }
      Console.printf("KICK front ADC closed-loop starts @%lums\n", (unsigned long)t);
    }
    updateKickContinuousTravel();
    for (int i = 2; i < 4; i++) {
      controlKickLegClosedLoop(i, FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_REAR_KP, FJ_S2_REAR_MIN_PWM,
                               FJ_S2_REAR_PWM, FJ_S2_REAR_MS, now, "REAR");
    }
    if (!fjFrontTravelStarted) {
      brakeLeg(0);
      brakeLeg(1);
    } else {
      for (int i = 0; i < 2; i++) {
        controlKickLegClosedLoop(i, FJ_S2_FRONT_TARGET_TRAVEL_ADC, FJ_S2_FRONT_KP,
                                 FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM, FJ_S2_FRONT_MS, now,
                                 "FRONT");
      }
    }
    bool allDone = fjKickLegDone[0] && fjKickLegDone[1] && fjKickLegDone[2] && fjKickLegDone[3];
    if (!allDone)
      return;
    brakeAllHardware();
    if (fjKickAllDoneWall == 0) {
      fjKickAllDoneWall = now;
      Console.printf("KICK all legs stopped; hard-brake hold %lums\n",
                     (unsigned long)FJ_S2_REAR_HOLD_MS);
    }
    if (now - fjKickAllDoneWall >= FJ_S2_REAR_HOLD_MS) {
      Console.println("KICK done: final nearest-path homing now");
      finishAction(true);
    }
  }
  /** fjStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* fjStageName() {
    if (testHold)
      return "TEST-HOLD";
    switch (fjStage) {
      case FJ_SIT:
        return "SIT";
      case FJ_S12_PAUSE:
        return "PAUSE";
      case FJ_KICK:
        return "KICK";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return fjStageName();
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN || CENTER[i] > SOFT_ADC_MAX)
        return false;
    }
    if (!isfinite(FJ_S1_REAR_SPAN_ADC) || FJ_S1_REAR_SPAN_ADC < 200.0f ||
        FJ_S1_REAR_SPAN_ADC > 1600.0f)
      return false;
    if (!isfinite(FJ_S1_SPEED) || FJ_S1_SPEED <= 0.0f || FJ_S1_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (FJ_S1_DEADBAND < 1 || FJ_S1_DEADBAND >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_STALL_MIN_TRAVEL_ADC < 0 || FJ_S1_STALL_MIN_TRAVEL_ADC >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_STALL_MAX_GOAL_ERROR_ADC < FJ_S1_DEADBAND ||
        FJ_S1_STALL_MAX_GOAL_ERROR_ADC >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_KP <= 0.0f || FJ_S1_MIN_PWM <= 0 || FJ_S1_MIN_PWM > FJ_S1_MAX_PWM ||
        FJ_S1_MAX_PWM > MAX_PWM)
      return false;
    if (FJ_S1_MAX_MS < 200 || FJ_S1_MAX_MS > 5000)
      return false;
    if (FJ_S12_PAUSE_MS > 1000)
      return false;
    if (!isfinite(FJ_S2_REAR_KP) || FJ_S2_REAR_KP <= 0.0f || FJ_S2_REAR_MIN_PWM <= 0 ||
        FJ_S2_REAR_MIN_PWM > FJ_S2_REAR_PWM || FJ_S2_REAR_PWM > MAX_PWM)
      return false;
    if (FJ_S2_REAR_MS < 50 || FJ_S2_REAR_MS > 3000)
      return false;
    if (FJ_S2_REAR_HOLD_MS > 1000)
      return false;
    if (FJ_S2_FRONT_MS < 50 || FJ_S2_FRONT_MS > 3000)
      return false;
    if (FJ_S2_FRONT_DELAY_MS > 1000)
      return false;
    if (!isfinite(FJ_S2_FRONT_KP) || FJ_S2_FRONT_KP <= 0.0f || FJ_S2_FRONT_MIN_PWM <= 0 ||
        FJ_S2_FRONT_MIN_PWM > FJ_S2_FRONT_PWM || FJ_S2_FRONT_PWM > MAX_PWM)
      return false;
    if (FJ_S2_REAR_TARGET_TRAVEL_ADC <= FJ_S2_KICK_DEADBAND ||
        FJ_S2_REAR_TARGET_TRAVEL_ADC >= ADC_PERIOD / 2 ||
        FJ_S2_FRONT_TARGET_TRAVEL_ADC <= FJ_S2_KICK_DEADBAND ||
        FJ_S2_FRONT_TARGET_TRAVEL_ADC >= ADC_PERIOD / 2 || FJ_S2_KICK_DEADBAND < 1 ||
        FJ_S2_KICK_DEADBAND > 300 || FJ_S2_WRONG_WAY_LIMIT_ADC <= 0 ||
        FJ_S2_WRONG_WAY_LIMIT_ADC > 500)
      return false;
    if (FJ_TOTAL_MAX_MS < 2000 || FJ_TOTAL_MAX_MS > 30000)
      return false;
    uint32_t kickWorstMs = std::max(FJ_S2_REAR_MS, FJ_S2_FRONT_DELAY_MS + FJ_S2_FRONT_MS);
    if (FJ_S1_MAX_MS + FJ_S12_PAUSE_MS + kickWorstMs + FJ_S2_REAR_HOLD_MS >= FJ_TOTAL_MAX_MS)
      return false;
    if (speedScale < 0.05f || speedScale > 5.0f || !isfinite(speedScale))
      return false;
    if (STALL_WINDOW_MS < 50 || STALL_WINDOW_MS > 1000)
      return false;
    if (STALL_MOVE_MIN < 0 || STALL_CHECK_PWM < 0 || STALL_CHECK_PWM > MAX_PWM)
      return false;
    if (LOCK_DEADBAND < 0 || LOCK_KP <= 0.0f || LOCK_MIN_PWM <= 0 || LOCK_MIN_PWM > LOCK_MAX_PWM ||
        LOCK_MAX_PWM > MAX_PWM)
      return false;
    if (SOFT_ADC_MIN < 0 || SOFT_ADC_MAX >= ADC_PERIOD || SOFT_ADC_MIN >= SOFT_ADC_MAX)
      return false;
    if (MAX_SPAN_ADC <= 0.0f || MAX_SPAN_ADC >= (float)ADC_PERIOD)
      return false;
    for (int i = 2; i < 4; i++) {
      float goal = sitGoal(i);
      if (goal < (float)SOFT_ADC_MIN || goal > (float)SOFT_ADC_MAX)
        return false;
    }
    return true;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION sit: rearSpan=%.0f ADC(~%.0f deg @13.3ADC/deg) kp=%.2f pwm=%d..%d db=%d "
        "wallMax=%lums\n",
        FJ_S1_REAR_SPAN_ADC, FJ_S1_REAR_SPAN_ADC / 13.3f, FJ_S1_KP, FJ_S1_MIN_PWM, FJ_S1_MAX_PWM,
        FJ_S1_DEADBAND, (unsigned long)FJ_S1_MAX_MS);
    Console.printf(
        "ACTION sit goals: LB=%d RB=%d (calibrate until the knee just touches ground) speed=%.0f "
        "dur@scale=%.0fms\n",
        (int)sitGoal(2), (int)sitGoal(3), FJ_S1_SPEED,
        speedScale > 0.0f ? 1000.0f * FJ_S1_REAR_SPAN_ADC / FJ_S1_SPEED / speedScale : 0.0f);
    Console.printf("ACTION pause: %lums (wall clock, four legs locked at sit pose)\n",
                   (unsigned long)FJ_S12_PAUSE_MS);
    Console.printf(
        "ACTION kick ADC loop: rear target=%d kp=%.2f pwm=%d..%d db=%d max=%lums | front target=%d "
        "kp=%.2f delay=%lums pwm=%d..%d max=%lums\n",
        FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_REAR_KP, FJ_S2_REAR_MIN_PWM, FJ_S2_REAR_PWM,
        FJ_S2_KICK_DEADBAND, (unsigned long)FJ_S2_REAR_MS, FJ_S2_FRONT_TARGET_TRAVEL_ADC,
        FJ_S2_FRONT_KP, (unsigned long)FJ_S2_FRONT_DELAY_MS, FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM,
        (unsigned long)FJ_S2_FRONT_MS);
    Console.printf("ACTION kick safety: wrongWay=%d ADC, all-done brakeHold=%lums\n",
                   FJ_S2_WRONG_WAY_LIMIT_ADC, (unsigned long)FJ_S2_REAR_HOLD_MS);
    Console.println("ACTION final reset: shared nearest path, all four together");
    Console.printf(
        "ACTION lock: db=%d kp=%.2f pwm=%d..%d | guard timeoutAbort=%d stallAbort=%d "
        "stallWin=%lums stallMove<%d stallPwm>=%d totalMax=%lums(wall)\n",
        LOCK_DEADBAND, LOCK_KP, LOCK_MIN_PWM, LOCK_MAX_PWM, FJ_TIMEOUT_ABORT ? 1 : 0,
        FJ_STALL_ABORT ? 1 : 0, (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN, STALL_CHECK_PWM,
        (unsigned long)FJ_TOTAL_MAX_MS);
    Console.printf(
        "ACTION soft=%d..%d maxSpan=%.0f maxSpeed=%.0f (self-check only, no drive clamp)\n",
        SOFT_ADC_MIN, SOFT_ADC_MAX, MAX_SPAN_ADC, MAX_SPEED_ADC_S);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d (0 = stop before that stage, hold pose)\n",
        STAGE1_ON, STAGE2_ON);
    Console.printf("ACTION now: stage=%s scale=%.2f adc=%d,%d,%d,%d stageMs=%.0f wall=%lums\n",
                   actionStageName(), speedScale, adc[0], adc[1], adc[2], adc[3], fjStageMs,
                   (unsigned long)(millis() - fjStageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    fjStageMs = 0.0f;
    testHold = false;
    fjKickAllDoneWall = 0;
    fjStallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      fjMoveStartADC[i] = adc[i];
      fjMoveGoal[i] = (float)adc[i];
      fjMoveDurMs[i] = 0.0f;
      fjArrived[i] = false;
      fjLockGoal[i] = (float)adc[i];
      fjHoldGoal[i] = (float)adc[i];
      fjKickTravelADC[i] = 0;
      fjKickLegDone[i] = false;
      fjKickLegStartWall[i] = 0;
    }
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      fjStage = FJ_DONE;
      fjStageWallStart = now;
      for (int i = 0; i < 4; i++)
        fjHoldGoal[i] = (float)CENTER[i];
      brakeAllHardware();
      Console.println("TEST STOP: switch 1 is off, frog jump not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    Console.printf("ACTION start: frog jump rearSpan=%.0f frontPwm=%d scale=%.2f totalMax=%lums\n",
                   FJ_S1_REAR_SPAN_ADC, FJ_S2_FRONT_PWM, speedScale,
                   (unsigned long)FJ_TOTAL_MAX_MS);
    enterFjSit(now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    fjStageMs += (float)limitedDt * speedScale;
    fjStallCheck(now);
    if (testHold) {
      brakeAllHardware();
      return;
    }
    switch (fjStage) {
      case FJ_SIT:
        runSit(now);
        break;
      case FJ_S12_PAUSE:
        runPause(now);
        break;
      case FJ_KICK:
        runKick(now);
        break;
      case FJ_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (FJ_STALL_ABORT) {
      for (int i = 0; i < 4; i++) {
        if (fjStallFlag[i]) {
          enterFault("leg stall detected");
          return;
        }
      }
    }
    if (now - actionStartWall >= FJ_TOTAL_MAX_MS) {
      fjStage = FJ_DONE;

      brakeAllHardware();
      setState(ST_MANUAL_BRAKE, now);
      Console.println("ACTION timeout: full hardware brake");
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    fjStage = FJ_DONE;
    testHold = false;
    fjStallReset();
    if (trailingReset) {
      Console.println("ACTION done: all legs enter final nearest-path homing now");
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
