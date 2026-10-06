/** BackRollAction：后翻滚动作；参数值和阶段公式从 复位over+后翻滚over(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class BackRollAction final : public ActionSupport {
 public:
  explicit BackRollAction(Hardware& hardware) : ActionSupport(hardware, false) {}
  const char* name() const override {
    return "后翻滚";
  }
  ActionType type() const override {
    return ActionType::BackRoll;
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
  bool isTestHold() const override {
    return stageTestHold;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    stageTestHold = false;
    stageMs = 0;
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
    ST_MANUAL_BRAKE
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};
  // 动作固定响应符号±1，0才使用复位学习结果；默认值保留，不在动作中探测。
  const int8_t BR_FIXED_ADC_RESPONSE_SIGN[4] = {-1, +1, -1, +1};
  // 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。
  int8_t actionAdcResponseSign[4] = {};

  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool stageTestHold = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  const char* stageTestHoldName = "";
  // 阶段枚举；动作不调用公共复位。
  enum RollStage { R_WINDUP, R_WINDUP_PAUSE, R_FLIP, R_FLIP_PUSH, R_FLIP_PAUSE, R_PIVOT, R_DONE };
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE1_ON = true;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE2_ON = true;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE2_EXTRA_PUSH_ON = true;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE3_ON = true;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE4_ON = true;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_LF = 0, LEG_RF = 1, LEG_LB = 2, LEG_RB = 3;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_HEAD = +1, BODY_TAIL = -1;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 4000.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float MAX_SPEED_ADC_S = 100000.0f;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int BR_TRAJECTORY_LOOKAHEAD_ADC = 140;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S1_A_SPAN_ADC = 100.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S1_B_SPAN_ADC = 600.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S1_SPEED_A = 4500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S1_SPEED_B = 4500.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float BR_S1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S1_MIN_PWM = 230, BR_S1_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S1_DEADBAND_A = 20, BR_S1_DEADBAND_B = 60;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t BR_S1_MAX_MS = 1500;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t BR_AFTER_WINDUP_PAUSE_MS = 0;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_A = 2000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_B = 2200.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S2_SPEED_A = 3500.0f, BR_S2_SPEED_B = 3500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S2_MIN_PWM = 200, BR_S2_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S2_DEADBAND = 45;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int BR_S2_DECEL_ZONE_ADC = 280;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t BR_S2_MAX_MS = 2500;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  float BR_S2_EXTRA_PUSH_A_ADC = 450.0f;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  float BR_S2_EXTRA_PUSH_B_ADC = 0.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S2_EXTRA_PUSH_SPEED_A = 4500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S2_EXTRA_PUSH_SPEED_B = 4500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S2_EXTRA_PUSH_MIN_PWM = 220, BR_S2_EXTRA_PUSH_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S2_EXTRA_PUSH_DB_ADC = 30;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int BR_S2_EXTRA_PUSH_DECEL_ADC = 220;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t BR_S2_EXTRA_PUSH_MAX_MS = 1200;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t BR_AFTER_FLIP_PUSH_PAUSE_MS = 0;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_A = 3000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_B = 400.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S3_SPEED_A = 4500.0f, BR_S3_SPEED_B = 4500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S3_MIN_PWM = 200, BR_S3_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S3_DEADBAND = 45;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int BR_S3_DECEL_ZONE_ADC = 280;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t BR_S3_MAX_MS = 2500;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t STALL_WINDOW_MS = 220;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int STALL_MOVE_MIN = 12, STALL_CHECK_PWM = 200;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  RollStage rStage = R_DONE;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageTrajectoryDurationMs = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rollADC[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int rollPrevAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rollUnwrapReady = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  long rollMoveStart[4] = {}, rollMoveGoal[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int rollMoveDir[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool actionTargetLocked[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  long stallAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool stallFlag[4] = {};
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
        return "UNKNOWN";
    }
  }
  /** clampf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampf(float value, float low, float high) {
    return fminf(high, fmaxf(low, value));
  }
  /** longAbs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long longAbs(long value) {
    return value < 0 ? -value : value;
  }
  /** isGroupA：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool isGroupA(int i) {
    return i == LEG_LF || i == LEG_RF;
  }
  /** bodyShift：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long bodyShift(int i, int bodyDir, long span) {
    return (long)HEAD_SIGN[i] * bodyDir * span;
  }
  /** windupGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long windupGoal(int i) {
    return CENTER[i] + bodyShift(i, isGroupA(i) ? BODY_TAIL : BODY_HEAD,
                                 lroundf(isGroupA(i) ? BR_S1_A_SPAN_ADC : BR_S1_B_SPAN_ADC));
  }
  /** flipGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long flipGoal(int i) {
    return CENTER[i] + bodyShift(i, isGroupA(i) ? BODY_HEAD : BODY_TAIL,
                                 lroundf(isGroupA(i) ? BR_S2_SPAN_A : BR_S2_SPAN_B));
  }
  /** trajectoryDurationMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float trajectoryDurationMs(long span, float speed) {
    return speed > 0.0f ? 1000.0f * (float)longAbs(span) / speed : 0.0f;
  }
  /** freezeActionDirections：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void freezeActionDirections() {
    for (int i = 0; i < 4; i++)
      actionAdcResponseSign[i] = BR_FIXED_ADC_RESPONSE_SIGN[i];
  }
  /** driveActionAdcDirection：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveActionAdcDirection(int i, int desiredAdcSign, int pwm) {
    if (desiredAdcSign == 0 || pwm <= 0 || actionAdcResponseSign[i] == 0) {
      brakeLeg(i);
      return;
    }
    int dir = desiredAdcSign > 0 ? +1 : -1;
    int command = dir * actionAdcResponseSign[i] * constrain(pwm, 0, MAX_PWM);
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** initRollAdc：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void initRollAdc() {
    for (int i = 0; i < 4; i++) {
      rollADC[i] = adc[i];
      rollPrevAdc[i] = adc[i];
    }
    rollUnwrapReady = true;
  }
  /** updateRollAdc：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateRollAdc() {
    if (!rollUnwrapReady) {
      initRollAdc();
      return;
    }
    for (int i = 0; i < 4; i++) {
      rollADC[i] += circularSignedDelta(adc[i], rollPrevAdc[i]);
      rollPrevAdc[i] = adc[i];
    }
  }
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = rollADC[i];
      stallFlag[i] = false;
    }
  }
  /** stallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (abs(electricalPWM[i]) < STALL_CHECK_PWM || stallT0[i] == 0) {
        stallT0[i] = now;
        stallAdc[i] = rollADC[i];
        continue;
      }
      if (now - stallT0[i] < STALL_WINDOW_MS)
        continue;
      if (longAbs(rollADC[i] - stallAdc[i]) < STALL_MOVE_MIN && !stallFlag[i]) {
        stallFlag[i] = true;
        if (Console.availableForWrite() >= 80)
          Console.printf("WARN stall leg=%d stage=%s; trajectory continues\n", i,
                         actionStageName());
      }
      stallT0[i] = now;
      stallAdc[i] = rollADC[i];
    }
  }
  /** armMove：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void armMove(int i, long from, long goal, int bodyDir) {
    rollMoveStart[i] = from;
    rollMoveGoal[i] = goal;
    rollMoveDir[i] = HEAD_SIGN[i] * bodyDir;
    actionTargetLocked[i] = goal == from;
    target[i] = (float)from;
  }
  /** theoreticalRollTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long theoreticalRollTarget(int i) {
    float phase = stageTrajectoryDurationMs > 0.0f
                      ? clampf(stageMs / stageTrajectoryDurationMs, 0.0f, 1.0f)
                      : 1.0f;
    return rollMoveStart[i] + lroundf((float)(rollMoveGoal[i] - rollMoveStart[i]) * phase);
  }
  /** trajectoryCommandWithLookahead：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long trajectoryCommandWithLookahead(long theory, long goal, int dir) {
    long command = theory + (long)dir * BR_TRAJECTORY_LOOKAHEAD_ADC;
    if ((goal - command) * (long)dir < 0)
      command = goal;
    return command;
  }
  /** rollMovePWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int rollMovePWM(long remaining, int approach, int maximum, int decel, int db) {
    if (remaining >= decel || decel <= db)
      return maximum;
    float phase = clampf((float)(remaining - db) / (float)(decel - db), 0.0f, 1.0f);
    return approach + lroundf((float)(maximum - approach) * phase);
  }
  /** trackTheoryMove：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackTheoryMove(int i, int minPwm, int maxPwm, int decel, int db, float kp) {
    int dir = rollMoveDir[i];
    long command = trajectoryCommandWithLookahead(theoreticalRollTarget(i), rollMoveGoal[i], dir);
    target[i] = (float)command;
    long finalRemaining = (rollMoveGoal[i] - rollADC[i]) * (long)dir;
    if (finalRemaining <= db)
      actionTargetLocked[i] = true;
    if (actionTargetLocked[i]) {
      brakeLeg(i);
      return;
    }
    long lag = (command - rollADC[i]) * (long)dir;
    long driveLag = std::max(lag, (long)db + 1L);
    int pwm = kp > 0.0f ? constrain((int)lroundf(kp * (float)driveLag), minPwm, maxPwm)
                        : rollMovePWM(driveLag, minPwm, maxPwm, decel, db);
    driveActionAdcDirection(i, dir, pwm);
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    if (stageTestHold)
      return "TEST_HOLD";
    switch (rStage) {
      case R_WINDUP:
        return "WINDUP";
      case R_WINDUP_PAUSE:
        return "WINDUP_PAUSE";
      case R_FLIP:
        return "FLIP";
      case R_FLIP_PUSH:
        return "FLIP_ADC_PUSH";
      case R_FLIP_PAUSE:
        return "FLIP_PAUSE";
      case R_PIVOT:
        return "PIVOT";
      default:
        return "DONE";
    }
  }
  /** outputCurrentStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void outputCurrentStage() {
    if (stageTestHold) {
      brakeAllHardware();
      return;
    }
    if (rStage == R_WINDUP_PAUSE || rStage == R_FLIP_PAUSE || rStage == R_DONE) {
      brakeAllHardware();
      return;
    }
    for (int i = 0; i < 4; i++) {
      switch (rStage) {
        case R_WINDUP:
          trackTheoryMove(i, BR_S1_MIN_PWM, BR_S1_MAX_PWM, 0,
                          isGroupA(i) ? BR_S1_DEADBAND_A : BR_S1_DEADBAND_B, BR_S1_KP);
          break;
        case R_FLIP:
          trackTheoryMove(i, BR_S2_MIN_PWM, BR_S2_MAX_PWM, BR_S2_DECEL_ZONE_ADC, BR_S2_DEADBAND,
                          0.0f);
          break;
        case R_FLIP_PUSH:
          trackTheoryMove(i, BR_S2_EXTRA_PUSH_MIN_PWM, BR_S2_EXTRA_PUSH_MAX_PWM,
                          BR_S2_EXTRA_PUSH_DECEL_ADC, BR_S2_EXTRA_PUSH_DB_ADC, 0.0f);
          break;
        case R_PIVOT:
          trackTheoryMove(i, BR_S3_MIN_PWM, BR_S3_MAX_PWM, BR_S3_DECEL_ZONE_ADC, BR_S3_DEADBAND,
                          0.0f);
          break;
        default:
          brakeLeg(i);
          break;
      }
    }
  }
  /** holdForDisabledStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdForDisabledStage(const char* name, uint32_t now) {
    stageTestHold = true;
    stageTestHoldName = name;

    rStage = R_DONE;
    brakeAllHardware();
    setState(ST_ACTION_DONE, now);
    if (Console.availableForWrite() >= 120)
      Console.printf(
          "TEST HOLD: %s disabled; brake255, no later stage/reset; enable and restart action "
          "button\n",
          name);
  }
  /** rollStageEnabled：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollStageEnabled(RollStage next) {
    switch (next) {
      case R_WINDUP:
        return STAGE1_ON;
      case R_FLIP:
        return STAGE2_ON;
      case R_FLIP_PUSH:
        return STAGE2_EXTRA_PUSH_ON;
      case R_PIVOT:
        return STAGE3_ON;
      default:
        return true;
    }
  }
  /** rollStageSwitchName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* rollStageSwitchName(RollStage next) {
    switch (next) {
      case R_WINDUP:
        return "STAGE1_ON / WINDUP";
      case R_FLIP:
        return "STAGE2_ON / FLIP";
      case R_FLIP_PUSH:
        return "STAGE2_EXTRA_PUSH_ON / FLIP_ADC_PUSH";
      case R_PIVOT:
        return "STAGE3_ON / PIVOT";
      default:
        return "STAGE";
    }
  }
  /** enterRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterRollStage(RollStage next, uint32_t now) {
    if (!rollStageEnabled(next)) {
      holdForDisabledStage(rollStageSwitchName(next), now);
      return;
    }
    long oldGoal[4];
    for (int i = 0; i < 4; i++)
      oldGoal[i] = rollMoveGoal[i];
    rStage = next;
    stageWallStart = now;
    stageMs = 0.0f;
    stageTrajectoryDurationMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++) {
      long from = oldGoal[i], goal = from;
      int bodyDir = BODY_TAIL;
      float speed = 4500.0f;
      switch (next) {
        case R_WINDUP:
          from = CENTER[i];
          goal = windupGoal(i);
          bodyDir = isGroupA(i) ? BODY_TAIL : BODY_HEAD;
          speed = isGroupA(i) ? BR_S1_SPEED_A : BR_S1_SPEED_B;
          break;
        case R_FLIP:
          goal = flipGoal(i);
          bodyDir = isGroupA(i) ? BODY_HEAD : BODY_TAIL;
          speed = isGroupA(i) ? BR_S2_SPEED_A : BR_S2_SPEED_B;
          break;
        case R_FLIP_PUSH:
          bodyDir = isGroupA(i) ? BODY_HEAD : BODY_TAIL;
          goal = from +
                 bodyShift(i, bodyDir,
                           lroundf(isGroupA(i) ? BR_S2_EXTRA_PUSH_A_ADC : BR_S2_EXTRA_PUSH_B_ADC));
          speed = isGroupA(i) ? BR_S2_EXTRA_PUSH_SPEED_A : BR_S2_EXTRA_PUSH_SPEED_B;
          break;
        case R_PIVOT:
          goal = from + bodyShift(i, BODY_TAIL, lroundf(isGroupA(i) ? BR_S3_SPAN_A : BR_S3_SPAN_B));
          speed = isGroupA(i) ? BR_S3_SPEED_A : BR_S3_SPEED_B;
          break;
        default:
          continue;
      }
      armMove(i, from, goal, bodyDir);
      stageTrajectoryDurationMs =
          std::max(stageTrajectoryDurationMs, trajectoryDurationMs(goal - from, speed));
    }
    outputCurrentStage();
    if (Console.availableForWrite() >= 100)
      Console.printf("BACKROLL stage=%s theory=%.0fms scale=%.2f\n", actionStageName(),
                     stageTrajectoryDurationMs, speedScale);
  }
  /** stageFinished：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stageFinished(uint32_t now, uint32_t maxMs) {
    if (stageMs >= stageTrajectoryDurationMs)
      return true;
    if (now - stageWallStart < maxMs)
      return false;
    if (Console.availableForWrite() >= 100)
      Console.printf("WARN %s wall timeout: continue next stage\n", actionStageName());
    return true;
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    stageTestHold = false;
    stageTestHoldName = "";
    hw.motor.wake();
    freezeActionDirections();
    initRollAdc();
    for (int i = 0; i < 4; i++)
      rollMoveGoal[i] = CENTER[i];
    setState(ST_ACTING, now);
    enterRollStage(R_WINDUP, now);
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    if (trailingReset && !STAGE4_ON) {
      holdForDisabledStage("STAGE4_ON / FINAL_RESET", millis());
      return;
    }
    rStage = R_DONE;
    rollUnwrapReady = false;
    stallReset();
    if (trailingReset) {
      markFinished();
      return;
    }
    brakeAllHardware();
    setState(ST_ACTION_DONE, millis());
    markFinished();
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    if (stageTestHold) {
      brakeAllHardware();
      return;
    }
    stageMs += (float)std::min(dt, GAIT_DT_MAX_MS) * speedScale;
    updateRollAdc();
    outputCurrentStage();
    stallCheck(now);
    switch (rStage) {
      case R_WINDUP:
        if (stageFinished(now, BR_S1_MAX_MS))
          enterRollStage(BR_AFTER_WINDUP_PAUSE_MS > 0 ? R_WINDUP_PAUSE : R_FLIP, now);
        break;
      case R_WINDUP_PAUSE:
        if (now - stageWallStart >= BR_AFTER_WINDUP_PAUSE_MS)
          enterRollStage(R_FLIP, now);
        break;
      case R_FLIP:
        if (stageFinished(now, BR_S2_MAX_MS)) {
          if (BR_S2_EXTRA_PUSH_A_ADC > 0.0f || BR_S2_EXTRA_PUSH_B_ADC > 0.0f)
            enterRollStage(R_FLIP_PUSH, now);
          else
            enterRollStage(BR_AFTER_FLIP_PUSH_PAUSE_MS > 0 ? R_FLIP_PAUSE : R_PIVOT, now);
        }
        break;
      case R_FLIP_PUSH: {
        bool allLocked = true;
        for (int i = 0; i < 4; i++)
          allLocked = allLocked && actionTargetLocked[i];
        bool timeout = now - stageWallStart >= BR_S2_EXTRA_PUSH_MAX_MS;
        if (timeout && !allLocked && Console.availableForWrite() >= 100)
          Console.println(
              "WARN FLIP_ADC_PUSH timeout: continue PIVOT without claiming ADC reached");
        if (allLocked || timeout)
          enterRollStage(BR_AFTER_FLIP_PUSH_PAUSE_MS > 0 ? R_FLIP_PAUSE : R_PIVOT, now);
      } break;
      case R_FLIP_PAUSE:
        if (now - stageWallStart >= BR_AFTER_FLIP_PUSH_PAUSE_MS)
          enterRollStage(R_PIVOT, now);
        break;
      case R_PIVOT:
        if (stageFinished(now, BR_S3_MAX_MS))
          finishAction(true);
        break;
      case R_DONE:
        break;
    }
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    const float spans[] = {BR_S1_A_SPAN_ADC,       BR_S1_B_SPAN_ADC,      BR_S2_SPAN_A,
                           BR_S2_SPAN_B,           BR_S3_SPAN_A,          BR_S3_SPAN_B,
                           BR_S2_EXTRA_PUSH_A_ADC, BR_S2_EXTRA_PUSH_B_ADC};
    for (float span : spans)
      if (!isfinite(span) || span < 0.0f || span > MAX_SPAN_ADC)
        return false;
    const float speeds[] = {BR_S1_SPEED_A,
                            BR_S1_SPEED_B,
                            BR_S2_SPEED_A,
                            BR_S2_SPEED_B,
                            BR_S3_SPEED_A,
                            BR_S3_SPEED_B,
                            BR_S2_EXTRA_PUSH_SPEED_A,
                            BR_S2_EXTRA_PUSH_SPEED_B};
    for (float speed : speeds)
      if (!isfinite(speed) || speed <= 0.0f || speed > MAX_SPEED_ADC_S)
        return false;
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (BR_FIXED_ADC_RESPONSE_SIGN[i] != 1 && BR_FIXED_ADC_RESPONSE_SIGN[i] != -1)
        return false;
    }
    if (BR_S1_KP <= 0.0f || BR_S1_MIN_PWM <= 0 || BR_S1_MAX_PWM < BR_S1_MIN_PWM ||
        BR_S1_MAX_PWM > MAX_PWM)
      return false;
    if (BR_S2_MIN_PWM <= 0 || BR_S2_MAX_PWM < BR_S2_MIN_PWM || BR_S2_MAX_PWM > MAX_PWM)
      return false;
    if (BR_S3_MIN_PWM <= 0 || BR_S3_MAX_PWM < BR_S3_MIN_PWM || BR_S3_MAX_PWM > MAX_PWM)
      return false;
    if (BR_S2_EXTRA_PUSH_MIN_PWM <= 0 || BR_S2_EXTRA_PUSH_MAX_PWM < BR_S2_EXTRA_PUSH_MIN_PWM ||
        BR_S2_EXTRA_PUSH_MAX_PWM > MAX_PWM)
      return false;
    if (BR_S1_DEADBAND_A < 0 || BR_S1_DEADBAND_B < 0 || BR_S2_DEADBAND < 0 || BR_S3_DEADBAND < 0 ||
        BR_S2_EXTRA_PUSH_DB_ADC < 0)
      return false;
    if (BR_S2_DECEL_ZONE_ADC <= BR_S2_DEADBAND || BR_S3_DECEL_ZONE_ADC <= BR_S3_DEADBAND ||
        BR_S2_EXTRA_PUSH_DECEL_ADC <= BR_S2_EXTRA_PUSH_DB_ADC)
      return false;
    if (BR_TRAJECTORY_LOOKAHEAD_ADC <= std::max(BR_S1_DEADBAND_A, BR_S1_DEADBAND_B))
      return false;
    if (BR_S1_MAX_MS == 0 || BR_S2_MAX_MS == 0 || BR_S3_MAX_MS == 0 || BR_S2_EXTRA_PUSH_MAX_MS == 0)
      return false;
    if (BR_AFTER_WINDUP_PAUSE_MS > 5000 || BR_AFTER_FLIP_PUSH_PAUSE_MS > 5000)
      return false;
    return isfinite(speedScale) && speedScale >= 0.05f && speedScale <= 5.0f;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    if (state != ST_ACTING) {
      Console.printf(
          "STAGE switches: S1=%d S2=%d S2_EXTRA=%d S3=%d S4_RESET=%d | testHold=%d blocked=%s\n",
          STAGE1_ON, STAGE2_ON, STAGE2_EXTRA_PUSH_ON, STAGE3_ON, STAGE4_ON, stageTestHold,
          stageTestHoldName);
    }
    if (state == ST_ACTING) {
      if (Console.availableForWrite() >= 100)
        Console.printf("BACKROLL stage=%s scale=%.2f theory=%.0f/%.0fms\n", actionStageName(),
                       speedScale, stageMs, stageTrajectoryDurationMs);
      return;
    }
    Console.printf("BACKROLL response=%d,%d,%d,%d | scale=%.2f | lookahead=%d ADC\n",
                   BR_FIXED_ADC_RESPONSE_SIGN[0], BR_FIXED_ADC_RESPONSE_SIGN[1],
                   BR_FIXED_ADC_RESPONSE_SIGN[2], BR_FIXED_ADC_RESPONSE_SIGN[3], speedScale,
                   BR_TRAJECTORY_LOOKAHEAD_ADC);
    Console.printf(
        "S1 front-tail=%.0f rear-head=%.0f ADC | pwm=%d..%d | speedA=%.0f speedB=%.0f | "
        "pause=%lums\n",
        BR_S1_A_SPAN_ADC, BR_S1_B_SPAN_ADC, BR_S1_MIN_PWM, BR_S1_MAX_PWM, BR_S1_SPEED_A,
        BR_S1_SPEED_B, (unsigned long)BR_AFTER_WINDUP_PAUSE_MS);
    Console.printf(
        "S2 center offsets front-head=%.0f rear-tail=%.0f ADC | pwm=%d..%d | speedA=%.0f "
        "speedB=%.0f\n",
        BR_S2_SPAN_A, BR_S2_SPAN_B, BR_S2_MIN_PWM, BR_S2_MAX_PWM, BR_S2_SPEED_A, BR_S2_SPEED_B);
    Console.printf(
        "S2 extra ADC push front=%.0f rear=%.0f (front head/rear tail) | pwm=%d..%d | "
        "pause=%lums\n",
        BR_S2_EXTRA_PUSH_A_ADC, BR_S2_EXTRA_PUSH_B_ADC, BR_S2_EXTRA_PUSH_MIN_PWM,
        BR_S2_EXTRA_PUSH_MAX_PWM, (unsigned long)BR_AFTER_FLIP_PUSH_PAUSE_MS);
    Console.printf(
        "S3 tail strokes front=%.0f rear=%.0f ADC | pwm=%d..%d | speedA=%.0f speedB=%.0f\n",
        BR_S3_SPAN_A, BR_S3_SPAN_B, BR_S3_MIN_PWM, BR_S3_MAX_PWM, BR_S3_SPEED_A, BR_S3_SPEED_B);
    Console.println(
        "No position pullback/probing/stall-arrived; same-pair theory phase; final reset=nearest "
        "all four");
  }
};
