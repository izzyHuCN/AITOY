/** RollRightAction：右翻滚动作；参数值和阶段公式从 复位最终+右翻滚最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class RollRightAction final : public ActionSupport {
 public:
  explicit RollRightAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "右翻滚";
  }
  ActionType type() const override {
    return ActionType::RollRight;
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
    return testHold;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    rollStableTiming = false;
    roll2HoldStarted = false;
    rollStageMs = 0;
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
  const float LOCK_KP = 2.5f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MIN_PWM = 100;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MAX_PWM = 210;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t ACTION_RUN_MS = 0;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_LF = 0;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_RF = 1;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_LB = 2;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_RB = 3;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_HEAD = +1;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_TAIL = -1;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LF = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RF = 75.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LB = 10.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RB = 1080.0f;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL1_DIR[4] = {BODY_HEAD, BODY_HEAD, BODY_TAIL, BODY_TAIL};
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float ROLL1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int ROLL1_MIN_PWM = 200, ROLL1_MAX_PWM = 230;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL1_DEADBAND = 25;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL1_DONE_DEADBAND = 80;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL1_LF_DELAY_MS = 100;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t ROLL1_STABLE_MS = 100;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t ROLL1_MAX_MS = 1000;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL2_REAR_SPAN_RF = 1000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL2_REAR_SPAN_LB = 800.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float ROLL2_KP = 1.2f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int ROLL2_MIN_PWM = 200, ROLL2_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL2_DEADBAND = 35;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL2_DONE_DEADBAND = 45;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t ROLL2_STABLE_MS = 100;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t ROLL2_HOLD_MS = 400;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t ROLL2_MAX_MS = 600;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_PUSH_DELTA_LF = +1105;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_PUSH_DELTA_RB = +520;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_RETURN_DELTA_LF = -1350;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_RETURN_DELTA_RB = -1350;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_PUSH_DIR_LF = BODY_HEAD;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_PUSH_DIR_RB = BODY_TAIL;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_RETURN_DIR_LF = BODY_TAIL;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_RETURN_DIR_RB = BODY_HEAD;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float ROLL3_KP = 1.35f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int ROLL3_MIN_PWM = 255, ROLL3_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL3_DEADBAND = 60;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int ROLL3_DONE_DEADBAND = 120;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t ROLL3_STABLE_MS = 100;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL3_RB_DELAY_MS = 80;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL3_RF_DELAY_MS = 70;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL3_LB_DELAY_MS = 70;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t ROLL3_HOLD_MS = 300;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_PUSH_MAX_MS = 2000;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_HOLD_MAX_MS = 1500;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_RETURN_MAX_MS = 1000;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 4000.0f;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t ROLL_TOTAL_MAX_MS = 10000;
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  const bool CONTINUE_ON_STAGE_TIMEOUT = true;
  // 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。
  const bool ROLL_STALL_ABORT = false;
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
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE3_ON = true;
  // 阶段枚举；动作不调用公共复位。
  enum RollStage { R_TIP, R_INERTIA, R_PUSH, R_DONE };
  // 阶段枚举；动作不调用公共复位。
  enum RollPushState { P3_PUSH_OUT, P3_HOLD_AND_RF, P3_RETURN_AND_LB, P3_FINISHED };
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  RollStage rStage = R_DONE;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  RollPushState pushState = P3_FINISHED;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool testHold = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float rollStageMs = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool rollStableTiming = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float rollStableStartMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t roll2HoldStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  bool roll2HoldStarted = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t pushStateStart = 0;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool rollTotalWarned = false;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rollADC[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int rollPrevAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rollUnwrapReady = false;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long moveGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long holdGoal[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool legArrived[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rollMoveLocked[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  long pushStart[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long pushGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long returnGoal[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t rollStallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  long rollStallAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rollStallFlag[4] = {};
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
  /** longAbs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long longAbs(long value) {
    return value < 0 ? -value : value;
  }
  /** bodyShift：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long bodyShift(int i, int bodyDir, long span) {
    return (long)HEAD_SIGN[i] * (long)bodyDir * span;
  }
  /** tipGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long tipGoal(int i) {
    float span = (i == LEG_LF)   ? ROLL1_SPAN_LF
                 : (i == LEG_RF) ? ROLL1_SPAN_RF
                 : (i == LEG_LB) ? ROLL1_SPAN_LB
                                 : ROLL1_SPAN_RB;
    return (long)CENTER[i] + bodyShift(i, ROLL1_DIR[i], lroundf(span));
  }
  /** rearGoal2：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long rearGoal2(int i) {
    float span = (i == LEG_RF) ? ROLL2_REAR_SPAN_RF : ROLL2_REAR_SPAN_LB;
    return (long)CENTER[i] + bodyShift(i, BODY_TAIL, lroundf(span));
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
  /** trackLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegRoll(int i, long goal, float kp, int minPwm, int maxPwm, int deadband) {
    target[i] = (float)goal;
    if (rollMoveLocked[i]) {
      brakeLeg(i);
      return;
    }
    long error = goal - rollADC[i];
    if (longAbs(error) <= (long)deadband) {
      rollMoveLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int scaledMin = constrain((int)lroundf((float)minPwm * speedScale), 120, MAX_PWM);
    int scaledMax = constrain((int)lroundf((float)maxPwm * speedScale), scaledMin, MAX_PWM);
    int pwm = constrain((int)(kp * (float)longAbs(error) * speedScale), scaledMin, scaledMax);
    adcCommand[i] = error > 0 ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** lockLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void lockLegRoll(int i, long goal) {
    target[i] = (float)goal;
    brakeLeg(i);
  }
  /** rollStallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallReset() {
    for (int i = 0; i < 4; i++) {
      rollStallT0[i] = 0;
      rollStallAdc[i] = 0;
      rollStallFlag[i] = false;
    }
  }
  /** checkRollStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkRollStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (rollStallT0[i] == 0) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (now - rollStallT0[i] >= STALL_WINDOW_MS) {
      if (longAbs(rollADC[i] - rollStallAdc[i]) < (long)STALL_MOVE_MIN)
        return true;
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
    }
    return false;
  }
  /** rollStallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkRollStall(i, now) && !rollStallFlag[i]) {
        rollStallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d rollADC=%ld)\n", i, electricalPWM[i], rollADC[i]);
      }
    }
  }
  /** rollLegSettled：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollLegSettled(int i, long goal, int doneDeadband) {
    return rollMoveLocked[i] || longAbs(goal - rollADC[i]) <= (long)doneDeadband;
  }
  /** rollStableForMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollStableForMs(float nowMs, bool condition, uint32_t requiredMs) {
    if (!condition) {
      rollStableTiming = false;
      return false;
    }
    if (!rollStableTiming) {
      rollStableTiming = true;
      rollStableStartMs = nowMs;
    }
    return nowMs - rollStableStartMs >= (float)requiredMs;
  }
  /** beginPushState：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginPushState(RollPushState s, uint32_t now) {
    pushState = s;
    pushStateStart = now;
    rollStableTiming = false;
    rollStallReset();
    for (int i = 0; i < 4; i++)
      rollMoveLocked[i] = false;
    if (s == P3_RETURN_AND_LB) {
      rollMoveLocked[LEG_RF] = true;
      rollMoveLocked[LEG_RB] = true;
    } else if (s == P3_FINISHED) {
      for (int i = 0; i < 4; i++)
        rollMoveLocked[i] = true;
    }
    if (s == P3_PUSH_OUT) {
      Console.println("ACTION stage: PUSH-A (push out LF head-side, RB delayed tail-side)");
    } else if (s == P3_HOLD_AND_RF) {
      Console.println("ACTION stage: PUSH-B (hold LF/RB, RF back to center)");
    } else if (s == P3_RETURN_AND_LB) {
      Console.println("ACTION stage: PUSH-C (reverse LF, brake-lock RB, LB back to center)");
    }
  }
  /** enterRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterRollStage(RollStage s, uint32_t now) {
    rStage = s;
    stageWallStart = now;
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      legArrived[i] = false;
      rollMoveLocked[i] = false;
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
    }
    switch (s) {
      case R_TIP:
        Console.println("ACTION stage: TIP (continuous ADC targets, may cross 0/4095)");
        for (int i = 0; i < 4; i++) {
          moveGoal[i] = tipGoal(i);
          holdGoal[i] = moveGoal[i];
        }
        break;
      case R_INERTIA:
        Console.println("ACTION stage: INERTIA (LF/RB lock, RF/LB swing tail-side)");
        moveGoal[LEG_LF] = holdGoal[LEG_LF] = tipGoal(LEG_LF);
        moveGoal[LEG_RB] = holdGoal[LEG_RB] = tipGoal(LEG_RB);
        moveGoal[LEG_RF] = holdGoal[LEG_RF] = rearGoal2(LEG_RF);
        moveGoal[LEG_LB] = holdGoal[LEG_LB] = rearGoal2(LEG_LB);
        break;
      case R_PUSH:
        for (int i = 0; i < 4; i++)
          pushStart[i] = rollADC[i];
        pushGoal[LEG_LF] =
            pushStart[LEG_LF] + bodyShift(LEG_LF, ROLL3_PUSH_DIR_LF, longAbs(ROLL3_PUSH_DELTA_LF));
        pushGoal[LEG_RB] =
            pushStart[LEG_RB] + bodyShift(LEG_RB, ROLL3_PUSH_DIR_RB, longAbs(ROLL3_PUSH_DELTA_RB));
        returnGoal[LEG_LF] = pushGoal[LEG_LF] +
                             bodyShift(LEG_LF, ROLL3_RETURN_DIR_LF, longAbs(ROLL3_RETURN_DELTA_LF));
        returnGoal[LEG_RB] = pushGoal[LEG_RB];
        holdGoal[LEG_LF] = tipGoal(LEG_LF);
        holdGoal[LEG_RB] = tipGoal(LEG_RB);
        holdGoal[LEG_RF] = rearGoal2(LEG_RF);
        holdGoal[LEG_LB] = rearGoal2(LEG_LB);
        Console.printf("P3 start: LF=%ld RB=%ld push LF=%ld RB=%ld return LF=%ld RB=%ld\n",
                       pushStart[LEG_LF], pushStart[LEG_RB], pushGoal[LEG_LF], pushGoal[LEG_RB],
                       returnGoal[LEG_LF], returnGoal[LEG_RB]);
        beginPushState(P3_PUSH_OUT, now);
        break;
      default:
        break;
    }
  }
  /** advanceRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void advanceRollStage(RollStage next, RollStage done, uint32_t now) {
    bool nextEnabled = (next == R_INERTIA) ? STAGE2_ON : (next == R_PUSH) ? STAGE3_ON : true;
    if (!nextEnabled) {
      testHold = true;
      rStage = R_DONE;
      pushState = P3_FINISHED;
      rollStallReset();
      Console.printf(
          "TEST STOP: stage%d done, switch for stage%d is off; hold pose (use b/s to intervene)\n",
          (int)done + 1, (int)next + 1);
      printPosition("TEST STOP");
      return;
    }
    enterRollStage(next, now);
  }
  /** runTip：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runTip(uint32_t now) {
    uint32_t tipElapsed = now - stageWallStart;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS) {
        brakeLeg(i);
        continue;
      }
      trackLegRoll(i, moveGoal[i], ROLL1_KP, ROLL1_MIN_PWM, ROLL1_MAX_PWM, ROLL1_DEADBAND);
    }
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS)
        continue;
      if (!legArrived[i] && longAbs(moveGoal[i] - rollADC[i]) <= (long)ROLL1_DEADBAND) {
        legArrived[i] = true;
        Console.printf("TIP arrived ch%d goal=%ld t=%lums\n", i, moveGoal[i],
                       (unsigned long)(now - stageWallStart));
      }
    }
    bool settled = true;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS) {
        settled = false;
        continue;
      }
      if (!rollLegSettled(i, moveGoal[i], ROLL1_DONE_DEADBAND))
        settled = false;
    }
    if (rollStableForMs(rollStageMs, settled, ROLL1_STABLE_MS)) {
      Console.println("TIP done: four legs settled, go stage2 immediately");
      advanceRollStage(R_INERTIA, R_TIP, now);
      return;
    }
    if (now - stageWallStart >= ROLL1_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: TIP timeout, force stage2 (continue-on-timeout)");
        advanceRollStage(R_INERTIA, R_TIP, now);
      } else {
        enterFault("TIP ADC target timeout");
      }
    }
  }
  /** runInertia：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runInertia(uint32_t now) {
    lockLegRoll(LEG_LF, holdGoal[LEG_LF]);
    lockLegRoll(LEG_RB, holdGoal[LEG_RB]);
    trackLegRoll(LEG_RF, moveGoal[LEG_RF], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    trackLegRoll(LEG_LB, moveGoal[LEG_LB], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    bool rfOk = rollLegSettled(LEG_RF, moveGoal[LEG_RF], ROLL2_DONE_DEADBAND);
    bool lbOk = rollLegSettled(LEG_LB, moveGoal[LEG_LB], ROLL2_DONE_DEADBAND);
    if (!roll2HoldStarted && rollStableForMs(rollStageMs, rfOk && lbOk, ROLL2_STABLE_MS)) {
      roll2HoldStarted = true;
      roll2HoldStart = now;
      Console.printf("INERTIA settled: hold %lums for the body to keep rolling\n",
                     (unsigned long)ROLL2_HOLD_MS);
    }
    if (roll2HoldStarted && now - roll2HoldStart >= ROLL2_HOLD_MS && rfOk && lbOk) {
      Console.println("INERTIA done: go stage3");
      advanceRollStage(R_PUSH, R_INERTIA, now);
      return;
    }
    if (now - stageWallStart >= ROLL2_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: INERTIA timeout, force stage3 (continue-on-timeout)");
        advanceRollStage(R_PUSH, R_INERTIA, now);
      } else {
        enterFault("INERTIA ADC target timeout");
      }
    }
  }
  /** runPush：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPush(uint32_t now) {
    uint32_t t = now - pushStateStart;
    if (pushState == P3_PUSH_OUT) {
      trackLegRoll(LEG_LF, pushGoal[LEG_LF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      if (t < ROLL3_RB_DELAY_MS) {
        lockLegRoll(LEG_RB, pushStart[LEG_RB]);
      } else {
        trackLegRoll(LEG_RB, pushGoal[LEG_RB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      lockLegRoll(LEG_RF, holdGoal[LEG_RF]);
      lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      bool lfOk = rollLegSettled(LEG_LF, pushGoal[LEG_LF], ROLL3_DONE_DEADBAND);
      bool rbOk = rollLegSettled(LEG_RB, pushGoal[LEG_RB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, lfOk && rbOk, ROLL3_STABLE_MS)) {
        Console.printf("P3A reached: LF=%ld RB=%ld\n", rollADC[LEG_LF], rollADC[LEG_RB]);
        beginPushState(P3_HOLD_AND_RF, now);
        return;
      }
      if (t >= ROLL3_PUSH_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3A timeout, continue P3B (continue-on-timeout)");
          beginPushState(P3_HOLD_AND_RF, now);
        } else {
          enterFault("P3A push ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_HOLD_AND_RF) {
      lockLegRoll(LEG_LF, pushGoal[LEG_LF]);
      lockLegRoll(LEG_RB, pushGoal[LEG_RB]);
      lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      if (t < ROLL3_RF_DELAY_MS) {
        lockLegRoll(LEG_RF, holdGoal[LEG_RF]);
      } else {
        trackLegRoll(LEG_RF, (long)CENTER[LEG_RF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool lfOk = longAbs(pushGoal[LEG_LF] - rollADC[LEG_LF]) <= (long)ROLL3_DONE_DEADBAND;
      bool rbOk = longAbs(pushGoal[LEG_RB] - rollADC[LEG_RB]) <= (long)ROLL3_DONE_DEADBAND;
      bool rfOk = longAbs((long)CENTER[LEG_RF] - rollADC[LEG_RF]) <= (long)ROLL3_DONE_DEADBAND;
      bool holdElapsed = t >= ROLL3_HOLD_MS;
      if (rollStableForMs(rollStageMs, holdElapsed && lfOk && rbOk && rfOk, ROLL3_STABLE_MS)) {
        Console.printf("P3B reached: LF=%ld RB=%ld RF=%d\n", rollADC[LEG_LF], rollADC[LEG_RB],
                       adc[LEG_RF]);
        beginPushState(P3_RETURN_AND_LB, now);
        return;
      }
      if (t >= ROLL3_HOLD_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3B timeout, continue P3C (continue-on-timeout)");
          beginPushState(P3_RETURN_AND_LB, now);
        } else {
          enterFault("P3B hold/RF ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_RETURN_AND_LB) {
      trackLegRoll(LEG_LF, returnGoal[LEG_LF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      lockLegRoll(LEG_RB, pushGoal[LEG_RB]);
      lockLegRoll(LEG_RF, (long)CENTER[LEG_RF]);
      if (t < ROLL3_LB_DELAY_MS) {
        lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      } else {
        trackLegRoll(LEG_LB, (long)CENTER[LEG_LB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool lfOk = rollLegSettled(LEG_LF, returnGoal[LEG_LF], ROLL3_DONE_DEADBAND);
      bool lbOk = rollLegSettled(LEG_LB, (long)CENTER[LEG_LB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, lfOk && lbOk, ROLL3_STABLE_MS)) {
        pushState = P3_FINISHED;
        for (int i = 0; i < 4; i++)
          brakeLeg(i);
        Console.printf("P3C reached: LF=%ld RB=%ld LB=%d; trailing reset\n", rollADC[LEG_LF],
                       rollADC[LEG_RB], adc[LEG_LB]);
        finishAction(true);
        return;
      }
      if (t >= ROLL3_RETURN_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3C timeout, trailing reset anyway");
          pushState = P3_FINISHED;
          for (int i = 0; i < 4; i++)
            brakeLeg(i);
          finishAction(true);
        } else {
          enterFault("P3C return/LB ADC timeout");
        }
      }
      return;
    }
    brakeAllHardware();
  }
  /** rollStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* rollStageName() {
    if (testHold)
      return "TEST-HOLD";
    if (rStage == R_TIP)
      return "TIP";
    if (rStage == R_INERTIA)
      return "INERTIA";
    if (rStage == R_PUSH) {
      switch (pushState) {
        case P3_PUSH_OUT:
          return "PUSH-A";
        case P3_HOLD_AND_RF:
          return "PUSH-B";
        case P3_RETURN_AND_LB:
          return "PUSH-C";
        default:
          return "PUSH";
      }
    }
    return "DONE";
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return rollStageName();
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (ROLL1_DIR[i] != BODY_HEAD && ROLL1_DIR[i] != BODY_TAIL)
        return false;
      if (CENTER[i] < 0 || CENTER[i] >= ADC_PERIOD)
        return false;
    }
    if (!isfinite(ROLL1_SPAN_LF) || ROLL1_SPAN_LF < 0.0f || ROLL1_SPAN_LF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_RF) || ROLL1_SPAN_RF < 0.0f || ROLL1_SPAN_RF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_LB) || ROLL1_SPAN_LB < 0.0f || ROLL1_SPAN_LB > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_RB) || ROLL1_SPAN_RB < 0.0f || ROLL1_SPAN_RB > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL2_REAR_SPAN_RF) || ROLL2_REAR_SPAN_RF < 0.0f ||
        ROLL2_REAR_SPAN_RF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL2_REAR_SPAN_LB) || ROLL2_REAR_SPAN_LB < 0.0f ||
        ROLL2_REAR_SPAN_LB > MAX_SPAN_ADC)
      return false;
    if (MAX_SPAN_ADC <= 0.0f || MAX_SPAN_ADC >= (float)ADC_PERIOD)
      return false;
    if (longAbs(ROLL3_PUSH_DELTA_LF) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_PUSH_DELTA_RB) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_RETURN_DELTA_LF) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_RETURN_DELTA_RB) > (long)MAX_SPAN_ADC)
      return false;
    if (ROLL3_PUSH_DELTA_LF <= 0 || ROLL3_PUSH_DELTA_RB <= 0)
      return false;
    if (ROLL3_RETURN_DELTA_LF >= 0 || ROLL3_RETURN_DELTA_RB >= 0)
      return false;
    if (ROLL1_KP <= 0.0f || ROLL1_MIN_PWM <= 0 || ROLL1_MIN_PWM > ROLL1_MAX_PWM ||
        ROLL1_MAX_PWM > MAX_PWM)
      return false;
    if (ROLL2_KP <= 0.0f || ROLL2_MIN_PWM <= 0 || ROLL2_MIN_PWM > ROLL2_MAX_PWM ||
        ROLL2_MAX_PWM > MAX_PWM)
      return false;
    if (ROLL3_KP <= 0.0f || ROLL3_MIN_PWM <= 0 || ROLL3_MIN_PWM > ROLL3_MAX_PWM ||
        ROLL3_MAX_PWM > MAX_PWM)
      return false;
    if (ROLL1_DEADBAND < 0 || ROLL1_DONE_DEADBAND < ROLL1_DEADBAND)
      return false;
    if (ROLL2_DEADBAND < 0 || ROLL2_DONE_DEADBAND < ROLL2_DEADBAND)
      return false;
    if (ROLL3_DEADBAND < 0 || ROLL3_DONE_DEADBAND < ROLL3_DEADBAND)
      return false;
    if (ROLL1_MAX_MS < 200 || ROLL1_MAX_MS > 5000)
      return false;
    if (ROLL1_LF_DELAY_MS >= ROLL1_MAX_MS)
      return false;
    if (ROLL2_HOLD_MS > 3000 || ROLL2_MAX_MS > 5000)
      return false;
    if (ROLL3_HOLD_MS > 3000)
      return false;
    if (ROLL1_STABLE_MS > ROLL1_MAX_MS)
      return false;
    if (ROLL2_STABLE_MS > ROLL2_MAX_MS)
      return false;
    if (ROLL3_STABLE_MS > ROLL3_PUSH_MAX_MS)
      return false;
    if (ROLL3_STABLE_MS > ROLL3_HOLD_MAX_MS)
      return false;
    if (ROLL3_STABLE_MS > ROLL3_RETURN_MAX_MS)
      return false;
    if (ROLL3_RB_DELAY_MS >= ROLL3_PUSH_MAX_MS)
      return false;
    if (ROLL3_RF_DELAY_MS >= ROLL3_HOLD_MAX_MS)
      return false;
    if (ROLL3_LB_DELAY_MS >= ROLL3_RETURN_MAX_MS)
      return false;
    if (ROLL_TOTAL_MAX_MS < 2000 || ROLL_TOTAL_MAX_MS > 30000)
      return false;
    if (STALL_WINDOW_MS < 50 || STALL_WINDOW_MS > 1000)
      return false;
    if (STALL_MOVE_MIN < 0 || STALL_CHECK_PWM < 0 || STALL_CHECK_PWM > MAX_PWM)
      return false;
    if (speedScale < 0.05f || speedScale > 5.0f || !isfinite(speedScale))
      return false;
    return true;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION tip: span LF=%.0f RF=%.0f LB=%.0f RB=%.0f ADC | dir LF=%d RF=%d LB=%d RB=%d (+1 "
        "head)\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, ROLL1_DIR[LEG_LF],
        ROLL1_DIR[LEG_RF], ROLL1_DIR[LEG_LB], ROLL1_DIR[LEG_RB]);
    Console.printf(
        "ACTION tip goals: LF=%ld RF=%ld LB=%ld RB=%ld | kp=%.2f pwm=%d..%d db=%d doneDB=%d "
        "lfDelay=%lums stable=%lums max=%lums\n",
        tipGoal(LEG_LF), tipGoal(LEG_RF), tipGoal(LEG_LB), tipGoal(LEG_RB), ROLL1_KP, ROLL1_MIN_PWM,
        ROLL1_MAX_PWM, ROLL1_DEADBAND, ROLL1_DONE_DEADBAND, (unsigned long)ROLL1_LF_DELAY_MS,
        (unsigned long)ROLL1_STABLE_MS, (unsigned long)ROLL1_MAX_MS);
    Console.printf(
        "ACTION inertia: rearSpan RF=%.0f LB=%.0f ADC | goals RF=%ld LB=%ld | kp=%.2f pwm=%d..%d "
        "db=%d doneDB=%d\n",
        ROLL2_REAR_SPAN_RF, ROLL2_REAR_SPAN_LB, rearGoal2(LEG_RF), rearGoal2(LEG_LB), ROLL2_KP,
        ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND, ROLL2_DONE_DEADBAND);
    Console.printf(
        "ACTION inertia time: stable=%lums hold=%lums max=%lums | hold goals LF=%ld RB=%ld\n",
        (unsigned long)ROLL2_STABLE_MS, (unsigned long)ROLL2_HOLD_MS, (unsigned long)ROLL2_MAX_MS,
        holdGoal[LEG_LF], holdGoal[LEG_RB]);
    Console.printf(
        "ACTION push: delta LF=%ld RB=%ld | return LF=%ld (RB return=%ld reserved; P3C brake-locks "
        "RB)\n",
        ROLL3_PUSH_DELTA_LF, ROLL3_PUSH_DELTA_RB, ROLL3_RETURN_DELTA_LF, ROLL3_RETURN_DELTA_RB);
    Console.printf(
        "ACTION push ctrl: kp=%.2f pwm=%d..%d db=%d doneDB=%d stable=%lums | P3A/P3B brake-latch "
        "only | P3C LF/LB move, RB brake-lock\n",
        ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM, ROLL3_DEADBAND, ROLL3_DONE_DEADBAND,
        (unsigned long)ROLL3_STABLE_MS);
    Console.printf(
        "ACTION push time (wall clock): rbDelay=%lums rfDelay=%lums lbDelay=%lums hold=%lums "
        "pushMax=%lums holdMax=%lums returnMax=%lums\n",
        (unsigned long)ROLL3_RB_DELAY_MS, (unsigned long)ROLL3_RF_DELAY_MS,
        (unsigned long)ROLL3_LB_DELAY_MS, (unsigned long)ROLL3_HOLD_MS,
        (unsigned long)ROLL3_PUSH_MAX_MS, (unsigned long)ROLL3_HOLD_MAX_MS,
        (unsigned long)ROLL3_RETURN_MAX_MS);
    Console.printf(
        "ACTION guard: continueOnTimeout=%d stallAbort=%d stallWindow=%lums stallMove<%d "
        "stallPwm>=%d totalMax=%lums\n",
        CONTINUE_ON_STAGE_TIMEOUT ? 1 : 0, ROLL_STALL_ABORT ? 1 : 0, (unsigned long)STALL_WINDOW_MS,
        STALL_MOVE_MIN, STALL_CHECK_PWM, (unsigned long)ROLL_TOTAL_MAX_MS);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d stage3=%d (0 = stop before that stage, hold "
        "pose)\n",
        STAGE1_ON, STAGE2_ON, STAGE3_ON);
    Console.printf(
        "ACTION now: stage=%s scale=%.2f rollADC=%ld,%ld,%ld,%ld stageMs=%.0f wall=%lums\n",
        actionStageName(), speedScale, rollADC[LEG_LF], rollADC[LEG_RF], rollADC[LEG_LB],
        rollADC[LEG_RB], rollStageMs, (unsigned long)(millis() - stageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    initRollAdc();
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    pushState = P3_FINISHED;
    rollTotalWarned = false;
    testHold = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)rollADC[i];
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
      legArrived[i] = false;
      rollMoveLocked[i] = false;
    }
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      rStage = R_DONE;
      stageWallStart = now;
      for (int i = 0; i < 4; i++)
        holdGoal[i] = (long)CENTER[i];
      Console.println("TEST STOP: stage1 switch off, roll not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    Console.printf(
        "ACTION start: roll right tip spans LF=%.0f RF=%.0f LB=%.0f RB=%.0f scale=%.2f "
        "totalMax=%lums\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, speedScale,
        (unsigned long)ROLL_TOTAL_MAX_MS);
    enterRollStage(R_TIP, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    rollStageMs += (float)limitedDt * speedScale;
    updateRollAdc();
    rollStallCheck(now);
    if (testHold) {
      for (int i = 0; i < 4; i++)
        lockLegRoll(i, holdGoal[i]);
      return;
    }
    switch (rStage) {
      case R_TIP:
        runTip(now);
        break;
      case R_INERTIA:
        runInertia(now);
        break;
      case R_PUSH:
        runPush(now);
        break;
      case R_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (ROLL_STALL_ABORT) {
      for (int i = 0; i < 4; i++) {
        if (rollStallFlag[i]) {
          enterFault("leg stall detected");
          return;
        }
      }
    }
    if (!rollTotalWarned && now - actionStartWall >= ROLL_TOTAL_MAX_MS) {
      rollTotalWarned = true;
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: roll total timeout, keep current stage");
      } else {
        enterFault("roll total timeout");
      }
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    rStage = R_DONE;
    pushState = P3_FINISHED;
    testHold = false;
    rollUnwrapReady = false;
    rollStallReset();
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
