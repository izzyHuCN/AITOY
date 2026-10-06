/** FrontRollAction：前翻滚动作；参数值和阶段公式从 复位over+前翻滚over(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class FrontRollAction final : public ActionSupport {
 public:
  explicit FrontRollAction(Hardware& hardware) : ActionSupport(hardware, false) {}
  const char* name() const override {
    return "前翻滚";
  }
  ActionType type() const override {
    return ActionType::FrontRoll;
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
  const int8_t FR_FIXED_ADC_RESPONSE_SIGN[4] = {-1, +1, -1, +1};
  // 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。
  int8_t actionAdcResponseSign[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool trailingCenterCaptured[4] = {};
  // 阶段枚举；动作不调用公共复位。
  enum FRStage {
    FR_WINDUP,
    FR_WINDUP_PAUSE,
    FR_ROLL1,
    FR_PAUSE34,
    FR_ROLL2_READY,
    FR_ROLL2,
    FR_ROLL2_REAR_WAIT,
    FR_REAR_HEAD_PREHOME,
    FR_DONE
  };
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float KP_TRACK = 1.35f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int MIN_PWM = 220;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int MOVE_DEADBAND = 4;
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
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int GROUP_A_FIRST = LEG_LF;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int GROUP_A_LAST = LEG_RF;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int GROUP_B_FIRST = LEG_LB;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int GROUP_B_LAST = LEG_RB;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_HEAD = +1;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_TAIL = -1;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FR_TRAJECTORY_TRACK_DEADBAND_ADC = 12;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FR_TRAJECTORY_LOOKAHEAD_ADC = 140;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S1_A_SPAN_ADC = 650.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S1_B_SPAN_ADC = 400.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S1_SPEED_A = 4500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S1_SPEED_B = 4500.0f;
  // 本阶段独立时间倍率，必须>0；调大缩短本组轨迹，与本动作speedScale共同作用。
  float FR_S1_TIME_SCALE_A = 0.6f;
  // 本阶段独立时间倍率，必须>0；调大缩短本组轨迹，与本动作speedScale共同作用。
  float FR_S1_TIME_SCALE_B = 0.6f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FR_S1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S1_MIN_PWM = 230, FR_S1_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FR_S1_DEADBAND = 60;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_AFTER_WINDUP_PAUSE_MS = 500;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S2_A_SPAN_ADC = 2280.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S2_B_SPAN_ADC = 1935.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S2_PWM_A = 255;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S2_PWM_B = 255;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S2_SPEED_A = 4500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S2_SPEED_B = 4500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S2_APPROACH_PWM = 220;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FR_S2_DECEL_ZONE_ADC = 280;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  int FR_S2_DEADBAND_ADC = 45;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FR_S2_B_MS = 1600;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FR_S2_A_MS = 1800;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S4_A_SPAN_ADC = 1365.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S4_B_SPAN_ADC = 2500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S4_PWM_A = 255;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S4_PWM_B = 255;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S4_SPEED_A = 4500.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S4_SPEED_B = 4500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S4_APPROACH_PWM = 250;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FR_S4_DECEL_ZONE_ADC = 260;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  int FR_S4_DEADBAND_ADC = 45;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FR_S4_A_MS = 1400;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FR_S4_B_MS = 1900;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_S4_REAR_CATCHUP_MS = 200;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC = 600.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM = 190;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM = 235;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC = 240;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FR_AFTER_ROLL2_REAR_HEAD_DB_ADC = 20;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_AFTER_ROLL2_REAR_HEAD_MAX_MS = 1000;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_S4_PRE_KICK_CATCHUP_MS = 100;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_S4_PRE_KICK_PAUSE_MS = 80;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FR_S34_REAR_EXTRA_SPAN_ADC = 200.0f;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FR_S34_REAR_START_DELAY_MS = 30;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FR_S34_REAR_EXTRA_SPEED_ADC_S = 3500.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FR_S34_REAR_EXTRA_KP = 1.2f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S34_REAR_EXTRA_MIN_PWM = 190;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FR_S34_REAR_EXTRA_MAX_PWM = 235;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t FR_S34_PAUSE_MS = 100;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 0;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4095;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 4000.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float MAX_SPEED_ADC_S = 100000.0f;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t STALL_WINDOW_MS = 220;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int STALL_MOVE_MIN = 12;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int STALL_CHECK_PWM = 200;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  FRStage rStage = FR_DONE;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t stageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageMs = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long moveStartADC[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long moveGoal[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float moveDurMs[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  long rollMoveStart[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rollMoveGoal[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int rollMoveDir[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool actionTargetLocked[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float stageTrajectoryDurationMs = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  bool pause34RearStarted = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float pause34RearStageStartMs = 0.0f;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool roll2ReadyRearLocked[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool roll2ReadyBraking = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t roll2ReadyBrakeStart = 0;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rearPreHomeGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rearPreHomeCenterGoal[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rearPreHomeLocked[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int frTimeKeyTarget = 0;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  long rollADC[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int rollPrevAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool rollUnwrapReady = false;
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
  /** lerpf：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float lerpf(float a, float b, float t) {
    return a + (b - a) * clampf(t, 0.0f, 1.0f);
  }
  /** smooth：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float smooth(float x) {
    x = clampf(x, 0.0f, 1.0f);
    return x * x * (3.0f - 2.0f * x);
  }
  /** freezeActionDirections：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void freezeActionDirections() {
    for (int i = 0; i < 4; i++) {
      int fixed = FR_FIXED_ADC_RESPONSE_SIGN[i];
      actionAdcResponseSign[i] = (fixed == 1 || fixed == -1) ? fixed : learnedAdcResponseSign[i];
      if (actionAdcResponseSign[i] == 0) {
        Console.printf(
            "WARN leg=%d response unknown: set FR_FIXED_ADC_RESPONSE_SIGN[%d] to measured +1/-1; "
            "this leg brakes, other legs/stages continue\n",
            i, i);
      }
    }
  }
  /** driveActionAdcDirection：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveActionAdcDirection(int i, int desiredAdcSign, int pwm) {
    if (desiredAdcSign == 0 || pwm <= 0 || actionAdcResponseSign[i] == 0) {
      brakeLeg(i);
      return;
    }
    desiredAdcSign = desiredAdcSign > 0 ? +1 : -1;
    pwm = constrain(pwm, 0, MAX_PWM);
    int command = desiredAdcSign * actionAdcResponseSign[i] * pwm;
    adcCommand[i] = command;
    driveADC(i, command);
  }
  /** holdPosition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdPosition(int i, float goal) {
    target[i] = goal;
    brakeLeg(i);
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
    driveActionAdcDirection(i, error > 0.0f ? +1 : -1, pwm);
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
    brakeLeg(i);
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
  /** windupGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long windupGoal(int i) {
    float span = (i <= GROUP_A_LAST) ? FR_S1_A_SPAN_ADC : FR_S1_B_SPAN_ADC;
    return (long)CENTER[i] + bodyShift(i, BODY_TAIL, lroundf(span));
  }
  /** windupTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long windupTarget(int i) {
    if (moveDurMs[i] <= 0.0f)
      return moveGoal[i];
    float t = clampf(stageMs / moveDurMs[i], 0.0f, 1.0f);
    return (long)lroundf(lerpf((float)moveStartADC[i], (float)moveGoal[i], t));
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
  /** rollMovePWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int rollMovePWM(long remaining, int approachPwm, int maxPwm, int decelZone, int deadband) {
    if (remaining >= (long)decelZone || decelZone <= deadband)
      return maxPwm;
    long usable = remaining - (long)deadband;
    if (usable < 0)
      usable = 0;
    float ratio = (float)usable / (float)(decelZone - deadband);
    ratio = clampf(ratio, 0.0f, 1.0f);
    return approachPwm + (int)lroundf((float)(maxPwm - approachPwm) * ratio);
  }
  /** armRollMoveFrom：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void armRollMoveFrom(int i, long theoreticalStart, int bodyDir, long spanADC) {
    actionTargetLocked[i] = false;
    rollMoveStart[i] = theoreticalStart;
    long shift = bodyShift(i, bodyDir, spanADC);
    rollMoveGoal[i] = rollMoveStart[i] + shift;
    rollMoveDir[i] = shift >= 0 ? +1 : -1;
    target[i] = (float)rollMoveStart[i];
  }
  /** theoreticalRollTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long theoreticalRollTarget(int i) {
    float phase = stageTrajectoryDurationMs > 0.0f ? stageMs / stageTrajectoryDurationMs : 1.0f;
    phase = clampf(phase, 0.0f, 1.0f);
    return (long)lroundf(lerpf((float)rollMoveStart[i], (float)rollMoveGoal[i], phase));
  }
  /** trajectoryCommandWithLookahead：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long trajectoryCommandWithLookahead(long theory, long goal, int adcDir) {
    long command = theory + (long)adcDir * FR_TRAJECTORY_LOOKAHEAD_ADC;
    if ((goal - command) * (long)adcDir < 0)
      command = goal;
    return command;
  }
  /** trackTheoreticalRollMove：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackTheoreticalRollMove(int i, int approachPwm, int maxPwm, int decelZone) {
    long theory = theoreticalRollTarget(i);
    long command = trajectoryCommandWithLookahead(theory, rollMoveGoal[i], rollMoveDir[i]);
    target[i] = (float)command;
    long finalRemaining = (rollMoveGoal[i] - rollADC[i]) * (long)rollMoveDir[i];
    if (finalRemaining <= (long)FR_TRAJECTORY_TRACK_DEADBAND_ADC) {
      actionTargetLocked[i] = true;
    }
    if (actionTargetLocked[i]) {
      brakeLeg(i);
      return;
    }
    long lag = (command - rollADC[i]) * (long)rollMoveDir[i];
    long driveLag = std::max(lag, (long)FR_TRAJECTORY_TRACK_DEADBAND_ADC + 1L);
    int pwm =
        rollMovePWM(driveLag, approachPwm, maxPwm, decelZone, FR_TRAJECTORY_TRACK_DEADBAND_ADC);
    driveActionAdcDirection(i, rollMoveDir[i], pwm);
  }
  /** trackOneWayTheory：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackOneWayTheory(int i, long theory, long segmentGoal, int adcDir, float kp, int minPwm,
                         int maxPwm, int deadband) {
    long command = trajectoryCommandWithLookahead(theory, segmentGoal, adcDir);
    target[i] = (float)command;
    long finalRemaining = (segmentGoal - rollADC[i]) * (long)adcDir;
    if (finalRemaining <= (long)deadband) {
      actionTargetLocked[i] = true;
    }
    if (actionTargetLocked[i]) {
      brakeLeg(i);
      return;
    }
    long lag = (command - rollADC[i]) * (long)adcDir;
    long driveLag = std::max(lag, 0L);
    int pwm = constrain((int)(kp * (float)driveLag), minPwm, maxPwm);
    driveActionAdcDirection(i, adcDir, pwm);
  }
  /** trajectoryDurationMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float trajectoryDurationMs(float spanADC, float speedADCPerSec) {
    if (speedADCPerSec <= 0.0f)
      return 0.0f;
    return 1000.0f * fabsf(spanADC) / speedADCPerSec;
  }
  /** lockLegCont：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void lockLegCont(int i, long goal) {
    target[i] = (float)goal;
    brakeLeg(i);
  }
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = 0;
      stallFlag[i] = false;
    }
  }
  /** checkStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      stallT0[i] = now;
      stallAdc[i] = rollADC[i];
      return false;
    }
    if (stallT0[i] == 0) {
      stallT0[i] = now;
      stallAdc[i] = rollADC[i];
      return false;
    }
    if (now - stallT0[i] >= STALL_WINDOW_MS) {
      if (longAbs(rollADC[i] - stallAdc[i]) < (long)STALL_MOVE_MIN)
        return true;
      stallT0[i] = now;
      stallAdc[i] = rollADC[i];
    }
    return false;
  }
  /** stallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkStall(i, now) && !stallFlag[i]) {
        stallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d rollADC=%ld)\n", i, electricalPWM[i], rollADC[i]);
      }
    }
  }
  /** frStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* frStageName(FRStage s) {
    switch (s) {
      case FR_WINDUP:
        return "WINDUP";
      case FR_WINDUP_PAUSE:
        return "WINDUP_PAUSE";
      case FR_ROLL1:
        return "ROLL1";
      case FR_PAUSE34:
        return "PAUSE34";
      case FR_ROLL2_READY:
        return "ROLL2_READY";
      case FR_ROLL2:
        return "ROLL2";
      case FR_ROLL2_REAR_WAIT:
        return "ROLL2_REAR_WAIT";
      case FR_REAR_HEAD_PREHOME:
        return "REAR_HEAD_PREHOME";
      default:
        return "DONE";
    }
  }
  /** enterFRStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterFRStage(FRStage s, uint32_t now) {
    rStage = s;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++) {
      moveStartADC[i] = rollADC[i];
    }
    switch (s) {
      case FR_WINDUP:
        for (int i = 0; i < 4; i++) {
          actionTargetLocked[i] = false;
          moveGoal[i] = windupGoal(i);
          float speed = (i <= GROUP_A_LAST) ? FR_S1_SPEED_A : FR_S1_SPEED_B;
          float timeScale = (i <= GROUP_A_LAST) ? FR_S1_TIME_SCALE_A : FR_S1_TIME_SCALE_B;
          if (timeScale <= 0.0f)
            timeScale = 1.0f;
          moveDurMs[i] =
              1000.0f * fabsf((float)(moveGoal[i] - moveStartADC[i])) / speed / timeScale;
        }
        {
          float aMotion = std::max(moveDurMs[LEG_LF], moveDurMs[LEG_RF]);
          float bMotion = std::max(moveDurMs[LEG_LB], moveDurMs[LEG_RB]);
          stageTrajectoryDurationMs = std::max(aMotion, bMotion);
          moveDurMs[LEG_LF] = moveDurMs[LEG_RF] = stageTrajectoryDurationMs;
          moveDurMs[LEG_LB] = moveDurMs[LEG_RB] = stageTrajectoryDurationMs;
        }
        Console.printf("ACTION stage: WINDUP independent theoretical trajectory %.0fms\n",
                       stageTrajectoryDurationMs);
        break;
      default:
        break;
    }
  }
  /** kickRoll1：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void kickRoll1(uint32_t now) {
    rStage = FR_ROLL1;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      armRollMoveFrom(i, moveGoal[i], BODY_HEAD, lroundf(FR_S2_A_SPAN_ADC));
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      armRollMoveFrom(i, moveGoal[i], BODY_TAIL, lroundf(FR_S2_B_SPAN_ADC));
    }
    float aMs = trajectoryDurationMs(FR_S2_A_SPAN_ADC, FR_S2_SPEED_A);
    float bMs = trajectoryDurationMs(FR_S2_B_SPAN_ADC, FR_S2_SPEED_B);
    stageTrajectoryDurationMs = std::max(aMs, bMs);
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S2_APPROACH_PWM, FR_S2_PWM_A, FR_S2_DECEL_ZONE_ADC);
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S2_APPROACH_PWM, FR_S2_PWM_B, FR_S2_DECEL_ZONE_ADC);
    }
  }
  /** beginWindupPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginWindupPause(uint32_t now) {
    rStage = FR_WINDUP_PAUSE;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++)
      brakeLeg(i);
    Console.printf("ACTION stage: WINDUP_PAUSE hard brake %lums\n",
                   (unsigned long)FR_AFTER_WINDUP_PAUSE_MS);
  }
  /** runWindup：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWindup(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      long theory = windupTarget(i);
      int dir = HEAD_SIGN[i] * BODY_TAIL;
      trackOneWayTheory(i, theory, moveGoal[i], dir, FR_S1_KP, FR_S1_MIN_PWM, FR_S1_MAX_PWM,
                        FR_TRAJECTORY_TRACK_DEADBAND_ADC);
    }
    if (stageMs < stageTrajectoryDurationMs)
      return;
    if (FR_AFTER_WINDUP_PAUSE_MS == 0) {
      kickRoll1(now);
      Console.println("ACTION stage: ROLL1 (continuous theoretical ADC trajectory)");
    } else {
      beginWindupPause(now);
    }
  }
  /** runWindupPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWindupPause(uint32_t now) {
    for (int i = 0; i < 4; i++)
      brakeLeg(i);
    if (now - stageWallStart < FR_AFTER_WINDUP_PAUSE_MS)
      return;
    kickRoll1(now);
    Console.println("ACTION stage: ROLL1 after WINDUP pause");
  }
  /** beginPause34：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginPause34(uint32_t now) {
    rStage = FR_PAUSE34;
    stageWallStart = now;
    stageMs = 0.0f;
    pause34RearStarted = false;
    pause34RearStageStartMs = 0.0f;
    stallReset();
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      brakeLeg(i);
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      long rearStart = rollMoveGoal[i];
      armRollMoveFrom(i, rearStart, BODY_TAIL, lroundf(FR_S34_REAR_EXTRA_SPAN_ADC));
      if (FR_S34_REAR_EXTRA_SPAN_ADC <= 0.0f) {
        brakeLeg(i);
      } else {
        electric(i, 0);
        adcCommand[i] = 0;
      }
    }
    float rearMoveMs =
        trajectoryDurationMs(FR_S34_REAR_EXTRA_SPAN_ADC, FR_S34_REAR_EXTRA_SPEED_ADC_S);
    stageTrajectoryDurationMs = std::max((float)FR_S34_PAUSE_MS, rearMoveMs);
  }
  /** runFRRoll1：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runFRRoll1(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S2_APPROACH_PWM, FR_S2_PWM_A, FR_S2_DECEL_ZONE_ADC);
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S2_APPROACH_PWM, FR_S2_PWM_B, FR_S2_DECEL_ZONE_ADC);
    }
    if (stageMs < stageTrajectoryDurationMs)
      return;
    beginPause34(now);
    Console.printf(
        "ACTION stage: PAUSE34 front brake 255, rear coast %lums then extra tail %.0f ADC\n",
        (unsigned long)FR_S34_REAR_START_DELAY_MS, FR_S34_REAR_EXTRA_SPAN_ADC);
  }
  /** beginRoll2：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginRoll2(uint32_t now) {
    long nextStart[4];
    for (int i = 0; i < 4; i++)
      nextStart[i] = rollMoveGoal[i];
    rStage = FR_ROLL2;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      armRollMoveFrom(i, nextStart[i], BODY_TAIL, lroundf(FR_S4_A_SPAN_ADC));
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      armRollMoveFrom(i, nextStart[i], BODY_HEAD, lroundf(FR_S4_B_SPAN_ADC));
    }
    float aMs = trajectoryDurationMs(FR_S4_A_SPAN_ADC, FR_S4_SPEED_A);
    float bMs = trajectoryDurationMs(FR_S4_B_SPAN_ADC, FR_S4_SPEED_B);
    stageTrajectoryDurationMs = std::max(aMs, bMs);
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S4_APPROACH_PWM, FR_S4_PWM_A, FR_S4_DECEL_ZONE_ADC);
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S4_APPROACH_PWM, FR_S4_PWM_B, FR_S4_DECEL_ZONE_ADC);
    }
  }
  /** trackRoll2ReadyRear：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackRoll2ReadyRear(int i) {
    target[i] = (float)rollMoveGoal[i];
    long remaining = (rollMoveGoal[i] - rollADC[i]) * (long)rollMoveDir[i];
    if (actionTargetLocked[i] || FR_S34_REAR_EXTRA_SPAN_ADC <= 0.0f ||
        remaining <= (long)FR_TRAJECTORY_TRACK_DEADBAND_ADC) {
      roll2ReadyRearLocked[i] = true;
    }
    if (roll2ReadyRearLocked[i]) {
      brakeLeg(i);
      return;
    }
    trackOneWayTheory(i, rollMoveGoal[i], rollMoveGoal[i], rollMoveDir[i], FR_S34_REAR_EXTRA_KP,
                      FR_S34_REAR_EXTRA_MIN_PWM, FR_S34_REAR_EXTRA_MAX_PWM,
                      FR_TRAJECTORY_TRACK_DEADBAND_ADC);
  }
  /** runRoll2Ready：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRoll2Ready(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++)
      brakeLeg(i);
    if (!roll2ReadyBraking) {
      if (now - stageWallStart < FR_S4_PRE_KICK_CATCHUP_MS) {
        for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++)
          trackRoll2ReadyRear(i);
        return;
      }
      for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++)
        roll2ReadyRearLocked[i] = true;
      brakeAllHardware();
      roll2ReadyBraking = true;
      roll2ReadyBrakeStart = now;
    }
    brakeAllHardware();
    if (now - roll2ReadyBrakeStart < FR_S4_PRE_KICK_PAUSE_MS)
      return;
    beginRoll2(now);
    Console.println("ACTION stage: ROLL2 after pre-kick hard-brake pause");
  }
  /** beginRoll2Ready：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginRoll2Ready(uint32_t now) {
    rStage = FR_ROLL2_READY;
    stageWallStart = now;
    stageMs = 0.0f;
    roll2ReadyBraking = false;
    roll2ReadyBrakeStart = 0;
    stallReset();
    for (int i = 0; i < 4; i++)
      roll2ReadyRearLocked[i] = false;
    Console.printf("ACTION stage: ROLL2_READY catchup=%lums hardBrake=%lums\n",
                   (unsigned long)FR_S4_PRE_KICK_CATCHUP_MS,
                   (unsigned long)FR_S4_PRE_KICK_PAUSE_MS);
    runRoll2Ready(now);
  }
  /** runFRPause34：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runFRPause34(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      brakeLeg(i);
    }
    if (!pause34RearStarted) {
      if (now - stageWallStart < FR_S34_REAR_START_DELAY_MS) {
        for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
          if (FR_S34_REAR_EXTRA_SPAN_ADC <= 0.0f) {
            brakeLeg(i);
          } else {
            electric(i, 0);
            adcCommand[i] = 0;
          }
        }
        return;
      }
      pause34RearStarted = true;
      pause34RearStageStartMs = stageMs;
      Console.printf("PAUSE34 rear movement starts after %lums coast\n",
                     (unsigned long)FR_S34_REAR_START_DELAY_MS);
    }
    float rearElapsedMs = stageMs - pause34RearStageStartMs;
    if (rearElapsedMs < 0.0f)
      rearElapsedMs = 0.0f;
    float rearMoveMs =
        trajectoryDurationMs(FR_S34_REAR_EXTRA_SPAN_ADC, FR_S34_REAR_EXTRA_SPEED_ADC_S);
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      if (FR_S34_REAR_EXTRA_SPAN_ADC <= 0.0f || rearMoveMs <= 0.0f || rearElapsedMs >= rearMoveMs) {
        brakeLeg(i);
        continue;
      }
      float phase = clampf(rearElapsedMs / rearMoveMs, 0.0f, 1.0f);
      long theory = (long)lroundf(lerpf((float)rollMoveStart[i], (float)rollMoveGoal[i], phase));
      trackOneWayTheory(i, theory, rollMoveGoal[i], rollMoveDir[i], FR_S34_REAR_EXTRA_KP,
                        FR_S34_REAR_EXTRA_MIN_PWM, FR_S34_REAR_EXTRA_MAX_PWM,
                        FR_TRAJECTORY_TRACK_DEADBAND_ADC);
    }
    if (rearElapsedMs < stageTrajectoryDurationMs)
      return;
    beginRoll2Ready(now);
  }
  /** trackRearToRoll2Goal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackRearToRoll2Goal(int i) {
    target[i] = (float)rollMoveGoal[i];
    long remaining = (rollMoveGoal[i] - rollADC[i]) * (long)rollMoveDir[i];
    if (remaining <= (long)FR_TRAJECTORY_TRACK_DEADBAND_ADC) {
      actionTargetLocked[i] = true;
    }
    if (actionTargetLocked[i]) {
      brakeLeg(i);
      return;
    }
    int pwm = rollMovePWM(remaining, FR_S4_APPROACH_PWM, FR_S4_PWM_B, FR_S4_DECEL_ZONE_ADC,
                          FR_TRAJECTORY_TRACK_DEADBAND_ADC);
    driveActionAdcDirection(i, rollMoveDir[i], pwm);
  }
  /** beginRoll2RearWait：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginRoll2RearWait(uint32_t now) {
    rStage = FR_ROLL2_REAR_WAIT;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++)
      brakeLeg(i);
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackRearToRoll2Goal(i);
    }
    Console.printf("ACTION stage: ROLL2_REAR_WAIT %lums, rear legs catch up independently\n",
                   (unsigned long)FR_S4_REAR_CATCHUP_MS);
  }
  /** runRoll2RearWait：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRoll2RearWait(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++)
      brakeLeg(i);
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackRearToRoll2Goal(i);
    }
    if (now - stageWallStart < FR_S4_REAR_CATCHUP_MS)
      return;
    beginRearHeadPreHome(now);
  }
  /** finishRearHeadPreHome：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void finishRearHeadPreHome() {
    finishAction(true);
  }
  /** trackRearHeadPreHome：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackRearHeadPreHome(int i) {
    if (rearPreHomeLocked[i]) {
      brakeLeg(i);
      return;
    }
    int dir = HEAD_SIGN[i] * BODY_HEAD;
    long centerRemaining = (rearPreHomeCenterGoal[i] - rollADC[i]) * (long)dir;
    int centerDistance = circularAbsoluteDistance(adc[i], CENTER[i]);
    if (centerRemaining <= 0 || centerDistance <= START_ACCEPT_DB) {
      trailingCenterCaptured[i] = true;
      rearPreHomeLocked[i] = true;
      target[i] = (float)rearPreHomeCenterGoal[i];
      brakeLeg(i);
      return;
    }
    target[i] = (float)rearPreHomeGoal[i];
    long remaining = (rearPreHomeGoal[i] - rollADC[i]) * (long)dir;
    if (remaining <= FR_AFTER_ROLL2_REAR_HEAD_DB_ADC) {
      rearPreHomeLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int pwm =
        rollMovePWM(remaining, FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM, FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM,
                    FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC, FR_AFTER_ROLL2_REAR_HEAD_DB_ADC);
    driveActionAdcDirection(i, dir, pwm);
  }
  /** runRearHeadPreHome：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRearHeadPreHome(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++)
      brakeLeg(i);
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++)
      trackRearHeadPreHome(i);
    bool bothLocked = rearPreHomeLocked[LEG_LB] && rearPreHomeLocked[LEG_RB];
    bool timedOut = now - stageWallStart >= FR_AFTER_ROLL2_REAR_HEAD_MAX_MS;
    if (!bothLocked && !timedOut)
      return;
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      int error = circularCenterError(i, adc[i]);
      int nearest = chooseNearestAdcSign(i, error);
      if (!trailingCenterCaptured[i] && nearest != 0 && nearest != HEAD_SIGN[i] * BODY_HEAD) {
        Console.printf(
            "WARN prehome leg=%d nearest is tail-side; increase rear head span or check actual "
            "motion\n",
            i);
      }
      if (timedOut && !rearPreHomeLocked[i]) {
        Console.printf("WARN prehome timeout leg=%d: continue nearest reset from actual ADC=%d\n",
                       i, adc[i]);
      }
    }
    finishRearHeadPreHome();
  }
  /** beginRearHeadPreHome：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginRearHeadPreHome(uint32_t now) {
    rStage = FR_REAR_HEAD_PREHOME;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++)
      trailingCenterCaptured[i] = false;
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++)
      brakeLeg(i);
    long requested = lroundf(FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC);
    requested = std::max(0L, std::min(requested, (long)MAX_SPAN_ADC));
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      int dir = HEAD_SIGN[i] * BODY_HEAD;
      int current = normalizeADC((int)(rollADC[i] % ADC_PERIOD));
      int distanceToCenter = normalizeADC((CENTER[i] - current) * dir);
      rearPreHomeCenterGoal[i] = rollADC[i] + (long)dir * distanceToCenter;
      long travel = std::min(requested, (long)distanceToCenter);
      rearPreHomeGoal[i] = rollADC[i] + (long)dir * travel;
      rearPreHomeLocked[i] = requested == 0;
      if (circularAbsoluteDistance(adc[i], CENTER[i]) <= START_ACCEPT_DB) {
        trailingCenterCaptured[i] = true;
        rearPreHomeLocked[i] = true;
      }
    }
    runRearHeadPreHome(now);
  }
  /** runFRRoll2：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runFRRoll2(uint32_t now) {
    for (int i = GROUP_A_FIRST; i <= GROUP_A_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S4_APPROACH_PWM, FR_S4_PWM_A, FR_S4_DECEL_ZONE_ADC);
    }
    for (int i = GROUP_B_FIRST; i <= GROUP_B_LAST; i++) {
      trackTheoreticalRollMove(i, FR_S4_APPROACH_PWM, FR_S4_PWM_B, FR_S4_DECEL_ZONE_ADC);
    }
    if (stageMs < stageTrajectoryDurationMs)
      return;
    beginRoll2RearWait(now);
    if (FR_S4_REAR_CATCHUP_MS == 0)
      runRoll2RearWait(now);
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return frStageName(rStage);
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN || CENTER[i] > SOFT_ADC_MAX)
        return false;
    }
    for (int i = 0; i < 4; i++) {
      if (FR_FIXED_ADC_RESPONSE_SIGN[i] < -1 || FR_FIXED_ADC_RESPONSE_SIGN[i] > 1)
        return false;
    }
    if (FR_TRAJECTORY_TRACK_DEADBAND_ADC <= 0 || FR_TRAJECTORY_TRACK_DEADBAND_ADC > 300)
      return false;
    if (FR_TRAJECTORY_LOOKAHEAD_ADC <= FR_TRAJECTORY_TRACK_DEADBAND_ADC ||
        FR_TRAJECTORY_LOOKAHEAD_ADC > 1000)
      return false;
    if (!isfinite(FR_S1_A_SPAN_ADC) || FR_S1_A_SPAN_ADC < 0.0f || FR_S1_A_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S1_B_SPAN_ADC) || FR_S1_B_SPAN_ADC < 0.0f || FR_S1_B_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S1_SPEED_A) || FR_S1_SPEED_A <= 0.0f || FR_S1_SPEED_A > MAX_SPEED_ADC_S)
      return false;
    if (!isfinite(FR_S1_SPEED_B) || FR_S1_SPEED_B <= 0.0f || FR_S1_SPEED_B > MAX_SPEED_ADC_S)
      return false;
    if (FR_S1_KP <= 0.0f || FR_S1_MIN_PWM <= 0 || FR_S1_MIN_PWM > FR_S1_MAX_PWM ||
        FR_S1_MAX_PWM > MAX_PWM)
      return false;
    if (FR_S1_DEADBAND < 0)
      return false;
    if (FR_S2_PWM_A < 100 || FR_S2_PWM_A > MAX_PWM || FR_S2_PWM_B < 100 || FR_S2_PWM_B > MAX_PWM)
      return false;
    if (FR_S4_PWM_A < 100 || FR_S4_PWM_A > MAX_PWM || FR_S4_PWM_B < 100 || FR_S4_PWM_B > MAX_PWM)
      return false;
    if (!isfinite(FR_S2_A_SPAN_ADC) || FR_S2_A_SPAN_ADC < 50.0f || FR_S2_A_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S2_B_SPAN_ADC) || FR_S2_B_SPAN_ADC < 50.0f || FR_S2_B_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S4_A_SPAN_ADC) || FR_S4_A_SPAN_ADC < 50.0f || FR_S4_A_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S4_B_SPAN_ADC) || FR_S4_B_SPAN_ADC < 50.0f || FR_S4_B_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S2_SPEED_A) || FR_S2_SPEED_A <= 0.0f || FR_S2_SPEED_A > MAX_SPEED_ADC_S)
      return false;
    if (!isfinite(FR_S2_SPEED_B) || FR_S2_SPEED_B <= 0.0f || FR_S2_SPEED_B > MAX_SPEED_ADC_S)
      return false;
    if (!isfinite(FR_S4_SPEED_A) || FR_S4_SPEED_A <= 0.0f || FR_S4_SPEED_A > MAX_SPEED_ADC_S)
      return false;
    if (!isfinite(FR_S4_SPEED_B) || FR_S4_SPEED_B <= 0.0f || FR_S4_SPEED_B > MAX_SPEED_ADC_S)
      return false;
    if (FR_S2_APPROACH_PWM <= 0 || FR_S2_APPROACH_PWM > FR_S2_PWM_A ||
        FR_S2_APPROACH_PWM > FR_S2_PWM_B)
      return false;
    if (FR_S4_APPROACH_PWM <= 0 || FR_S4_APPROACH_PWM > FR_S4_PWM_A ||
        FR_S4_APPROACH_PWM > FR_S4_PWM_B)
      return false;
    if (FR_S2_DEADBAND_ADC < 5 || FR_S2_DEADBAND_ADC >= FR_S2_DECEL_ZONE_ADC)
      return false;
    if (FR_S4_DEADBAND_ADC < 5 || FR_S4_DEADBAND_ADC >= FR_S4_DECEL_ZONE_ADC)
      return false;
    if (!isfinite(FR_S34_REAR_EXTRA_SPAN_ADC) || FR_S34_REAR_EXTRA_SPAN_ADC < 0.0f ||
        FR_S34_REAR_EXTRA_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (!isfinite(FR_S34_REAR_EXTRA_SPEED_ADC_S) || FR_S34_REAR_EXTRA_SPEED_ADC_S <= 0.0f ||
        FR_S34_REAR_EXTRA_SPEED_ADC_S > MAX_SPEED_ADC_S)
      return false;
    if (!isfinite(FR_S34_REAR_EXTRA_KP) || FR_S34_REAR_EXTRA_KP <= 0.0f)
      return false;
    if (FR_S34_REAR_EXTRA_MIN_PWM <= 0 || FR_S34_REAR_EXTRA_MIN_PWM > FR_S34_REAR_EXTRA_MAX_PWM ||
        FR_S34_REAR_EXTRA_MAX_PWM > MAX_PWM)
      return false;
    if (FR_S34_REAR_START_DELAY_MS > 500)
      return false;
    if (FR_S2_A_MS < 50 || FR_S2_A_MS > 3000 || FR_S2_B_MS < 50 || FR_S2_B_MS > 3000)
      return false;
    if (FR_S4_A_MS < 50 || FR_S4_A_MS > 3000 || FR_S4_B_MS < 50 || FR_S4_B_MS > 3000)
      return false;
    if (FR_S34_PAUSE_MS > 3000)
      return false;
    if (FR_AFTER_WINDUP_PAUSE_MS > 5000)
      return false;
    if (FR_S4_REAR_CATCHUP_MS > 5000)
      return false;
    if (!isfinite(FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC) || FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC < 0.0f ||
        FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC > MAX_SPAN_ADC)
      return false;
    if (FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM <= 0 ||
        FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM > FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM ||
        FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM > MAX_PWM)
      return false;
    if (FR_AFTER_ROLL2_REAR_HEAD_DB_ADC <= 0 ||
        FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC <= FR_AFTER_ROLL2_REAR_HEAD_DB_ADC)
      return false;
    if (FR_AFTER_ROLL2_REAR_HEAD_MAX_MS == 0 || FR_AFTER_ROLL2_REAR_HEAD_MAX_MS > 5000)
      return false;
    if (FR_S4_PRE_KICK_CATCHUP_MS > 5000 || FR_S4_PRE_KICK_PAUSE_MS > 5000)
      return false;
    if (!isfinite(FR_S1_TIME_SCALE_A) || FR_S1_TIME_SCALE_A < 0.3f || FR_S1_TIME_SCALE_A > 3.0f)
      return false;
    if (!isfinite(FR_S1_TIME_SCALE_B) || FR_S1_TIME_SCALE_B < 0.3f || FR_S1_TIME_SCALE_B > 3.0f)
      return false;
    for (int i = 0; i < 4; i++) {
      long goal = windupGoal(i);
      if (goal < SOFT_ADC_MIN || goal > SOFT_ADC_MAX)
        return false;
    }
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
    return true;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION fixed response: manual=%d,%d,%d,%d frozen=%d,%d,%d,%d (no action learning/probe)\n",
        FR_FIXED_ADC_RESPONSE_SIGN[0], FR_FIXED_ADC_RESPONSE_SIGN[1], FR_FIXED_ADC_RESPONSE_SIGN[2],
        FR_FIXED_ADC_RESPONSE_SIGN[3], actionAdcResponseSign[0], actionAdcResponseSign[1],
        actionAdcResponseSign[2], actionAdcResponseSign[3]);
    Console.printf(
        "ACTION windup: aSpan=%.0f bSpan=%.0f ADC | speedA=%.0f speedB=%.0f ADC/s no-lead "
        "timeScaleA=%.2f timeScaleB=%.2f (internal time target=%s)\n",
        FR_S1_A_SPAN_ADC, FR_S1_B_SPAN_ADC, FR_S1_SPEED_A, FR_S1_SPEED_B, FR_S1_TIME_SCALE_A,
        FR_S1_TIME_SCALE_B, (frTimeKeyTarget == 0) ? "A" : ((frTimeKeyTarget == 1) ? "B" : "A+B"));
    Console.printf("ACTION windup goals: LF=%ld RF=%ld LB=%ld RB=%ld | kp=%.2f pwm=%d..%d db=%d\n",
                   windupGoal(LEG_LF), windupGoal(LEG_RF), windupGoal(LEG_LB), windupGoal(LEG_RB),
                   FR_S1_KP, FR_S1_MIN_PWM, FR_S1_MAX_PWM, FR_S1_DEADBAND);
    Console.printf("ACTION windup actual-ms@scale%.2f: a=%.0f b=%.0f\n", speedScale,
                   1000.0f * FR_S1_A_SPAN_ADC / FR_S1_SPEED_A / speedScale / FR_S1_TIME_SCALE_A,
                   1000.0f * FR_S1_B_SPAN_ADC / FR_S1_SPEED_B / speedScale / FR_S1_TIME_SCALE_B);
    Console.printf("ACTION after-windup pause: %lums wall time, all legs hard brake 255\n",
                   (unsigned long)FR_AFTER_WINDUP_PAUSE_MS);
    Console.printf(
        "ACTION independent trajectory: trackDB=%d lookahead=%d ADC | no ahead wait | final "
        "reset=shared nearest path\n",
        FR_TRAJECTORY_TRACK_DEADBAND_ADC, FR_TRAJECTORY_LOOKAHEAD_ADC);
    Console.printf(
        "ACTION roll1 trajectory: aSpan=%.0f speed=%.0f head-side pwm=%d | bSpan=%.0f speed=%.0f "
        "tail-side pwm=%d | common=%.0fms approach=%d decel=%d\n",
        FR_S2_A_SPAN_ADC, FR_S2_SPEED_A, FR_S2_PWM_A, FR_S2_B_SPAN_ADC, FR_S2_SPEED_B, FR_S2_PWM_B,
        std::max(trajectoryDurationMs(FR_S2_A_SPAN_ADC, FR_S2_SPEED_A),
                 trajectoryDurationMs(FR_S2_B_SPAN_ADC, FR_S2_SPEED_B)),
        FR_S2_APPROACH_PWM, FR_S2_DECEL_ZONE_ADC);
    Console.printf(
        "ACTION pause34: front brake 255 | rear coast=%lums | rear extra tail=%.0f ADC speed=%.0f "
        "ADC/s pwm=%d..%d kp=%.2f | minPause=%lums\n",
        (unsigned long)FR_S34_REAR_START_DELAY_MS, FR_S34_REAR_EXTRA_SPAN_ADC,
        FR_S34_REAR_EXTRA_SPEED_ADC_S, FR_S34_REAR_EXTRA_MIN_PWM, FR_S34_REAR_EXTRA_MAX_PWM,
        FR_S34_REAR_EXTRA_KP, (unsigned long)FR_S34_PAUSE_MS);
    Console.printf(
        "ACTION rear head prehome: span=%.0f ADC pwm=%d..%d decel=%d db=%d max=%lums; then nearest "
        "reset\n",
        FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC, FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM,
        FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM, FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC,
        FR_AFTER_ROLL2_REAR_HEAD_DB_ADC, (unsigned long)FR_AFTER_ROLL2_REAR_HEAD_MAX_MS);
    Console.printf(
        "ACTION roll2 pre-kick: rear catchup=%lums then all legs hard brake=%lums (wall time)\n",
        (unsigned long)FR_S4_PRE_KICK_CATCHUP_MS, (unsigned long)FR_S4_PRE_KICK_PAUSE_MS);
    Console.printf(
        "ACTION roll2 trajectory: aSpan=%.0f speed=%.0f tail-side pwm=%d | bSpan=%.0f speed=%.0f "
        "head-side pwm=%d | common=%.0fms approach=%d decel=%d\n",
        FR_S4_A_SPAN_ADC, FR_S4_SPEED_A, FR_S4_PWM_A, FR_S4_B_SPAN_ADC, FR_S4_SPEED_B, FR_S4_PWM_B,
        std::max(trajectoryDurationMs(FR_S4_A_SPAN_ADC, FR_S4_SPEED_A),
                 trajectoryDurationMs(FR_S4_B_SPAN_ADC, FR_S4_SPEED_B)),
        FR_S4_APPROACH_PWM, FR_S4_DECEL_ZONE_ADC);
    Console.printf(
        "ACTION roll2 rear catch-up: %lums wall time; reached rear brakes, lagging rear keeps "
        "original direction\n",
        (unsigned long)FR_S4_REAR_CATCHUP_MS);
    Console.printf(
        "ACTION guard: automatic aborts disabled | stall is log-only | stallWindow=%lums "
        "stallMove<%d stallPwm>=%d soft=%d..%d\n",
        (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN, STALL_CHECK_PWM, SOFT_ADC_MIN,
        SOFT_ADC_MAX);
    Console.printf(
        "ACTION now: stage=%s scale=%.2f rollADC=%ld,%ld,%ld,%ld stageMs=%.0f wall=%lums\n",
        actionStageName(), speedScale, rollADC[LEG_LF], rollADC[LEG_RF], rollADC[LEG_LB],
        rollADC[LEG_RB], stageMs, (unsigned long)(millis() - stageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    freezeActionDirections();
    initRollAdc();
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)rollADC[i];
      moveStartADC[i] = rollADC[i];
      moveGoal[i] = rollADC[i];
      trailingCenterCaptured[i] = false;
      rearPreHomeLocked[i] = false;
    }
    setState(ST_ACTING, now);
    Console.printf(
        "ACTION start: fixed direction front roll; aSpan=%.0f bSpan=%.0f scale=%.2f; automatic "
        "aborts disabled\n",
        FR_S1_A_SPAN_ADC, FR_S1_B_SPAN_ADC, speedScale);
    enterFRStage(FR_WINDUP, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    stageMs += (float)limitedDt * speedScale;
    updateRollAdc();
    stallCheck(now);
    switch (rStage) {
      case FR_WINDUP:
        runWindup(now);
        break;
      case FR_WINDUP_PAUSE:
        runWindupPause(now);
        break;
      case FR_ROLL1:
        runFRRoll1(now);
        break;
      case FR_PAUSE34:
        runFRPause34(now);
        break;
      case FR_ROLL2_READY:
        runRoll2Ready(now);
        break;
      case FR_ROLL2:
        runFRRoll2(now);
        break;
      case FR_ROLL2_REAR_WAIT:
        runRoll2RearWait(now);
        break;
      case FR_REAR_HEAD_PREHOME:
        runRearHeadPreHome(now);
        break;
      case FR_DONE:
        brakeAllHardware();
        break;
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    rStage = FR_DONE;
    rollUnwrapReady = false;
    stallReset();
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
