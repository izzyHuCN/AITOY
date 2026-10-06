/** GreetAction：打招呼动作；参数值和阶段公式从 复位最终+打招呼1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class GreetAction final : public ActionSupport {
 public:
  explicit GreetAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "打招呼";
  }
  ActionType type() const override {
    return ActionType::Greet;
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
    stageMs = 0;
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
  enum GStage {
    G_SIT,
    G_PAUSE,
    G_RISE,
    G_RISE_SETTLE,
    G_WAVE_PREP,
    G_WAVE,
    G_WAVE_RETURN,
    G_SWEEP_OUT,
    G_DONE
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
  const float KP_TRACK = 0.9f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int MIN_PWM = 100;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 10;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_DEADBAND = 20;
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
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int sitSpan = 500;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int SIT_SPAN_MAX = 700;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float SIT_SPEED = 3200.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float SIT_KP = 1.3f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SIT_MIN_PWM = 200;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SIT_MAX_PWM = 255;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t SIT_RAMP_MS = 120;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int SIT_DONE_DEADBAND = 30;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t SIT_MAX_MS = 1500;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t SIT_PAUSE_MS = 500;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int riseForward = 180;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int RISE_FORWARD_MAX = 700;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float RISE_SPEED = 900.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float RISE_KP = 1.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RISE_MIN_PWM = 230;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RISE_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int RISE_DONE_DEADBAND = 99;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t RISE_MAX_MS = 3000;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t RISE_PAUSE_MS = 500;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  uint32_t waveCycleMs = 800;
  // 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。
  const int WAVE_CYCLES = 5;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int waveExtra = 300;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int waveFrontExtra = 300;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int waveBackForward = 50;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t WAVE_MAX_MS = 40000;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t WAVE_TRANSITION_MS = 250;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t WAVE_TRANSITION_MAX_MS = 900;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int WAVE_TRANSITION_DEADBAND = 20;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t SWEEP_MAX_MS = 2000;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float SWEEP_KP = 1.35f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SWEEP_MIN_PWM = 220;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SWEEP_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int SWEEP_DONE_DEADBAND = 60;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int FRONT_RESET_FORWARD_SPAN = 350;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HOLD_LOCK_DEADBAND = 10;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HOLD_LOCK_KP = 1.8f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HOLD_LOCK_MIN_PWM = 60;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HOLD_LOCK_MAX_PWM = 200;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float REAR_HOLD_KP = 3.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int REAR_HOLD_MIN_PWM = 90;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int REAR_HOLD_MAX_PWM = 210;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int REAR_HOLD_DEADBAND = 5;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 60;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4035;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t STALL_WINDOW_MS = 220;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int STALL_MOVE_MIN = 12;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int STALL_CHECK_PWM = 200;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int SYNC_PWM_GAP = 60;
  // 数学圆周率，弧度；固定常量，不用于调参。
  const float PI_F = 3.14159265f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  GStage gStage = G_DONE;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageMs = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float sitDur = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float riseDur = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float waveDur = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float waveSpan = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  int sitStart[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  int riseStart[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int stallAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool stallFlag[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  GStage pauseNext = G_DONE;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  uint32_t pauseDuration = 0;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  float pauseHoldLB = 0.0f;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  float pauseHoldRB = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float waveTransitionStart = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long sweepADC[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int sweepPrevADC[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  long sweepStart[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long sweepGoal[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  long sweepTravel[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool sweepLocked[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool sweepUnwrapReady = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool riseStallWarned = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool riseSettleActive[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rearHoldActive[4] = {};
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t RISE_SETTLE_MS = 800;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int RISE_SETTLE_DB = 3;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int RISE_SETTLE_DB_OFF = 2;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float RISE_SETTLE_KP = 2.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RISE_SETTLE_MIN_PWM = 60;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RISE_SETTLE_MAX_PWM = 180;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int riseTrim[4] = {0, 0, 0, 0};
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
    sitDur = 1000.0f * (float)sitSpan / SIT_SPEED;
    riseDur = 1000.0f * (float)sitSpan / RISE_SPEED;
    waveSpan = (float)(sitSpan + waveExtra);
    waveDur = (float)(WAVE_CYCLES * waveCycleMs);
  }
  /** holdCenterLock：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdCenterLock(int i) {
    target[i] = (float)CENTER[i];
    int e = CENTER[i] - adc[i];
    if (abs(e) <= HOLD_LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int u = constrain((int)(HOLD_LOCK_KP * abs(e)), HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM);
    adcCommand[i] = e > 0 ? u : -u;
    driveADC(i, adcCommand[i]);
  }
  /** holdRearPosition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdRearPosition(int i, float goal) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)(target[i] - (float)adc[i]);
    int errAbs = abs(e);
    if (!rearHoldActive[i] && errAbs <= REAR_HOLD_DEADBAND) {
      brakeLeg(i);
      return;
    }
    if (rearHoldActive[i] && errAbs <= REAR_HOLD_DEADBAND / 2) {
      rearHoldActive[i] = false;
      brakeLeg(i);
      return;
    }
    rearHoldActive[i] = true;
    int u = constrain((int)(REAR_HOLD_KP * errAbs), REAR_HOLD_MIN_PWM, REAR_HOLD_MAX_PWM);
    adcCommand[i] = u = e > 0 ? u : -u;
    driveADC(i, u);
  }
  /** rearPWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rearPWM(int i, float goal, float kp, int minPwm, int maxPwm, int deadband, int& u) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)(target[i] - (float)adc[i]);
    if (abs(e) <= deadband) {
      brakeLeg(i);
      u = 0;
      return true;
    }
    u = constrain((int)(kp * abs(e)), minPwm, maxPwm);
    u = e > 0 ? u : -u;
    return false;
  }
  /** driveRearPair：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveRearPair(float goalLB, float goalRB, float kp, int minPwm, int maxPwm, int deadband) {
    int u2, u3;
    bool b2 = rearPWM(2, goalLB, kp, minPwm, maxPwm, deadband, u2);
    bool b3 = rearPWM(3, goalRB, kp, minPwm, maxPwm, deadband, u3);
    if (!b2 && !b3) {
      int a2 = abs(u2), a3 = abs(u3);
      if (a2 > a3 + SYNC_PWM_GAP) {
        u2 = u2 > 0 ? (a3 + SYNC_PWM_GAP) : -(a3 + SYNC_PWM_GAP);
      } else if (a3 > a2 + SYNC_PWM_GAP) {
        u3 = u3 > 0 ? (a2 + SYNC_PWM_GAP) : -(a2 + SYNC_PWM_GAP);
      }
    }
    if (!b2)
      driveADC(2, u2);
    if (!b3)
      driveADC(3, u3);
  }
  /** rearInDeadband：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rearInDeadband(float goalLB, float goalRB, int deadband) {
    return abs((int)(clampf(goalLB, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX)) - adc[2]) <=
               deadband &&
           abs((int)(clampf(goalRB, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX)) - adc[3]) <=
               deadband;
  }
  /** rampCeil：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int rampCeil(float ms, uint32_t rampMs, int lo, int hi) {
    if (ms >= (float)rampMs)
      return hi;
    return lo + (int)((hi - lo) * ms / (float)rampMs);
  }
  /** checkStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (stallT0[i] == 0) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (now - stallT0[i] >= STALL_WINDOW_MS) {
      if (abs(adc[i] - stallAdc[i]) < STALL_MOVE_MIN)
        return true;
      stallT0[i] = now;
      stallAdc[i] = adc[i];
    }
    return false;
  }
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = 0;
      stallFlag[i] = false;
    }
  }
  /** stallAny：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stallAny(uint32_t now) {
    for (int i = 2; i <= 3; i++) {
      if (checkStall(i, now))
        stallFlag[i] = true;
    }
    return stallFlag[2] || stallFlag[3];
  }
  /** initSweepADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void initSweepADC() {
    for (int i = 0; i < 4; i++) {
      sweepADC[i] = adc[i];
      sweepPrevADC[i] = adc[i];
      sweepStart[i] = sweepADC[i];
      sweepGoal[i] = sweepADC[i];
      sweepTravel[i] = 0;
      sweepLocked[i] = false;
    }
    for (int i = 2; i <= 3; i++) {
      int direction = HEAD_SIGN[i];
      int travel =
          direction > 0 ? normalizeADC(CENTER[i] - adc[i]) : normalizeADC(adc[i] - CENTER[i]);
      if (travel <= SWEEP_DONE_DEADBAND)
        travel += ADC_PERIOD;
      sweepTravel[i] = travel;
      sweepGoal[i] = sweepStart[i] + (long)direction * travel;
    }
    sweepUnwrapReady = true;
  }
  /** updateSweepADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateSweepADC() {
    if (!sweepUnwrapReady) {
      initSweepADC();
      return;
    }
    for (int i = 0; i < 4; i++) {
      sweepADC[i] += circularSignedDelta(adc[i], sweepPrevADC[i]);
      sweepPrevADC[i] = adc[i];
    }
  }
  /** sweepProgress：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float sweepProgress(int i) {
    if (sweepTravel[i] <= 0)
      return 1.0f;
    long moved = (sweepADC[i] - sweepStart[i]) * HEAD_SIGN[i];
    return clampf((float)moved / (float)sweepTravel[i], 0.0f, 1.0f);
  }
  /** driveSweepLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveSweepLeg(int i) {
    target[i] = (float)CENTER[i];
    if (sweepLocked[i]) {
      brakeLeg(i);
      return;
    }
    long remaining = (sweepGoal[i] - sweepADC[i]) * HEAD_SIGN[i];
    if (remaining <= SWEEP_DONE_DEADBAND) {
      sweepLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(SWEEP_KP * (float)remaining), SWEEP_MIN_PWM, SWEEP_MAX_PWM);
    adcCommand[i] = HEAD_SIGN[i] * pwm;
    driveADC(i, adcCommand[i]);
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    switch (gStage) {
      case G_SIT:
        return "SIT";
      case G_PAUSE:
        return pauseNext == G_RISE ? "PAUSE1" : "PAUSE2";
      case G_RISE:
        return "RISE";
      case G_RISE_SETTLE:
        return "RISE-SETTLE";
      case G_WAVE_PREP:
        return "WAVE-PREP";
      case G_WAVE:
        return "WAVE";
      case G_WAVE_RETURN:
        return "WAVE-RETURN";
      case G_SWEEP_OUT:
        return "SWEEP";
      default:
        return "DONE";
    }
  }
  /** enterStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterStage(GStage s, uint32_t now) {
    gStage = s;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++)
      rearHoldActive[i] = false;
    Console.printf("ACTION stage: %s\n", actionStageName());
    switch (s) {
      case G_SIT:
        sitStart[2] = adc[2];
        sitStart[3] = adc[3];
        break;
      case G_RISE:
        riseStart[2] = adc[2];
        riseStart[3] = adc[3];
        riseStallWarned = false;
        break;
      case G_RISE_SETTLE:
        for (int i = 0; i < 4; i++)
          riseSettleActive[i] = false;
        break;
      case G_WAVE_PREP:
      case G_WAVE_RETURN:
        waveTransitionStart = (float)adc[1];
        break;
      case G_SWEEP_OUT:
        initSweepADC();
        Console.printf("ACTION sweep: continuous goals LB=%ld RB=%ld, timeout=%lums\n",
                       sweepGoal[2], sweepGoal[3], (unsigned long)SWEEP_MAX_MS);
        break;
      default:
        break;
    }
  }
  /** enterPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterPause(GStage next, uint32_t ms, uint32_t now, float holdLB, float holdRB) {
    gStage = G_PAUSE;
    stageWallStart = now;
    stageMs = 0.0f;
    pauseNext = next;
    pauseDuration = ms;
    pauseHoldLB = holdLB;
    pauseHoldRB = holdRB;
    stallReset();
    for (int i = 0; i < 4; i++)
      rearHoldActive[i] = false;
    Console.printf("ACTION stage: %s\n", actionStageName());
  }
  /** runSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSit(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    float t = clampf(stageMs / sitDur, 0.0f, 1.0f);
    float sitLB = (float)CENTER[2] + HEAD_SIGN[2] * (float)sitSpan;
    float sitRB = (float)CENTER[3] + HEAD_SIGN[3] * (float)sitSpan;
    float goalLB = lerpf((float)sitStart[2], sitLB, t);
    float goalRB = lerpf((float)sitStart[3], sitRB, t);
    int ceilPwm = rampCeil(stageMs, SIT_RAMP_MS, SIT_MIN_PWM, SIT_MAX_PWM);
    driveRearPair(goalLB, goalRB, SIT_KP, SIT_MIN_PWM, ceilPwm, SIT_DONE_DEADBAND);
    if (rearInDeadband(sitLB, sitRB, SIT_DONE_DEADBAND)) {
      Console.println("SIT done (target reached)");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
    if (stallAny(now)) {
      Console.println("SIT done (knee grounded, stall)");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
    if (now - stageWallStart >= SIT_MAX_MS) {
      Console.println("WARN: SIT timeout, assume sat");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
  }
  /** runRise：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRise(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    float t = clampf(stageMs / riseDur, 0.0f, 1.0f);
    float riseLB = riseTargetAdc(2);
    float riseRB = riseTargetAdc(3);
    float goalLB = lerpf((float)riseStart[2], riseLB, t);
    float goalRB = lerpf((float)riseStart[3], riseRB, t);
    driveRearPair(goalLB, goalRB, RISE_KP, RISE_MIN_PWM, RISE_MAX_PWM, RISE_DONE_DEADBAND);
    if (rearInDeadband(riseLB, riseRB, RISE_DONE_DEADBAND)) {
      Console.println("RISE done (forward hold) -> settle & calibrate");
      enterStage(G_RISE_SETTLE, now);
      return;
    }
    if (stallAny(now)) {
      if (!riseStallWarned) {
        riseStallWarned = true;
        Console.println("WARN: RISE stall detected; continue until target or timeout");
      }
    }
    if (now - stageWallStart >= RISE_MAX_MS) {
      Console.println("WARN: RISE timeout; continue to settle");
      enterStage(G_RISE_SETTLE, now);
      return;
    }
  }
  /** riseTargetAdc：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseTargetAdc(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * ((float)riseForward + (float)riseTrim[i]);
  }
  /** runRiseSettle：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRiseSettle(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    for (int i = 2; i <= 3; i++) {
      int e = (int)lroundf(riseTargetAdc(i)) - adc[i];
      int errAbs = abs(e);
      if (!riseSettleActive[i] && errAbs <= RISE_SETTLE_DB) {
        brakeLeg(i);
        continue;
      }
      if (riseSettleActive[i] && errAbs <= RISE_SETTLE_DB_OFF) {
        riseSettleActive[i] = false;
        brakeLeg(i);
        continue;
      }
      riseSettleActive[i] = true;
      int u = constrain((int)(RISE_SETTLE_KP * errAbs), RISE_SETTLE_MIN_PWM, RISE_SETTLE_MAX_PWM);
      int cmd = e > 0 ? u : -u;
      adcCommand[i] = cmd;
      driveADC(i, cmd);
    }
    if (now - stageWallStart >= RISE_SETTLE_MS) {
      Console.printf(
          "SETTLE done: LB tgt=%d adc=%d err=%d | RB tgt=%d adc=%d err=%d (trim LB=%d RB=%d)\n",
          (int)lroundf(riseTargetAdc(2)), adc[2], (int)lroundf(riseTargetAdc(2)) - adc[2],
          (int)lroundf(riseTargetAdc(3)), adc[3], (int)lroundf(riseTargetAdc(3)) - adc[3],
          riseTrim[2], riseTrim[3]);
      enterStage(G_WAVE_PREP, now);
    }
  }
  /** waveFrontOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveFrontOffset() {
    return waveSpan + (float)waveFrontExtra;
  }
  /** waveBackOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveBackOffset() {
    return fminf((float)waveBackForward, waveFrontOffset() - 1.0f);
  }
  /** holdWaveSupport：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdWaveSupport() {
    holdCenterLock(0);
    holdRearPosition(2, riseTargetAdc(2));
    holdRearPosition(3, riseTargetAdc(3));
  }
  /** runWaveTransition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWaveTransition(uint32_t now, bool returnToCenter) {
    holdWaveSupport();
    float goal =
        returnToCenter ? (float)CENTER[1] : (float)CENTER[1] + HEAD_SIGN[1] * waveBackOffset();
    float ratio = smooth(stageMs / (float)WAVE_TRANSITION_MS);
    trackMoving(1, lerpf(waveTransitionStart, goal, ratio));
    bool trajectoryDone = stageMs >= (float)WAVE_TRANSITION_MS;
    bool positionDone = fabsf(goal - (float)adc[1]) <= WAVE_TRANSITION_DEADBAND;
    bool timedOut = now - stageWallStart >= WAVE_TRANSITION_MAX_MS;
    if ((trajectoryDone && positionDone) || timedOut) {
      if (timedOut && !positionDone) {
        Console.println("WARN: wave transition timeout; continue");
      }
      if (returnToCenter) {
        enterPause(G_SWEEP_OUT, RISE_PAUSE_MS, now, riseTargetAdc(2), riseTargetAdc(3));
      } else {
        enterStage(G_WAVE, now);
      }
    }
  }
  /** runWave：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWave(uint32_t now) {
    holdWaveSupport();
    float phase = 2.0f * PI_F * stageMs / (float)waveCycleMs;
    float wave01 = 0.5f - 0.5f * cosf(phase);
    float offset = lerpf(waveBackOffset(), waveFrontOffset(), wave01);
    trackMoving(1, (float)CENTER[1] + HEAD_SIGN[1] * offset);
    if (stageMs >= waveDur) {
      Console.println("WAVE done");
      enterStage(G_WAVE_RETURN, now);
      return;
    }
    if (now - stageWallStart >= WAVE_MAX_MS) {
      Console.println("WARN: WAVE timeout; return to center");
      enterStage(G_WAVE_RETURN, now);
    }
  }
  /** trackResetFront：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackResetFront(int i, float goal) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)lroundf(target[i]) - adc[i];
    if (abs(e) <= HOLD_LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int u = constrain((int)(HOLD_LOCK_KP * abs(e)), HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM);
    adcCommand[i] = e > 0 ? u : -u;
    driveADC(i, adcCommand[i]);
  }
  /** runSweepOut：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSweepOut(uint32_t now) {
    updateSweepADC();
    float phase = fminf(sweepProgress(2), sweepProgress(3));
    float offset;
    if (phase < 0.25f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN * smooth(phase / 0.25f);
    } else if (phase < 0.65f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN;
    } else if (phase < 0.85f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN * (1.0f - smooth((phase - 0.65f) / 0.20f));
    } else {
      offset = 0.0f;
    }
    trackResetFront(0, (float)CENTER[0] + HEAD_SIGN[0] * offset);
    trackResetFront(1, (float)CENTER[1] + HEAD_SIGN[1] * offset);
    driveSweepLeg(2);
    driveSweepLeg(3);
    if (sweepLocked[2] && sweepLocked[3]) {
      Console.printf("SWEEP done: LB=%ld RB=%ld; start final reset\n", sweepADC[2], sweepADC[3]);
      finishAction(true);
      return;
    }
    if (now - stageWallStart >= SWEEP_MAX_MS) {
      Console.println("WARN: SWEEP timeout; start final reset");
      brakeLeg(2);
      brakeLeg(3);
      finishAction(true);
      return;
    }
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    rebuildTiming();
    hw.motor.wake();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)CENTER[i];
      rearHoldActive[i] = false;
      riseSettleActive[i] = false;
      sweepLocked[i] = false;
    }
    sweepUnwrapReady = false;
    enterStage(G_SIT, now);
    actionStartWall = now;
    setState(ST_ACTING, now);
    Console.printf("ACTION start: greet sit=%d riseFwd=%d waveCycle=%lums x%d scale=%.2f\n",
                   sitSpan, riseForward, (unsigned long)waveCycleMs, WAVE_CYCLES, speedScale);
    Console.printf(
        "ACTION timing: sit=%.1fms rise=%.1fms wave=%.1fms (divided by scale) | pause1=%lums "
        "pause2=%lums sweepMax=%lums\n",
        sitDur / speedScale, riseDur / speedScale, waveDur / speedScale,
        (unsigned long)SIT_PAUSE_MS, (unsigned long)RISE_PAUSE_MS, (unsigned long)SWEEP_MAX_MS);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    stageMs += (float)limitedDt * speedScale;
    switch (gStage) {
      case G_SIT:
        runSit(now);
        break;
      case G_PAUSE:
        holdCenterLock(0);
        holdCenterLock(1);
        holdRearPosition(2, pauseHoldLB);
        holdRearPosition(3, pauseHoldRB);
        if (now - stageWallStart >= pauseDuration) {
          enterStage(pauseNext, now);
        }
        break;
      case G_RISE:
        runRise(now);
        break;
      case G_RISE_SETTLE:
        runRiseSettle(now);
        break;
      case G_WAVE_PREP:
        runWaveTransition(now, false);
        break;
      case G_WAVE:
        runWave(now);
        break;
      case G_WAVE_RETURN:
        runWaveTransition(now, true);
        break;
      case G_SWEEP_OUT:
        runSweepOut(now);
        break;
      case G_DONE:
        brakeAllHardware();
        break;
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    gStage = G_DONE;
    pauseNext = G_DONE;
    sweepUnwrapReady = false;
    stallReset();
    if (trailingReset) {
      Console.println("ACTION done: trailing reset (skip 1s power wait)");
      markFinished();
      return;
    }
    brakeAllHardware();
    setState(ST_ACTION_DONE, millis());
    Console.println("ACTION done: full brake (standing)");
    printPosition("ACTION end");
    markFinished();
  }
  /** printConfigRangeHints：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printConfigRangeHints() {
    Console.println("CONFIG FAIL: 有参数超出允许范围（括号内是允许区间，逐项对照）：");
    Console.printf("  sitSpan=%d (200~%d)   riseForward=%d (0~%d)\n", sitSpan, SIT_SPAN_MAX,
                   riseForward, RISE_FORWARD_MAX);
    Console.printf(
        "  waveExtra=%d (0~300)  waveFrontExtra=%d (0~300)  waveBackForward=%d (0~300)\n",
        waveExtra, waveFrontExtra, waveBackForward);
    Console.printf("  waveCycleMs=%lu (200~3000)\n", (unsigned long)waveCycleMs);
    Console.printf("  后腿坐姿目标 LB=%d RB=%d（必须在 SOFT_ADC_MIN..MAX=%d..%d 内）\n",
                   CENTER[2] + HEAD_SIGN[2] * sitSpan, CENTER[3] + HEAD_SIGN[3] * sitSpan,
                   SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("  招手前/后限位(相对中位前移)=%d / %d（后限位必须小于前限位）\n",
                   sitSpan + waveExtra + waveFrontExtra, waveBackForward);
    Console.printf("  撑起目标 LB=%d RB=%d  堵转/软限位/速度/时长相关见上方参数区\n",
                   CENTER[2] + HEAD_SIGN[2] * riseForward, CENTER[3] + HEAD_SIGN[3] * riseForward);
  }
  /** actionConfigChecks：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigChecks() {
    rebuildTiming();
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN + 60 || CENTER[i] > SOFT_ADC_MAX - 60)
        return false;
    }
    if (sitSpan < 200 || sitSpan > SIT_SPAN_MAX)
      return false;
    if (CENTER[2] + HEAD_SIGN[2] * sitSpan < SOFT_ADC_MIN ||
        CENTER[2] + HEAD_SIGN[2] * sitSpan > SOFT_ADC_MAX)
      return false;
    if (CENTER[3] + HEAD_SIGN[3] * sitSpan < SOFT_ADC_MIN ||
        CENTER[3] + HEAD_SIGN[3] * sitSpan > SOFT_ADC_MAX)
      return false;
    if (waveExtra < 0 || waveExtra > 300)
      return false;
    if (waveFrontExtra < 0 || waveFrontExtra > 300)
      return false;
    if (waveBackForward < 0 || waveBackForward > 300)
      return false;
    int baseWaveFwd = sitSpan + waveExtra;
    int waveFrontFwd = baseWaveFwd + waveFrontExtra;
    int waveBackFwd = waveBackForward;
    if (waveBackFwd >= waveFrontFwd)
      return false;
    if (CENTER[1] + HEAD_SIGN[1] * waveFrontFwd < SOFT_ADC_MIN ||
        CENTER[1] + HEAD_SIGN[1] * waveFrontFwd > SOFT_ADC_MAX)
      return false;
    if (CENTER[1] + HEAD_SIGN[1] * waveBackFwd < SOFT_ADC_MIN ||
        CENTER[1] + HEAD_SIGN[1] * waveBackFwd > SOFT_ADC_MAX)
      return false;
    if (waveCycleMs < 200 || waveCycleMs > 3000)
      return false;
    if (riseForward < 0 || riseForward > RISE_FORWARD_MAX)
      return false;
    if (CENTER[2] + HEAD_SIGN[2] * riseForward < SOFT_ADC_MIN ||
        CENTER[2] + HEAD_SIGN[2] * riseForward > SOFT_ADC_MAX)
      return false;
    if (CENTER[3] + HEAD_SIGN[3] * riseForward < SOFT_ADC_MIN ||
        CENTER[3] + HEAD_SIGN[3] * riseForward > SOFT_ADC_MAX)
      return false;
    for (int i = 2; i <= 3; i++) {
      float goal = riseTargetAdc(i);
      if (goal < SOFT_ADC_MIN || goal > SOFT_ADC_MAX)
        return false;
    }
    if (FRONT_RESET_FORWARD_SPAN < 0)
      return false;
    if (SWEEP_MAX_MS == 0 || SWEEP_KP <= 0.0f)
      return false;
    if (SWEEP_MIN_PWM <= 0 || SWEEP_MIN_PWM > SWEEP_MAX_PWM || SWEEP_MAX_PWM > MAX_PWM ||
        SWEEP_DONE_DEADBAND < 0)
      return false;
    if (WAVE_TRANSITION_MS == 0 || WAVE_TRANSITION_MAX_MS < WAVE_TRANSITION_MS ||
        WAVE_TRANSITION_DEADBAND < 0)
      return false;
    if (!(SIT_SPEED > 0.0f) || !(RISE_SPEED > 0.0f))
      return false;
    if (!(sitDur > 0.0f) || !(riseDur > 0.0f) || !(waveDur > 0.0f))
      return false;
    if (!isfinite(speedScale) || speedScale <= 0.0f)
      return false;
    if (SOFT_ADC_MIN < 0 || SOFT_ADC_MAX >= ADC_PERIOD || SOFT_ADC_MIN >= SOFT_ADC_MAX)
      return false;
    if (SIT_DONE_DEADBAND < 0 || RISE_DONE_DEADBAND < 0)
      return false;
    if (STALL_MOVE_MIN < 0 || STALL_CHECK_PWM < 0 || SYNC_PWM_GAP < 0)
      return false;
    if (HOLD_LOCK_MIN_PWM <= 0 || HOLD_LOCK_MIN_PWM > HOLD_LOCK_MAX_PWM ||
        HOLD_LOCK_MAX_PWM > MAX_PWM)
      return false;
    if (REAR_HOLD_MIN_PWM <= 0 || REAR_HOLD_MIN_PWM > REAR_HOLD_MAX_PWM ||
        REAR_HOLD_MAX_PWM > MAX_PWM)
      return false;
    if (HOLD_LOCK_DEADBAND < 0 || REAR_HOLD_DEADBAND < 0)
      return false;
    return MIN_PWM > 0 && MIN_PWM <= MAX_PWM && MOVE_DEADBAND >= 0 && HOLD_DEADBAND >= 0 &&
           KP_TRACK > 0.0f;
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
    Console.printf("ACTION greet: sitSpan=%d (LB %d RB %d) riseFwd=%d (LB %d RB %d)\n", sitSpan,
                   CENTER[2] + HEAD_SIGN[2] * sitSpan, CENTER[3] + HEAD_SIGN[3] * sitSpan,
                   riseForward, (int)lroundf(riseTargetAdc(2)), (int)lroundf(riseTargetAdc(3)));
    Console.printf(
        "ACTION wave: cycle=%lums x%d total=%lums (divided by scale) base=%d frontExtra=%d "
        "backFwd=%d RF front=%d RF back=%d\n",
        (unsigned long)waveCycleMs, WAVE_CYCLES, (unsigned long)(WAVE_CYCLES * waveCycleMs),
        sitSpan + waveExtra, waveFrontExtra, waveBackForward,
        CENTER[1] + HEAD_SIGN[1] * (sitSpan + waveExtra + waveFrontExtra),
        CENTER[1] + HEAD_SIGN[1] * waveBackForward);
    Console.printf("ACTION sweep: continuous ADC kp=%.2f pwm=%d..%d db=%d max=%lums frontSpan=%d\n",
                   SWEEP_KP, SWEEP_MIN_PWM, SWEEP_MAX_PWM, SWEEP_DONE_DEADBAND,
                   (unsigned long)SWEEP_MAX_MS, FRONT_RESET_FORWARD_SPAN);
    Console.printf(
        "ACTION traj-ms: sit=%.1f rise=%.1f wave=%.1f | actual: sit=%.1f rise=%.1f wave=%.1f "
        "(scale=%.2f, ramp=%lums on stageMs axis)\n",
        sitDur, riseDur, waveDur, sitDur / speedScale, riseDur / speedScale, waveDur / speedScale,
        speedScale, (unsigned long)SIT_RAMP_MS);
    Console.printf(
        "ACTION wall-ms: pause1=%lu pause2=%lu sweepMax=%lu sitMax=%lu riseMax=%lu waveMax=%lu "
        "(not scaled)\n",
        (unsigned long)SIT_PAUSE_MS, (unsigned long)RISE_PAUSE_MS, (unsigned long)SWEEP_MAX_MS,
        (unsigned long)SIT_MAX_MS, (unsigned long)RISE_MAX_MS, (unsigned long)WAVE_MAX_MS);
    Console.printf(
        "ACTION hold: frontLock=%.2f/%d..%d/%ddb rearHold=%.2f/%d..%d/%ddb holdDB=%d soft=%d..%d\n",
        HOLD_LOCK_KP, HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM, HOLD_LOCK_DEADBAND, REAR_HOLD_KP,
        REAR_HOLD_MIN_PWM, REAR_HOLD_MAX_PWM, REAR_HOLD_DEADBAND, HOLD_DEADBAND, SOFT_ADC_MIN,
        SOFT_ADC_MAX);
    Console.printf(
        "ACTION protect: stall=%lums/%d/pwm%d syncGap=%d sitDB=%d riseDB=%d trackKP=%.2f "
        "trackPWM=%d..%d moveDB=%d runLimit=%lums\n",
        (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN, STALL_CHECK_PWM, SYNC_PWM_GAP,
        SIT_DONE_DEADBAND, RISE_DONE_DEADBAND, KP_TRACK, MIN_PWM, MAX_PWM, MOVE_DEADBAND,
        (unsigned long)ACTION_RUN_MS);
    Console.printf(
        "ACTION settle: ms=%lums db=%d/%d kp=%.2f pwm=%d..%d | LB tgt=%d RB tgt=%d (trim LB=%d "
        "RB=%d riseForward=%d)\n",
        (unsigned long)RISE_SETTLE_MS, RISE_SETTLE_DB, RISE_SETTLE_DB_OFF, RISE_SETTLE_KP,
        RISE_SETTLE_MIN_PWM, RISE_SETTLE_MAX_PWM, (int)lroundf(riseTargetAdc(2)),
        (int)lroundf(riseTargetAdc(3)), riseTrim[2], riseTrim[3], riseForward);
    Console.printf(
        "ACTION direction: goal = CENTER[i] + HEAD_SIGN[i] * amplitude (positive = head side); "
        "stage=%s\n",
        actionStageName());
  }
};
