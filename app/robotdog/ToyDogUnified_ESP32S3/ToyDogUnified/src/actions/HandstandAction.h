/** HandstandAction：倒立动作；参数值和阶段公式从 复位最终+倒立1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class HandstandAction final : public ActionSupport {
 public:
  explicit HandstandAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "倒立";
  }
  ActionType type() const override {
    return ActionType::Handstand;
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
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};

  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t actionStartWall = 0;
  // 阶段枚举；动作不调用公共复位。
  enum HSStage {
    HS_S1_POUNCE,
    HS_S12_PAUSE,
    HS_S2_RISE,
    HS_S3A_REARBACK,
    HS_S3B_WAVE,
    HS_S4_RETURN,
    HS_SETTLE,
    HS_DONE
  };
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float KP_TRACK = 1.35f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int MIN_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 4;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t ACTION_RUN_MS = 0;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // 数学圆周率，弧度；固定常量，不用于调参。
  const float PI_F = 3.14159265f;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int HS_TRACK_APPROACH_ZONE_ADC = 180;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_TRACK_NEAR_PWM = 80;
  // ADC计数/角度的原日志估算系数；机械角度仍需标定，控制以ADC为准。
  const float ADC_PER_DEG = 13.3f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float HS_S1_FRONT_SPAN_ADC = 800.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float HS_S1_SPEED = 3000.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S1_MIN_PWM = 230, HS_S1_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S1_DEADBAND = 40;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_S1_MAX_MS = 1500;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t HS_S12_PAUSE_MS = 800;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float HS_S2_FRONT_SPAN_ADC = 888.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float HS_S2_SPEED = 720.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S2_KP = 1.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S2_MIN_PWM = 150, HS_S2_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S2_TRACK_DEADBAND = 10;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S2_DEADBAND = 40;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_S2_RUN_MS = 3000;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float HS_S3A_REAR_SPAN_ADC = 100.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float HS_S3A_SPEED = 700.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S3A_KP = 1.2f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S3A_MIN_PWM = 80, HS_S3A_MAX_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S3A_DEADBAND = 30;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_S3A_MAX_MS = 1000;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float HS_S3B_AMP_ADC = 500.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float HS_S3B_AMP_MAX_ADC = 900.0f;
  // 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。
  int HS_S3B_CYCLES = 5;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  uint32_t HS_S3B_CYCLE_MS = 900;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S3B_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S3B_MIN_PWM = 80, HS_S3B_MAX_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S3B_DEADBAND = 20;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t HS_S4_FRONT_MS = 800;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S4_FRONT_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S4_FRONT_MIN_PWM = 180;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S4_FRONT_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S4_FRONT_TRACK_DEADBAND = 8;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S4_FRONT_SEAT_DEADBAND = 25;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t HS_S4_FRONT_WARN_MS = 5000;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  float HS_S3C_SPEED = 300.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S3C_KP = 1.2f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S3C_MIN_PWM = 80, HS_S3C_MAX_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_S3C_DEADBAND = 20;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_SETTLE_MS = 300;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int HS_SETTLE_DEADBAND = 20;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_SETTLE_WARN_MS = 3000;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 0;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4095;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 2000.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float MAX_SPEED_ADC_S = 100000.0f;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t HS_TOTAL_MAX_MS = 15000;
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
  // 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。
  bool STAGE4_ON = true;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  HSStage gStage = HS_DONE;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t riseStartMs = 0;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool riseFrontLocked[2] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float waveCenterADC[2] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageMs = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float moveStartADC[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float moveGoal[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float moveDurMs[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float holdGoal[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool rearSeated[2] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool frontSeated[2] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float frontReturnStart[2] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float frontReturnGoal[2] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float frontUnwrappedADC[2] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int frontPreviousADC[2] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool testHold = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t hsStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t settleStableStart = 0;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool stageTimeoutWarned = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool totalTimeoutWarned = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool actionRunLimitWarned = false;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool stageLegCaptured[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int stallAdc[4] = {};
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
  /** hsStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* hsStageName(HSStage s) {
    switch (s) {
      case HS_S1_POUNCE:
        return "POUNCE";
      case HS_S12_PAUSE:
        return "PAUSE";
      case HS_S2_RISE:
        return "RISE";
      case HS_S3A_REARBACK:
        return "REARBACK";
      case HS_S3B_WAVE:
        return "WAVE";
      case HS_S4_RETURN:
        return "RETURN";
      case HS_SETTLE:
        return "SETTLE";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    if (testHold)
      return "TEST-HOLD";
    return hsStageName(gStage);
  }
  /** pounceGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float pounceGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC);
  }
  /** riseGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC + HS_S2_FRONT_SPAN_ADC);
  }
  /** waveMidGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveMidGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S3A_REAR_SPAN_ADC);
  }
  /** stageTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float stageTarget(float startADC, float goalADC, float durMs) {
    if (durMs <= 0.0f)
      return goalADC;
    float t = clampf(stageMs / durMs, 0.0f, 1.0f);
    return startADC + (goalADC - startADC) * t;
  }
  /** trackLegHS：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegHS(int i, float goal, float kp, int minPwm, int maxPwm, int deadband) {
    goal = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    target[i] = goal;
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)deadband) {
      brakeLeg(i);
      return;
    }
    float errorAbs = fabsf(error);
    int floorPwm = minPwm;
    if (errorAbs < (float)HS_TRACK_APPROACH_ZONE_ADC) {
      float denominator = (float)(HS_TRACK_APPROACH_ZONE_ADC - deadband);
      float ratio = denominator > 0.0f
                        ? clampf((errorAbs - (float)deadband) / denominator, 0.0f, 1.0f)
                        : 1.0f;
      floorPwm = (int)lroundf(lerpf((float)HS_TRACK_NEAR_PWM, (float)minPwm, ratio));
    }
    int proportionalPwm = (int)lroundf(kp * errorAbs);
    int pwm = constrain(std::max(proportionalPwm, floorPwm), HS_TRACK_NEAR_PWM, maxPwm);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** resetStageLegCapture：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void resetStageLegCapture() {
    for (int i = 0; i < 4; i++)
      stageLegCaptured[i] = false;
  }
  /** captureStageLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool captureStageLeg(int i, float goal, int deadband, const char* stageName) {
    if (!stageLegCaptured[i] && fabsf(goal - (float)adc[i]) <= (float)deadband) {
      stageLegCaptured[i] = true;
      brakeLeg(i);
      Console.printf("%s capture: leg=%d adc=%d goal=%d\n", stageName, i, adc[i],
                     (int)lroundf(goal));
    }
    return stageLegCaptured[i];
  }
  /** stagePairCaptured：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stagePairCaptured(int first, int second) {
    return stageLegCaptured[first] && stageLegCaptured[second];
  }
  /** legAtCenterCircular：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool legAtCenterCircular(int i, int deadband) {
    return circularAbsoluteDistance(adc[i], CENTER[i]) <= deadband;
  }
  /** allLegsAtCenterCircular：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool allLegsAtCenterCircular(int deadband) {
    for (int i = 0; i < 4; i++) {
      if (!legAtCenterCircular(i, deadband))
        return false;
    }
    return true;
  }
  /** updateFrontContinuousADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateFrontContinuousADC(int i) {
    int delta = circularSignedDelta(adc[i], frontPreviousADC[i]);
    frontUnwrappedADC[i] += (float)delta;
    frontPreviousADC[i] = adc[i];
  }
  /** trackFrontReturnContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackFrontReturnContinuous(int i, uint32_t elapsed) {
    if (frontSeated[i]) {
      brakeLeg(i);
      return;
    }
    updateFrontContinuousADC(i);
    int direction = -HEAD_SIGN[i];
    float remaining = direction * (frontReturnGoal[i] - frontUnwrappedADC[i]);
    if (remaining <= (float)HS_S4_FRONT_SEAT_DEADBAND) {
      frontSeated[i] = true;
      brakeLeg(i);
      Console.printf("RETURN: front leg %d captured adc=%d center=%d remaining=%.1f\n", i, adc[i],
                     CENTER[i], remaining);
      return;
    }
    float ratio = HS_S4_FRONT_MS > 0 ? (float)elapsed / (float)HS_S4_FRONT_MS : 1.0f;
    float continuousTarget = lerpf(frontReturnStart[i], frontReturnGoal[i], smooth(ratio));
    target[i] = (float)normalizeADC((int)lroundf(continuousTarget));
    float forwardError = direction * (continuousTarget - frontUnwrappedADC[i]);
    if (forwardError <= (float)HS_S4_FRONT_TRACK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(HS_S4_FRONT_KP * forwardError), HS_S4_FRONT_MIN_PWM, HS_S4_FRONT_PWM);
    adcCommand[i] = direction * pwm;
    driveADC(i, adcCommand[i]);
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
  /** stallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkStall(i, now) && !stallFlag[i]) {
        stallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d adc=%d)\n", i, electricalPWM[i], adc[i]);
      }
    }
  }
  /** enterHSStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterHSStage(HSStage s, uint32_t now) {
    gStage = s;
    stageWallStart = now;
    stageMs = 0.0f;
    stageTimeoutWarned = false;
    resetStageLegCapture();
    stallReset();
    switch (s) {
      case HS_S1_POUNCE:
        for (int i = 0; i < 4; i++) {
          moveStartADC[i] = (float)adc[i];
          if (i < 2) {
            moveGoal[i] = pounceGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S1_SPEED;
          } else {
            moveGoal[i] = (float)CENTER[i];
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf("ACTION stage: %s (front legs %.0f ADC tail-side, rear legs PWM255 brake)\n",
                       hsStageName(s), HS_S1_FRONT_SPAN_ADC);
        break;
      case HS_S12_PAUSE:
        Console.printf("ACTION stage: %s (wall %.0fms, four-leg PWM255 brake)\n", hsStageName(s),
                       (float)HS_S12_PAUSE_MS);
        break;
      case HS_S2_RISE:
        riseStartMs = now;
        riseFrontLocked[0] = false;
        riseFrontLocked[1] = false;
        for (int i = 0; i < 4; i++) {
          if (i < 2) {
            moveStartADC[i] = (float)adc[i];
            moveGoal[i] = riseGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S2_SPEED;
          } else {
            moveGoal[i] = (float)CENTER[i];
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf(
            "ACTION stage: %s (front legs %.0f ADC head-side; rear full brake; fixed %lums from "
            "entry)\n",
            hsStageName(s), HS_S2_FRONT_SPAN_ADC, (unsigned long)HS_S2_RUN_MS);
        break;
      case HS_S3A_REARBACK:
        brakeLeg(0);
        brakeLeg(1);
        for (int i = 0; i < 4; i++) {
          if (i >= 2) {
            moveStartADC[i] = (float)adc[i];
            moveGoal[i] = waveMidGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S3A_SPEED;
          } else {
            moveGoal[i] = riseGoal(i);
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf(
            "ACTION stage: %s (rear legs %.0f ADC tail-side = swing mid, front legs PWM255 "
            "brake)\n",
            hsStageName(s), HS_S3A_REAR_SPAN_ADC);
        break;
      case HS_S3B_WAVE:
        waveCenterADC[0] = (float)adc[2];
        waveCenterADC[1] = (float)adc[3];
        Console.printf(
            "ACTION stage: %s (direct swing center=%.0f,%.0f amp=%.0f ADC, %d cycles x %lums)\n",
            hsStageName(s), waveCenterADC[0], waveCenterADC[1], HS_S3B_AMP_ADC, HS_S3B_CYCLES,
            (unsigned long)HS_S3B_CYCLE_MS);
        break;
      case HS_S4_RETURN:
        for (int i = 2; i < 4; i++) {
          moveStartADC[i] = (float)adc[i];
          moveGoal[i] = (float)CENTER[i];
          moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S3C_SPEED;
        }
        rearSeated[0] = rearSeated[1] = false;
        frontSeated[0] = frontSeated[1] = false;
        for (int i = 0; i < 2; i++) {
          int direction = -HEAD_SIGN[i];
          int distance =
              direction > 0 ? normalizeADC(CENTER[i] - adc[i]) : normalizeADC(adc[i] - CENTER[i]);
          if (distance == 0)
            distance = ADC_PERIOD;
          frontReturnStart[i] = (float)adc[i];
          frontUnwrappedADC[i] = (float)adc[i];
          frontPreviousADC[i] = adc[i];
          frontReturnGoal[i] = frontReturnStart[i] + direction * (float)distance;
          target[i] = (float)adc[i];
        }
        Console.printf(
            "ACTION stage: RETURN (front reverse full-turn %.0fms reference, then startup "
            "homing)\n",
            (float)HS_S4_FRONT_MS);
        Console.printf("RETURN front continuous: LF %.0f->%.0f dir=%d | RF %.0f->%.0f dir=%d\n",
                       frontReturnStart[0], frontReturnGoal[0], -HEAD_SIGN[0], frontReturnStart[1],
                       frontReturnGoal[1], -HEAD_SIGN[1]);
        break;
      case HS_SETTLE:
        settleStableStart = 0;
        Console.printf(
            "ACTION stage: %s (four legs truly centered and stable %.0fms, then full brake)\n",
            hsStageName(s), (float)HS_SETTLE_MS);
        break;
      default:
        break;
    }
  }
  /** testStop：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void testStop(uint32_t now, float g0, float g1, float g2, float g3) {
    testHold = true;
    gStage = HS_DONE;
    stageWallStart = now;
    holdGoal[0] = g0;
    holdGoal[1] = g1;
    holdGoal[2] = g2;
    holdGoal[3] = g3;
    Console.println("TEST STOP: four-leg PWM255 brake only; no position correction");
    printPosition("TEST STOP");
  }
  /** runPounce：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPounce(uint32_t now) {
    brakeLeg(2);
    brakeLeg(3);
    for (int i = 0; i < 2; i++) {
      if (stageLegCaptured[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S1_KP,
                 HS_S1_MIN_PWM, HS_S1_MAX_PWM, HS_S1_DEADBAND);
      captureStageLeg(i, moveGoal[i], HS_S1_DEADBAND, "POUNCE");
    }
    const bool bothCaptured = stagePairCaptured(0, 1);
    const bool forceAdvance = now - stageWallStart >= HS_S1_MAX_MS;
    if (bothCaptured || forceAdvance) {
      brakeLeg(0);
      brakeLeg(1);
      if (forceAdvance && !bothCaptured) {
        Console.printf("POUNCE %lums timeout: captured=%d,%d; force PAUSE\n",
                       (unsigned long)HS_S1_MAX_MS, stageLegCaptured[0] ? 1 : 0,
                       stageLegCaptured[1] ? 1 : 0);
      }
      if (!STAGE2_ON) {
        testStop(now, pounceGoal(0), pounceGoal(1), (float)CENTER[2], (float)CENTER[3]);
        return;
      }
      if (bothCaptured) {
        Console.println("POUNCE done: 扑地到位，停顿后进入阶段2");
      } else {
        Console.println("POUNCE timeout: 硬刹车，停顿后强制进入阶段2");
      }
      enterHSStage(HS_S12_PAUSE, now);
      return;
    }
  }
  /** runPause12：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPause12(uint32_t now) {
    brakeAllHardware();
    if (now - stageWallStart >= HS_S12_PAUSE_MS) {
      Console.println("PAUSE done: 进入阶段2 撑起");
      enterHSStage(HS_S2_RISE, now);
    }
  }
  /** runRise：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRise(uint32_t now) {
    brakeLeg(2);
    brakeLeg(3);
    for (int i = 0; i < 2; i++) {
      if (riseFrontLocked[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S2_KP,
                 HS_S2_MIN_PWM, HS_S2_MAX_PWM, HS_S2_TRACK_DEADBAND);
      if (fabsf(moveGoal[i] - (float)adc[i]) <= (float)HS_S2_DEADBAND) {
        riseFrontLocked[i] = true;
        brakeLeg(i);
        Console.printf("RISE hard-lock: leg=%d adc=%d goal=%d\n", i, adc[i],
                       (int)lroundf(moveGoal[i]));
      }
    }
    if (now - riseStartMs >= HS_S2_RUN_MS) {
      if (!STAGE3_ON) {
        testStop(now, riseGoal(0), riseGoal(1), (float)adc[2], (float)adc[3]);
        return;
      }
      Console.printf("RISE fixed %lums complete: locked=%d,%d; start WAVE immediately\n",
                     (unsigned long)HS_S2_RUN_MS, riseFrontLocked[0] ? 1 : 0,
                     riseFrontLocked[1] ? 1 : 0);
      enterHSStage(HS_S3B_WAVE, now);
      return;
    }
  }
  /** runRearBack：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRearBack(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    for (int i = 2; i < 4; i++) {
      if (stageLegCaptured[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S3A_KP,
                 HS_S3A_MIN_PWM, HS_S3A_MAX_PWM, HS_S3A_DEADBAND);
      captureStageLeg(i, moveGoal[i], HS_S3A_DEADBAND, "REARBACK");
    }
    if (stagePairCaptured(2, 3)) {
      Console.println("REARBACK done: 两后腿到达摆动中线");
      enterHSStage(HS_S3B_WAVE, now);
      return;
    }
    if (!stageTimeoutWarned && now - stageWallStart >= HS_S3A_MAX_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: REARBACK slow; continue ADC tracking until both rear legs arrive");
    }
  }
  /** runWave：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWave(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    float waveTotalMs = (float)HS_S3B_CYCLES * (float)HS_S3B_CYCLE_MS;
    if (stageMs >= waveTotalMs) {
      if (!STAGE4_ON) {
        testStop(now, riseGoal(0), riseGoal(1), waveCenterADC[0], waveCenterADC[1]);
        return;
      }
      Console.println("WAVE five cycles complete: enter reverse full-turn RETURN immediately");
      enterHSStage(HS_S4_RETURN, now);
      return;
    }
    float phase = 2.0f * PI_F * stageMs / (float)HS_S3B_CYCLE_MS;
    for (int i = 2; i < 4; i++) {
      float goal = waveCenterADC[i - 2] + HS_S3B_AMP_ADC * sinf(phase);
      trackLegHS(i, goal, HS_S3B_KP, HS_S3B_MIN_PWM, HS_S3B_MAX_PWM, HS_S3B_DEADBAND);
    }
  }
  /** runReturn：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runReturn(uint32_t now) {
    uint32_t elapsed = now - stageWallStart;
    trackFrontReturnContinuous(0, elapsed);
    trackFrontReturnContinuous(1, elapsed);
    for (int i = 2; i < 4; i++) {
      if (rearSeated[i - 2]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S3C_KP,
                 HS_S3C_MIN_PWM, HS_S3C_MAX_PWM, HS_S3C_DEADBAND);
      if (legAtCenterCircular(i, HS_S3C_DEADBAND)) {
        rearSeated[i - 2] = true;
        brakeLeg(i);
      }
    }
    if (frontSeated[0] && frontSeated[1] && rearSeated[0] && rearSeated[1]) {
      Console.println("RETURN complete: reverse full-turn finished; start startup-style homing");
      finishAction(true);
      return;
    }
    if (!stageTimeoutWarned && elapsed >= HS_S4_FRONT_WARN_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: RETURN slow; continue until full-turn and rear return are complete");
    }
  }
  /** runSettle：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSettle(uint32_t now) {
    brakeAllHardware();
    if (allLegsAtCenterCircular(HS_SETTLE_DEADBAND)) {
      if (settleStableStart == 0)
        settleStableStart = now;
    } else {
      settleStableStart = 0;
    }
    if (settleStableStart != 0 && now - settleStableStart >= HS_SETTLE_MS) {
      Console.println("SETTLE done: 四腿中位顶死结束，满刹车收尾");
      finishAction(false);
    } else if (!stageTimeoutWarned && now - stageWallStart >= HS_SETTLE_WARN_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: SETTLE slow; continue center control until all four legs are stable");
    }
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN || CENTER[i] > SOFT_ADC_MAX)
        return false;
    }
    if (!isfinite(HS_S1_FRONT_SPAN_ADC) || HS_S1_FRONT_SPAN_ADC < 100.0f ||
        HS_S1_FRONT_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(HS_S1_SPEED) || HS_S1_SPEED <= 0.0f || HS_S1_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (HS_S1_KP <= 0.0f || HS_S1_MIN_PWM <= 0 || HS_S1_MIN_PWM > HS_S1_MAX_PWM ||
        HS_S1_MAX_PWM > MAX_PWM)
      return false;
    if (HS_S1_DEADBAND < 0 || HS_S1_MAX_MS < 100 || HS_S1_MAX_MS > 5000)
      return false;
    if (HS_S12_PAUSE_MS > 1000)
      return false;
    if (!isfinite(HS_S2_FRONT_SPAN_ADC) || HS_S2_FRONT_SPAN_ADC < 60.0f ||
        HS_S2_FRONT_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(HS_S2_SPEED) || HS_S2_SPEED <= 0.0f || HS_S2_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (HS_S2_KP <= 0.0f || HS_S2_MIN_PWM <= 0 || HS_S2_MIN_PWM > HS_S2_MAX_PWM ||
        HS_S2_MAX_PWM > MAX_PWM)
      return false;
    if (HS_S2_DEADBAND < 0 || HS_S2_TRACK_DEADBAND < 0 ||
        HS_S2_TRACK_DEADBAND >= HS_TRACK_APPROACH_ZONE_ADC || HS_S2_RUN_MS < 200 ||
        HS_S2_RUN_MS > 8000)
      return false;
    if (HS_TRACK_NEAR_PWM <= 0 || HS_TRACK_NEAR_PWM > HS_S1_MIN_PWM ||
        HS_TRACK_NEAR_PWM > HS_S2_MIN_PWM || HS_TRACK_NEAR_PWM > HS_S3A_MIN_PWM ||
        HS_TRACK_NEAR_PWM > HS_S3B_MIN_PWM || HS_TRACK_NEAR_PWM > HS_S3C_MIN_PWM)
      return false;
    if (HS_TRACK_APPROACH_ZONE_ADC <= HS_S1_DEADBAND ||
        HS_TRACK_APPROACH_ZONE_ADC <= HS_S2_DEADBAND ||
        HS_TRACK_APPROACH_ZONE_ADC <= HS_S3A_DEADBAND ||
        HS_TRACK_APPROACH_ZONE_ADC <= HS_S3B_DEADBAND ||
        HS_TRACK_APPROACH_ZONE_ADC <= HS_S3C_DEADBAND)
      return false;
    if (!isfinite(HS_S3A_REAR_SPAN_ADC) || HS_S3A_REAR_SPAN_ADC < 20.0f ||
        HS_S3A_REAR_SPAN_ADC > 800.0f)
      return false;
    if (!isfinite(HS_S3A_SPEED) || HS_S3A_SPEED <= 0.0f || HS_S3A_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (HS_S3A_KP <= 0.0f || HS_S3A_MIN_PWM <= 0 || HS_S3A_MIN_PWM > HS_S3A_MAX_PWM ||
        HS_S3A_MAX_PWM > MAX_PWM)
      return false;
    if (HS_S3A_DEADBAND < 0 || HS_S3A_MAX_MS < 100 || HS_S3A_MAX_MS > 4000)
      return false;
    if (!isfinite(HS_S3B_AMP_ADC) || HS_S3B_AMP_ADC < 50.0f || HS_S3B_AMP_ADC > HS_S3B_AMP_MAX_ADC)
      return false;
    if (HS_S3B_CYCLES < 1 || HS_S3B_CYCLES > 10)
      return false;
    if (HS_S3B_CYCLE_MS < 200 || HS_S3B_CYCLE_MS > 3000)
      return false;
    if (HS_S3B_KP <= 0.0f || HS_S3B_MIN_PWM <= 0 || HS_S3B_MIN_PWM > HS_S3B_MAX_PWM ||
        HS_S3B_MAX_PWM > MAX_PWM)
      return false;
    if (HS_S3B_DEADBAND < 0)
      return false;
    if (HS_S4_FRONT_MS < 100 || HS_S4_FRONT_MS > 4000)
      return false;
    if (HS_S4_FRONT_KP <= 0.0f || HS_S4_FRONT_MIN_PWM <= 0 ||
        HS_S4_FRONT_MIN_PWM > HS_S4_FRONT_PWM || HS_S4_FRONT_PWM > MAX_PWM)
      return false;
    if (HS_S4_FRONT_TRACK_DEADBAND < 0 || HS_S4_FRONT_SEAT_DEADBAND < HS_S4_FRONT_TRACK_DEADBAND ||
        HS_S4_FRONT_WARN_MS <= HS_S4_FRONT_MS)
      return false;
    if (!isfinite(HS_S3C_SPEED) || HS_S3C_SPEED <= 0.0f || HS_S3C_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (HS_S3C_KP <= 0.0f || HS_S3C_MIN_PWM <= 0 || HS_S3C_MIN_PWM > HS_S3C_MAX_PWM ||
        HS_S3C_MAX_PWM > MAX_PWM)
      return false;
    if (HS_S3C_DEADBAND < 0)
      return false;
    if (HS_SETTLE_MS == 0 || HS_SETTLE_MS > 3000 || HS_SETTLE_DEADBAND < 0 ||
        HS_SETTLE_WARN_MS <= HS_SETTLE_MS)
      return false;
    if (HS_TOTAL_MAX_MS < 2000 || HS_TOTAL_MAX_MS > 60000)
      return false;
    if (STALL_WINDOW_MS < 50 || STALL_WINDOW_MS > 1000)
      return false;
    if (STALL_MOVE_MIN < 0 || STALL_CHECK_PWM < 0 || STALL_CHECK_PWM > MAX_PWM)
      return false;
    if (SOFT_ADC_MIN < 0 || SOFT_ADC_MAX > 4095 || SOFT_ADC_MIN >= SOFT_ADC_MAX)
      return false;
    if (MAX_SPAN_ADC <= 0.0f || MAX_SPAN_ADC >= (float)ADC_PERIOD)
      return false;
    if (speedScale < 0.05f || speedScale > 5.0f || !isfinite(speedScale))
      return false;
    for (int i = 0; i < 2; i++) {
      if (pounceGoal(i) < (float)SOFT_ADC_MIN || pounceGoal(i) > (float)SOFT_ADC_MAX)
        return false;
      if (riseGoal(i) < (float)SOFT_ADC_MIN || riseGoal(i) > (float)SOFT_ADC_MAX)
        return false;
    }
    for (int i = 2; i < 4; i++) {
      if ((float)CENTER[i] - HS_S3B_AMP_ADC < (float)SOFT_ADC_MIN ||
          (float)CENTER[i] + HS_S3B_AMP_ADC > (float)SOFT_ADC_MAX)
        return false;
    }
    return true;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION pounce: frontSpan=%.0f ADC (~%.0fdeg tail-side) speed=%.0f ADC/s kp=%.2f "
        "pwm=%d..%d db=%d max=%lums (wall)\n",
        HS_S1_FRONT_SPAN_ADC, HS_S1_FRONT_SPAN_ADC / ADC_PER_DEG, HS_S1_SPEED, HS_S1_KP,
        HS_S1_MIN_PWM, HS_S1_MAX_PWM, HS_S1_DEADBAND, (unsigned long)HS_S1_MAX_MS);
    Console.printf(
        "ACTION pause12: %lums (wall) | rise: frontSpan=%.0f ADC (~%.0fdeg head-side) speed=%.0f "
        "ADC/s kp=%.2f pwm=%d..%d trackDB=%d arriveDB=%d fixedRun=%lums (from entry)\n",
        (unsigned long)HS_S12_PAUSE_MS, HS_S2_FRONT_SPAN_ADC, HS_S2_FRONT_SPAN_ADC / ADC_PER_DEG,
        HS_S2_SPEED, HS_S2_KP, HS_S2_MIN_PWM, HS_S2_MAX_PWM, HS_S2_TRACK_DEADBAND, HS_S2_DEADBAND,
        (unsigned long)HS_S2_RUN_MS);
    Console.printf("ACTION goals: pounce=%d,%d rise=%d,%d | waveCenter=captured at WAVE entry\n",
                   (int)lroundf(pounceGoal(0)), (int)lroundf(pounceGoal(1)),
                   (int)lroundf(riseGoal(0)), (int)lroundf(riseGoal(1)));
    Console.printf(
        "ACTION wave: amp=%.0f/%.0fmax ADC (peak-peak %.0f, ~%.1fdeg) cycles=%d cycle=%lums "
        "(actual %.1fms, total %.1fms @scale) kp=%.2f pwm=%d..%d db=%d\n",
        HS_S3B_AMP_ADC, HS_S3B_AMP_MAX_ADC, 2.0f * HS_S3B_AMP_ADC, HS_S3B_AMP_ADC / ADC_PER_DEG,
        HS_S3B_CYCLES, (unsigned long)HS_S3B_CYCLE_MS, (float)HS_S3B_CYCLE_MS / speedScale,
        (float)HS_S3B_CYCLES * (float)HS_S3B_CYCLE_MS / speedScale, HS_S3B_KP, HS_S3B_MIN_PWM,
        HS_S3B_MAX_PWM, HS_S3B_DEADBAND);
    Console.printf(
        "ACTION return: front full-turn ref=%lums kp=%.2f pwm=%d..%d trackDB=%d seatDB=%d "
        "warn=%lums | rear speed=%.0f ADC/s pwm=%d..%d db=%d\n",
        (unsigned long)HS_S4_FRONT_MS, HS_S4_FRONT_KP, HS_S4_FRONT_MIN_PWM, HS_S4_FRONT_PWM,
        HS_S4_FRONT_TRACK_DEADBAND, HS_S4_FRONT_SEAT_DEADBAND, (unsigned long)HS_S4_FRONT_WARN_MS,
        HS_S3C_SPEED, HS_S3C_MIN_PWM, HS_S3C_MAX_PWM, HS_S3C_DEADBAND);
    Console.println(
        "ACTION after RETURN: startup nearest-path homing + center-cross capture + full brake");
    Console.printf(
        "ACTION hold: arrival/static legs use PWM255 electrical brake only | soft=%d..%d "
        "maxSpan=%.0f\n",
        SOFT_ADC_MIN, SOFT_ADC_MAX, MAX_SPAN_ADC);
    Console.printf("ACTION anti-shake: approachZone=%d ADC nearPWM=%d per-leg capture=ON\n",
                   HS_TRACK_APPROACH_ZONE_ADC, HS_TRACK_NEAR_PWM);
    Console.printf(
        "ACTION guard: totalWarn=%lums (wall, no abort) stallWarnOnly=1 window=%lums move<%d "
        "pwm>=%d\n",
        (unsigned long)HS_TOTAL_MAX_MS, (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN,
        STALL_CHECK_PWM);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d stage3=%d stage4=%d (0 = stop before that "
        "stage, hold pose)\n",
        STAGE1_ON, STAGE2_ON, STAGE3_ON, STAGE4_ON);
    Console.printf("ACTION now: stage=%s scale=%.2f runLimit=%lums dtLimit=%lums wall=%lums\n",
                   actionStageName(), speedScale, (unsigned long)ACTION_RUN_MS,
                   (unsigned long)GAIT_DT_MAX_MS, (unsigned long)(millis() - hsStart));
    Console.println(
        "ACTION timing: RISE entry starts independent 3s timer | 3s -> WAVE regardless of arrival "
        "| 5 cycles -> RETURN -> homing");
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    stallReset();
    testHold = false;
    frontSeated[0] = frontSeated[1] = false;
    rearSeated[0] = rearSeated[1] = false;
    riseFrontLocked[0] = riseFrontLocked[1] = false;
    riseStartMs = 0;
    waveCenterADC[0] = waveCenterADC[1] = 0.0f;
    totalTimeoutWarned = false;
    actionRunLimitWarned = false;
    settleStableStart = 0;
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      moveStartADC[i] = (float)adc[i];
      moveGoal[i] = (float)CENTER[i];
      moveDurMs[i] = 0.0f;
      holdGoal[i] = (float)CENTER[i];
    }
    hsStart = now;
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      gStage = HS_DONE;
      stageWallStart = now;
      Console.println("TEST STOP: stage1 switch off, handstand not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    if (!STAGE2_ON || !STAGE3_ON || !STAGE4_ON) {
      Console.printf(
          "WARN: test switches not all on (stage1=%d stage2=%d stage3=%d stage4=%d); the action "
          "stops before the disabled stage\n",
          STAGE1_ON ? 1 : 0, STAGE2_ON ? 1 : 0, STAGE3_ON ? 1 : 0, STAGE4_ON ? 1 : 0);
    }
    Console.printf(
        "ACTION start: handstand S1=%.0f S2=%.0f S3Bamp=%.0f cycles=%d riseRun=%lums "
        "returnRef=%lums scale=%.2f totalMax=%lums\n",
        HS_S1_FRONT_SPAN_ADC, HS_S2_FRONT_SPAN_ADC, HS_S3B_AMP_ADC, HS_S3B_CYCLES,
        (unsigned long)HS_S2_RUN_MS, (unsigned long)HS_S4_FRONT_MS, speedScale,
        (unsigned long)HS_TOTAL_MAX_MS);
    enterHSStage(HS_S1_POUNCE, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    stageMs += (float)limitedDt * speedScale;
    if (testHold) {
      brakeAllHardware();
      return;
    }
    stallCheck(now);
    switch (gStage) {
      case HS_S1_POUNCE:
        runPounce(now);
        break;
      case HS_S12_PAUSE:
        runPause12(now);
        break;
      case HS_S2_RISE:
        runRise(now);
        break;
      case HS_S3A_REARBACK:
        runRearBack(now);
        break;
      case HS_S3B_WAVE:
        runWave(now);
        break;
      case HS_S4_RETURN:
        runReturn(now);
        break;
      case HS_SETTLE:
        runSettle(now);
        break;
      case HS_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (!totalTimeoutWarned && now - hsStart >= HS_TOTAL_MAX_MS) {
      totalTimeoutWarned = true;
      Console.println("WARN: handstand total time exceeded; continue closed-loop action");
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    gStage = HS_DONE;
    testHold = false;
    frontSeated[0] = frontSeated[1] = false;
    rearSeated[0] = rearSeated[1] = false;
    if (trailingReset) {
      Console.println("ACTION done: start startup-style homing (skip 1s power wait)");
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
