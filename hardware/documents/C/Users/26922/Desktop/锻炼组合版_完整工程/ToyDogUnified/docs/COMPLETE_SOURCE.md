> 已直接合并到本工程目录：左右翻滚后支撑腿600 ADC、动作内全部超时告警取消，保持完整镜像。该目录本地蛙跳前腿抬幅600 ADC原样保留。本次仅合并源码，未重新编译固件；旧编译与全量测试记录对应此前蛙跳300 ADC版本。

# 当前完整工程源码：左右翻滚后腿加长、超时静默

以本工程src和ToyDogUnified.ino编译。当前行为见roll_rear_extended_silent.md；保留最新蛙跳小抬腿与倒立同步调参。LocalSecrets.h不在此文本中展示。

## ToyDogUnified.ino

````cpp
/** 工程入口占位。Arduino会编译src/main.cpp及src子目录，勿在此添加第二个setup/loop。 */
````

## build_opt.h

````cpp
-std=gnu++17
-fno-rtti
-fno-exceptions
````

## partitions.csv

````cpp
# 4MB双OTA槽。无文件系统，动作与参数均编译进固件；不得选Huge APP/No OTA。
# Name, Type, SubType, Offset, Size, Flags
nvs,data,nvs,0x9000,0x5000,
otadata,data,ota,0xe000,0x2000,
app0,app,ota_0,0x10000,0x1F0000,
app1,app,ota_1,0x200000,0x1F0000,
coredump,data,coredump,0x3F0000,0x10000,
````

## src/actions/ActionSupport.h

````cpp
/** ActionSupport：迁移动作共用硬件门面与完成标记。
 * 旧动作命令通过sourceMotorDir转成基准命令，保证相同u的实际电气PWM不变。
 * 不包含任何复位函数；结束/取消只停止输出，由ActionManager调用ResetService。
 */
#pragma once
#include "IAction.h"
#include "LegTimePlan.h"
#include "TimedLegProgram.h"
#include "../hardware/HardwareAccess.h"
#include <cmath>
#include <algorithm>
using std::isfinite;
class ActionSupport : public IAction, protected HardwareAccess {
  friend struct TimeControlProbe;
 public:
  explicit ActionSupport(Hardware& hardware, bool oldDirection = false)
      : HardwareAccess(hardware), oldProfile(oldDirection) {}
  bool isFinished() const override {
    return finished;
  }
  bool isFault() const override {
    return fault;
  }
  void cancel() override {
    brakeAllHardware();
    finished = true;
    cancelled = true;
  }

 protected:
  bool finished = true, fault = false, cancelled = false;
  LegTimePlan legTime[4];
  // Default is exactly the timed plan. Greeting alone overrides rear holding;
  // its feedback never affects advance(), the front legs or other actions.
  virtual int timedLegCommand(TimedLegProgram& program, int i, uint32_t now,
                              float wall, float speed) {
    (void)now;
    return program.stages[program.index].legs[i].command(wall,program.motionElapsed,speed);
  }
  // Used only by the eight special actions. Walking/turning do not call it.
  void outputTimedProgram(TimedLegProgram& timedProgram, uint32_t now, float speed) {
    if (timedProgram.index >= timedProgram.count || timedProgram.holding) {
      brakeAllHardware();
      return;
    }
    const auto& stage = timedProgram.stages[timedProgram.index];
    const float wall = float(uint32_t(now-timedProgram.wallStart));
    for (int i=0;i<4;++i) {
      const auto& plan = stage.legs[i];
      legTime[i].route = plan.direction; // Diagnostic direction; never read by execution.
      const int command = timedLegCommand(timedProgram,i,now,wall,speed);
      if (plan.shape == TimedLegProgram::Coast && wall < plan.coastDelay) {
        electric(i,0);
        adcCommand[i]=0;
      } else if (command == 0) {
        brakeLeg(i);
      } else {
        // Fixed wiring polarity, identical to the original front/back-roll mapping.
        HardwareAccess::driveADC(i, command*BoardConfig::HOME_ADC_RESPONSE_SIGN[i]);
        adcCommand[i]=command;
      }
    }
  }
  void updateTimedProgram(TimedLegProgram& timedProgram, uint32_t now, uint32_t dt, float speed) {
    if (timedProgram.advance(now,dt,speed)) markFinished();
    else outputTimedProgram(timedProgram,now,speed);
  }
  void printTimedProgram(const TimedLegProgram& timedProgram) {
    Console.printf("%s: independent time/PWM stages; actual-position reset before/after\n",name());
    for (int j=0;j<timedProgram.count;++j) {
      const auto& s=timedProgram.stages[j];
      Console.printf("%s motion=%.0fms wall=%.0fms\n",s.name,s.motionDuration,s.wallDuration);
      for (int i=0;i<4;++i) {
        const auto& p=s.legs[i];
        Console.printf(" leg%d dir=%d delay=%.0f run=%.0f PWM=%d..%d clock=%s\n",i,p.direction,p.delay,p.duration,p.minimum,p.maximum,p.wallClock?"wall":"motion");
      }
    }
  }
  void startLifecycle() {
    for (auto& plan : legTime) plan = LegTimePlan{};
    finished = false;
    fault = false;
    cancelled = false;
  }
  void markFinished() {
    brakeAllHardware();
    finished = true;
  }
  void enterFault(const char* reason) {
    Console.printf("FAULT action=%s reason=%s\n", name(), reason);
    releaseAllHardware();
    fault = true;
    finished = true;
  }
  void driveADC(int i, int u) {
    const int sourceSign = oldProfile ? -1 : BoardConfig::motorDir[i];
    HardwareAccess::driveADC(i, u * sourceSign * BoardConfig::motorDir[i]);
  }

 private:
  bool oldProfile;
};
````

## src/actions/BackRollAction.h

````cpp
/** BackRollAction：后翻滚动作；参数值和阶段公式从 复位over+后翻滚over(2).txt 迁移。
 * 执行：各腿独立时间/PWM，不读取ADC；归中由原ResetService负责。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * 原SPAN/DELTA仅作固定计划参数；PWM=0..255。旧KP/捕获参数仅保留配置兼容，执行不纠偏。
 * 空闲腿使用原双路255刹车；阶段只由时间推进，受阻不反向纠偏。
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
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override { if(timedProgram.count==0) configureTimedProgram(); printTimedProgram(timedProgram); }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  bool isTestHold() const override { return timedProgram.holding; }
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
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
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
  TimedLegProgram timedProgram;
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};

  void configureTimedProgram() {
    timedProgram.clear();

    const float wa=1000*BR_S1_A_SPAN_ADC/BR_S1_SPEED_A,wb=1000*BR_S1_B_SPAN_ADC/BR_S1_SPEED_B;
    auto& wind=timedProgram.add("WINDUP",std::max(wa,wb),0,STAGE1_ON);
    for(int i=0;i<4;++i) wind.pulse(i,HEAD_SIGN[i]*(i<2?-1:1),i<2?wa:wb,BR_S1_MIN_PWM,BR_S1_MAX_PWM,0,false,10);
    if(BR_AFTER_WINDUP_PAUSE_MS) timedProgram.add("WINDUP-PAUSE",0,BR_AFTER_WINDUP_PAUSE_MS);
    const float fa=1000*(BR_S1_A_SPAN_ADC+BR_S2_SPAN_A)/BR_S2_SPEED_A;
    const float fb=1000*(BR_S1_B_SPAN_ADC+BR_S2_SPAN_B)/BR_S2_SPEED_B;
    auto& flip=timedProgram.add("FLIP",std::max(fa,fb),0,STAGE2_ON);
    for(int i=0;i<4;++i) flip.pulse(i,HEAD_SIGN[i]*(i<2?1:-1),i<2?fa:fb,BR_S2_MIN_PWM,BR_S2_MAX_PWM,0,false,20);
    const float pa=1000*BR_S2_EXTRA_PUSH_A_ADC/BR_S2_EXTRA_PUSH_SPEED_A,pb=1000*BR_S2_EXTRA_PUSH_B_ADC/BR_S2_EXTRA_PUSH_SPEED_B;
    if(pa>0 || pb>0) {
      auto& push=timedProgram.add("FLIP-PUSH",std::max(pa,pb),0,STAGE2_EXTRA_PUSH_ON);
      for(int i=0;i<4;++i) push.pulse(i,HEAD_SIGN[i]*(i<2?1:-1),i<2?pa:pb,BR_S2_EXTRA_PUSH_MIN_PWM,BR_S2_EXTRA_PUSH_MAX_PWM,0,false,10);
    }
    if(BR_AFTER_FLIP_PUSH_PAUSE_MS) timedProgram.add("FLIP-PAUSE",0,BR_AFTER_FLIP_PUSH_PAUSE_MS);
    const float ta=1000*BR_S3_SPAN_A/BR_S3_SPEED_A,tb=1000*BR_S3_SPAN_B/BR_S3_SPEED_B;
    auto& pivot=timedProgram.add("PIVOT",std::max(ta,tb),0,STAGE3_ON);
    for(int i=0;i<4;++i) pivot.pulse(i,-HEAD_SIGN[i],i<2?ta:tb,BR_S3_MIN_PWM,BR_S3_MAX_PWM,0,false,20);
  }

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
  float BR_S1_A_SPAN_ADC = 0.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S1_B_SPAN_ADC = 500.0f;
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
  const uint32_t BR_AFTER_WINDUP_PAUSE_MS = 100;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_A = 2000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_B = 800.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S2_SPEED_A = 3300.0f, BR_S2_SPEED_B = 3500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S2_MIN_PWM = 230, BR_S2_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S2_DEADBAND = 45;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int BR_S2_DECEL_ZONE_ADC = 280;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t BR_S2_MAX_MS = 2500;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  float BR_S2_EXTRA_PUSH_A_ADC = 0.0f;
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
  const uint32_t BR_AFTER_FLIP_PUSH_PAUSE_MS = 100;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_A = 1800.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_B = 400.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S3_SPEED_A =  2000.0f, BR_S3_SPEED_B = 4500.0f;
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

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
};
````

## src/actions/BackwardAction.h

````cpp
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
    uint32_t limitedDt = dt;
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
````

## src/actions/DanceActionV1.h

````cpp
/** TODO：未提供跳舞源码。禁止凭文字编造运动阶段或参数；不注册为可执行动作。
 * 收到DANCE仅报告未实现。拿到已验证源码后实现begin/update/validate并注册。
 */
#pragma once
#include "IAction.h"
class DanceActionV1 final : public IAction {
 public:
  const char* name() const override {
    return "跳舞待实现";
  }
  ActionType type() const override {
    return ActionType::Dance;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {}
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return true;
  }
  void cancel() override {}
  void printParameters() override {}
  bool validate() override {
    return false;
  }
};
````

## src/actions/ForwardAction.h

````cpp
/** ForwardAction：前进动作；参数值和阶段公式从 复位最终+前进最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class ForwardAction final : public ActionSupport {
 public:
  explicit ForwardAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "前进";
  }
  ActionType type() const override {
    return ActionType::Forward;
  }
  uint8_t version() const override {
    return 1;
  }
  /** now=当前millis；公共复位已完成后进入轨迹，初始化本次缓存，无等待。 */
  void begin(uint32_t now) override {
    startLifecycle();
    rebuildTiming();
    travelledPhaseMs = 0;
    beginWalk(now);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t, uint32_t dt) override {
    if (finished)
      return;
    runWalk(dt);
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
  const float GAIT_FORWARD_BIAS[4] = {0.0f, 0.0f, 0.0f, 0.0f};
  // 阶段枚举；动作不调用公共复位。
  enum ResetState {
    ST_RELEASED,
    ST_POWER_WAIT,
    ST_HOMING,
    ST_FINAL_BRAKE,
    ST_CENTER_HOLD,
    ST_WALKING,
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 阶段枚举；动作不调用公共复位。
  enum Stage { RETURN_FORWARD, FRONT_TO_CENTER, CENTER_PAUSE, PUSH_BACK };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  Stage stage[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float gaitClockMs = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tReturn = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tFront = 0.0f;
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  float tPush = 0.0f;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float cycleMs = 0.0f;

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
    tFront = 1000.0f * FRONT_SPAN / FAST_SPEED;
    tPush = 1000.0f * REAR_SPAN / PUSH_SPEED;
    cycleMs = tReturn + tFront + (float)PAUSE_MS + tPush;
  }
  /** anatomicalOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float anatomicalOffset(float timeMs, Stage& outStage) {
    timeMs = fmodf(timeMs, cycleMs);
    if (timeMs < 0.0f)
      timeMs += cycleMs;
    if (timeMs < tReturn) {
      outStage = RETURN_FORWARD;
      return -REAR_SPAN + (FRONT_SPAN + REAR_SPAN) * timeMs / tReturn;
    }
    timeMs -= tReturn;
    if (timeMs < tFront) {
      outStage = FRONT_TO_CENTER;
      return FRONT_SPAN * (1.0f - timeMs / tFront);
    }
    timeMs -= tFront;
    if (timeMs < (float)PAUSE_MS) {
      outStage = CENTER_PAUSE;
      return 0.0f;
    }
    timeMs -= (float)PAUSE_MS;
    outStage = PUSH_BACK;
    return -REAR_SPAN * clampf(timeMs / tPush, 0.0f, 1.0f);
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
      case ST_WALKING:
        return "WALKING";
      case ST_MANUAL_BRAKE:
        return "MANUAL_BRAKE";
      default:
        return "FAULT";
    }
  }
  /** beginWalk：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginWalk(uint32_t now) {
    hw.motor.wake();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)CENTER[i];
      stage[i] = CENTER_PAUSE;
    }
    gaitClockMs = tReturn * REAR_SPAN / (FRONT_SPAN + REAR_SPAN);

    setState(ST_WALKING, now);
    Console.println("WALK started: full amplitude, no startup ramp");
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
  /** runWalk：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWalk(uint32_t dt) {
    uint32_t limitedDt = dt;
    for (int i = 0; i < 4; i++) {
      float offset = anatomicalOffset(gaitClockMs + PHASE_OFF[i] * cycleMs, stage[i]);
      float gaitCenter = CENTER[i] + HEAD_SIGN[i] * GAIT_FORWARD_BIAS[i];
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
      float frontGoal =
          CENTER[i] + HEAD_SIGN[i] * (GAIT_FORWARD_BIAS[i] + FRONT_SPAN * LEG_SWING_GAIN[i]);
      float rearGoal =
          CENTER[i] + HEAD_SIGN[i] * (GAIT_FORWARD_BIAS[i] - REAR_SPAN * LEG_SWING_GAIN[i]);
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
````

## src/actions/FrogJumpAction.h

````cpp
/** 蛙跳：后腿保留参考收腿/蹬伸；前腿小幅抬起，落地时原路放下。
 * WINDUP -> WINDUP-PAUSE -> FLIP -> LAND -> 原ActionManager公共复位。
 * 前腿固定ADC目标反馈，取消原2200的大行程；后腿仍按原时间/PWM执行。
 * LAND按预计落地时间回落；没有机身触地传感器。生命周期归中仍由原调度器负责。
 */
#pragma once
#include "ActionSupport.h"
#include "RearPositionHold.h"
#include "../app/ActionPolicy.h"
class FrogJumpAction final : public ActionSupport {
 public:
  explicit FrogJumpAction(Hardware& hardware) : ActionSupport(hardware,false) {}
  const char* name() const override { return "蛙跳"; }
  ActionType type() const override { return ActionType::FrogJump; }
  uint8_t version() const override { return 1; }
  void begin(uint32_t now) override {
    startLifecycle(); resetFront(); configureTimedProgram(); timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  void update(uint32_t now,uint32_t dt) override {
    if(finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("Frog small front lift=%d ADC, return to initial ADC; rear windup=%.0f kick=%.0f; land=%lu motion ms\n",
                   FJ_FRONT_LIFT_ADC,double(FJ_S1_B_SPAN_ADC),
                   double(FJ_S1_B_SPAN_ADC+FJ_S2_SPAN_B),(unsigned long)FJ_FRONT_LAND_MS);
  }
  const char* phase() override { return cancelled?"CANCELLED":finished?"DONE":timedProgram.phase(); }
  bool isTestHold() const override { return timedProgram.holding; }
  void cancel() override { ActionSupport::cancel(); resetFront(); }
  bool validate() override {
    const float spans[]={FJ_S1_B_SPAN_ADC,FJ_S2_SPAN_B};
    for(float span:spans) if(!isfinite(span)||span<0||span>MAX_SPAN_ADC) return false;
    const float rates[]={FJ_S1_SPEED_B,FJ_S2_SPEED_B};
    for(float rate:rates) if(!isfinite(rate)||rate<=0||rate>MAX_SPEED_ADC_S) return false;
    if(FJ_S1_MIN_PWM<=0||FJ_S1_MIN_PWM>FJ_S1_MAX_PWM||FJ_S1_MAX_PWM>MAX_PWM||
       FJ_S2_MIN_PWM<=0||FJ_S2_MIN_PWM>FJ_S2_MAX_PWM||FJ_S2_MAX_PWM>MAX_PWM||FJ_AFTER_WINDUP_PAUSE_MS>5000) return false;
    if(FJ_FRONT_LIFT_ADC<=FJ_FRONT_OUTER_ADC || FJ_FRONT_LIFT_ADC>600 ||
       FJ_FRONT_LAND_MS<100 || FJ_FRONT_LAND_MS>1000 || FJ_FRONT_INNER_ADC<0 ||
       FJ_FRONT_OUTER_ADC<=FJ_FRONT_INNER_ADC || FJ_FRONT_MIN_PWM<=0 ||
       FJ_FRONT_MIN_PWM>FJ_FRONT_MAX_PWM || FJ_FRONT_MAX_PWM>MAX_PWM) return false;
    for(int i=0;i<4;++i)
      if((HEAD_SIGN[i]!=1&&HEAD_SIGN[i]!=-1)||CENTER[i]<0||CENTER[i]>=ADC_PERIOD) return false;
    return isfinite(speedScale)&&speedScale>=ActionPolicy::MIN_SPEED_SCALE&&speedScale<=ActionPolicy::MAX_SPEED_SCALE;
  }
  void adjustSpeed(char c) override {
    const float previous=speedScale;
    if(c=='+'||c=='-')
      speedScale=std::max(ActionPolicy::MIN_SPEED_SCALE,std::min(ActionPolicy::MAX_SPEED_SCALE,
                         speedScale+(c=='+'?ActionPolicy::SPEED_STEP:-ActionPolicy::SPEED_STEP)));
    else if(c>='1'&&c<='3') speedScale=ActionPolicy::SPEED_PRESETS[c-'1'];
    if(!validate()) speedScale=previous;
    Console.printf("%s speedScale=%.2f\n",name(),speedScale);
  }
 private:
  TimedLegProgram timedProgram;
  const int HEAD_SIGN[4]={+1,-1,+1,-1};
  const float MAX_SPAN_ADC=4000.0f,MAX_SPEED_ADC_S=100000.0f;
  float speedScale=1.0f;
  bool STAGE1_ON=true,STAGE2_ON=true;
  // 前腿抬幅独立调参；300 ADC约为小幅抬腿，机械角度以实机标定为准。
  const int FJ_FRONT_LIFT_ADC=600;
  const uint32_t FJ_FRONT_LAND_MS=220;
  const int FJ_FRONT_MIN_PWM=65,FJ_FRONT_MAX_PWM=150;
  const int FJ_FRONT_INNER_ADC=8,FJ_FRONT_OUTER_ADC=16;
  RearPositionHold frontHold[2];
  bool frontReady[2]={};
  int frontBase[2]={},frontStage[2]={-1,-1};
  int kickStageIndex=0,landStageIndex=0;
  // 原文件BR_S1/S2参数一一对应迁移为FJ_S1/S2，便于继续调蛙跳。
  float FJ_S1_B_SPAN_ADC=750.0f;
  const float FJ_S1_SPEED_B=4500.0f;
  const int FJ_S1_MIN_PWM=230,FJ_S1_MAX_PWM=255;
  const uint32_t FJ_AFTER_WINDUP_PAUSE_MS=100;
  float FJ_S2_SPAN_B=800.0f;
  const float FJ_S2_SPEED_B=3500.0f;
  const int FJ_S2_MIN_PWM=200,FJ_S2_MAX_PWM=255;
  void configureTimedProgram() {
    timedProgram.clear();
    const float wb=1000*FJ_S1_B_SPAN_ADC/FJ_S1_SPEED_B;
    auto& wind=timedProgram.add("WINDUP",wb,0,STAGE1_ON);
    for(int i=2;i<4;++i) wind.pulse(i,HEAD_SIGN[i],wb,FJ_S1_MIN_PWM,FJ_S1_MAX_PWM,0,false,10);
    if(FJ_AFTER_WINDUP_PAUSE_MS) timedProgram.add("WINDUP-PAUSE",0,FJ_AFTER_WINDUP_PAUSE_MS);
    const float fb=1000*(FJ_S1_B_SPAN_ADC+FJ_S2_SPAN_B)/FJ_S2_SPEED_B;
    kickStageIndex=timedProgram.count;
    auto& flip=timedProgram.add("FLIP",fb,0,STAGE2_ON);
    for(int i=2;i<4;++i) flip.pulse(i,-HEAD_SIGN[i],fb,FJ_S2_MIN_PWM,FJ_S2_MAX_PWM,0,false,20);
    landStageIndex=timedProgram.count;
    timedProgram.add("LAND",float(FJ_FRONT_LAND_MS));
  }
  void resetFront() {
    for(int i=0;i<2;++i) {
      frontHold[i].reset(); frontReady[i]=false; frontBase[i]=0; frontStage[i]=-1;
    }
  }
  int timedLegCommand(TimedLegProgram& program,int i,uint32_t now,float wall,float speed) override {
    if(i>=2) return ActionSupport::timedLegCommand(program,i,now,wall,speed);
    const bool fresh=adcFilterReady[i] && adcCandidateAcceptedThisTick[i] &&
                     !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
    if(!frontReady[i]) {
      if(!fresh) return 0;
      frontReady[i]=true; frontBase[i]=adc[i];
    }
    if(program.index!=kickStageIndex && program.index!=landStageIndex) return 0;
    if(frontStage[i]!=program.index) {
      frontStage[i]=program.index;
      frontHold[i].setTarget(frontBase[i]+(program.index==kickStageIndex ? HEAD_SIGN[i]*FJ_FRONT_LIFT_ADC : 0),now);
    }
    RearPositionHold::Config c;
    c.innerADC=FJ_FRONT_INNER_ADC; c.outerADC=FJ_FRONT_OUTER_ADC;
    c.minimumPWM=FJ_FRONT_MIN_PWM; c.maximumPWM=FJ_FRONT_MAX_PWM;
    c.confirmMS=0; c.filterMS=15; c.kp=1.0f; c.kd=0.03f; c.risePWMPerSecond=3000;
    return frontHold[i].command(adc[i],fresh,now,c);
  }
};
````

## src/actions/FrontRollAction.h

````cpp
/** FrontRollAction：前翻滚动作；参数值和阶段公式从 复位over+前翻滚over(2).txt 迁移。
 * 执行：各腿独立时间/PWM，不读取ADC；归中由原ResetService负责。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * 原SPAN/DELTA仅作固定计划参数；PWM=0..255。旧KP/捕获参数仅保留配置兼容，执行不纠偏。
 * 空闲腿使用原双路255刹车；阶段只由时间推进，受阻不反向纠偏。
 * 最后ROLL2的两前腿朝尾行程追加一整圈名义ADC行程；后腿沿用原窗口。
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
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override { if(timedProgram.count==0) configureTimedProgram(); printTimedProgram(timedProgram); }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    stageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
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
  TimedLegProgram timedProgram;
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};
  float pulseTime(int i, float span, int minimum, int maximum) const {
    const float mean = 0.5f*float(minimum+maximum)/255.0f;
    return span <= 0 || mean <= 0 ? 0 : 1000.0f*span/(TIMED_NOMINAL_RATE[i]*mean);
  }
  void configureTimedProgram() {
    timedProgram.clear();

    const float wa=1000*FR_S1_A_SPAN_ADC/FR_S1_SPEED_A/FR_S1_TIME_SCALE_A;
    const float wb=1000*FR_S1_B_SPAN_ADC/FR_S1_SPEED_B/FR_S1_TIME_SCALE_B;
    auto& wind=timedProgram.add("WINDUP",std::max(wa,wb));
    for(int i=0;i<4;++i) wind.pulse(i,-HEAD_SIGN[i],i<2?wa:wb,FR_S1_MIN_PWM,FR_S1_MAX_PWM,0,false,15);
    if(FR_AFTER_WINDUP_PAUSE_MS) timedProgram.add("WINDUP-PAUSE",0,FR_AFTER_WINDUP_PAUSE_MS);
    const float ra=1000*FR_S2_A_SPAN_ADC/FR_S2_SPEED_A, rb=1000*FR_S2_B_SPAN_ADC/FR_S2_SPEED_B;
    auto& first=timedProgram.add("ROLL1",std::max(ra,rb));
    for(int i=0;i<4;++i) first.pulse(i,HEAD_SIGN[i]*(i<2?1:-1),i<2?ra:rb,FR_S2_APPROACH_PWM,i<2?FR_S2_PWM_A:FR_S2_PWM_B,0,false,20);
    const float extra=1000*FR_S34_REAR_EXTRA_SPAN_ADC/FR_S34_REAR_EXTRA_SPEED_ADC_S;
    auto& pause=timedProgram.add("PAUSE34",extra,FR_S34_REAR_START_DELAY_MS);
    // Coast delay uses wall time; rear motion starts after it on the motion clock.
    for(int i=2;i<4;++i) {
      pause.pulse(i,-HEAD_SIGN[i],extra,FR_S34_REAR_EXTRA_MIN_PWM,FR_S34_REAR_EXTRA_MAX_PWM,0,false,10);
      pause.legs[i].shape=TimedLegProgram::Coast;
      pause.legs[i].coastDelay=FR_S34_REAR_START_DELAY_MS;
    }
    pause.wallDuration=FR_S34_REAR_START_DELAY_MS;
    pause.motionDelayWall=FR_S34_REAR_START_DELAY_MS;
    pause.motionDuration=std::max(float(FR_S34_PAUSE_MS),extra);
    // Former feedback catch-up is now a scheduled brake, with the same pause length.
    timedProgram.add("ROLL2-READY",0,FR_S4_PRE_KICK_CATCHUP_MS+FR_S4_PRE_KICK_PAUSE_MS);
    // 整圈行程直接累加，不取ADC模；沿原朝尾方向延长前腿脉冲。
    const float sa=1000*(FR_S4_A_SPAN_ADC+FR_S4_FRONT_EXTRA_TAIL_SPAN_ADC)/FR_S4_SPEED_A;
    const float sb=1000*FR_S4_B_SPAN_ADC/FR_S4_SPEED_B;
    auto& second=timedProgram.add("ROLL2",std::max(sa,sb));
    for(int i=0;i<4;++i) second.pulse(i,HEAD_SIGN[i]*(i<2?-1:1),i<2?sa:sb,FR_S4_APPROACH_PWM,i<2?FR_S4_PWM_A:FR_S4_PWM_B,0,false,20);
    timedProgram.add("ROLL2-REAR-WAIT",0,FR_S4_REAR_CATCHUP_MS);
    auto& home=timedProgram.add("REAR-HEAD-PREHOME",0,FR_AFTER_ROLL2_REAR_HEAD_MAX_MS);
    // Planned rear offset only. Actual ADC and nearest-direction choice are not used.
    const float offset=-FR_S1_B_SPAN_ADC-FR_S2_B_SPAN_ADC-FR_S34_REAR_EXTRA_SPAN_ADC+FR_S4_B_SPAN_ADC;
    const float toCenter=std::fmod(-offset+4096.0f,4096.0f);
    const float span=std::min(FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC,toCenter);
    for(int i=2;i<4;++i) home.pulse(i,HEAD_SIGN[i],pulseTime(i,span,FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM,FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM),FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM,FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM,0,true,10);
  }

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
  float speedScale = 1.2f;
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
  float FR_S1_A_SPAN_ADC = 500.0f;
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
  float FR_S2_B_SPAN_ADC = 2500.0f;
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
  // 最后前腿朝尾追加名义行程：4096为一圈，0关闭；独立于原前腿行程，按时间/PWM执行。
  float FR_S4_FRONT_EXTRA_TAIL_SPAN_ADC = 3000.0f;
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
  /** bodyShift：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long bodyShift(int i, int bodyDir, long span) {
    return (long)HEAD_SIGN[i] * (long)bodyDir * span;
  }
  /** windupGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long windupGoal(int i) {
    float span = (i <= GROUP_A_LAST) ? FR_S1_A_SPAN_ADC : FR_S1_B_SPAN_ADC;
    return (long)CENTER[i] + bodyShift(i, BODY_TAIL, lroundf(span));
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
      if (FR_FIXED_ADC_RESPONSE_SIGN[i] != 1 && FR_FIXED_ADC_RESPONSE_SIGN[i] != -1)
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
    if (!isfinite(FR_S4_FRONT_EXTRA_TAIL_SPAN_ADC) || FR_S4_FRONT_EXTRA_TAIL_SPAN_ADC < 0.0f ||
        FR_S4_FRONT_EXTRA_TAIL_SPAN_ADC > float(ADC_PERIOD))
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

};
````

## src/actions/GreetAction.h

````cpp
/** GreetAction：打招呼动作；参数值和阶段公式从 复位最终+打招呼1最终(2).txt 迁移。
 * 执行：仅后腿RISE按ADC规定行程并保持同一目标；其他动作部分按各腿时间/PWM。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * 原SPAN/DELTA仅作固定计划参数；PWM=0..255。旧KP/捕获参数保留兼容；保持使用独立参数。
 * 空闲腿使用原双路255刹车；阶段只由时间推进，后腿保持不参与阶段等待。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "RearPositionHold.h"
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
    for(auto& hold : rearHold) hold.reset();
    for(auto& reached : rearRiseReached) reached=false;
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("GREET WAVE cycles=%.1f; cycle=%lu ms; motion=%.0f ms; last half headward, RF brake through finish\n",
                   double(WAVE_CYCLES),(unsigned long)waveCycleMs,double(waveDur));
    Console.printf("GREET rear travel ADC: LB=%d RB=%d; lift PWM=%d..%d/%d..%d; hold PWM=%d..%d/%d..%d; deadband %d/%d; fixed target, no stage wait\n",
                   RISE_REAR_TRAVEL_ADC[2],RISE_REAR_TRAVEL_ADC[3],
                   RISE_REAR_LIFT_MIN_PWM[2],RISE_REAR_LIFT_MAX_PWM[2],
                   RISE_REAR_LIFT_MIN_PWM[3],RISE_REAR_LIFT_MAX_PWM[3],
                   RISE_REAR_HOLD_MIN_PWM[2],RISE_REAR_HOLD_MAX_PWM[2],
                   RISE_REAR_HOLD_MIN_PWM[3],RISE_REAR_HOLD_MAX_PWM[3],
                   RISE_REAR_HOLD_INNER_ADC,RISE_REAR_HOLD_OUTER_ADC);
  }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    for(auto& hold : rearHold) hold.reset();
    for(auto& reached : rearRiseReached) reached=false;
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    stageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(int i=2;i<4;++i) {
      if(RISE_REAR_TRAVEL_ADC[i]<0 || RISE_REAR_TRAVEL_ADC[i]>=ADC_PERIOD/2) return false;
      if(RISE_REAR_LIFT_MIN_PWM[i]<0 || RISE_REAR_LIFT_MIN_PWM[i]>RISE_REAR_LIFT_MAX_PWM[i] ||
         RISE_REAR_LIFT_MAX_PWM[i]>255) return false;
      if(RISE_REAR_HOLD_MIN_PWM[i]<0 || RISE_REAR_HOLD_MIN_PWM[i]>RISE_REAR_HOLD_MAX_PWM[i] ||
         RISE_REAR_HOLD_MAX_PWM[i]>255) return false;
    }
    if(RISE_REAR_HOLD_INNER_ADC<0 || RISE_REAR_HOLD_OUTER_ADC<=RISE_REAR_HOLD_INNER_ADC) return false;
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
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
  TimedLegProgram timedProgram;
  RearPositionHold rearHold[2];
  bool rearRiseReached[2] = {};
  int riseStageIndex=0, holdEndStageIndex=0;
  // LF/RF/LB/RB. Actual ADC travel from each rear leg's RISE-entry position.
  // Old nominal (500-180)/5 = 64 counts; now distance, never a pulse duration.
  const int RISE_REAR_TRAVEL_ADC[4] = {0, 0, 600, 600};
  // LF/RF/LB/RB；这里只调后腿下标2/3（左后/右后），PWM范围0..255。
  // 抬升力度：仅RISE阶段尚未首次到位的腿使用；与保持力度完全分开。
  const int RISE_REAR_LIFT_MIN_PWM[4] = {0, 0, 200, 200};
  const int RISE_REAR_LIFT_MAX_PWM[4] = {0, 0, 220, 220};
  // 保持/拉回力度：本腿首次到位后，或RISE按时结束后使用。
  // PWM是纠偏范围，到位仍刹车，不会持续按最大PWM顶住。
  const int RISE_REAR_HOLD_MIN_PWM[4] = {0, 0, 160, 160};
  const int RISE_REAR_HOLD_MAX_PWM[4] = {0, 0, 210, 210};
  const int RISE_REAR_HOLD_INNER_ADC = 4;
  const int RISE_REAR_HOLD_OUTER_ADC = 12;
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};
  float pulseTime(int i, float span, int minimum, int maximum) const {
    const float mean = 0.5f*float(minimum+maximum)/255.0f;
    return span <= 0 || mean <= 0 ? 0 : 1000.0f*span/(TIMED_NOMINAL_RATE[i]*mean);
  }
  void configureTimedProgram() {
    timedProgram.clear();

    rebuildTiming();
    auto& sit=timedProgram.add("SIT",sitDur);
    for(int i=2;i<4;++i) sit.pulse(i,HEAD_SIGN[i],sitDur,SIT_MIN_PWM,SIT_MAX_PWM,0,false,SIT_RAMP_MS);
    timedProgram.add("PAUSE1",0,SIT_PAUSE_MS);
    riseStageIndex=timedProgram.count;
    auto& rise=timedProgram.add("RISE",riseDur);
    for(int i=2;i<4;++i) {
      const float delta=float(riseForward+riseTrim[i]-sitSpan);
      // Direction only. Rear output is the ADC controller for the full timed
      // stage, then the SAME target is held; arrival never advances the stage.
      rise.pulse(i,HEAD_SIGN[i]*(delta>=0?1:-1),riseDur,
                 RISE_MIN_PWM,RISE_MAX_PWM,0,false,20.0f);
    }
    timedProgram.add("RISE-SETTLE",0,RISE_SETTLE_MS);
    auto& prep=timedProgram.add("WAVE-PREP",WAVE_TRANSITION_MS);
    prep.pulse(1,HEAD_SIGN[1],pulseTime(1,fabsf(waveBackOffset()),MIN_PWM,255),MIN_PWM,255,0,false,10);
    auto& wave=timedProgram.add("WAVE",waveDur);
    const int wavePWM=constrain(int(lroundf(255*3.14159265f*(waveFrontOffset()-waveBackOffset())*1000/(float(waveCycleMs)*TIMED_NOMINAL_RATE[1]))),MIN_PWM,255);
    wave.oscillate(1,HEAD_SIGN[1],waveDur,float(waveCycleMs),MIN_PWM,wavePWM);
    // The last half-cycle already ends headward. Keep its endpoint with
    // the original brake; do not issue the old outward return pulse.
    timedProgram.add("WAVE-RETURN",WAVE_TRANSITION_MS);
    timedProgram.add("PAUSE2",0,RISE_PAUSE_MS);
    holdEndStageIndex=timedProgram.count;
    auto& sweep=timedProgram.add("SWEEP",0,SWEEP_MAX_MS);
    for(int i=2;i<4;++i) sweep.pulse(i,HEAD_SIGN[i],pulseTime(i,4096.0f-float(riseForward+riseTrim[i]),SWEEP_MIN_PWM,SWEEP_MAX_PWM),SWEEP_MIN_PWM,SWEEP_MAX_PWM,0,true,20);
    // LF keeps its original step; RF brakes at the final headward endpoint
    // until the unchanged common after-action reset starts.
    for(int i=0;i<1;++i) {
      sweep.oscillate(i,HEAD_SIGN[i],float(SWEEP_MAX_MS),float(SWEEP_MAX_MS),HOLD_LOCK_MIN_PWM,constrain(int(lroundf(255*3.14159265f*FRONT_RESET_FORWARD_SPAN*1000/(0.4f*float(SWEEP_MAX_MS)*TIMED_NOMINAL_RATE[i]))),HOLD_LOCK_MIN_PWM,HOLD_LOCK_MAX_PWM),TimedLegProgram::FrontStep,true);
    }
  }

  int timedLegCommand(TimedLegProgram& program, int i, uint32_t now,
                       float wall, float speed) override {
    const auto& leg=program.stages[program.index].legs[i];
    const bool holdStage=program.index>=riseStageIndex && program.index<holdEndStageIndex;
    if(i<2 || !holdStage)
      return leg.command(wall,program.motionElapsed,speed);
    const bool fresh=adcFilterReady[i] && adcCandidateAcceptedThisTick[i] &&
                     !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
    auto& hold=rearHold[i-2];
    if(!hold.captured) {
      // Only establish a start/target during RISE. Missing the entire RISE
      // must not unexpectedly start a new rise during the later wave.
      if(!fresh || program.index!=riseStageIndex) return 0;
      hold.setTarget(adc[i]+legTimeRiseDirection(i)*RISE_REAR_TRAVEL_ADC[i],now);
    }
    // Each rear leg switches once on its own arrival/crossing. Never recapture
    // the target or return to lift power when it later sags or overshoots.
    const int error=circularSignedDelta(hold.targetADC,adc[i]);
    if(fresh && program.index==riseStageIndex &&
       (std::abs(error)<=RISE_REAR_HOLD_INNER_ADC || error*legTimeRiseDirection(i)<=0))
      rearRiseReached[i-2]=true;
    const bool lifting=program.index==riseStageIndex && !rearRiseReached[i-2];
    RearPositionHold::Config c;
    c.minimumPWM=lifting ? RISE_REAR_LIFT_MIN_PWM[i] : RISE_REAR_HOLD_MIN_PWM[i];
    c.maximumPWM=lifting ? RISE_REAR_LIFT_MAX_PWM[i] : RISE_REAR_HOLD_MAX_PWM[i];
    c.innerADC=RISE_REAR_HOLD_INNER_ADC; c.outerADC=RISE_REAR_HOLD_OUTER_ADC;
    // Preserve filter/ramp state and the fixed target across the power change.
    return hold.command(adc[i],fresh,now,c);
  }

  int legTimeRiseDirection(int i) const {
    const int delta=riseForward+riseTrim[i]-sitSpan;
    return HEAD_SIGN[i]*(delta>=0?1:-1);
  }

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
  const int RISE_MIN_PWM = 250;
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
  // 5个完整往复+最后朝头半周期，共11次单向摆动；允许半周期。
  // 单周期800ms，默认WAVE共4400ms；实际墙钟按speedScale缩放。
  const float WAVE_CYCLES = 5.5f;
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
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    sitDur = 1000.0f * (float)sitSpan / SIT_SPEED;
    riseDur = 1000.0f * (float)sitSpan / RISE_SPEED;
    waveSpan = (float)(sitSpan + waveExtra);
    waveDur = (float)(WAVE_CYCLES * waveCycleMs);
  }
  /** riseTargetAdc：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseTargetAdc(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * ((float)riseForward + (float)riseTrim[i]);
  }
  /** waveFrontOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveFrontOffset() {
    return waveSpan + (float)waveFrontExtra;
  }
  /** waveBackOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveBackOffset() {
    return fminf((float)waveBackForward, waveFrontOffset() - 1.0f);
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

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
};
````

## src/actions/HandstandAction.h

````cpp
/** HandstandAction：倒立动作；参数值和阶段公式从 复位最终+倒立1最终(2).txt 迁移。
 * 执行：四腿全阶段ADC控制；前腿跪下/顶起后PWM拉回保持，后腿跟踪周期ADC目标。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * 前腿跪下/顶起目标锚定本次起始ADC；同一帧更新双腿进度，领先腿减速等另一腿。
 * 阶段只由时间推进，不等腿；位置目标固定，偏移后拉回，不学习方向或重新捕获下沉位置。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "RearPositionHold.h"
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
    resetAdcState();
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("HS front ADC travel kneel LF/RF=%d/%d; rise LF/RF=%d/%d; fixed initial-pose goals, paired progress sync\n",
                   int(lroundf(HS_S1_FRONT_SPAN_ADC))+HS_S1_FRONT_TRIM_ADC[0],
                   int(lroundf(HS_S1_FRONT_SPAN_ADC))+HS_S1_FRONT_TRIM_ADC[1],
                   int(lroundf(HS_S2_FRONT_SPAN_ADC))+HS_S2_FRONT_TRIM_ADC[0],
                   int(lroundf(HS_S2_FRONT_SPAN_ADC))+HS_S2_FRONT_TRIM_ADC[1]);
    for(int i=0;i<2;++i)
      Console.printf("HS leg%d kneel start/goal/progress/done=%d/%d/%ld/%d; rise=%d/%d/%ld/%d\n",i,
                     kneelTravel[i].startADC,kneelTravel[i].targetADC,kneelTravel[i].progress,kneelTravel[i].done?1:0,
                     riseTravel[i].startADC,riseTravel[i].targetADC,riseTravel[i].progress,riseTravel[i].done?1:0);
    Console.printf("HS ADC hold front PWM=%d..%d/%d..%d; rear=%d..%d/%d..%d; wave amp=%.0f/%.0f cycle=%lu ms x%d; all stages time-driven\n",
                   HS_FRONT_HOLD_MIN_PWM[0],HS_FRONT_HOLD_MAX_PWM[0],HS_FRONT_HOLD_MIN_PWM[1],HS_FRONT_HOLD_MAX_PWM[1],
                   HS_REAR_HOLD_MIN_PWM[0],HS_REAR_HOLD_MAX_PWM[0],HS_REAR_HOLD_MIN_PWM[1],HS_REAR_HOLD_MAX_PWM[1],
                   double(HS_S3B_AMP_ADC+HS_REAR_WAVE_TRIM_ADC[0]),double(HS_S3B_AMP_ADC+HS_REAR_WAVE_TRIM_ADC[1]),
                   (unsigned long)HS_S3B_CYCLE_MS,HS_S3B_CYCLES);
  }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  bool isTestHold() const override { return timedProgram.holding; }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    resetAdcState();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    stageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
    for(int i=0;i<2;++i) {
      const float kneel=HS_S1_FRONT_SPAN_ADC+HS_S1_FRONT_TRIM_ADC[i];
      const float rise=HS_S2_FRONT_SPAN_ADC+HS_S2_FRONT_TRIM_ADC[i];
      if(!isfinite(kneel) || kneel<=HS_S1_DEADBAND || kneel>=ADC_PERIOD/2 ||
         !isfinite(rise) || rise<=HS_S2_TRACK_DEADBAND || rise>=ADC_PERIOD/2) return false;
      const float amp=HS_S3B_AMP_ADC+HS_REAR_WAVE_TRIM_ADC[i];
      if(!isfinite(amp) || amp<=HS_S3B_DEADBAND || amp>HS_S3B_AMP_MAX_ADC ||
         HS_FRONT_HOLD_MIN_PWM[i]<0 || HS_FRONT_HOLD_MIN_PWM[i]>HS_FRONT_HOLD_MAX_PWM[i] || HS_FRONT_HOLD_MAX_PWM[i]>255 ||
         HS_REAR_HOLD_MIN_PWM[i]<0 || HS_REAR_HOLD_MIN_PWM[i]>HS_REAR_HOLD_MAX_PWM[i] || HS_REAR_HOLD_MAX_PWM[i]>255) return false;
    }
    if(HS_HOLD_INNER_ADC<0 || HS_HOLD_OUTER_ADC<=HS_HOLD_INNER_ADC ||
       HS_FRONT_SYNC_SLOW_ADC<0 || HS_FRONT_SYNC_STOP_ADC<=HS_FRONT_SYNC_SLOW_ADC ||
       HS_FRONT_SYNC_STOP_ADC>=HS_S1_FRONT_SPAN_ADC || HS_FRONT_SYNC_STOP_ADC>=HS_S2_FRONT_SPAN_ADC ||
       !isfinite(HS_REAR_WAVE_KD) || HS_REAR_WAVE_KD<0 ||
       !isfinite(HS_REAR_WAVE_FF_GAIN) || HS_REAR_WAVE_FF_GAIN<0 ||
       !isfinite(HS_REAR_WAVE_BRAKE_AHEAD_MS) || HS_REAR_WAVE_BRAKE_AHEAD_MS<0 || HS_REAR_WAVE_BRAKE_AHEAD_MS>200 ||
       !isfinite(HS_REAR_WAVE_RAMP_PWM_S) || HS_REAR_WAVE_RAMP_PWM_S<=0) return false;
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
  TimedLegProgram timedProgram;
  struct FrontTravel {
    bool captured=false, done=false;
    int startADC=0, targetADC=0, previousADC=0, direction=0, distance=0;
    long progress=0;
  };
  FrontTravel kneelTravel[2], riseTravel[2];
  int riseStageIndex=0, waveStageIndex=0, returnStageIndex=0;
  RearPositionHold poseHold[4];
  bool baseReady[4] = {};
  int baseADC[4] = {}, lastControlStage[4] = {-1,-1,-1,-1};
  struct RearWaveLoop {
    bool primed=false;
    int previousADC=0, sign=0;
    uint32_t previousNow=0;
    float velocity=0, magnitude=0;
  } rearWave[2];
  // 左前/右前：倒立支撑、跪下后的保持力度，独立于移动力度。
  const int HS_FRONT_HOLD_MIN_PWM[2] = {100, 100};
  const int HS_FRONT_HOLD_MAX_PWM[2] = {220, 220};
  // 左后/右后：准备、起身期间的固定ADC位置保持。
  const int HS_REAR_HOLD_MIN_PWM[2] = {80, 80};
  const int HS_REAR_HOLD_MAX_PWM[2] = {200, 200};
  const int HS_HOLD_INNER_ADC = 6, HS_HOLD_OUTER_ADC = 16;
  const int HS_REAR_WAVE_TRIM_ADC[2] = {0, 0};
  // 周期目标使用速度前馈；阻尼来自实测ADC速度，不是目标的导数。
  const float HS_REAR_WAVE_FF_GAIN = 1.0f;
  const float HS_REAR_WAVE_KD = 0.02f;
  const float HS_REAR_WAVE_RAMP_PWM_S = 6000.0f;
  const float HS_REAR_WAVE_BRAKE_AHEAD_MS = 25.0f;
  // 左前/右前独立标定修正；加到当前800/720行程上，单位ADC计数。
  const int HS_S1_FRONT_TRIM_ADC[2] = {0, 0};
  const int HS_S2_FRONT_TRIM_ADC[2] = {0, 0};
  // 比较归一化行程后的领先量；领先40 ADC开始减速，100 ADC时刹车等另一腿。
  const int HS_FRONT_SYNC_SLOW_ADC=40, HS_FRONT_SYNC_STOP_ADC=100;
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};

  void configureTimedProgram() {
    timedProgram.clear();

    const float pounceMs=1000*HS_S1_FRONT_SPAN_ADC/HS_S1_SPEED;
    auto& pounce=timedProgram.add("POUNCE",pounceMs,0,STAGE1_ON);
    for(int i=0;i<2;++i) pounce.pulse(i,-HEAD_SIGN[i],pounceMs,HS_S1_MIN_PWM,HS_S1_MAX_PWM,0,false,15);
    timedProgram.add("PAUSE",0,HS_S12_PAUSE_MS,STAGE2_ON);
    riseStageIndex=timedProgram.count;
    auto& rise=timedProgram.add("RISE",0,HS_S2_RUN_MS);
    const float riseMs=1000*(HS_S1_FRONT_SPAN_ADC+HS_S2_FRONT_SPAN_ADC)/HS_S2_SPEED;
    for(int i=0;i<2;++i) rise.pulse(i,HEAD_SIGN[i],riseMs,HS_S2_MIN_PWM,HS_S2_MAX_PWM,0,false,30);
    const float waveMs=float(HS_S3B_CYCLES)*HS_S3B_CYCLE_MS;
    waveStageIndex=timedProgram.count;
    auto& wave=timedProgram.add("WAVE",waveMs,0,STAGE3_ON);
    // Original rear sine goals used ADC-positive on BOTH rear motors, not HEAD_SIGN.
    for(int i=2;i<4;++i) {
      const int wavePWM=constrain(int(lroundf(255*6.2831853f*HS_S3B_AMP_ADC*1000/(float(HS_S3B_CYCLE_MS)*TIMED_NOMINAL_RATE[i]))),HS_S3B_MIN_PWM,HS_S3B_MAX_PWM);
      wave.oscillate(i,1,waveMs,float(HS_S3B_CYCLE_MS),HS_S3B_MIN_PWM,wavePWM,TimedLegProgram::SineSwing);
    }
    returnStageIndex=timedProgram.count;
    auto& back=timedProgram.add("RETURN",1000*HS_S3B_AMP_ADC/HS_S3C_SPEED,HS_S4_FRONT_MS,STAGE4_ON);
    for(int i=0;i<2;++i) back.pulse(i,-HEAD_SIGN[i],float(HS_S4_FRONT_MS),HS_S4_FRONT_MIN_PWM,HS_S4_FRONT_PWM,0,true,20);
    // These plans retain the original stage clocks; output is ADC feedback below.
  }

  int timedLegCommand(TimedLegProgram& program, int i, uint32_t now,
                      float wall, float speed) override {
    const auto& leg=program.stages[program.index].legs[i];
    const bool kneeling=program.index==0;
    const bool rising=program.index==riseStageIndex;
    // Both motors must use the same sensor frame, independent of output order.
    if(i==0 && (kneeling || rising)) refreshFrontPair(kneeling,now);
    (void)wall;
    const bool fresh=adcFilterReady[i] && adcCandidateAcceptedThisTick[i] &&
                     !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
    auto& hold=poseHold[i];
    if(!baseReady[i]) {
      if(!fresh) return 0;
      baseReady[i]=true; baseADC[i]=adc[i]; hold.setTarget(baseADC[i],now);
    }
    if(lastControlStage[i]!=program.index) {
      lastControlStage[i]=program.index;
      if(program.index==returnStageIndex) hold.setTarget(baseADC[i],now);
      if(i>=2 && program.index==waveStageIndex) rearWave[i-2]=RearWaveLoop{};
    }
    RearPositionHold::Config c;
    c.minimumPWM=i<2 ? HS_FRONT_HOLD_MIN_PWM[i] : HS_REAR_HOLD_MIN_PWM[i-2];
    c.maximumPWM=i<2 ? HS_FRONT_HOLD_MAX_PWM[i] : HS_REAR_HOLD_MAX_PWM[i-2];
    c.innerADC=HS_HOLD_INNER_ADC; c.outerADC=HS_HOLD_OUTER_ADC;
    if(program.index==returnStageIndex) {
      c.minimumPWM=i<2 ? HS_S4_FRONT_MIN_PWM : HS_S3C_MIN_PWM;
      c.maximumPWM=i<2 ? HS_S4_FRONT_PWM : HS_S3C_MAX_PWM;
      c.kp=i<2 ? HS_S4_FRONT_KP : HS_S3C_KP;
    }
    if(i>=2 && program.index==waveStageIndex) return rearWaveCommand(program,i,now,fresh,speed);
    if(i>=2 || (!kneeling && !rising)) return hold.command(adc[i],fresh,now,c);
    auto& move=kneeling ? kneelTravel[i] : riseTravel[i];
    if(!fresh) return hold.command(adc[i],false,now,c);
    const int peer=i^1;
    const bool peerFresh=adcFilterReady[peer] && adcCandidateAcceptedThisTick[peer] &&
                         !adcLargeJumpRejectedThisTick[peer] && !adcRecoveryPending[peer];
    if(!move.captured || !peerFresh) return hold.command(adc[i],false,now,c);
    if(move.done) return hold.command(adc[i],fresh,now,c);
    const float remaining=float(move.distance-move.progress);
    const int minimum=kneeling ? HS_S1_MIN_PWM : HS_S2_MIN_PWM;
    const int maximum=kneeling ? HS_S1_MAX_PWM : HS_S2_MAX_PWM;
    const float kp=kneeling ? HS_S1_KP : HS_S2_KP;
    const int floor=remaining<=HS_TRACK_APPROACH_ZONE_ADC ? HS_TRACK_NEAR_PWM : minimum;
    int magnitude=constrain(int(lroundf(kp*remaining)),floor,maximum);
    // Retain the original start ramp and stage time limits.
    if(leg.ramp>0) {
      const float gain=std::min(1.0f,program.motionElapsed/leg.ramp);
      magnitude=std::min(magnitude,int(lroundf(minimum+(maximum-minimum)*gain)));
    }
    const auto& other=kneeling ? kneelTravel[peer] : riseTravel[peer];
    if(!other.captured) return 0;
    const float nominal=frontSpan(kneeling,i), peerNominal=frontSpan(kneeling,peer);
    const float lead=(float(other.distance-other.progress)/peerNominal-remaining/nominal)*nominal;
    if(lead>=HS_FRONT_SYNC_STOP_ADC) return 0;
    if(lead>HS_FRONT_SYNC_SLOW_ADC) {
      const float gain=float(HS_FRONT_SYNC_STOP_ADC-lead)/float(HS_FRONT_SYNC_STOP_ADC-HS_FRONT_SYNC_SLOW_ADC);
      magnitude=int(lroundf(float(magnitude)*gain));
    }
    return move.direction*magnitude;
  }

  int frontSpan(bool kneeling,int i) const {
    return int(lroundf(kneeling ? HS_S1_FRONT_SPAN_ADC : HS_S2_FRONT_SPAN_ADC))+
           (kneeling ? HS_S1_FRONT_TRIM_ADC[i] : HS_S2_FRONT_TRIM_ADC[i]);
  }
  void refreshFrontPair(bool kneeling,uint32_t now) {
    for(int i=0;i<2;++i) {
      const bool fresh=adcFilterReady[i] && adcCandidateAcceptedThisTick[i] &&
                       !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
      if(!fresh) continue;
      if(!baseReady[i]) {
        baseReady[i]=true; baseADC[i]=adc[i]; poseHold[i].setTarget(baseADC[i],now);
      }
      auto& move=kneeling ? kneelTravel[i] : riseTravel[i];
      if(!move.captured) {
        move.captured=true; move.startADC=move.previousADC=adc[i];
        move.direction=(kneeling ? -1 : 1)*HEAD_SIGN[i];
        const int knee=baseADC[i]-HEAD_SIGN[i]*frontSpan(true,i);
        move.targetADC=normalizeADC(kneeling ? knee : knee+HEAD_SIGN[i]*frontSpan(false,i));
        // Use the fixed planned knee as the RISE anchor. Sag during PAUSE
        // cannot redefine the final support pose or cause another full turn.
        move.distance=circularSignedDelta(move.targetADC,move.startADC)*move.direction;
        poseHold[i].setTarget(move.targetADC,now);
      } else {
        move.progress+=long(circularSignedDelta(adc[i],move.previousADC))*move.direction;
        move.previousADC=adc[i];
      }
      const int deadband=kneeling ? HS_S1_DEADBAND : HS_S2_TRACK_DEADBAND;
      if(move.progress>=move.distance-deadband) move.done=true;
    }
  }

  int rearWaveCommand(const TimedLegProgram& program,int i,uint32_t now,bool fresh,float speed) {
    auto& loop=rearWave[i-2];
    if(!fresh) { loop=RearWaveLoop{}; return 0; }
    const uint32_t elapsed=loop.primed ? uint32_t(now-loop.previousNow) : 0;
    if(!loop.primed) { loop.primed=true; loop.previousADC=adc[i]; }
    else if(elapsed>0) {
      const float measured=float(circularSignedDelta(adc[i],loop.previousADC))*1000.0f/float(elapsed);
      const float alpha=float(elapsed)/(30.0f+float(elapsed));
      loop.velocity+=alpha*(measured-loop.velocity);
    }
    loop.previousADC=adc[i]; loop.previousNow=now;
    const float amplitude=HS_S3B_AMP_ADC+HS_REAR_WAVE_TRIM_ADC[i-2];
    const float phase=2.0f*PI_F*program.motionElapsed/float(HS_S3B_CYCLE_MS);
    const int target=normalizeADC(baseADC[i]+int(lroundf(amplitude*sinf(phase))));
    const float error=float(circularSignedDelta(target,adc[i]));
    const float goalSpeed=amplitude*2.0f*PI_F*1000.0f/float(HS_S3B_CYCLE_MS)*cosf(phase)*speed;
    float effort=HS_S3B_KP*error+HS_REAR_WAVE_FF_GAIN*255.0f*goalSpeed/TIMED_NOMINAL_RATE[i]-HS_REAR_WAVE_KD*loop.velocity;
    const int position=circularSignedDelta(adc[i],baseADC[i]);
    // Allow for outward momentum before the ADC endpoint. Inward correction
    // remains available even outside this predicted stopping boundary.
    const float positiveMargin=HS_S3B_DEADBAND+std::max(0.0f,loop.velocity)*HS_REAR_WAVE_BRAKE_AHEAD_MS/1000.0f;
    const float negativeMargin=HS_S3B_DEADBAND+std::max(0.0f,-loop.velocity)*HS_REAR_WAVE_BRAKE_AHEAD_MS/1000.0f;
    if((position>=amplitude-positiveMargin && effort>0) ||
       (position<=-amplitude+negativeMargin && effort<0) ||
       (fabsf(error)<=HS_S3B_DEADBAND && fabsf(goalSpeed)<60.0f) || fabsf(effort)<1.0f) {
      loop.magnitude=0; loop.sign=0; return 0;
    }
    const int sign=effort>0 ? 1 : -1;
    if(loop.sign && sign!=loop.sign) { loop.sign=0; loop.magnitude=0; return 0; }
    loop.sign=sign;
    const float desired=std::min(float(HS_S3B_MAX_PWM),std::max(float(HS_S3B_MIN_PWM),fabsf(effort)));
    loop.magnitude=std::min(desired,loop.magnitude+HS_REAR_WAVE_RAMP_PWM_S*float(std::min<uint32_t>(elapsed,50))/1000.0f);
    return sign*int(lroundf(loop.magnitude));
  }

  void resetAdcState() {
    for(auto& move : kneelTravel) move=FrontTravel{};
    for(auto& move : riseTravel) move=FrontTravel{};
    for(int i=0;i<4;++i) {
      poseHold[i].reset(); baseReady[i]=false; baseADC[i]=0; lastControlStage[i]=-1;
    }
    for(auto& loop : rearWave) loop=RearWaveLoop{};
  }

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
  float HS_S2_FRONT_SPAN_ADC = 720.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float HS_S2_SPEED = 720.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S2_KP = 1.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S2_MIN_PWM = 180, HS_S2_MAX_PWM = 230;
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
  /** pounceGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float pounceGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC);
  }
  /** riseGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC + HS_S2_FRONT_SPAN_ADC);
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

};
````

## src/actions/IAction.h

````cpp
/** IAction：非阻塞动作协议；begin仅在公共复位完成后调用。 */
#pragma once
#include <Arduino.h>
enum class ActionType : uint8_t {
  Reset,
  Forward,
  Backward,
  TurnLeft,
  TurnRight,
  RollLeft,
  RollRight,
  FrontRoll,
  BackRoll,
  Greet,
  Pee,
  Handstand,
  FrogJump,
  Dance,
  Count
};
class IAction {
 public:
  virtual ~IAction() = default;
  virtual const char* name() const = 0;
  virtual ActionType type() const = 0;
  virtual uint8_t version() const = 0;
  virtual void begin(uint32_t now) = 0;
  virtual void update(uint32_t now, uint32_t dt) = 0;
  virtual bool isFinished() const = 0;
  virtual void cancel() = 0;
  virtual void printParameters() = 0;
  virtual bool validate() = 0;
  virtual bool isFault() const {
    return false;
  }
  virtual bool isTestHold() const {
    return false;
  }
  virtual const char* phase() {
    return "RUN";
  }
  virtual void adjustSpeed(char) {}
};
````

## src/actions/LegTimePlan.h

````cpp
#pragma once
#include <algorithm>
/** 单腿时间轨迹：只规划目标，不改PWM算法，不读取其他腿的位置。
 * 同一动作时间轴给四条腿采样，各腿有独立起点/终点/延迟/运动时长。
 * 连续ADC目标允许跨越0/4095，计划方向在整个段内固定。
 */
struct LegTimePlan {
  float from = 0, to = 0, duration = 0, delay = 0;
  bool smooth = false;
  int route = 0;
  void set(float start, float end, float moveMs, float delayMs = 0, bool ease = false,
           int fixedDirection = 0) {
    from = start; to = end; duration = std::max(0.0f, moveMs);
    delay = std::max(0.0f, delayMs); smooth = ease;
    route = fixedDirection > 0 ? 1 : fixedDirection < 0 ? -1 : 0;
  }
  float phase(float elapsed) const {
    if (elapsed < delay) return 0;
    return duration > 0 ? std::clamp((elapsed - delay) / duration, 0.0f, 1.0f) : 1;
  }
  float goal(float elapsed) const {
    float p = phase(elapsed);
    if (smooth) p = p * p * (3.0f - 2.0f * p);
    return from + (to - from) * p;
  }
  int direction() const { return route ? route : to > from ? 1 : to < from ? -1 : 0; }
  bool active(float elapsed) const { return elapsed >= delay; }
};
````

## src/actions/PeeAction.h

````cpp
/** PeeAction：撒尿动作；参数值和阶段公式从 复位最终+撒尿1最终.txt 迁移。
 * 执行：右后腿原时间/PWM；左前/右前/左后用ADC目标+PWM拉回支撑。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * 左后抖动按原时间在初始ADC中心±幅度切目标，不能随下沉重新捕获中心。
 * 到位使用原双路255刹车，偏离后主动拉回；阶段只由时间推进，不等腿。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "RearPositionHold.h"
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
    for(auto& hold : supportHold) hold.reset();
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** now/dt=墙钟及实际tick间隔（ms）；单次有限推进，不等待腿到位。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("PEE support PWM LF/RF/LB=%d..%d/%d..%d/%d..%d; fixed initial targets ADC=%d/%d/%d; ready=%d/%d/%d; no stage wait\n",
                   PEE_SUPPORT_MIN_PWM[0],PEE_SUPPORT_MAX_PWM[0],
                   PEE_SUPPORT_MIN_PWM[1],PEE_SUPPORT_MAX_PWM[1],
                   PEE_SUPPORT_MIN_PWM[2],PEE_SUPPORT_MAX_PWM[2],
                   supportTargetADC[0],supportTargetADC[1],supportTargetADC[2],
                   supportHold[0].captured?1:0,supportHold[1].captured?1:0,supportHold[2].captured?1:0);
    Console.printf("PEE LB shake: same initial center, +/- %d ADC; PWM %d..%d; half=%lu ms brake=%lu ms\n",
                   LB_SHAKE_HALF_AMPLITUDE_ADC,PEE_SHAKE_MIN_PWM,LB_SHAKE_PWM,
                   (unsigned long)LB_SHAKE_HALF_PERIOD_MS,(unsigned long)LB_SHAKE_BRAKE_MS);
  }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    for(auto& hold : supportHold) hold.reset();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
    for(int i=0;i<3;++i)
      if(PEE_SUPPORT_MIN_PWM[i]<0 || PEE_SUPPORT_MIN_PWM[i]>PEE_SUPPORT_MAX_PWM[i] ||
         PEE_SUPPORT_MAX_PWM[i]>255) return false;
    if(PEE_SHAKE_MIN_PWM<0 || PEE_SHAKE_MIN_PWM>LB_SHAKE_PWM ||
       !isfinite(PEE_SHAKE_KP) || PEE_SHAKE_KP<=0 ||
       !isfinite(PEE_SHAKE_RAMP_PWM_PER_SECOND) || PEE_SHAKE_RAMP_PWM_PER_SECOND<=0) return false;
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
  TimedLegProgram timedProgram;
  RearPositionHold supportHold[3];
  int supportTargetADC[3] = {};
  int shakeStageIndex=0;
  // 左前/右前/左后独立保持力度；到位刹车，偏移后PWM拉回，不持续顶住。
  const int PEE_SUPPORT_MIN_PWM[3] = {80, 80, 80};
  const int PEE_SUPPORT_MAX_PWM[3] = {200, 200, 200};
  // 左后抖动跟踪力度；中心固定，目标按原50ms半周期切换±25ADC。
  const int PEE_SHAKE_MIN_PWM = 80;
  const float PEE_SHAKE_KP = 8.0f;
  const float PEE_SHAKE_RAMP_PWM_PER_SECOND = 6000.0f;
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};
  float pulseTime(int i, float span, int minimum, int maximum) const {
    const float mean = 0.5f*float(minimum+maximum)/255.0f;
    return span <= 0 || mean <= 0 ? 0 : 1000.0f*span/(TIMED_NOMINAL_RATE[i]*mean);
  }
  void configureTimedProgram() {
    timedProgram.clear();

    auto& lunge=timedProgram.add("LUNGE",0,LUNGE_MAX_MS);
    for(int i=0;i<4;++i) if(PEE_LUNGE_AMP_ADC[i]>LUNGE_DEADBAND)
      lunge.pulse(i,HEAD_SIGN[i]*(i==0?1:-1),pulseTime(i,PEE_LUNGE_AMP_ADC[i],LUNGE_MIN_PWM,LUNGE_MAX_PWM),LUNGE_MIN_PWM,LUNGE_MAX_PWM,0,true,10);
    auto& prep=timedProgram.add("LIFT-PREP",0,LIFT_PREP_MS);
    prep.pulse(3,-HEAD_SIGN[3],pulseTime(3,float(liftFront-PEE_LUNGE_RB_AMP_ADC),SWING_MIN_PWM,SWING_MAX_PWM),SWING_MIN_PWM,SWING_MAX_PWM,0,true,10);
    auto& lift=timedProgram.add("LIFT",float(PEE_SWING_CYCLES)*swingCycleMs);
    const int swingPWM=constrain(int(lroundf(255*3.14159265f*float(liftRear-liftFront)*1000/(float(swingCycleMs)*TIMED_NOMINAL_RATE[3]))),SWING_MIN_PWM,SWING_MAX_PWM);
    lift.oscillate(3,-HEAD_SIGN[3],float(PEE_SWING_CYCLES)*swingCycleMs,float(swingCycleMs),SWING_MIN_PWM,swingPWM);
    auto& rear=timedProgram.add("RB-REAR",0,RB_REAR_MOVE_MS);
    rear.pulse(3,-HEAD_SIGN[3],pulseTime(3,float(liftRear-liftFront),SWING_MIN_PWM,SWING_MAX_PWM),SWING_MIN_PWM,SWING_MAX_PWM,0,true,15);
    shakeStageIndex=timedProgram.count;
    auto& shake=timedProgram.add("LB-SHAKE",0,LB_SHAKE_DURATION_MS);
    shake.oscillate(2,1,float(LB_SHAKE_DURATION_MS),float(LB_SHAKE_HALF_PERIOD_MS),LB_SHAKE_PWM,LB_SHAKE_PWM,TimedLegProgram::Shake,true,LB_SHAKE_BRAKE_MS);
  }

  int timedLegCommand(TimedLegProgram& program, int i, uint32_t now,
                      float wall, float speed) override {
    const auto& leg=program.stages[program.index].legs[i];
    if(i==3) return leg.command(wall,program.motionElapsed,speed); // Original RB action.
    const bool fresh=adcFilterReady[i] && adcCandidateAcceptedThisTick[i] &&
                     !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
    auto& hold=supportHold[i];
    if(!hold.captured) {
      if(!fresh) return 0;
      // Capture once before this leg moves. Front targets retain the original
      // lunge offsets; LB's ignored 5-count lunge stays at its initial ADC.
      const int offset=program.index==0 && PEE_LUNGE_AMP_ADC[i]>LUNGE_DEADBAND
                       ? HEAD_SIGN[i]*(i==0?1:-1)*PEE_LUNGE_AMP_ADC[i] : 0;
      supportTargetADC[i]=normalizeADC(adc[i]+offset);
      hold.setTarget(supportTargetADC[i],now);
    }
    if(program.index==0) {
      const int planned=leg.command(wall,program.motionElapsed,speed);
      if(planned!=0) return fresh ? planned : 0; // Preserve original preparation pulse.
    }
    RearPositionHold::Config c;
    c.minimumPWM=PEE_SUPPORT_MIN_PWM[i]; c.maximumPWM=PEE_SUPPORT_MAX_PWM[i];
    c.innerADC=LOCK_DEADBAND; c.outerADC=SUPPORT_CAPTURE_DEADBAND;
    c.kp=SUPPORT_CAPTURE_KP;
    hold.targetADC=supportTargetADC[i]; // No adopting a sagged/overshot position.
    if(i==2 && program.index==shakeStageIndex) {
      const uint32_t elapsed=uint32_t(now-program.wallStart);
      const uint32_t half=elapsed/LB_SHAKE_HALF_PERIOD_MS;
      const uint32_t within=elapsed%LB_SHAKE_HALF_PERIOD_MS;
      if(within>=LB_SHAKE_HALF_PERIOD_MS-LB_SHAKE_BRAKE_MS)
        return hold.command(adc[i],false,now,c); // Keep original 10ms brake tail.
      hold.targetADC=normalizeADC(supportTargetADC[i]+((half&1U)?-1:1)*LB_SHAKE_HALF_AMPLITUDE_ADC);
      c.minimumPWM=PEE_SHAKE_MIN_PWM; c.maximumPWM=LB_SHAKE_PWM;
      c.innerADC=LB_SHAKE_DEADBAND; c.outerADC=LB_SHAKE_DEADBAND+1;
      // Short alternating targets: no 50ms static confirmation, target-error
      // filter or derivative of the target. Arrival/crossing still brakes now.
      c.confirmMS=0; c.filterMS=0; c.kd=0; c.kp=PEE_SHAKE_KP;
      c.risePWMPerSecond=PEE_SHAKE_RAMP_PWM_PER_SECOND;
    }
    return hold.command(adc[i],fresh,now,c);
  }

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
  const int PEE_LUNGE_RF_AMP_ADC = 80;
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
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    liftMid = 0.5f * (float)(liftFront + liftRear);
    liftHalfAmp = 0.5f * (float)(liftRear - liftFront);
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

};
````

## src/actions/RearPositionHold.h

````cpp
/** Greeting-only position keeper. Target may be assigned before ADC-driven RISE.
 * No integral, relearning, arrival wait or stage timer; output is desired ADC direction.
 */
#pragma once
#include "../hardware/AdcMath.h"
#include <algorithm>
#include <cmath>
struct RearPositionHold {
  struct Config {
    int innerADC = 16, outerADC = 36, minimumPWM = 65, maximumPWM = 200;
    uint32_t confirmMS = 50;
    float filterMS = 30, kp = 1.4f, kd = 0.08f, risePWMPerSecond = 1200;
  };
  bool captured = false, primed = false;
  int targetADC = 0, activeSign = 0, pendingSign = 0;
  uint32_t previousNow = 0, pendingSince = 0;
  float error = 0, velocity = 0, magnitude = 0;
  void reset() { *this = RearPositionHold{}; }
  void setTarget(int value, uint32_t now) {
    reset(); captured = true; targetADC = AdcMath::normalizeADC(value);
    previousNow = now;
  }
  int command(int measured, bool valid, uint32_t now, const Config& c) {
    // A stale/rejected measurement cannot sustain motor drive. Preserve the
    // target on dropout; recovery must confirm displacement again.
    if (!valid || c.maximumPWM <= 0) {
      primed = false; activeSign = pendingSign = 0; magnitude = 0;
      previousNow = now; return 0;
    }
    if (!captured) {
      captured = true; targetADC = AdcMath::normalizeADC(measured);
      primed = true; error = velocity = magnitude = 0;
      previousNow = now; return 0;
    }
    const uint32_t elapsed = uint32_t(now-previousNow);
    previousNow = now;
    const float sample = float(AdcMath::circularSignedDelta(targetADC,measured));
    // ADC already passed the shared hardware filter. At arrival/crossing,
    // brake NOW rather than waiting for the extra error low-pass to catch up.
    if (std::fabs(sample)<=c.innerADC || (activeSign && sample*activeSign<=0)) {
      error=sample; velocity=magnitude=0; primed=true;
      activeSign=pendingSign=0; return 0;
    }
    if (!primed) {
      error = sample; velocity = 0; primed = true;
    } else if (elapsed > 0) {
      const float alpha = float(elapsed)/(c.filterMS+float(elapsed));
      const float old = error;
      error += alpha*(sample-error);
      // Positive velocity means measured ADC is increasing; damp approach
      // to the target before braking, with no derivative of a moving target.
      velocity += alpha*((old-error)*1000.0f/float(elapsed)-velocity);
    }
    const float distance = std::fabs(error);
    const int sign = error >= 0 ? 1 : -1;
    if (activeSign && (distance <= c.innerADC || sign != activeSign)) {
      activeSign = pendingSign = 0; magnitude = 0; return 0;
    }
    if (!activeSign) {
      if (distance < c.outerADC) { pendingSign = 0; magnitude = 0; return 0; }
      if (pendingSign != sign) { pendingSign = sign; pendingSince = now; }
      if (uint32_t(now-pendingSince) < c.confirmMS) return 0;
      activeSign = sign; pendingSign = 0;
    }
    const float effort = c.kp*distance-c.kd*velocity*float(activeSign);
    if (effort <= 0) { magnitude = 0; return 0; }
    const float desired = std::min(float(c.maximumPWM),std::max(float(c.minimumPWM),effort));
    // Rise gently; reaching the deadband or stopping always brakes immediately.
    magnitude = std::min(desired,magnitude+c.risePWMPerSecond*float(std::min<uint32_t>(elapsed,50))/1000.0f);
    return activeSign*int(std::lround(magnitude));
  }
};
````

## src/actions/ResetOnlyAction.h

````cpp
/** Reset按钮由管理器请求一次公共复位；此类作为注册表可扩展的无轨迹动作。 */
#pragma once
#include "IAction.h"
class ResetOnlyAction final : public IAction {
 public:
  const char* name() const override {
    return "复位";
  }
  ActionType type() const override {
    return ActionType::Reset;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {
    done = true;
  }
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return done;
  }
  void cancel() override {
    done = true;
  }
  void printParameters() override {}
  bool validate() override {
    return true;
  }

 private:
  bool done = true;
};
````

## src/actions/RollLeftAction.h

````cpp
/** RollLeftAction：左翻滚动作；参数值和阶段公式从 复位最终+左翻滚最终(2).txt 迁移。
 * 执行：前两阶段定时；第三阶段两蹬伸腿ADC全力到顶，锁存刹车保持后回拉。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * PUSH-A两腿独立255蹬伸，到顶立即锁存；均锁存后刹车保持600ms，再执行原回拉。
 * 未到目标或回拉超时即静默刹车、结束本次动作，由调度器归中，不再执行后续翻滚段。
 * 最高点指本腿设定ADC蹬伸终点；不测机身高度。归中由原ResetService负责。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class RollLeftAction final : public ActionSupport {
 public:
  explicit RollLeftAction(Hardware& hardware) : ActionSupport(hardware, true) {}

  const char* name() const override {
    return "左翻滚";
  }
  ActionType type() const override {
    return ActionType::RollLeft;
  }
  uint8_t version() const override {
    return 1;
  }
  /** now=当前millis；公共复位已完成后进入轨迹，初始化本次缓存，无等待。 */
  void begin(uint32_t now) override {
    startLifecycle();
    resetPushTravel();
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** PUSH-A两腿到顶锁存并定时刹车保持后回拉；双腿回拉完成才进入原收尾。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    if(timedProgram.index==2 && !timedProgram.holding && STAGE3_ON) {
      outputTimedProgram(timedProgram,now,speedScale);
      if(pushTimeout) { markFinished(); return; }
      if(pushTravel[LEG_RF].reached && pushTravel[LEG_LB].reached && !pushTravel[LEG_RF].returning) {
        // 到顶标志锁存，不因ADC偏移或掉采样重新驱动，也不重计保持时间。
        if(!peakHoldTiming) { peakHoldTiming=true; peakHoldStart=now; }
        if(peakHoldTiming && uint32_t(now-peakHoldStart)>=ROLL3_HOLD_MS) {
          for(int i:{LEG_RF,LEG_LB}) { pushTravel[i].returning=true; pushTravel[i].returnStart=now; }
          Console.printf("%s PUSH-A both peaks brake-latched %lu ms; return\n",name(),(unsigned long)ROLL3_HOLD_MS);
          outputTimedProgram(timedProgram,now,speedScale);
          if(pushTimeout) { markFinished(); return; }
        }
      }
      if(pushTravel[LEG_RF].done && pushTravel[LEG_LB].done) {
        ++timedProgram.index;
        timedProgram.wallStart=now;
        timedProgram.motionElapsed=0;
        outputTimedProgram(timedProgram,now,speedScale);
      }
    } else updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("PUSH-A ADC kick/return PWM=255; peak hold=BRAKE LATCH, no position PWM; RF/LB push=%ld/%ld return=%ld/%ld\n",
                   ROLL3_PUSH_DELTA_RF,ROLL3_PUSH_DELTA_LB,ROLL3_RETURN_DELTA_RF,ROLL3_RETURN_DELTA_LB);
    Console.printf("PUSH-A kick limit=%lu ms; both peaks latched brake hold=%lu ms; return limit=%lu ms\n",
                   (unsigned long)ROLL3_PUSH_MAX_MS,(unsigned long)ROLL3_HOLD_MS,
                   (unsigned long)ROLL3_RETRACT_MAX_MS);
  }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  bool isTestHold() const override { return timedProgram.holding; }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    resetPushTravel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    rollStableTiming = false;
    roll2HoldStarted = false;
    rollStageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
    if(ROLL3_DEADBAND>=ROLL3_PUSH_DELTA_RF || ROLL3_DEADBAND>=ROLL3_PUSH_DELTA_LB ||
       ROLL3_DEADBAND>=-ROLL3_RETURN_DELTA_RF || ROLL3_DEADBAND>=-ROLL3_RETURN_DELTA_LB ||
       ROLL3_PUSH_DIR_RF!=-ROLL3_RETURN_DIR_RF || ROLL3_PUSH_DIR_LB!=-ROLL3_RETURN_DIR_LB ||
       ROLL3_PUSH_MAX_MS==0 || ROLL3_PUSH_MAX_MS>10000 || ROLL3_RETURN_MAX_MS==0 ||
       ROLL3_RETRACT_MAX_MS==0 || ROLL3_RETRACT_MAX_MS>4000) return false;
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
  TimedLegProgram timedProgram;
  struct PushTravel {
    bool captured=false, reached=false, returning=false, done=false;
    int previousADC=0, direction=0;
    long position=0, peak=0, returnTarget=0;
    uint32_t returnStart=0;
  };
  PushTravel pushTravel[4];
  bool peakHoldTiming=false;
  uint32_t peakHoldStart=0;
  bool pushTimeout=false;
  void resetPushTravel() {
    for(auto& move:pushTravel) move=PushTravel{};
    peakHoldTiming=false; peakHoldStart=0; pushTimeout=false;
  }
  bool freshPushADC(int i) const {
    return adcFilterReady[i] && adcCandidateAcceptedThisTick[i] && !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
  }
  int stopForPushTimeout() {
    // 到位超时仅标记本次动作结束；update统一刹车并交给原AfterAction归中，不输出告警。
    pushTimeout=true;
    return 0;
  }
  int timedLegCommand(TimedLegProgram& program,int i,uint32_t now,
                      float wall,float speed) override {
    if(pushTimeout) return 0;
    const auto& leg=program.stages[program.index].legs[i];
    if(program.index!=2 || (i!=LEG_RF && i!=LEG_LB))
      return leg.command(wall,program.motionElapsed,speed);
    auto& move=pushTravel[i];
    if(move.done) return 0;
    const bool fresh=freshPushADC(i);
    if(!fresh) {
      if(!move.reached && wall>=leg.delay+ROLL3_PUSH_MAX_MS) return stopForPushTimeout();
      if(move.returning && uint32_t(now-move.returnStart)>=ROLL3_RETRACT_MAX_MS) return stopForPushTimeout();
      return 0;
    }
    if(!move.captured) {
      move.captured=true; move.previousADC=adc[i]; move.position=adc[i];
      move.direction=leg.direction;
      const long pushSpan=i==LEG_RF ? ROLL3_PUSH_DELTA_RF : ROLL3_PUSH_DELTA_LB;
      const long returnSpan=-(i==LEG_RF ? ROLL3_RETURN_DELTA_RF : ROLL3_RETURN_DELTA_LB);
      move.peak=move.position+move.direction*pushSpan;
      // Anchor return to the planned peak, not an overshot measurement.
      move.returnTarget=move.peak-move.direction*returnSpan;
    } else {
      move.position+=circularSignedDelta(adc[i],move.previousADC);
      move.previousADC=adc[i];
    }
    if(wall<leg.delay) return 0;
    if(!move.reached && (move.peak-move.position)*move.direction<=ROLL3_DEADBAND) move.reached=true;
    if(!move.reached && wall>=leg.delay+ROLL3_PUSH_MAX_MS) return stopForPushTimeout();
    if(move.returning) {
      goalADC[i]=normalizeADC(int(move.returnTarget));
      if((move.position-move.returnTarget)*move.direction<=ROLL3_DEADBAND) {
        move.done=true; return 0;
      }
      if(uint32_t(now-move.returnStart)>=ROLL3_RETRACT_MAX_MS) return stopForPushTimeout();
      return -move.direction*MAX_PWM;
    }
    goalADC[i]=normalizeADC(int(move.peak));
    // 到顶后永久锁存到本次回拉开始；0命令由原驱动转换为双路刹车。
    if(move.reached) return 0;
    return move.direction*MAX_PWM;
  }
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};
  float pulseTime(int i, float span, int minimum, int maximum) const {
    const float mean = 0.5f*float(minimum+maximum)/255.0f;
    return span <= 0 || mean <= 0 ? 0 : 1000.0f*span/(TIMED_NOMINAL_RATE[i]*mean);
  }
  void configureTimedProgram() {
    timedProgram.clear();

    auto& tip=timedProgram.add("TIP",0,ROLL1_MAX_MS,STAGE1_ON);
    const float spans[4]={ROLL1_SPAN_LF,ROLL1_SPAN_RF,ROLL1_SPAN_LB,ROLL1_SPAN_RB};
    // Assign by physical roles so the generator can mirror the whole action.
    const int roles[4]={LEG_LF,LEG_RF,LEG_LB,LEG_RB};
    for(int k=0;k<4;++k) {
      const int i=roles[k]; const float delay=i==LEG_RF?float(ROLL1_RF_DELAY_MS):0;
      if(spans[k]>ROLL1_DEADBAND)
        tip.pulse(i,HEAD_SIGN[i]*ROLL1_DIR[i],pulseTime(i,spans[k],ROLL1_MIN_PWM,ROLL1_MAX_PWM),ROLL1_MIN_PWM,ROLL1_MAX_PWM,delay,true,10,true);
    }
    auto& inertia=timedProgram.add("INERTIA",0,ROLL2_MAX_MS,STAGE2_ON);
    inertia.pulse(LEG_LF,-HEAD_SIGN[LEG_LF],std::min(float(ROLL2_MAX_MS-ROLL2_HOLD_MS),pulseTime(LEG_LF,ROLL1_SPAN_LF+ROLL2_REAR_SPAN_LF,ROLL2_MIN_PWM,ROLL2_MAX_PWM)),ROLL2_MIN_PWM,ROLL2_MAX_PWM,0,true,15,true);
    inertia.pulse(LEG_RB,-HEAD_SIGN[LEG_RB],std::min(float(ROLL2_MAX_MS-ROLL2_HOLD_MS),pulseTime(LEG_RB,fabsf(ROLL2_REAR_SPAN_RB-ROLL1_SPAN_RB),ROLL2_MIN_PWM,ROLL2_MAX_PWM)),ROLL2_MIN_PWM,ROLL2_MAX_PWM,0,true,15,true);
    auto& push=timedProgram.add("PUSH-A",0,ROLL3_PUSH_MAX_MS+ROLL3_LB_DELAY_MS+ROLL3_HOLD_MS+ROLL3_RETRACT_MAX_MS,STAGE3_ON);
    push.pulse(LEG_RF,HEAD_SIGN[LEG_RF]*ROLL3_PUSH_DIR_RF,ROLL3_PUSH_MAX_MS,MAX_PWM,MAX_PWM,0,true);
    push.pulse(LEG_LB,HEAD_SIGN[LEG_LB]*ROLL3_PUSH_DIR_LB,ROLL3_PUSH_MAX_MS,MAX_PWM,MAX_PWM,ROLL3_LB_DELAY_MS,true);
    auto& hold=timedProgram.add("PUSH-B",0,ROLL3_HOLD_MAX_MS);
    hold.pulse(LEG_LF,HEAD_SIGN[LEG_LF],pulseTime(LEG_LF,ROLL2_REAR_SPAN_LF,ROLL3_MIN_PWM,ROLL3_MAX_PWM),ROLL3_MIN_PWM,ROLL3_MAX_PWM,ROLL3_LF_DELAY_MS,true);
    auto& back=timedProgram.add("PUSH-C",0,ROLL3_RETURN_MAX_MS);
    back.pulse(LEG_RB,HEAD_SIGN[LEG_RB],pulseTime(LEG_RB,ROLL2_REAR_SPAN_RB,ROLL3_MIN_PWM,ROLL3_MAX_PWM),ROLL3_MIN_PWM,ROLL3_MAX_PWM,ROLL3_RB_DELAY_MS,true);
  }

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
  float ROLL1_SPAN_LF = 150.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RF = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LB = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RB = 10.0f;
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
  const uint32_t ROLL1_RF_DELAY_MS = 100;
  // 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。
  const uint32_t ROLL1_STABLE_MS = 100;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t ROLL1_MAX_MS = 1000;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL2_REAR_SPAN_LF = 1000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL2_REAR_SPAN_RB = 800.0f;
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
  long ROLL3_PUSH_DELTA_RF = +1105;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_PUSH_DELTA_LB = +600;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_RETURN_DELTA_RF = -1350;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  long ROLL3_RETURN_DELTA_LB = -1350;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_PUSH_DIR_RF = BODY_HEAD;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_PUSH_DIR_LB = BODY_TAIL;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_RETURN_DIR_RF = BODY_TAIL;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int ROLL3_RETURN_DIR_LB = BODY_HEAD;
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
  const uint32_t ROLL3_LB_DELAY_MS = 80;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL3_LF_DELAY_MS = 70;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  const uint32_t ROLL3_RB_DELAY_MS = 70;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t ROLL3_HOLD_MS = 600;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_PUSH_MAX_MS = 4000;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_HOLD_MAX_MS = 1500;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_RETURN_MAX_MS = 1000;
  // PUSH-A两条支撑腿的ADC回拉保护上限；独立于原PUSH-C的1000ms收尾，到位立即停。
  const uint32_t ROLL3_RETRACT_MAX_MS = 2000;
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
  enum RollPushState { P3_PUSH_OUT, P3_HOLD_AND_LF, P3_RETURN_AND_RB, P3_FINISHED };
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
  /** longAbs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long longAbs(long value) {
    return value < 0 ? -value : value;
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
    if (!isfinite(ROLL2_REAR_SPAN_LF) || ROLL2_REAR_SPAN_LF < 0.0f ||
        ROLL2_REAR_SPAN_LF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL2_REAR_SPAN_RB) || ROLL2_REAR_SPAN_RB < 0.0f ||
        ROLL2_REAR_SPAN_RB > MAX_SPAN_ADC)
      return false;
    if (MAX_SPAN_ADC <= 0.0f || MAX_SPAN_ADC >= (float)ADC_PERIOD)
      return false;
    if (longAbs(ROLL3_PUSH_DELTA_RF) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_PUSH_DELTA_LB) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_RETURN_DELTA_RF) > (long)MAX_SPAN_ADC)
      return false;
    if (longAbs(ROLL3_RETURN_DELTA_LB) > (long)MAX_SPAN_ADC)
      return false;
    if (ROLL3_PUSH_DELTA_RF <= 0 || ROLL3_PUSH_DELTA_LB <= 0)
      return false;
    if (ROLL3_RETURN_DELTA_RF >= 0 || ROLL3_RETURN_DELTA_LB >= 0)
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
    if (ROLL1_RF_DELAY_MS >= ROLL1_MAX_MS)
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
    if (ROLL3_LB_DELAY_MS >= ROLL3_PUSH_MAX_MS)
      return false;
    if (ROLL3_LF_DELAY_MS >= ROLL3_HOLD_MAX_MS)
      return false;
    if (ROLL3_RB_DELAY_MS >= ROLL3_RETURN_MAX_MS)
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

};
````

## src/actions/RollRightAction.h

````cpp
// 当前左翻滚的完整左右镜像；由 tools/mirror_right_roll.py 生成。
/** RollRightAction：右翻滚动作；参数值和阶段公式从 复位最终+右翻滚最终(2).txt 迁移。
 * 执行：前两阶段定时；第三阶段两蹬伸腿ADC全力到顶，锁存刹车保持后回拉。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * PUSH-A两腿独立255蹬伸，到顶立即锁存；均锁存后刹车保持600ms，再执行原回拉。
 * 未到目标或回拉超时即静默刹车、结束本次动作，由调度器归中，不再执行后续翻滚段。
 * 最高点指本腿设定ADC蹬伸终点；不测机身高度。归中由原ResetService负责。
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
    resetPushTravel();
    configureTimedProgram();
    timedProgram.begin(now);
    outputTimedProgram(timedProgram,now,speedScale);
  }
  /** PUSH-A两腿到顶锁存并定时刹车保持后回拉；双腿回拉完成才进入原收尾。 */
  void update(uint32_t now, uint32_t dt) override {
    if (finished) return;
    if(timedProgram.index==2 && !timedProgram.holding && STAGE3_ON) {
      outputTimedProgram(timedProgram,now,speedScale);
      if(pushTimeout) { markFinished(); return; }
      if(pushTravel[LEG_LF].reached && pushTravel[LEG_RB].reached && !pushTravel[LEG_LF].returning) {
        // 到顶标志锁存，不因ADC偏移或掉采样重新驱动，也不重计保持时间。
        if(!peakHoldTiming) { peakHoldTiming=true; peakHoldStart=now; }
        if(peakHoldTiming && uint32_t(now-peakHoldStart)>=ROLL3_HOLD_MS) {
          for(int i:{LEG_LF,LEG_RB}) { pushTravel[i].returning=true; pushTravel[i].returnStart=now; }
          Console.printf("%s PUSH-A both peaks brake-latched %lu ms; return\n",name(),(unsigned long)ROLL3_HOLD_MS);
          outputTimedProgram(timedProgram,now,speedScale);
          if(pushTimeout) { markFinished(); return; }
        }
      }
      if(pushTravel[LEG_LF].done && pushTravel[LEG_RB].done) {
        ++timedProgram.index;
        timedProgram.wallStart=now;
        timedProgram.motionElapsed=0;
        outputTimedProgram(timedProgram,now,speedScale);
      }
    } else updateTimedProgram(timedProgram,now,dt,speedScale);
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    if(timedProgram.count==0) configureTimedProgram();
    printTimedProgram(timedProgram);
    Console.printf("PUSH-A ADC kick/return PWM=255; peak hold=BRAKE LATCH, no position PWM; LF/RB push=%ld/%ld return=%ld/%ld\n",
                   ROLL3_PUSH_DELTA_LF,ROLL3_PUSH_DELTA_RB,ROLL3_RETURN_DELTA_LF,ROLL3_RETURN_DELTA_RB);
    Console.printf("PUSH-A kick limit=%lu ms; both peaks latched brake hold=%lu ms; return limit=%lu ms\n",
                   (unsigned long)ROLL3_PUSH_MAX_MS,(unsigned long)ROLL3_HOLD_MS,
                   (unsigned long)ROLL3_RETRACT_MAX_MS);
  }
  const char* phase() override { return cancelled ? "CANCELLED" : finished ? "DONE" : timedProgram.phase(); }
  bool isTestHold() const override { return timedProgram.holding; }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    resetPushTravel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    rollStableTiming = false;
    roll2HoldStarted = false;
    rollStageMs = 0;
  }
  /** 合法返回true；起动及调速前校验，失败不驱动，保留原边界。 */
  bool validate() override {
    for(float rate : TIMED_NOMINAL_RATE) if(!isfinite(rate) || rate<=0) return false;
    if(ROLL3_DEADBAND>=ROLL3_PUSH_DELTA_LF || ROLL3_DEADBAND>=ROLL3_PUSH_DELTA_RB ||
       ROLL3_DEADBAND>=-ROLL3_RETURN_DELTA_LF || ROLL3_DEADBAND>=-ROLL3_RETURN_DELTA_RB ||
       ROLL3_PUSH_DIR_LF!=-ROLL3_RETURN_DIR_LF || ROLL3_PUSH_DIR_RB!=-ROLL3_RETURN_DIR_RB ||
       ROLL3_PUSH_MAX_MS==0 || ROLL3_PUSH_MAX_MS>10000 || ROLL3_RETURN_MAX_MS==0 ||
       ROLL3_RETRACT_MAX_MS==0 || ROLL3_RETRACT_MAX_MS>4000) return false;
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
  TimedLegProgram timedProgram;
  struct PushTravel {
    bool captured=false, reached=false, returning=false, done=false;
    int previousADC=0, direction=0;
    long position=0, peak=0, returnTarget=0;
    uint32_t returnStart=0;
  };
  PushTravel pushTravel[4];
  bool peakHoldTiming=false;
  uint32_t peakHoldStart=0;
  bool pushTimeout=false;
  void resetPushTravel() {
    for(auto& move:pushTravel) move=PushTravel{};
    peakHoldTiming=false; peakHoldStart=0; pushTimeout=false;
  }
  bool freshPushADC(int i) const {
    return adcFilterReady[i] && adcCandidateAcceptedThisTick[i] && !adcLargeJumpRejectedThisTick[i] && !adcRecoveryPending[i];
  }
  int stopForPushTimeout() {
    // 到位超时仅标记本次动作结束；update统一刹车并交给原AfterAction归中，不输出告警。
    pushTimeout=true;
    return 0;
  }
  int timedLegCommand(TimedLegProgram& program,int i,uint32_t now,
                      float wall,float speed) override {
    if(pushTimeout) return 0;
    const auto& leg=program.stages[program.index].legs[i];
    if(program.index!=2 || (i!=LEG_LF && i!=LEG_RB))
      return leg.command(wall,program.motionElapsed,speed);
    auto& move=pushTravel[i];
    if(move.done) return 0;
    const bool fresh=freshPushADC(i);
    if(!fresh) {
      if(!move.reached && wall>=leg.delay+ROLL3_PUSH_MAX_MS) return stopForPushTimeout();
      if(move.returning && uint32_t(now-move.returnStart)>=ROLL3_RETRACT_MAX_MS) return stopForPushTimeout();
      return 0;
    }
    if(!move.captured) {
      move.captured=true; move.previousADC=adc[i]; move.position=adc[i];
      move.direction=leg.direction;
      const long pushSpan=i==LEG_LF ? ROLL3_PUSH_DELTA_LF : ROLL3_PUSH_DELTA_RB;
      const long returnSpan=-(i==LEG_LF ? ROLL3_RETURN_DELTA_LF : ROLL3_RETURN_DELTA_RB);
      move.peak=move.position+move.direction*pushSpan;
      // Anchor return to the planned peak, not an overshot measurement.
      move.returnTarget=move.peak-move.direction*returnSpan;
    } else {
      move.position+=circularSignedDelta(adc[i],move.previousADC);
      move.previousADC=adc[i];
    }
    if(wall<leg.delay) return 0;
    if(!move.reached && (move.peak-move.position)*move.direction<=ROLL3_DEADBAND) move.reached=true;
    if(!move.reached && wall>=leg.delay+ROLL3_PUSH_MAX_MS) return stopForPushTimeout();
    if(move.returning) {
      goalADC[i]=normalizeADC(int(move.returnTarget));
      if((move.position-move.returnTarget)*move.direction<=ROLL3_DEADBAND) {
        move.done=true; return 0;
      }
      if(uint32_t(now-move.returnStart)>=ROLL3_RETRACT_MAX_MS) return stopForPushTimeout();
      return -move.direction*MAX_PWM;
    }
    goalADC[i]=normalizeADC(int(move.peak));
    // 到顶后永久锁存到本次回拉开始；0命令由原驱动转换为双路刹车。
    if(move.reached) return 0;
    return move.direction*MAX_PWM;
  }
  // Initial time conversion estimate from the original 4500 ADC/s roll reference.
  // These four independent constants need mechanical calibration for exact angles.
  const float TIMED_NOMINAL_RATE[4] = {4500,4500,4500,4500};
  float pulseTime(int i, float span, int minimum, int maximum) const {
    const float mean = 0.5f*float(minimum+maximum)/255.0f;
    return span <= 0 || mean <= 0 ? 0 : 1000.0f*span/(TIMED_NOMINAL_RATE[i]*mean);
  }
  void configureTimedProgram() {
    timedProgram.clear();

    auto& tip=timedProgram.add("TIP",0,ROLL1_MAX_MS,STAGE1_ON);
    const float spans[4]={ROLL1_SPAN_RF,ROLL1_SPAN_LF,ROLL1_SPAN_RB,ROLL1_SPAN_LB};
    // Assign by physical roles so the generator can mirror the whole action.
    const int roles[4]={LEG_RF,LEG_LF,LEG_RB,LEG_LB};
    for(int k=0;k<4;++k) {
      const int i=roles[k]; const float delay=i==LEG_LF?float(ROLL1_LF_DELAY_MS):0;
      if(spans[k]>ROLL1_DEADBAND)
        tip.pulse(i,HEAD_SIGN[i]*ROLL1_DIR[i],pulseTime(i,spans[k],ROLL1_MIN_PWM,ROLL1_MAX_PWM),ROLL1_MIN_PWM,ROLL1_MAX_PWM,delay,true,10,true);
    }
    auto& inertia=timedProgram.add("INERTIA",0,ROLL2_MAX_MS,STAGE2_ON);
    inertia.pulse(LEG_RF,-HEAD_SIGN[LEG_RF],std::min(float(ROLL2_MAX_MS-ROLL2_HOLD_MS),pulseTime(LEG_RF,ROLL1_SPAN_RF+ROLL2_REAR_SPAN_RF,ROLL2_MIN_PWM,ROLL2_MAX_PWM)),ROLL2_MIN_PWM,ROLL2_MAX_PWM,0,true,15,true);
    inertia.pulse(LEG_LB,-HEAD_SIGN[LEG_LB],std::min(float(ROLL2_MAX_MS-ROLL2_HOLD_MS),pulseTime(LEG_LB,fabsf(ROLL2_REAR_SPAN_LB-ROLL1_SPAN_LB),ROLL2_MIN_PWM,ROLL2_MAX_PWM)),ROLL2_MIN_PWM,ROLL2_MAX_PWM,0,true,15,true);
    auto& push=timedProgram.add("PUSH-A",0,ROLL3_PUSH_MAX_MS+ROLL3_RB_DELAY_MS+ROLL3_HOLD_MS+ROLL3_RETRACT_MAX_MS,STAGE3_ON);
    push.pulse(LEG_LF,HEAD_SIGN[LEG_LF]*ROLL3_PUSH_DIR_LF,ROLL3_PUSH_MAX_MS,MAX_PWM,MAX_PWM,0,true);
    push.pulse(LEG_RB,HEAD_SIGN[LEG_RB]*ROLL3_PUSH_DIR_RB,ROLL3_PUSH_MAX_MS,MAX_PWM,MAX_PWM,ROLL3_RB_DELAY_MS,true);
    auto& hold=timedProgram.add("PUSH-B",0,ROLL3_HOLD_MAX_MS);
    hold.pulse(LEG_RF,HEAD_SIGN[LEG_RF],pulseTime(LEG_RF,ROLL2_REAR_SPAN_RF,ROLL3_MIN_PWM,ROLL3_MAX_PWM),ROLL3_MIN_PWM,ROLL3_MAX_PWM,ROLL3_RF_DELAY_MS,true);
    auto& back=timedProgram.add("PUSH-C",0,ROLL3_RETURN_MAX_MS);
    back.pulse(LEG_LB,HEAD_SIGN[LEG_LB],pulseTime(LEG_LB,ROLL2_REAR_SPAN_LB,ROLL3_MIN_PWM,ROLL3_MAX_PWM),ROLL3_MIN_PWM,ROLL3_MAX_PWM,ROLL3_LB_DELAY_MS,true);
  }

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
  const int LEG_RF = 1;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_LF = 0;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_RB = 3;
  // 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。
  const int LEG_LB = 2;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_HEAD = +1;
  // 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。
  const int BODY_TAIL = -1;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RF = 150.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LF = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RB = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LB = 10.0f;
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
  long ROLL3_PUSH_DELTA_RB = +600;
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
  uint32_t ROLL3_HOLD_MS = 600;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_PUSH_MAX_MS = 4000;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_HOLD_MAX_MS = 1500;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_RETURN_MAX_MS = 1000;
  // PUSH-A两条支撑腿的ADC回拉保护上限；独立于原PUSH-C的1000ms收尾，到位立即停。
  const uint32_t ROLL3_RETRACT_MAX_MS = 2000;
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
  /** longAbs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long longAbs(long value) {
    return value < 0 ? -value : value;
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
    if (!isfinite(ROLL1_SPAN_RF) || ROLL1_SPAN_RF < 0.0f || ROLL1_SPAN_RF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_LF) || ROLL1_SPAN_LF < 0.0f || ROLL1_SPAN_LF > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_RB) || ROLL1_SPAN_RB < 0.0f || ROLL1_SPAN_RB > MAX_SPAN_ADC)
      return false;
    if (!isfinite(ROLL1_SPAN_LB) || ROLL1_SPAN_LB < 0.0f || ROLL1_SPAN_LB > MAX_SPAN_ADC)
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
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */

};
````

## src/actions/TimedLegProgram.h

````cpp
/** Four independent motor time windows. No sensor input and no leg-arrival state.
 * A stage can require wall time, motion time (dt * speed), or both.
 * An idle leg uses the original hardware brake; coast is explicit.
 */
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
struct TimedLegProgram {
  enum Shape : uint8_t { Pulse, Swing, SineSwing, Shake, Coast, FrontStep };
  struct Leg {
    float delay = 0, duration = 0, period = 0, brakeTail = 0, coastDelay = 0;
    int direction = 0, minimum = 0, maximum = 0;
    // Optional drive after this leg's movement window. Default zero keeps the
    // original brake behavior. No position measurement or arrival condition.
    int supportDirection = 0, supportPWM = 0, supportStartPWM = 0;
    float supportRamp = 0;
    bool wallClock = false, scalePWM = false;
    Shape shape = Pulse;
    float ramp = 0;
    int command(float wall, float motion, float speed) const {
      const float t = (wallClock ? wall : motion) - delay;
      if (t < 0) return 0;
      if (t >= duration) {
        if (supportDirection == 0 || supportPWM <= 0) return 0;
        const float p = supportRamp > 0 ? std::min(1.0f,(t-duration)/supportRamp) : 1.0f;
        const int pwm = int(std::lround(supportStartPWM+(supportPWM-supportStartPWM)*p));
        return supportDirection*std::max(0,std::min(255,pwm));
      }
      if (direction == 0) return 0;
      float gain = 1;
      int sign = direction;
      if (shape == FrontStep) {
        const float p=t/duration;
        if (p<0.25f) gain=std::sin(3.141592654f*p/0.25f);
        else if (p<0.65f) return 0;
        else if (p<0.85f) { sign=-sign; gain=std::sin(3.141592654f*(p-0.65f)/0.20f); }
        else return 0;
      } else if (shape == Swing || shape == SineSwing) {
        const float p = std::fmod(t, period) / period;
        const float v = shape == Swing ? std::sin(6.283185307f*p) : std::cos(6.283185307f*p);
        if (std::fabs(v) < 0.0001f) return 0;
        sign *= v > 0 ? 1 : -1;
        gain = std::fabs(v);
      } else if (shape == Shake) {
        const float p = std::fmod(t, period);
        if (p >= period - brakeTail) return 0;
        sign *= (int(t/period) & 1) ? -1 : 1;
      } else if (ramp > 0) {
        // Gentle start/end determined solely by time, never by measured position.
        gain = std::min(1.0f, std::min(t/ramp, (duration-t)/ramp));
      }
      float pwm = minimum + (maximum-minimum)*gain;
      if (scalePWM) pwm *= speed;
      const int magnitude = std::max(0, std::min(255, int(std::lround(pwm))));
      return sign*magnitude;
    }
  };
  struct Stage {
    const char* name = "DONE";
    float wallDuration = 0, motionDuration = 0, motionDelayWall = 0;
    bool enabled = true;
    Leg legs[4];
    void pulse(int i, int dir, float duration, int minimum, int maximum,
               float delay=0, bool wall=false, float ramp=0, bool scalePWM=false) {
      Leg& p = legs[i];
      p.direction=dir; p.duration=std::max(0.0f,duration); p.delay=delay;
      p.minimum=minimum; p.maximum=maximum; p.wallClock=wall;
      p.ramp=ramp; p.scalePWM=scalePWM;
    }
    void oscillate(int i, int dir, float duration, float period, int minimum,
                   int maximum, Shape shape=Swing, bool wall=false, float brakeTail=0) {
      pulse(i,dir,duration,minimum,maximum,0,wall);
      legs[i].period=period; legs[i].shape=shape; legs[i].brakeTail=brakeTail;
    }
  };
  static constexpr int CAPACITY = 12;
  Stage stages[CAPACITY];
  int count = 0, index = 0;
  uint32_t wallStart = 0;
  float motionElapsed = 0;
  bool holding = false;
  void clear() { count=0; index=0; motionElapsed=0; holding=false; }
  Stage& add(const char* name, float motion=0, float wall=0, bool enabled=true) {
    Stage& s=stages[count++]; s=Stage{};
    s.name=name; s.motionDuration=motion; s.wallDuration=wall; s.enabled=enabled;
    return s;
  }
  void begin(uint32_t now) { index=0; wallStart=now; motionElapsed=0; holding=false; }
  bool advance(uint32_t now, uint32_t dt, float speed) {
    if (index>=count || holding) return index>=count;
    if (!stages[index].enabled) { holding=true; return false; }
    Stage& s=stages[index];
    const float wall=float(uint32_t(now-wallStart));
    const float before=std::max(0.0f,wall-float(dt));
    motionElapsed += (std::max(0.0f,wall-s.motionDelayWall)-
                      std::max(0.0f,before-s.motionDelayWall))*speed;
    if (float(uint32_t(now-wallStart))>=s.wallDuration && motionElapsed>=s.motionDuration) {
      ++index; wallStart=now; motionElapsed=0;
      if (index<count && !stages[index].enabled) holding=true;
    }
    return index>=count;
  }
  const char* phase() const { return index<count ? stages[index].name : "DONE"; }
};
````

## src/actions/TurnLeftAction.h

````cpp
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
````

## src/actions/TurnRightAction.h

````cpp
/** TurnRightAction：右转动作；参数值和阶段公式从 复位最终+右转最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class TurnRightAction final : public ActionSupport {
 public:
  explicit TurnRightAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "右转";
  }
  ActionType type() const override {
    return ActionType::TurnRight;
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
  const bool RIGHT_SIDE[4] = {false, true, false, true};
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  const int RIGHT_REAR_OFFSET_ADC[4] = {0, 150, 0, 150};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float RIGHT_SWAY_AMPLITUDE_ADC[4] = {0.0f, 150.0f, 0.0f, 100.0f};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float TURN_FRONT_SPAN[4] = {300.0f, 0.0f, 300.0f, 0.0f};
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float TURN_REAR_SPAN[4] = {100.0f, 0.0f, 100.0f, 0.0f};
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
  const float RIGHT_MOVE_KP = 2.3f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RIGHT_MOVE_MIN_PWM = 180;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int RIGHT_MOVE_MAX_PWM = 220;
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
    LEFT_RETURN = 0,
    LEFT_TO_CENTER = 1,
    LEFT_PAUSE = 2,
    LEFT_PUSH = 3,
    RIGHT_HOLD = 6,
    RIGHT_SWAY = 7
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  Stage stage[4] = {LEFT_RETURN, RIGHT_HOLD, LEFT_RETURN, RIGHT_HOLD};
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
    return RIGHT_SIDE[i] ? CENTER[i] - HEAD_SIGN[i] * RIGHT_REAR_OFFSET_ADC[i] : CENTER[i];
  }
  /** turnOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float turnOffset(int i, float timeMs, Stage& outStage) {
    timeMs = fmodf(timeMs, cycleMs);
    if (timeMs < 0.0f)
      timeMs += cycleMs;
    const float rear = TURN_REAR_SPAN[i];
    if (RIGHT_SIDE[i]) {
      outStage = RIGHT_HOLD;
      return -(float)RIGHT_REAR_OFFSET_ADC[i];
    }
    const float front = TURN_FRONT_SPAN[i];
    if (timeMs < halfCycleMs) {
      outStage = LEFT_RETURN;
      float p = smooth(timeMs / halfCycleMs);
      return -rear + (front + rear) * p;
    }
    float u = timeMs - halfCycleMs;
    if (u < TO_CENTER_MS) {
      outStage = LEFT_TO_CENTER;
      float p = smooth(u / TO_CENTER_MS);
      return front * (1.0f - p);
    }
    u -= TO_CENTER_MS;
    if (u < (float)PAUSE_MS) {
      outStage = LEFT_PAUSE;
      return 0.0f;
    }
    outStage = LEFT_PUSH;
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
        return "TURN_RIGHT";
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
      stage[i] = RIGHT_SIDE[i] ? RIGHT_HOLD : LEFT_RETURN;
      gaitAppliedCommand[i] = 0;
      gaitTracking[i] = false;
      gaitReverseBrakeTicks[i] = 0;
      brakeLeg(i);
    }
    turnStart = now;
    gaitClockMs = 0.0f;

    setState(ST_TURNING, now);
    Console.println("RIGHT TURN started: RF follows LF, RB follows LB");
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
  /** swayRightPose：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void swayRightPose(int i, float startBlend) {
    const int left = i - 1;
    Stage leftStage;
    float x = turnOffset(left, gaitClockMs + PHASE_OFF[left] * cycleMs, leftStage);
    float front = TURN_FRONT_SPAN[left];
    float rear = TURN_REAR_SPAN[left];
    float wave = x >= 0.0f ? x / front : x / rear;
    wave = clampf(wave, -1.0f, 1.0f);
    float amplitude = RIGHT_SWAY_AMPLITUDE_ADC[i];
    float rawGoal = startPoseTarget(i) + HEAD_SIGN[i] * amplitude * wave;
    float goal = (float)CENTER[i] + (rawGoal - (float)CENTER[i]) * startBlend;
    target[i] = goal;
    stage[i] = RIGHT_SWAY;
    if (leftStage == LEFT_PAUSE || amplitude <= 0.0f) {
      stage[i] = RIGHT_HOLD;
      stopGaitLeg(i);
      return;
    }
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    int pwm = constrain((int)(RIGHT_MOVE_KP * errorAbs), RIGHT_MOVE_MIN_PWM, RIGHT_MOVE_MAX_PWM);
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
      if (RIGHT_SIDE[i]) {
        swayRightPose(i, startBlend);
        continue;
      }
      float offset = turnOffset(i, gaitClockMs + PHASE_OFF[i] * cycleMs, stage[i]);
      if (stage[i] == LEFT_PAUSE) {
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
      if (RIGHT_REAR_OFFSET_ADC[i] < 0)
        return false;
      if (!RIGHT_SIDE[i] && RIGHT_REAR_OFFSET_ADC[i] != 0)
        return false;
      if (!isfinite(RIGHT_SWAY_AMPLITUDE_ADC[i]) || RIGHT_SWAY_AMPLITUDE_ADC[i] < 0.0f)
        return false;
      int startGoal = startPoseTarget(i);
      if (startGoal < 0 || startGoal >= ADC_PERIOD)
        return false;
      if (RIGHT_SIDE[i]) {
        if (TURN_FRONT_SPAN[i] != 0.0f || TURN_REAR_SPAN[i] != 0.0f)
          return false;
        float rightLow = startGoal - RIGHT_SWAY_AMPLITUDE_ADC[i];
        float rightHigh = startGoal + RIGHT_SWAY_AMPLITUDE_ADC[i];
        if (rightLow < 0.0f || rightHigh >= ADC_PERIOD)
          return false;
      } else {
        if (RIGHT_SWAY_AMPLITUDE_ADC[i] != 0.0f)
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
           RIGHT_MOVE_KP > 0.0f && RIGHT_MOVE_MIN_PWM > 0 &&
           RIGHT_MOVE_MIN_PWM <= RIGHT_MOVE_MAX_PWM && RIGHT_MOVE_MAX_PWM <= MAX_PWM &&
           GAIT_PWM_SLEW_STEP > 0 && GAIT_PWM_SLEW_STEP <= MAX_PWM && GAIT_REVERSE_BRAKE_TICKS > 0;
  }
};
````

## src/app/ActionManager.h

````cpp
/** ActionManager：静态版本注册、同键排队、异键立即取消。所有轨迹前后调用同一ResetService。
 * 相邻动作之间的一次AfterAction复位同时满足下一段的前置条件，避免无意义重复释放/归中。
 * RELEASE保持nSLEEP低；BRAKE保持满刹车；STOP取消后复位；OTA上传期间拒绝运动请求。
 */
#pragma once
#include "../actions/IAction.h"
#include "../hardware/Hardware.h"
#include "../hardware/NetworkConfig.h"
#include "../services/IResetControl.h"
#include "../services/IOtaControl.h"
#include "../services/FaultManager.h"
#include "../services/InputEvent.h"
#include "ActionPolicy.h"
enum class ManagerState : uint8_t {
  BootReset,
  Idle,
  WaitRadioOff,
  BeforeReset,
  Running,
  AfterReset,
  OtaMode,
  Fault,
  Released,
  ManualBrake
};
class ActionManager {
 public:
  ActionManager(Hardware& hardware, IResetControl& resetService, IOtaControl& otaService,
                FaultManager& faultService)
      : hw(hardware), reset(resetService), ota(otaService), faults(faultService) {}
  /** 静态实例注册，最多每种4版本，注册顺序即轮转顺序；版本号必须唯一。 */
  bool registerAction(IAction& action) {
    if (uint8_t(action.type()) >= uint8_t(ActionType::Count))
      return false;
    auto& row = registry[uint8_t(action.type())];
    if (row.count >= kVersions)
      return false;
    for (uint8_t i = 0; i < row.count; ++i)
      if (row.items[i]->version() == action.version())
        return false;
    row.items[row.count++] = &action;
    return true;
  }
  bool validateAll() {
    for (auto& row : registry)
      for (uint8_t i = 0; i < row.count; ++i)
        if (!row.items[i]->validate()) {
          Console.printf("ERROR invalid action=%s V%u\n", row.items[i]->name(),
                         row.items[i]->version());
          return false;
        }
    return true;
  }
  void boot(uint32_t now, bool valid) {
    if (!valid) {
      fail("PWM/configuration initialization failed", now);
      return;
    }
    hw.allowMotion(ota.isOff());
    if (!reset.requestReset({ResetReason::Boot, false, true}, now)) {
      fail("boot radio interlock", now);
      return;
    }
    setState(ManagerState::BootReset);
  }
  /** 主循环输入路径。取消/刹车在本调用立刻执行，复位和新动作随后10ms tick推进。 */
  void handle(const InputEvent& e) {
    uint32_t now = millis();
    Console.printf("INPUT src=%u button=%u press=%u time=%lu\n", unsigned(e.origin),
                   unsigned(e.button), unsigned(e.press), (unsigned long)e.timestamp);
    if (e.button == ButtonId::HELP) {
      help();
      return;
    }
    if (e.button == ButtonId::LOG) {
      verbose = !verbose;
      Console.printf("LOG=%u dropped=%lu\n", verbose, (unsigned long)Console.droppedCount());
      return;
    }
    if (ota.isUploading() || ota.blocksInput(e.timestamp)) {
      Console.println("WARN command rejected: OTA upload/buffer isolation; motors released");
      return;
    }
    switch (e.button) {
      case ButtonId::POSITION:
        printPosition();
        return;
      case ButtonId::NOISE:
        if (!ota.isOff()) {
          Console.println("NOISE unavailable with WiFi; close window using r or s, then n");
          return;
        }
        if (state != ManagerState::Released && state != ManagerState::ManualBrake &&
            state != ManagerState::Idle) {
          Console.println("NOISE needs idle/brake/release; use s then n");
          return;
        }
        noiseRemaining = kNoiseSamples;
        for (int i = 0; i < 4; ++i) {
          noiseMin[i] = 4095;
          noiseMax[i] = 0;
        }
        Console.println("NOISE bounded 100-tick diagnostic (BLE on); no trajectory change");
        return;
      case ButtonId::SPEED_UP:
      case ButtonId::SPEED_DOWN:
      case ButtonId::SPEED_1:
      case ButtonId::SPEED_2:
      case ButtonId::SPEED_3:
        if (current) {
          char c = e.button == ButtonId::SPEED_UP ? '+'
                   : e.button == ButtonId::SPEED_DOWN
                       ? '-'
                       : char('1' + uint8_t(e.button) - uint8_t(ButtonId::SPEED_1));
          current->adjustSpeed(c);
        } else
          Console.println("SPEED ignored: no active action");
        return;
      case ButtonId::RELEASE:
        stopCurrent();
        hw.motor.releaseAllHardware();
        ota.close("RELEASE");
        setState(ManagerState::Released);
        hw.data.state = ST_RELEASED;
        return;
      case ButtonId::BRAKE:
        stopCurrent();
        hw.motor.brakeAllHardware();
        ota.close("BRAKE");
        setState(ManagerState::ManualBrake);
        hw.data.state = ST_MANUAL_BRAKE;
        return;
      case ButtonId::OTA:
        stopCurrent();
        hw.motor.releaseAllHardware();
        ota.open(now, true);
        setState(ManagerState::OtaMode);
        return;
      case ButtonId::STOP:
        stopCurrent();
        requestBefore(nullptr, ResetReason::Interrupted, now);
        return;
      case ButtonId::RESET:
        stopCurrent();
        requestBefore(nullptr, ResetReason::User, now);
        return;
      default:
        break;
    }
    ActionType type = actionType(e.button);
    if (type == ActionType::Count)
      return;
    auto& row = registry[uint8_t(type)];
    if (!row.count) {
      Console.println("TODO DANCE: source missing; no trajectory registered");
      return;
    }
    bool same = (current && current->type() == type) || (pending && pending->type() == type);
    if (same && queueCount == ActionPolicy::QUEUE_CAPACITY) {
      Console.println("WARN same-button queue full; command rejected, version index unchanged");
      return;
    }
    IAction* selected = row.items[row.next];
    row.next = (row.next + 1) % row.count;
    Console.printf("SELECT action=%s V%u nextIndex=%u\n", selected->name(), selected->version(),
                   row.next);
    if (same) {
      queue[queueTail] = selected;
      queueTail = (queueTail + 1) % ActionPolicy::QUEUE_CAPACITY;
      ++queueCount;
      Console.printf("QUEUE count=%u\n", queueCount);
      return;
    }
    bool interrupted = current || pending || state == ManagerState::BootReset ||
                       state == ManagerState::BeforeReset || state == ManagerState::AfterReset;
    stopCurrent();
    requestBefore(selected, interrupted ? ResetReason::Interrupted : ResetReason::BeforeAction,
                  now);
  }
  /** 每10ms调用，dt是实际间隔；动作内部保留各自dt裁剪/速度时间语义。 */
  void update(uint32_t now, uint32_t dt) {
    if (ota.isUploading())
      return;
    if (ota.takeExpired()) {
      if (state == ManagerState::Fault || state == ManagerState::Released ||
          state == ManagerState::ManualBrake) {
        ota.open(now, true);
        return;
      }
      stopCurrent();
      expiredReset = true;
      requestBefore(nullptr, ResetReason::WindowExpired, now);
    }
    if (state == ManagerState::WaitRadioOff) {
      if (ota.isOff()) {
        hw.allowMotion(true);
        if (!reset.requestReset({reason, true, true}, now)) {
          fail("reset refused after WiFi OFF", now);
          return;
        }
        setState(ManagerState::BeforeReset);
      }
      return;
    }
    if (state == ManagerState::BootReset || state == ManagerState::BeforeReset ||
        state == ManagerState::AfterReset) {
      if (!ota.isOff()) {
        fail("radio unexpectedly on during reset", now);
        return;
      }
      hw.filter.sampleAll();
      reset.update(now);
      if (reset.isFault()) {
        fail("unified homing timeout", now);
        return;
      }
      if (!reset.isDone())
        return;
      if (state == ManagerState::AfterReset) {
        current = nullptr;
        if (queueCount) {
          pending = dequeue();
          startPending(now);
          return;
        }
      }
      if (pending) {
        startPending(now);
        return;
      }
      if (expiredReset && NetworkConfig::AUTO_ACTION_AFTER_WINDOW) {
        expiredReset = false;
        auto& row = registry[uint8_t(ActionType::Forward)];
        if (row.count) {
          pending = row.items[row.next];
          row.next = (row.next + 1) % row.count;
          startPending(now);
          return;
        }
      }
      expiredReset = false;
      enterIdle(now);
      return;
    }
    if (state == ManagerState::Running) {
      if (!ota.isOff() || !hw.data.motionAllowed) {
        fail("radio interlock while moving", now);
        return;
      }
      hw.filter.sampleAll();
      current->update(now, dt);
      if (current->isFault()) {
        fail("action reported fault", now);
        return;
      }
      if (current->isFinished()) {
        hw.motor.brakeAllHardware();
        if (!reset.requestReset({ResetReason::AfterAction, true, true}, now)) {
          fail("after-action reset refused", now);
          return;
        }
        setState(ManagerState::AfterReset);
      }
    } else if (state == ManagerState::Idle) {
      hw.motor.brakeAllHardware();
      if (now - idleSince >= NetworkConfig::IDLE_WINDOW_DELAY_MS) {
        ota.open(now, false);
        setState(ManagerState::OtaMode);
      }
    } else if (state == ManagerState::Released) {
      hw.motor.releaseAllHardware();
    } else if (state == ManagerState::ManualBrake) {
      hw.motor.brakeAllHardware();
    } else if (state == ManagerState::Fault) {
      hw.motor.releaseAllHardware();
      if (ota.isOff())
        ota.open(now, true);
    }
    if (noiseRemaining && ota.isOff() && hw.data.motionAllowed) {
      hw.filter.sampleAll();
      for (int i = 0; i < 4; ++i) {
        noiseMin[i] = std::min(noiseMin[i], hw.data.adcBatchCandidate[i]);
        noiseMax[i] = std::max(noiseMax[i], hw.data.adcBatchCandidate[i]);
      }
      if (--noiseRemaining == 0)
        for (int i = 0; i < 4; ++i)
          Console.printf(
              "NOISE leg=%d batchRange=%d..%d span=%d ADC (seam/motion need separate "
              "interpretation)\n",
              i, noiseMin[i], noiseMax[i], noiseMax[i] - noiseMin[i]);
    }
    if (verbose && now - lastLog >= ActionPolicy::LOG_MS) {
      lastLog = now;
      Console.printf("STATUS manager=%s action=%s V%u phase=%s reset=%s queue=%u\n", phase(),
                     current ? current->name() : "none", current ? current->version() : 0,
                     current ? current->phase() : "-", reset.phase(), queueCount);
      printPosition();
    }
  }
  const char* phase() const {
    return states[uint8_t(state)];
  }
  ManagerState getState() const {
    return state;
  }
  IAction* activeAction() const {
    return current;
  }
  uint8_t queuedCount() const {
    return queueCount;
  }
  void printPosition() {
    if (!ota.isOff()) {
      Console.println("ADC blocked: WiFi on; cached values only");
    }
    Console.printf("ADC=%d,%d,%d,%d PWM=%d,%d,%d,%d\n", hw.data.adc[0], hw.data.adc[1],
                   hw.data.adc[2], hw.data.adc[3], hw.data.electricalPWM[0],
                   hw.data.electricalPWM[1], hw.data.electricalPWM[2], hw.data.electricalPWM[3]);
  }
  void help() {
    Console.println(
        "r reset; w forward; x backward; l/d left/right; L/R side-roll; f/k front/back-roll; g "
        "greet; u pee; h handstand; j frog; t dance TODO; q STOP+reset; o OTA; b brake; s/space "
        "release; p cached ADC; v logs; n noise; +/-/123 active speed; ? help");
    if (current)
      current->printParameters();
  }

 private:
  static constexpr uint8_t kVersions = 4;
  static constexpr uint16_t kNoiseSamples = 100;
  struct Versions {
    IAction* items[kVersions]{};
    uint8_t count = 0, next = 0;
  };
  Hardware& hw;
  IResetControl& reset;
  IOtaControl& ota;
  FaultManager& faults;
  Versions registry[uint8_t(ActionType::Count)]{};
  IAction *current = nullptr, *pending = nullptr, *queue[ActionPolicy::QUEUE_CAPACITY]{};
  uint8_t queueHead = 0, queueTail = 0, queueCount = 0;
  ManagerState state = ManagerState::BootReset;
  ResetReason reason = ResetReason::User;
  uint32_t idleSince = 0, lastLog = 0;
  bool verbose = false, expiredReset = false;
  uint16_t noiseRemaining = 0;
  int noiseMin[4]{}, noiseMax[4]{};
  static constexpr const char* states[] = {
      "BOOT_RESET",  "IDLE",     "WAIT_WIFI_OFF", "RESET_BEFORE", "RUNNING",
      "RESET_AFTER", "OTA_MODE", "FAULT",         "RELEASED",     "MANUAL_BRAKE"};
  static ActionType actionType(ButtonId b) {
    switch (b) {
      case ButtonId::FORWARD:
        return ActionType::Forward;
      case ButtonId::BACKWARD:
        return ActionType::Backward;
      case ButtonId::TURN_LEFT:
        return ActionType::TurnLeft;
      case ButtonId::TURN_RIGHT:
        return ActionType::TurnRight;
      case ButtonId::ROLL_LEFT:
        return ActionType::RollLeft;
      case ButtonId::ROLL_RIGHT:
        return ActionType::RollRight;
      case ButtonId::FRONT_ROLL:
        return ActionType::FrontRoll;
      case ButtonId::BACK_ROLL:
        return ActionType::BackRoll;
      case ButtonId::GREET:
        return ActionType::Greet;
      case ButtonId::PEE:
        return ActionType::Pee;
      case ButtonId::HANDSTAND:
        return ActionType::Handstand;
      case ButtonId::FROG_JUMP:
        return ActionType::FrogJump;
      case ButtonId::DANCE:
        return ActionType::Dance;
      default:
        return ActionType::Count;
    }
  }
  void setState(ManagerState next) {
    if (next != state) {
      Console.printf("MANAGER %s -> %s\n", phase(), states[uint8_t(next)]);
      state = next;
    }
  }
  void stopCurrent() {
    if (current) {
      Console.printf("CANCEL action=%s V%u\n", current->name(), current->version());
      current->cancel();
    }
    current = pending = nullptr;
    queueHead = queueTail = queueCount = 0;
    noiseRemaining = 0;
    expiredReset = false;
    reset.abort();
    hw.motor.brakeAllHardware();
  }
  void requestBefore(IAction* action, ResetReason why, uint32_t now) {
    pending = action;
    reason = why;
    ota.close("motion/reset command");
    setState(ManagerState::WaitRadioOff);
    (void)now;
  }
  IAction* dequeue() {
    auto p = queue[queueHead];
    queueHead = (queueHead + 1) % ActionPolicy::QUEUE_CAPACITY;
    --queueCount;
    return p;
  }
  void startPending(uint32_t now) {
    current = pending;
    pending = nullptr;
    if (!current->validate()) {
      fail("selected action parameters invalid", now);
      return;
    }
    faults.clear();
    hw.data.state = ST_ACTION;
    current->begin(now);
    current->printParameters();
    setState(ManagerState::Running);
  }
  void enterIdle(uint32_t now) {
    current = pending = nullptr;
    faults.clear();
    idleSince = now;
    hw.motor.brakeAllHardware();
    setState(ManagerState::Idle);
  }
  void fail(const char* reasonText, uint32_t now) {
    if (current)
      current->cancel();
    current = pending = nullptr;
    queueHead = queueTail = queueCount = 0;
    reset.abort();
    hw.motor.releaseAllHardware();
    faults.raise(reasonText);
    setState(ManagerState::Fault);
    ota.open(now, true);
  }
};
````

## src/app/ActionPolicy.h

````cpp
/** 调度策略：新增的一段动作边界，不修改原轨迹幅度/速度公式。 */
#pragma once
#include <Arduino.h>
#ifndef TOYDOG_GAIT_CYCLES
#define TOYDOG_GAIT_CYCLES 1
#endif
struct ActionPolicy {
  static constexpr float MIN_SPEED_SCALE = 0.4f, MAX_SPEED_SCALE = 3.0f,
                         SPEED_STEP = 0.1f;  // 统一调速命令范围，原默认倍率各类独立。
  static constexpr float SPEED_PRESETS[3] = {0.7f, 1.0f, 1.3f};  // 1/2/3按钮设定当前实例。
  static constexpr int HOLD_MID_PWM = 120,
                       HOLD_LOW_PWM = 60;  // 原共用gaitHoldPWM两个近区力度，0..255。
  static constexpr uint16_t GAIT_CYCLES =
      TOYDOG_GAIT_CYCLES;  // 前进/后退/转弯每次完整周期数；0连续直到打断。
  static constexpr uint8_t QUEUE_CAPACITY =
      16;                                      // 固定同按钮队列；满时拒绝并记录，不丢失已排队动作。
  static constexpr uint32_t DEBOUNCE_MS = 30;  // 同输入源同键去抖；STOP/BRAKE/RELEASE不延迟。
  static constexpr uint32_t LOG_MS = 100;      // 运动诊断输出节流，避免堵塞串口。
};
````

## src/app/RobotDog.h

````cpp
/** RobotDog：静态组合根。loop先服务无线/输入，10ms tick推进复位或轨迹，没有追赶式while。
 * PWM失败立即开恢复窗口；初始化BLE需要官方栈启动时间，运动仍保持释放。
 */
#pragma once
#include "ActionManager.h"
#include "../services/ResetService.h"
#include "../services/SerialInputSource.h"
#include "../services/RemoteControllerInputSource.h"
#include "../services/InputManager.h"
#include "../services/BleService.h"
#include "../services/OtaService.h"
#include "../actions/ResetOnlyAction.h"
#include "../actions/ForwardAction.h"
#include "../actions/BackwardAction.h"
#include "../actions/TurnLeftAction.h"
#include "../actions/TurnRightAction.h"
#include "../actions/RollLeftAction.h"
#include "../actions/RollRightAction.h"
#include "../actions/FrontRollAction.h"
#include "../actions/BackRollAction.h"
#include "../actions/GreetAction.h"
#include "../actions/PeeAction.h"
#include "../actions/HandstandAction.h"
#include "../actions/FrogJumpAction.h"
class RobotDog {
 public:
  void setup() {
    Serial.begin(kBaud);
    WiFi.mode(WIFI_OFF);
    bool pwm = hardware.begin();
    hardware.allowMotion(WiFi.getMode() == WIFI_OFF);
    inputs.add(serialInput);
    inputs.add(telnetInput);
    inputs.add(bleInput);
    inputs.add(remoteInput);
    inputs.add(httpInput);
    manager.registerAction(resetOnly);
    manager.registerAction(forward);
    manager.registerAction(backward);
    manager.registerAction(turnLeft);
    manager.registerAction(turnRight);
    manager.registerAction(rollLeft);
    manager.registerAction(rollRight);
    manager.registerAction(frontRoll);
    manager.registerAction(backRoll);
    manager.registerAction(greet);
    manager.registerAction(pee);
    manager.registerAction(handstand);
    manager.registerAction(frogJump);
    bool valid = pwm && reset.valid() && manager.validateAll();
    manager.boot(millis(), valid);
    ble.begin();
    manager.help();
    reset.printSettings();
    lastTick = millis();
  }
  void loop() {
    uint32_t now = millis();
    http.setStatus(manager.phase(), manager.activeAction() ? manager.activeAction()->name() : "",
                   manager.queuedCount(), ota.isUploading());
    ota.update(now);
    now = millis();  // OTA官方handle可能耗时，输入不能沿用上传前的时间戳。
    inputs.poll(now);
    inputs.dispatch([this](const InputEvent& e) { manager.handle(e); });
    now = millis();
    uint32_t dt = now - lastTick;
    if (dt >= BoardConfig::TICK_MS) {
      lastTick = now;
      manager.update(now, dt);
    }
    char status[21];
    snprintf(status, sizeof(status), "%s", manager.phase());
    ble.update(now, status);
    Console.flushBudget();
    yield();  // 交还FreeRTOS调度，不等待动作/连接/电机。
  }

 private:
  static constexpr uint32_t kBaud = 115200;
  Hardware hardware;
  ResetService reset{hardware};
  FaultManager faults;
  SerialInputSource serialInput;
  TelnetInputSource telnetInput;
  BleInputSource bleInput;
  RemoteControllerInputSource remoteInput;
  BufferedInput httpInput{InputOrigin::Http};
  InputManager inputs;
  RemoteConsole remoteConsole{telnetInput};
  HttpControl http{httpInput};
  OtaService ota{hardware, remoteConsole, http};
  BleService ble{bleInput};
  ActionManager manager{hardware, reset, ota, faults};
  ResetOnlyAction resetOnly;
  ForwardAction forward{hardware};
  BackwardAction backward{hardware};
  TurnLeftAction turnLeft{hardware};
  TurnRightAction turnRight{hardware};
  RollLeftAction rollLeft{hardware};
  RollRightAction rollRight{hardware};
  FrontRollAction frontRoll{hardware};
  BackRollAction backRoll{hardware};
  GreetAction greet{hardware};
  PeeAction pee{hardware};
  HandstandAction handstand{hardware};
  FrogJumpAction frogJump{hardware};
  uint32_t lastTick = 0;
};
````

## src/hardware/AdcMath.h

````cpp
/** 环形ADC数学工具：原基准公式，不改变符号或半圈边界。 */
#pragma once
#include "BoardConfig.h"
namespace AdcMath {
inline int normalizeADC(int value) {
  value %= BoardConfig::ADC_PERIOD;
  if (value < 0)
    value += BoardConfig::ADC_PERIOD;
  return value;
}
inline int circularSignedDelta(int current, int previous) {
  int delta = current - previous;
  if (delta > BoardConfig::ADC_PERIOD / 2)
    delta -= BoardConfig::ADC_PERIOD;
  if (delta < -BoardConfig::ADC_PERIOD / 2)
    delta += BoardConfig::ADC_PERIOD;
  return delta;
}
inline int circularAbsoluteDistance(int a, int b) {
  return abs(circularSignedDelta(a, b));
}
}  // namespace AdcMath
````

## src/hardware/AdcRingFilter.h

````cpp
/** AdcRingFilter：基准16次环形解包、双端各去2样本、接缝确认与大跳恢复。
 * 输入共享复位状态，输出adc与批候选；每次采样有限64次analogRead。
 * ADC2入口有二次闸门：motionAllowed && WIFI_OFF；禁止OTA时采样。
 */
#pragma once
#include "ControlState.h"
#include "AdcMath.h"
#include <algorithm>
#include <limits.h>
#include <WiFi.h>
class AdcRingFilter {
 public:
  explicit AdcRingFilter(ControlState& data) : s(data) {}
  /** chooseCircularAnchor：基准滤波步骤；仅主循环调用，有限执行。 */
  int chooseCircularAnchor(const int raw[BoardConfig::ADC_SAMPLE_COUNT]) {
    int bestAnchor = raw[0];
    int bestScore = INT_MAX;
    for (int candidate = 0; candidate < BoardConfig::ADC_SAMPLE_COUNT; candidate++) {
      int score = 0;
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        score += AdcMath::circularAbsoluteDistance(raw[candidate], raw[k]);
      }
      if (score < bestScore) {
        bestScore = score;
        bestAnchor = raw[candidate];
      }
    }
    return bestAnchor;
  }
  /** resetAdcFilters：基准滤波步骤；仅主循环调用，有限执行。 */
  void resetAdcFilters() {
    for (int i = 0; i < 4; i++) {
      s.adcFilterReady[i] = false;
      s.adcLastGood[i] = 0;
      s.adcWrapPendingSide[i] = 0;
      s.adcWrapPendingCount[i] = 0;
      s.adcRejectedCount[i] = 0;
      s.adcBatchCandidate[i] = 0;
      s.adcCandidateAcceptedThisTick[i] = false;
      s.adcLargeJumpRejectedThisTick[i] = false;
      s.adcRecoveryPending[i] = false;
      s.adcRecoveryCandidate[i] = 0;
      s.adcRecoveryDirection[i] = 0;
      s.adcRecoveryCount[i] = 0;
      s.adcRecoveredCount[i] = 0;
    }
  }
  /** acceptFilteredADC：基准滤波步骤；仅主循环调用，有限执行。 */
  void acceptFilteredADC(int i, int candidate) {
    candidate = AdcMath::normalizeADC(candidate);
    s.adcLastGood[i] = candidate;
    s.adc[i] = candidate;
    s.adcFilterReady[i] = true;
    s.adcWrapPendingSide[i] = 0;
    s.adcWrapPendingCount[i] = 0;
    s.adcCandidateAcceptedThisTick[i] = true;
    s.adcRecoveryPending[i] = false;
    s.adcRecoveryDirection[i] = 0;
    s.adcRecoveryCount[i] = 0;
  }
  /** rejectFilteredADC：基准滤波步骤；仅主循环调用，有限执行。 */
  void rejectFilteredADC(int i) {
    s.adc[i] = s.adcLastGood[i];
    s.adcRejectedCount[i]++;
  }
  /** filterADCCandidate：基准滤波步骤；仅主循环调用，有限执行。 */
  void filterADCCandidate(int i, int candidate) {
    candidate = AdcMath::normalizeADC(candidate);
    if (!s.adcFilterReady[i]) {
      acceptFilteredADC(i, candidate);
      return;
    }
    int previous = s.adcLastGood[i];
    int delta = AdcMath::circularSignedDelta(candidate, previous);
    int deltaAbs = abs(delta);
    bool highToLow =
        previous >= BoardConfig::ADC_SEAM_HIGH && candidate <= BoardConfig::ADC_SEAM_LOW;
    bool lowToHigh =
        previous <= BoardConfig::ADC_SEAM_LOW && candidate >= BoardConfig::ADC_SEAM_HIGH;
    bool crossing = highToLow || lowToHigh;
    if (crossing) {
      s.adcRecoveryPending[i] = false;
      s.adcRecoveryDirection[i] = 0;
      s.adcRecoveryCount[i] = 0;
      int8_t side = highToLow ? +1 : -1;
      if (deltaAbs > BoardConfig::ADC_MAX_WRAP_STEP) {
        s.adcWrapPendingSide[i] = 0;
        s.adcWrapPendingCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      if (s.adcWrapPendingSide[i] == side) {
        if (s.adcWrapPendingCount[i] < 255)
          s.adcWrapPendingCount[i]++;
      } else {
        s.adcWrapPendingSide[i] = side;
        s.adcWrapPendingCount[i] = 1;
      }
      if (s.adcWrapPendingCount[i] < BoardConfig::ADC_WRAP_CONFIRM_COUNT) {
        rejectFilteredADC(i);
        return;
      }
      acceptFilteredADC(i, candidate);
      return;
    }
    s.adcWrapPendingSide[i] = 0;
    s.adcWrapPendingCount[i] = 0;
    if (deltaAbs > BoardConfig::ADC_MAX_NORMAL_STEP) {
      s.adcLargeJumpRejectedThisTick[i] = true;
      if (deltaAbs > BoardConfig::ADC_RECOVERY_MAX_FROM_LAST) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      int8_t candidateDirection = delta > 0 ? +1 : -1;
      int expectedAdcDirection = 0;
      // 固定方向归中从起点就有确定方向；仍拒绝与归中目标相反的大跳样本。
      if (s.state == ST_HOMING && !s.homeLocked[i]) {
        expectedAdcDirection = s.homeDesiredAdcSign[i];
      }
      if (expectedAdcDirection != 0 && candidateDirection != expectedAdcDirection) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      if (s.adcRecoveryPending[i]) {
        int continuation = AdcMath::circularSignedDelta(candidate, s.adcRecoveryCandidate[i]);
        int continuationAbs = abs(continuation);
        bool sameDirection = continuation == 0 ||
                             (continuation > 0 && s.adcRecoveryDirection[i] > 0) ||
                             (continuation < 0 && s.adcRecoveryDirection[i] < 0);
        bool plausibleStep = continuationAbs <= BoardConfig::ADC_RECOVERY_MAX_STEP;
        if (sameDirection && plausibleStep) {
          s.adcRecoveryCandidate[i] = candidate;
          if (s.adcRecoveryCount[i] < 255)
            s.adcRecoveryCount[i]++;
          if (s.adcRecoveryCount[i] >= BoardConfig::ADC_RECOVERY_CONFIRM_COUNT) {
            s.adcRecoveredCount[i]++;
            acceptFilteredADC(i, candidate);
            return;
          }
          rejectFilteredADC(i);
          return;
        }
      }
      s.adcRecoveryPending[i] = true;
      s.adcRecoveryCandidate[i] = candidate;
      s.adcRecoveryDirection[i] = candidateDirection;
      s.adcRecoveryCount[i] = 1;
      rejectFilteredADC(i);
      return;
    }
    acceptFilteredADC(i, candidate);
  }
  /** sampleAll：基准滤波步骤；仅主循环调用，有限执行。 */
  bool sampleAll() {
    if (!s.motionAllowed || s.otaUploading || WiFi.getMode() != WIFI_OFF)
      return false;
    for (int i = 0; i < 4; i++) {
      s.adcCandidateAcceptedThisTick[i] = false;
      s.adcLargeJumpRejectedThisTick[i] = false;
      int raw[BoardConfig::ADC_SAMPLE_COUNT];
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        int value = analogRead(BoardConfig::POT[i]);
        if (value < 5)
          value = 0;
        if (value > 4090)
          value = 4095;
        raw[k] = value;
      }
      int anchor = s.adcFilterReady[i] ? s.adcLastGood[i] : chooseCircularAnchor(raw);
      int unwrapped[BoardConfig::ADC_SAMPLE_COUNT];
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        int value = raw[k];
        int delta = value - anchor;
        if (delta > BoardConfig::ADC_PERIOD / 2)
          value -= BoardConfig::ADC_PERIOD;
        if (delta < -BoardConfig::ADC_PERIOD / 2)
          value += BoardConfig::ADC_PERIOD;
        unwrapped[k] = value;
      }
      std::sort(unwrapped, unwrapped + BoardConfig::ADC_SAMPLE_COUNT);
      long sum = 0;
      for (int k = BoardConfig::ADC_TRIM_COUNT;
           k < BoardConfig::ADC_SAMPLE_COUNT - BoardConfig::ADC_TRIM_COUNT; k++) {
        sum += unwrapped[k];
      }
      const int keptCount = BoardConfig::ADC_SAMPLE_COUNT - 2 * BoardConfig::ADC_TRIM_COUNT;
      int candidate = AdcMath::normalizeADC((int)(sum / keptCount));
      s.adcBatchCandidate[i] = candidate;
      filterADCCandidate(i, candidate);
    }
    return true;
  }

 private:
  ControlState& s;
};
````

## src/hardware/BoardConfig.h

````cpp
/** BoardConfig：唯一硬件/复位/ADC参数；以复位最终over(2).txt为准。
 * 单位：ADC=12位计数，PWM=0..255，MS=毫秒；所有数组顺序LF/RF/LB/RB。
 * GPIO19占用原生USB D-；使用UART桥，USB CDC On Boot关闭。
 */
#pragma once
#include <Arduino.h>
struct BoardConfig {
  // 两块DRV8833的IN1/IN2；顺序LF/RF/LB/RB。
  static inline constexpr uint8_t M[4][2] = {{4, 5}, {6, 7}, {15, 16}, {17, 18}};
  // 电位器GPIO11~14，ADC2；Wi-Fi关闭才采样。
  static inline constexpr uint8_t POT[4] = {14, 13, 12, 11};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t SLEEP_PIN = 19;
  // 当前实测中位ADC；所有动作以此为参考。
  static inline constexpr int CENTER[4] = {1881, 2793, 2510, 3020};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int SGN[4] = {-1, -1, -1, -1};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int motorDir[4] = {+1, -1, +1, -1};
  // 固定归中响应符号，顺序LF/RF/LB/RB；沿用前/后翻滚已使用的固定符号。
  // 含义：MotorDriver::driveADC正命令对应的ADC变化符号；与朝头/朝尾方向不同。
  static inline constexpr int8_t HOME_ADC_RESPONSE_SIGN[4] = {-1, +1, -1, +1};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_PERIOD = 4096;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SAMPLE_COUNT = 16;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_TRIM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SEAM_LOW = 450;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_SEAM_HIGH = 3645;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_MAX_NORMAL_STEP = 300;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_MAX_WRAP_STEP = 1000;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t ADC_WRAP_CONFIRM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_RECOVERY_MAX_FROM_LAST = 1200;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int ADC_RECOVERY_MAX_STEP = 700;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t ADC_RECOVERY_CONFIRM_COUNT = 2;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int RAW_CENTER_ARM_DISTANCE = 800;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int RAW_CENTER_CAPTURE_WINDOW = 120;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int HALF_TURN_TIE_SIGN[4] = {+1, +1, +1, +1};
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int FAST_PWM[4] = {255, 255, 255, 255};
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int NEAR_PWM[4] = {200, 200, 200, 200};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int NEAR_ZONE[4] = {300, 300, 300, 300};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int BASE_BRAKE_LEAD[4] = {40, 40, 40, 40};
  // 无量纲系数；保持复位基准。
  static inline constexpr float SPEED_BRAKE_GAIN[4] = {2.50f, 2.50f, 2.50f, 2.50f};
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MIN_BRAKE_LEAD = 90;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MAX_BRAKE_LEAD = 230;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int START_ACCEPT_DB = 40;
  // 历史动作validate检查的兼容常量；不参与复位，不触发方向探测或学习。
  static inline constexpr int DIRECTION_CONFIRM_MIN_DELTA = 10;
  // 无量纲系数；保持复位基准。
  static inline constexpr float SPEED_FILTER_ALPHA = 0.35f;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int MAX_VALID_PROGRESS_PER_TICK = 180;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int CENTER_CROSS_MAX_SPAN = 1600;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int CENTER_APPROACH_TOLERANCE = 8;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t POWER_ON_WAIT_MS = 1000;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t FINAL_BRAKE_HOLD_MS = 150;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t HOME_MAX_MS = 5000;
  // 真实毫秒；复位参数不受动作speedScale影响。
  static inline constexpr uint32_t TICK_MS = 10;
  // PWM幅值0..255；调大力度增加，保持基准默认值。
  static inline constexpr int MAX_PWM = 255;
  static inline constexpr uint32_t PWM_HZ = 20000;  // PWM载波Hz；源文件一致。
  static inline constexpr uint8_t PWM_BITS = 8;     // 8位占空比。
};
static_assert((BoardConfig::HOME_ADC_RESPONSE_SIGN[0] == 1 || BoardConfig::HOME_ADC_RESPONSE_SIGN[0] == -1) &&
              (BoardConfig::HOME_ADC_RESPONSE_SIGN[1] == 1 || BoardConfig::HOME_ADC_RESPONSE_SIGN[1] == -1) &&
              (BoardConfig::HOME_ADC_RESPONSE_SIGN[2] == 1 || BoardConfig::HOME_ADC_RESPONSE_SIGN[2] == -1) &&
              (BoardConfig::HOME_ADC_RESPONSE_SIGN[3] == 1 || BoardConfig::HOME_ADC_RESPONSE_SIGN[3] == -1),
              "Fixed homing response signs must be +1 or -1");
````

## src/hardware/ControlState.h

````cpp
/** ControlState：共享采样和复位诊断存储，无动态分配。只由主循环写。 */
#pragma once
#include <Arduino.h>
enum ResetState {
  ST_RELEASED,
  ST_POWER_WAIT,
  ST_HOMING,
  ST_FINAL_BRAKE,
  ST_CENTER_HOLD,
  ST_MANUAL_BRAKE,
  ST_ACTION,
  ST_FAULT
};
struct ControlState {
  ResetState state = ST_RELEASED;
  bool pwmReady = false;
  int adc[4] = {};
  int electricalPWM[4] = {};
  int adcCommand[4] = {};
  int goalADC[4] = {};
  bool homeLocked[4] = {};
  int homeDesiredAdcSign[4] = {};
  int homeDriveSign[4] = {};
  int previousADC[4] = {};
  int previousCenterError[4] = {};
  int previousCenterDistance[4] = {};
  int dynamicBrakeLead[4] = {};
  float filteredSpeed[4] = {};
  bool adcFilterReady[4] = {};
  int adcLastGood[4] = {};
  int8_t adcWrapPendingSide[4] = {};
  uint8_t adcWrapPendingCount[4] = {};
  uint32_t adcRejectedCount[4] = {};
  int adcBatchCandidate[4] = {};
  bool adcCandidateAcceptedThisTick[4] = {};
  bool adcLargeJumpRejectedThisTick[4] = {};
  bool adcRecoveryPending[4] = {};
  int adcRecoveryCandidate[4] = {};
  int8_t adcRecoveryDirection[4] = {};
  uint8_t adcRecoveryCount[4] = {};
  uint32_t adcRecoveredCount[4] = {};
  uint32_t stateStart = 0;
  bool otaUploading = false;   // 上传拥有硬件：连硬刹车也不能唤醒，必须保持释放。
  bool motionAllowed = false;  // 网络启动前关闭，确认WIFI_OFF之后打开。
};
````

## src/hardware/Hardware.h

````cpp
/** Hardware：共享硬件门面，ADC/电机/四个腿对象只初始化一次。 */
#pragma once
#include "AdcRingFilter.h"
#include "Leg.h"
class Hardware {
 public:
  ControlState data;
  AdcRingFilter filter{data};
  MotorDriver motor{data};
  Leg legs[4] = {{0, motor, data}, {1, motor, data}, {2, motor, data}, {3, motor, data}};
  bool begin() {
    analogReadResolution(12);
    for (int i = 0; i < 4; ++i)
      analogSetPinAttenuation(BoardConfig::POT[i], ADC_11db);
    return motor.begin();
  }
  void allowMotion(bool allow) {
    data.motionAllowed = allow;
  }
};
````

## src/hardware/HardwareAccess.h

````cpp
/** HardwareAccess：迁移内核的引用门面，无第二份ADC/复位数据。 */
#pragma once
#include "Hardware.h"
#include "../services/Logger.h"
class HardwareAccess : protected BoardConfig {
 protected:
  Hardware& hw;
  decltype(ControlState::pwmReady)& pwmReady;
  decltype(ControlState::adc)& adc;
  decltype(ControlState::electricalPWM)& electricalPWM;
  decltype(ControlState::adcCommand)& adcCommand;
  decltype(ControlState::goalADC)& goalADC;
  decltype(ControlState::homeLocked)& homeLocked;
  decltype(ControlState::homeDesiredAdcSign)& homeDesiredAdcSign;
  decltype(ControlState::homeDriveSign)& homeDriveSign;
  decltype(ControlState::previousADC)& previousADC;
  decltype(ControlState::previousCenterError)& previousCenterError;
  decltype(ControlState::previousCenterDistance)& previousCenterDistance;
  decltype(ControlState::dynamicBrakeLead)& dynamicBrakeLead;
  decltype(ControlState::filteredSpeed)& filteredSpeed;
  decltype(ControlState::adcFilterReady)& adcFilterReady;
  decltype(ControlState::adcLastGood)& adcLastGood;
  decltype(ControlState::adcWrapPendingSide)& adcWrapPendingSide;
  decltype(ControlState::adcWrapPendingCount)& adcWrapPendingCount;
  decltype(ControlState::adcRejectedCount)& adcRejectedCount;
  decltype(ControlState::adcBatchCandidate)& adcBatchCandidate;
  decltype(ControlState::adcCandidateAcceptedThisTick)& adcCandidateAcceptedThisTick;
  decltype(ControlState::adcLargeJumpRejectedThisTick)& adcLargeJumpRejectedThisTick;
  decltype(ControlState::adcRecoveryPending)& adcRecoveryPending;
  decltype(ControlState::adcRecoveryCandidate)& adcRecoveryCandidate;
  decltype(ControlState::adcRecoveryDirection)& adcRecoveryDirection;
  decltype(ControlState::adcRecoveryCount)& adcRecoveryCount;
  decltype(ControlState::adcRecoveredCount)& adcRecoveredCount;
  explicit HardwareAccess(Hardware& hardware)
      : hw(hardware),
        pwmReady(hardware.data.pwmReady),
        adc(hardware.data.adc),
        electricalPWM(hardware.data.electricalPWM),
        adcCommand(hardware.data.adcCommand),
        goalADC(hardware.data.goalADC),
        homeLocked(hardware.data.homeLocked),
        homeDesiredAdcSign(hardware.data.homeDesiredAdcSign),
        homeDriveSign(hardware.data.homeDriveSign),
        previousADC(hardware.data.previousADC),
        previousCenterError(hardware.data.previousCenterError),
        previousCenterDistance(hardware.data.previousCenterDistance),
        dynamicBrakeLead(hardware.data.dynamicBrakeLead),
        filteredSpeed(hardware.data.filteredSpeed),
        adcFilterReady(hardware.data.adcFilterReady),
        adcLastGood(hardware.data.adcLastGood),
        adcWrapPendingSide(hardware.data.adcWrapPendingSide),
        adcWrapPendingCount(hardware.data.adcWrapPendingCount),
        adcRejectedCount(hardware.data.adcRejectedCount),
        adcBatchCandidate(hardware.data.adcBatchCandidate),
        adcCandidateAcceptedThisTick(hardware.data.adcCandidateAcceptedThisTick),
        adcLargeJumpRejectedThisTick(hardware.data.adcLargeJumpRejectedThisTick),
        adcRecoveryPending(hardware.data.adcRecoveryPending),
        adcRecoveryCandidate(hardware.data.adcRecoveryCandidate),
        adcRecoveryDirection(hardware.data.adcRecoveryDirection),
        adcRecoveryCount(hardware.data.adcRecoveryCount),
        adcRecoveredCount(hardware.data.adcRecoveredCount) {}
  void electric(int i, int u) {
    hw.legs[i].electric(u);
  }
  void driveADC(int i, int u) {
    hw.legs[i].driveADC(u);
  }
  void brakeLeg(int i) {
    hw.legs[i].brake();
  }
  void brakeAllHardware() {
    hw.motor.brakeAllHardware();
  }
  void releaseAllHardware() {
    hw.motor.releaseAllHardware();
  }
  bool sampleAll() {
    return hw.filter.sampleAll();
  }
  void resetAdcFilters() {
    hw.filter.resetAdcFilters();
  }
  static int normalizeADC(int x) {
    return AdcMath::normalizeADC(x);
  }
  static int circularSignedDelta(int x, int y) {
    return AdcMath::circularSignedDelta(x, y);
  }
  static int circularAbsoluteDistance(int x, int y) {
    return AdcMath::circularAbsoluteDistance(x, y);
  }
  int circularCenterError(int i, int x) {
    return circularSignedDelta(CENTER[i], x);
  }
  int chooseNearestAdcSign(int i, int e) {
    if (abs(e) <= START_ACCEPT_DB)
      return 0;
    return abs(e) == ADC_PERIOD / 2 ? HALF_TURN_TIE_SIGN[i] : (e > 0 ? 1 : -1);
  }
  void printPosition(const char* prefix) {
    Console.printf("%s ADC=%d,%d,%d,%d pwm=%d,%d,%d,%d\n", prefix, adc[0], adc[1], adc[2], adc[3],
                   electricalPWM[0], electricalPWM[1], electricalPWM[2], electricalPWM[3]);
  }
};
````

## src/hardware/Leg.h

````cpp
/** Leg：单腿接口；动作只通过此类/硬件门面访问驱动。 */
#pragma once
#include "MotorDriver.h"
class Leg {
 public:
  Leg(uint8_t index, MotorDriver& driver, ControlState& data) : i(index), motor(driver), s(data) {}
  int position() const {
    return s.adc[i];
  }  // 已确认ADC；不自行采样。
  void driveADC(int pwm) {
    motor.driveADC(i, pwm);
  }
  void electric(int pwm) {
    motor.electric(i, pwm);
  }
  void brake() {
    motor.brakeLeg(i);
  }
  void release() {
    motor.electric(i, 0);
  }

 private:
  uint8_t i;
  MotorDriver& motor;
  ControlState& s;
};
````

## src/hardware/LocalSecrets.example.h

````cpp
/** 复制为同目录LocalSecrets.h后修改；不要把实际场地密码提交公开仓库。 */
#pragma once
#define TOYDOG_WIFI_SSID "REDACTED"
#define TOYDOG_WIFI_PASSWORD "REDACTED"
#define TOYDOG_OTA_HOSTNAME "toydog-reset"  // 第二台改为toydog-reset-02，并保持固定。
#define TOYDOG_OTA_PASSWORD "REDACTED"
#define TOYDOG_TELNET_PASSWORD "REDACTED"
#define TOYDOG_TELNET_PORT 23
````

## src/hardware/MotorDriver.h

````cpp
/** MotorDriver：两个DRV8833的唯一GPIO/PWM入口；失败时保持nSLEEP低。 */
#pragma once
#include "ControlState.h"
#include "BoardConfig.h"
#include <WiFi.h>
class MotorDriver {
 public:
  explicit MotorDriver(ControlState& data) : s(data) {}
  /** 初始化八路20kHz/8bit PWM，任一失败不允许唤醒。 */
  bool begin() {
    pinMode(BoardConfig::SLEEP_PIN, OUTPUT);
    digitalWrite(BoardConfig::SLEEP_PIN, LOW);
    bool ok = true;
    for (int i = 0; i < 4; ++i)
      for (int j = 0; j < 2; ++j) {
        pinMode(BoardConfig::M[i][j], OUTPUT);
        digitalWrite(BoardConfig::M[i][j], LOW);
        bool attached = ledcAttachChannel(BoardConfig::M[i][j], BoardConfig::PWM_HZ,
                                          BoardConfig::PWM_BITS, 2 * i + j);
        ok = attached && ok;
      }
    s.pwmReady = ok;
    releaseAllHardware();
    return ok;
  }
  /** 唤醒硬件；调度器确认网络已关闭后调用。 */
  void wake() {
    if (s.pwmReady && s.motionAllowed && !s.otaUploading && WiFi.getMode() == WIFI_OFF)
      digitalWrite(BoardConfig::SLEEP_PIN, HIGH);
  }
  /** electric：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void electric(int i, int u) {
    if (!s.pwmReady ||
        (u != 0 && (!s.motionAllowed || s.otaUploading || WiFi.getMode() != WIFI_OFF)))
      return;
    u = constrain(u, -BoardConfig::MAX_PWM, BoardConfig::MAX_PWM);
    if (u > 0) {
      ledcWrite(BoardConfig::M[i][1], 0);
      ledcWrite(BoardConfig::M[i][0], u);
    } else if (u < 0) {
      ledcWrite(BoardConfig::M[i][0], 0);
      ledcWrite(BoardConfig::M[i][1], -u);
    } else {
      ledcWrite(BoardConfig::M[i][0], 0);
      ledcWrite(BoardConfig::M[i][1], 0);
    }
    s.electricalPWM[i] = u;
  }
  /** driveADC：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void driveADC(int i, int u) {
    electric(i, u * BoardConfig::SGN[i] * BoardConfig::motorDir[i]);
  }
  /** brakeLeg：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void brakeLeg(int i) {
    if (!s.pwmReady || s.otaUploading)
      return;
    ledcWrite(BoardConfig::M[i][0], 255);
    ledcWrite(BoardConfig::M[i][1], 255);
    s.adcCommand[i] = 0;
    s.electricalPWM[i] = 0;
  }
  /** brakeAllHardware：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void brakeAllHardware() {
    if (!s.pwmReady || s.otaUploading) {
      releaseAllHardware();
      return;
    }
    digitalWrite(BoardConfig::SLEEP_PIN, HIGH);
    for (int i = 0; i < 4; i++)
      brakeLeg(i);
  }
  /** releaseAllHardware：立即写硬件，有限执行；满刹车不做位置回拉。 */
  void releaseAllHardware() {
    if (s.pwmReady) {
      for (int i = 0; i < 4; i++) {
        electric(i, 0);
        s.adcCommand[i] = 0;
      }
    }
    digitalWrite(BoardConfig::SLEEP_PIN, LOW);
  }

 private:
  ControlState& s;
};
````

## src/hardware/NetworkConfig.h

````cpp
/** NetworkConfig：唯一网络配置入口；-D同名宏或LocalSecrets.h可覆盖。
 * OTA/Telnet密码必须非空。示例密码用于首次测试，请改成场地独立密码。
 * HOSTNAME同一局域网内必须唯一；保持固定才容易找到OTA端口。
 */
#pragma once
#include <Arduino.h>
#if __has_include("LocalSecrets.h")
#include "LocalSecrets.h"
#endif
#ifndef TOYDOG_WIFI_SSID
#define TOYDOG_WIFI_SSID "REDACTED"
#endif
#ifndef TOYDOG_WIFI_PASSWORD
#define TOYDOG_WIFI_PASSWORD "REDACTED"
#endif
#ifndef TOYDOG_OTA_HOSTNAME
#define TOYDOG_OTA_HOSTNAME "toydog-reset"
#endif
#ifndef TOYDOG_OTA_PASSWORD
#define TOYDOG_OTA_PASSWORD "REDACTED"
#endif
#ifndef TOYDOG_TELNET_PASSWORD
#define TOYDOG_TELNET_PASSWORD "REDACTED"
#endif
#ifndef TOYDOG_TELNET_PORT
#define TOYDOG_TELNET_PORT 23
#endif
#ifndef TOYDOG_OTA_WINDOW_MS
#define TOYDOG_OTA_WINDOW_MS 300000UL
#endif
#ifndef TOYDOG_WIFI_RETRY_MS
#define TOYDOG_WIFI_RETRY_MS 5000UL
#endif
#ifndef TOYDOG_WIFI_STATUS_LOG_MS
#define TOYDOG_WIFI_STATUS_LOG_MS 5000UL
#endif
#ifndef TOYDOG_AUTO_ACTION_AFTER_WINDOW
#define TOYDOG_AUTO_ACTION_AFTER_WINDOW 0
#endif
#ifndef TOYDOG_BLE_ENABLED
#define TOYDOG_BLE_ENABLED 1
#endif
struct NetworkConfig {
  static constexpr const char* WIFI_SSID = TOYDOG_WIFI_SSID;          // 2.4GHz场地SSID。
  static constexpr const char* WIFI_PASSWORD = TOYDOG_WIFI_PASSWORD;  // 路由器密码，不输出到日志。
  static constexpr const char* OTA_HOSTNAME =
      TOYDOG_OTA_HOSTNAME;  // mDNS名称，每台狗在场地内唯一且固定。
  static constexpr const char* OTA_PASSWORD = TOYDOG_OTA_PASSWORD;  // ArduinoOTA上传密码。
  static constexpr const char* TELNET_PASSWORD =
      TOYDOG_TELNET_PASSWORD;  // Telnet AUTH及HTTP Basic共用测试密码。
  static constexpr uint16_t TELNET_PORT = TOYDOG_TELNET_PORT, HTTP_PORT = 80, OTA_PORT = 3232;
  static constexpr uint32_t OTA_WINDOW_MS = TOYDOG_OTA_WINDOW_MS;  // 仅累计连接且未上传的毫秒。
  static constexpr uint32_t WIFI_RETRY_MS = TOYDOG_WIFI_RETRY_MS;  // 基础重连间隔，最多6倍退避。
  static constexpr uint32_t WIFI_STATUS_LOG_MS = TOYDOG_WIFI_STATUS_LOG_MS;
  static constexpr uint32_t IDLE_WINDOW_DELAY_MS = 3000, WIFI_OFF_TIMEOUT_MS = 3000,
                            AUTH_TIMEOUT_MS = 10000;
  static constexpr uint32_t INPUT_RESUME_MS = 30;  // 上传失败后的输入静默清缓冲时间，真实毫秒。
  static constexpr uint8_t RETRY_BEGIN_EVERY = 3, RETRY_BACKOFF_MAX = 6;
  static constexpr bool AUTO_ACTION_AFTER_WINDOW = TOYDOG_AUTO_ACTION_AFTER_WINDOW;
  static constexpr bool BLE_ENABLED = TOYDOG_BLE_ENABLED;
  static constexpr const char* BLE_NAME = "ToyDog-S3";
  static constexpr const char* BLE_SERVICE = "6E400001-B5A3-F393-E0A9-E50E24DCCA9E";
  static constexpr const char* BLE_RX = "6E400002-B5A3-F393-E0A9-E50E24DCCA9E";
  static constexpr const char* BLE_TX = "6E400003-B5A3-F393-E0A9-E50E24DCCA9E";
};
static_assert(sizeof(TOYDOG_OTA_PASSWORD) > 1 && sizeof(TOYDOG_TELNET_PASSWORD) > 1,
              "OTA/Telnet password cannot be empty");
static_assert(TOYDOG_TELNET_PORT > 0 && TOYDOG_TELNET_PORT <= 65535, "Invalid Telnet port");
static_assert(TOYDOG_OTA_WINDOW_MS > 0 && TOYDOG_WIFI_RETRY_MS > 0,
              "Network timing must be positive");
````

## src/main.cpp

````cpp
/** Arduino入口；GPIO19作为DRV8833 nSLEEP，禁用原生USB CDC。 */
#include "app/RobotDog.h"
#if defined(ARDUINO_USB_CDC_ON_BOOT) && ARDUINO_USB_CDC_ON_BOOT
#error "GPIO19 is nSLEEP: disable USB CDC On Boot and use UART0 (GPIO43/44)"
#endif
static RobotDog robot;
void setup() {
  robot.setup();
}
void loop() {
  robot.loop();
}
````

## src/services/BleService.h

````cpp
/** BleService/BleInputSource：S3 BLE NUS按钮服务。回调只入队或置连接标志。
 * 不访问ADC、电机、复位或WiFi。notify由主线程节流执行，20字节兼容默认MTU。
 * 临时测试默认不配对；量产安全/遥控器协议必须另行设计。
 */
#pragma once
#include "IInputSource.h"
#include "Logger.h"
#include "../hardware/NetworkConfig.h"
#if TOYDOG_BLE_ENABLED
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#endif
class BleInputSource final : public BufferedInput {
 public:
  BleInputSource() : BufferedInput(InputOrigin::Ble) {}
};
class BleService {
 public:
  explicit BleService(BleInputSource& input)
      : source(input)
#if TOYDOG_BLE_ENABLED
        ,
        writeCallbacks(*this),
        serverCallbacks(*this)
#endif
  {
  }
  void begin() {
#if TOYDOG_BLE_ENABLED
    BLEDevice::init(NetworkConfig::BLE_NAME);
    auto server = BLEDevice::createServer();
    server->setCallbacks(&serverCallbacks);
    auto service = server->createService(NetworkConfig::BLE_SERVICE);
    auto rx = service->createCharacteristic(
        NetworkConfig::BLE_RX,
        BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
    rx->setCallbacks(&writeCallbacks);
    tx = service->createCharacteristic(NetworkConfig::BLE_TX, BLECharacteristic::PROPERTY_NOTIFY |
                                                                  BLECharacteristic::PROPERTY_READ);
    tx->addDescriptor(new BLE2902());
    service->start();
    auto adv = BLEDevice::getAdvertising();
    adv->addServiceUUID(NetworkConfig::BLE_SERVICE);
    adv->setScanResponse(true);
    BLEDevice::startAdvertising();
    Console.println("BLE ready name=ToyDog-S3 NUS RX(write)/TX(notify)");
#else
    Console.println("BLE disabled: use UART/remote input");
#endif
  }
  void update(uint32_t now, const char* status) {
#if TOYDOG_BLE_ENABLED
    bool restart = false, online = false;
    portENTER_CRITICAL(&mux);
    restart = advertisePending;
    advertisePending = false;
    online = connected;
    portEXIT_CRITICAL(&mux);
    if (restart)
      BLEDevice::startAdvertising();
    if (online && now - lastNotify >= kNotifyMs) {
      lastNotify = now;
      char packet[kPacketBytes + 1];
      snprintf(packet, sizeof(packet), "%.20s", status);
      tx->setValue(reinterpret_cast<uint8_t*>(packet), strlen(packet));
      tx->notify();
    }
#else
    (void)now;
    (void)status;
#endif
  }

 private:
  BleInputSource& source;
#if TOYDOG_BLE_ENABLED
  static constexpr uint32_t kNotifyMs = 200;
  static constexpr size_t kPacketBytes = 20, kCommandBytes = 16;
  BLECharacteristic* tx = nullptr;
  uint32_t lastNotify = 0;
  bool connected = false, advertisePending = false;
  portMUX_TYPE mux = portMUX_INITIALIZER_UNLOCKED;
  class WriteCallbacks final : public BLECharacteristicCallbacks {
    BleService& owner;

   public:
    explicit WriteCallbacks(BleService& o) : owner(o) {}
    void onWrite(BLECharacteristic* c) override {
      String data = c->getValue();
      size_t n = std::min(size_t(data.length()), kCommandBytes);
      for (size_t i = 0; i < n; ++i)
        owner.source.feed(uint8_t(data[i]), millis());
    }
  } writeCallbacks;
  class ServerCallbacks final : public BLEServerCallbacks {
    BleService& owner;

   public:
    explicit ServerCallbacks(BleService& o) : owner(o) {}
    void onConnect(BLEServer*) override {
      portENTER_CRITICAL(&owner.mux);
      owner.connected = true;
      portEXIT_CRITICAL(&owner.mux);
    }
    void onDisconnect(BLEServer*) override {
      portENTER_CRITICAL(&owner.mux);
      owner.connected = false;
      owner.advertisePending = true;
      portEXIT_CRITICAL(&owner.mux);
    }
  } serverCallbacks;
#endif
};
````

## src/services/FaultManager.h

````cpp
/** FaultManager：记录最后故障；动作自己的告警/阶段推进语义保留，真正FAULT进入释放+OTA恢复。 */
#pragma once
#include "Logger.h"
class FaultManager {
 public:
  void raise(const char* reason) {
    active = true;
    snprintf(last, sizeof(last), "%s", reason);
    Console.printf("ERROR FAULT reason=%s recovery=OTA/UART\n", last);
  }
  void clear() {
    active = false;
    last[0] = '\0';
  }
  bool hasFault() const {
    return active;
  }
  const char* reason() const {
    return last;
  }

 private:
  bool active = false;
  char last[96]{};
};
````

## src/services/HttpControl.h

````cpp
/** HttpControl：WiFi窗口内的浏览器备选控制，增量解析、有界缓冲，请求2秒/响应10秒超时。
 * Basic用户名dog，密码复用TELNET_PASSWORD。POST /cmd单字符，先响应再入队。
 * GET /status仅提供主循环快照；网页从只读Flash分块发送，不复制到RAM响应数组。
 * 无readString/阻塞等待；WiFi关闭后网页不能打断动作。没有实现WebSocket，避免误导。
 */
#pragma once
#include <WiFi.h>
#include <mbedtls/base64.h>
#include "IInputSource.h"
#include "../hardware/NetworkConfig.h"
#include "WebConsolePage.h"
class HttpControl {
 public:
  explicit HttpControl(BufferedInput& input) : source(input), server(NetworkConfig::HTTP_PORT) {}
  void setStatus(const char* phase, const char* action, uint8_t queued, bool uploading) {
    // Strings are fixed firmware phase/action names, never client input.
    snprintf(status, sizeof(status),
             "{\"phase\":\"%s\",\"action\":\"%s\",\"queue\":%u,\"uploading\":%s}",
             phase, action ? action : "", unsigned(queued), uploading ? "true" : "false");
  }
  void begin() {
    char plain[160];
    snprintf(plain, sizeof(plain), "dog:%s", NetworkConfig::TELNET_PASSWORD);
    size_t n = 0;
    mbedtls_base64_encode(reinterpret_cast<unsigned char*>(auth), sizeof(auth) - 1, &n,
                          reinterpret_cast<unsigned char*>(plain), strlen(plain));
    auth[n] = '\0';
    memset(plain, 0, sizeof(plain));
    server.begin();
  }
  void end() {
    client.stop();
    server.end();
    reset();
  }
  void update(uint32_t now) {
    if (!client || !client.connected()) {
      client = server.accept();
      if (!client)
        return;
      reset();
      accepted = now;
    }
    if (now - accepted >= (responseSize ? kResponseTimeoutMs : kTimeoutMs)) {
      client.stop();
      reset();
      return;
    }
    if (responseSize) {
      int room = client.availableForWrite();
      if (room > 0) {
        const char* data = sent < headerSize ? response + sent : responseBody + sent - headerSize;
        size_t left = sent < headerSize ? headerSize - sent : responseSize - sent;
        size_t n = std::min(size_t(room), std::min(kWriteBudget, left));
        sent += client.write(reinterpret_cast<const uint8_t*>(data), n);
      }
      if (sent == responseSize) {
        if (command)
          source.feed(command, now);
        client.stop();
        reset();
      }
      return;
    }
    for (size_t n = 0; n < kReadBudget && client.available(); ++n) {
      if (size >= sizeof(request) - 1) {
        reply("413 Payload Too Large", "too large");
        return;
      }
      request[size++] = char(client.read());
      request[size] = '\0';
    }
    char* body = strstr(request, "\r\n\r\n");
    if (!body)
      return;
    body += 4;
    char supplied[256];
    bool found = header("Authorization", supplied, sizeof(supplied), body - 4);
    char expected[256];
    snprintf(expected, sizeof(expected), "Basic %s", auth);
    if (!found || strcmp(supplied, expected) != 0) {
      reply("401 Unauthorized", "", "text/plain", "WWW-Authenticate: Basic realm=\"ToyDog\"\r\n");
      return;
    }
    if (strncmp(request, "GET / HTTP/", 11) == 0) {
      reply("200 OK", kWebConsolePage, "text/html; charset=utf-8");
      return;
    }
    if (strncmp(request, "GET /status HTTP/", 17) == 0) {
      // Snapshot body must remain stable while a slow client receives it.
      snprintf(statusReply, sizeof(statusReply), "%s", status);
      reply("200 OK", statusReply, "application/json; charset=utf-8");
      return;
    }
    if (strncmp(request, "POST /cmd HTTP/", 15) != 0) {
      reply("404 Not Found", "use POST /cmd");
      return;
    }
    char length[24];
    if (!header("Content-Length", length, sizeof(length), body - 4) || strcmp(length, "1") != 0) {
      reply("400 Bad Request", "one command byte required");
      return;
    }
    if (size_t(body - request) >= size)
      return;
    ButtonId b;
    if (!decodeButton(uint8_t(*body), b)) {
      reply("400 Bad Request", "unknown command");
      return;
    }
    command = uint8_t(*body);
    reply("202 Accepted", "queued; motion closes WiFi, use BLE to interrupt");
  }

 private:
  static constexpr size_t kReadBudget = 64, kWriteBudget = 512;
  static constexpr uint32_t kTimeoutMs = 2000, kResponseTimeoutMs = 10000;
  BufferedInput& source;
  NetworkServer server;
  NetworkClient client;
  char auth[224]{}, request[1536]{}, response[512]{};
  char status[256] = "{\"phase\":\"BOOT_RESET\",\"action\":\"\",\"queue\":0,\"uploading\":false}";
  char statusReply[256]{};
  const char* responseBody = nullptr;
  size_t size = 0, responseSize = 0, headerSize = 0, sent = 0;
  uint32_t accepted = 0;
  uint8_t command = 0;
  bool header(const char* name, char* out, size_t capacity, const char* end) {
    const char* line = strstr(request, "\r\n");
    if (!line)
      return false;
    line += 2;
    size_t keyLength = strlen(name);
    while (line < end) {
      const char* next = strstr(line, "\r\n");
      if (!next || next > end)
        return false;
      if (size_t(next - line) > keyLength && strncasecmp(line, name, keyLength) == 0 &&
          line[keyLength] == ':') {
        const char* value = line + keyLength + 1;
        while (value < next && *value == ' ')
          ++value;
        size_t n = next - value;
        while (n && value[n - 1] == ' ')
          --n;
        if (n >= capacity)
          return false;
        memcpy(out, value, n);
        out[n] = '\0';
        return true;
      }
      line = next + 2;
    }
    return false;
  }
  void reset() {
    size = responseSize = headerSize = sent = 0;
    responseBody = nullptr;
    command = 0;
    request[0] = '\0';
  }
  void reply(const char* code, const char* body, const char* type = "text/plain; charset=utf-8",
             const char* extra = "") {
    snprintf(response, sizeof(response),
             "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %u\r\nCache-Control: no-store\r\n"
             "X-Content-Type-Options: nosniff\r\n%sConnection: close\r\n\r\n",
             code, type, unsigned(strlen(body)), extra);
    headerSize = strlen(response);
    responseBody = body;
    responseSize = headerSize + strlen(body);
  }
};
````

## src/services/IInputSource.h

````cpp
/** 输入源只产事件。硬件运动只在主循环处理事件后执行。 */
#pragma once
#include "InputEvent.h"
class IInputSource {
 public:
  virtual ~IInputSource() = default;
  virtual void poll(uint32_t now) = 0;
  virtual bool pop(InputEvent& event) = 0;
};
/** 固定32事件缓冲。BLE任务与主循环间使用ESP32临界区；只复制小结构。
 * 队列满时保留最新事件，紧急键清空本源旧事件；不同按钮仲裁由ActionManager决定。
 */
class BufferedInput : public IInputSource {
 public:
  explicit BufferedInput(InputOrigin source) : origin(source) {}
  void poll(uint32_t) override {}
  void feed(uint8_t value, uint32_t now) {
    ButtonId b;
    if (decodeButton(value, b))
      push({b, PressType::Down, now, origin});
  }
  void push(InputEvent event) {
    event.origin = origin;
    portENTER_CRITICAL(&mux);
    if (isUrgent(event.button)) {
      head = tail = count = 0;
    }
    if (count == kCapacity) {
      head = (head + 1) % kCapacity;
      --count;
      ++overflows;
    }
    events[tail] = event;
    tail = (tail + 1) % kCapacity;
    ++count;
    portEXIT_CRITICAL(&mux);
  }
  bool pop(InputEvent& event) override {
    portENTER_CRITICAL(&mux);
    bool ok = count > 0;
    if (ok) {
      event = events[head];
      head = (head + 1) % kCapacity;
      --count;
    }
    portEXIT_CRITICAL(&mux);
    return ok;
  }
  uint32_t overflowCount() {
    portENTER_CRITICAL(&mux);
    auto n = overflows;
    portEXIT_CRITICAL(&mux);
    return n;
  }

 private:
  static constexpr uint8_t kCapacity = 32;
  InputOrigin origin;
  InputEvent events[kCapacity]{};
  uint8_t head = 0, tail = 0, count = 0;
  uint32_t overflows = 0;
  portMUX_TYPE mux = portMUX_INITIALIZER_UNLOCKED;
};
````

## src/services/InputEvent.h

````cpp
/** 输入协议：ASCII字符兼容串口；二进制ID使用0x80+枚举值，避免与ASCII冲突。 */
#pragma once
#include <Arduino.h>
enum class ButtonId : uint8_t {
  RESET,
  FORWARD,
  BACKWARD,
  TURN_LEFT,
  TURN_RIGHT,
  ROLL_LEFT,
  ROLL_RIGHT,
  FRONT_ROLL,
  BACK_ROLL,
  GREET,
  PEE,
  HANDSTAND,
  FROG_JUMP,
  DANCE,
  STOP,
  OTA,
  BRAKE,
  RELEASE,
  POSITION,
  LOG,
  NOISE,
  HELP,
  SPEED_UP,
  SPEED_DOWN,
  SPEED_1,
  SPEED_2,
  SPEED_3,
  Count
};
enum class PressType : uint8_t { Down, Up, Long };
enum class InputOrigin : uint8_t { Serial, Telnet, Ble, Remote, Http, Count };
struct InputEvent {
  ButtonId button = ButtonId::HELP;
  PressType press = PressType::Down;
  uint32_t timestamp = 0;
  InputOrigin origin = InputOrigin::Serial;
};
inline bool isUrgent(ButtonId b) {
  return b == ButtonId::STOP || b == ButtonId::BRAKE || b == ButtonId::RELEASE ||
         b == ButtonId::OTA;
}
inline bool decodeButton(uint8_t c, ButtonId& b) {
  if (c >= 0x80 && c < 0x80 + uint8_t(ButtonId::Count)) {
    b = ButtonId(c - 0x80);
    return true;
  }
  switch (c) {
    case 'r':
      b = ButtonId::RESET;
      break;
    case 'w':
      b = ButtonId::FORWARD;
      break;
    case 'x':
      b = ButtonId::BACKWARD;
      break;
    case 'l':
      b = ButtonId::TURN_LEFT;
      break;
    case 'd':
      b = ButtonId::TURN_RIGHT;
      break;
    case 'L':
      b = ButtonId::ROLL_LEFT;
      break;
    case 'R':
      b = ButtonId::ROLL_RIGHT;
      break;
    case 'f':
      b = ButtonId::FRONT_ROLL;
      break;
    case 'k':
      b = ButtonId::BACK_ROLL;
      break;
    case 'g':
      b = ButtonId::GREET;
      break;
    case 'u':
      b = ButtonId::PEE;
      break;
    case 'h':
      b = ButtonId::HANDSTAND;
      break;
    case 'j':
      b = ButtonId::FROG_JUMP;
      break;
    case 't':
      b = ButtonId::DANCE;
      break;
    case 'q':
      b = ButtonId::STOP;
      break;
    case 'o':
      b = ButtonId::OTA;
      break;
    case 'b':
      b = ButtonId::BRAKE;
      break;
    case 's':
    case ' ':
      b = ButtonId::RELEASE;
      break;
    case 'p':
      b = ButtonId::POSITION;
      break;
    case 'v':
      b = ButtonId::LOG;
      break;
    case 'n':
      b = ButtonId::NOISE;
      break;
    case '?':
      b = ButtonId::HELP;
      break;
    case '+':
      b = ButtonId::SPEED_UP;
      break;
    case '-':
      b = ButtonId::SPEED_DOWN;
      break;
    case '1':
      b = ButtonId::SPEED_1;
      break;
    case '2':
      b = ButtonId::SPEED_2;
      break;
    case '3':
      b = ButtonId::SPEED_3;
      break;
    default:
      return false;
  }
  return true;
}
````

## src/services/InputManager.h

````cpp
/** InputManager：公平轮询输入源，30ms同源同键去抖；安全键不去抖。
 * 有界消费上限160条，足够清空所有5个固定32条缓冲。Up事件不执行动作。
 */
#pragma once
#include "IInputSource.h"
#include "../app/ActionPolicy.h"
class InputManager {
 public:
  void add(IInputSource& source) {
    if (count < kSources)
      sources[count++] = &source;
  }
  void poll(uint32_t now) {
    for (uint8_t i = 0; i < count; ++i)
      sources[i]->poll(now);
  }
  template <class Consumer>
  void dispatch(Consumer&& accept) {
    InputEvent batch[kSources * kSourceCapacity];
    size_t used = 0;
    InputEvent e;
    for (uint16_t round = 0; round < kSourceCapacity; ++round)
      for (uint8_t i = 0; i < count; ++i) {
        if (sources[i]->pop(e))
          batch[used++] = e;
      }
    // 有界插入排序；millis差值使用有符号比较，支持回绕附近的短时间输入。
    for (size_t i = 1; i < used; ++i) {
      InputEvent value = batch[i];
      size_t j = i;
      while (j > 0 && int32_t(batch[j - 1].timestamp - value.timestamp) > 0) {
        batch[j] = batch[j - 1];
        --j;
      }
      batch[j] = value;
    }
    for (size_t i = 0; i < used; ++i) {
      e = batch[i];
      if (e.press == PressType::Up)
        continue;
      auto origin = uint8_t(e.origin), button = uint8_t(e.button);
      if (origin >= uint8_t(InputOrigin::Count) || button >= uint8_t(ButtonId::Count))
        continue;
      if (!isUrgent(e.button) && seen[origin][button] &&
          e.timestamp - last[origin][button] < ActionPolicy::DEBOUNCE_MS)
        continue;
      seen[origin][button] = true;
      last[origin][button] = e.timestamp;
      accept(e);
    }
  }

 private:
  static constexpr uint8_t kSources = 5, kSourceCapacity = 32;
  IInputSource* sources[kSources]{};
  uint8_t count = 0;
  uint32_t last[uint8_t(InputOrigin::Count)][uint8_t(ButtonId::Count)]{};
  bool seen[uint8_t(InputOrigin::Count)][uint8_t(ButtonId::Count)]{};
};
````

## src/services/IOtaControl.h

````cpp
/** ActionManager只依赖无线门接口，方便用假时钟/假无线做调度回归。 */
#pragma once
#include <cstdint>
class IOtaControl {
 public:
  virtual ~IOtaControl() = default;
  virtual bool isOff() const = 0;
  virtual bool isUploading() const = 0;
  virtual bool blocksInput(uint32_t) const {
    return false;
  }  // 上传期积压事件是否拒绝。
  virtual void close(const char* reason) = 0;
  virtual void open(uint32_t now, bool release) = 0;
  virtual bool takeExpired() = 0;
};
````

## src/services/IResetControl.h

````cpp
/** 公共复位接口：所有复位原因使用同一个内核；只有释放等待和完成后保持选项不同。 */
#pragma once
#include <cstdint>
enum class ResetReason { Boot, BeforeAction, AfterAction, Interrupted, WindowExpired, User };
struct ResetOptions {
  ResetReason reason = ResetReason::User;
  bool skipPowerWait = true;
  bool holdBrake = true;
};
class IResetControl {
 public:
  virtual ~IResetControl() = default;
  virtual bool requestReset(ResetOptions, uint32_t) = 0;
  virtual void update(uint32_t) = 0;
  virtual bool isDone() const = 0;
  virtual bool isFault() const = 0;
  virtual void abort() = 0;
  virtual const char* phase() = 0;
};
````

## src/services/Logger.h

````cpp
/** Logger：统一UART及已认证Telnet输出。主线程使用；有限环形缓存，慢终端丢日志而不阻塞电机。
 * print/println兼容原动作输出，自动识别WARN/FAULT/ERROR前缀；log可显式指定级别。
 * printf/println统一加[毫秒][级别]，不打印任何密码。
 */
#pragma once
#include <Arduino.h>
#include <cstdarg>
#include <cstdio>
enum class LogLevel : uint8_t { Debug, Info, Warning, Error };
class Logger : public Print {
 public:
  using Sink = size_t (*)(const uint8_t*, size_t);
  size_t write(uint8_t c) override {
    if (count == kCapacity) {
      ++dropped;
      return 0;
    }
    bytes[tail] = c;
    tail = (tail + 1) % kCapacity;
    ++count;
    return 1;
  }
  using Print::write;
  int availableForWrite() override {
    return int(kCapacity - count);
  }  // 旧动作按缓存余量节流日志。
  /** 最低输出级别；默认Info，调试时可显式Debug。只影响业务格式化日志。 */
  void setLevel(LogLevel level) {
    minimum = level;
  }
  using Print::println;
  size_t println(const char* line) {
    LogLevel level = infer(line);
    if (level < minimum)
      return 0;
    prefix(level);
    size_t n = print(line);
    return n + Print::println();
  }
  /** 兼容原printf；WARN/FAULT/ERROR归类，其他为Info，不改变原参数值。 */
  void printf(const char* fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    emit(infer(fmt), fmt, ap);
    va_end(ap);
  }
  /** 新模块显式级别入口；格式、缓存及不阻塞语义与printf相同。 */
  void log(LogLevel level, const char* fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    emit(level, fmt, ap);
    va_end(ap);
  }
  void setSink(Sink fn) {
    sink = fn;
  }
  void flushBudget() {
    uint8_t out[kBudget];
    size_t n = 0;
    int room = Serial.availableForWrite();
    while (count && n < sizeof(out) && n < size_t(room > 0 ? room : 0)) {
      out[n++] = bytes[head];
      head = (head + 1) % kCapacity;
      --count;
    }
    if (n) {
      Serial.write(out, n);
      if (sink)
        sink(out, n);
    }  // 远程慢客户端只丢远程日志，不拖延UART。
  }
  uint32_t droppedCount() const {
    return dropped;
  }

 private:
  static LogLevel infer(const char* text) {
    if (strncmp(text, "ERROR", 5) == 0 || strncmp(text, "FAULT", 5) == 0)
      return LogLevel::Error;
    if (strncmp(text, "WARN", 4) == 0)
      return LogLevel::Warning;
    return LogLevel::Info;
  }
  void prefix(LogLevel level) {
    static constexpr const char* names[] = {"DEBUG", "INFO", "WARN", "ERROR"};
    char prefixText[48];
    snprintf(prefixText, sizeof(prefixText), "[%lu][%s] ", (unsigned long)millis(),
             names[uint8_t(level)]);
    print(prefixText);
  }
  void emit(LogLevel level, const char* fmt, va_list args) {
    if (level < minimum)
      return;
    char line[kLine];
    vsnprintf(line, sizeof(line), fmt, args);
    prefix(level);
    print(line);
  }
  LogLevel minimum = LogLevel::Info;
  static constexpr size_t kCapacity = 16384, kLine = 768, kBudget = 64;
  uint8_t bytes[kCapacity]{};
  size_t head = 0, tail = 0, count = 0;
  uint32_t dropped = 0;
  Sink sink = nullptr;
};
inline Logger Console;
````

## src/services/OtaService.h

````cpp
/** OtaService：网络窗口独立状态机，唯一WiFi开关入口。
 * open先关运动闸；close直到确认WIFI_OFF才开运动闸。上传在ArduinoOTA主线程回调开始时释放。
 * 连接/上传暂停计时，失败给足5分钟；PWM/参数故障仍可发现设备。
 * ArduinoOTA.handle上传由官方库同步处理；上传时不运行运动/ADC，不声称运动指令能抢断上传。
 */
#pragma once
#include <WiFi.h>
#include <ArduinoOTA.h>
#include "../hardware/Hardware.h"
#include "../hardware/NetworkConfig.h"
#include "Logger.h"
#include "RemoteConsole.h"
#include "HttpControl.h"
#include "WindowTimer.h"
#include "UploadInputGate.h"
#include "IOtaControl.h"
enum class OtaState : uint8_t {
  Off,
  WifiConnecting,
  WifiConnected,
  OtaReady,
  OtaUploading,
  OtaError,
  Stopping,
  WindowExpired
};
class OtaService final : public IOtaControl {
 public:
  OtaService(Hardware& hardware, RemoteConsole& console, HttpControl& http)
      : hw(hardware), remote(console), web(http), timer(NetworkConfig::OTA_WINDOW_MS) {}
  bool isOff() const override {
    return state == OtaState::Off && WiFi.getMode() == WIFI_OFF;
  }
  bool isUploading() const override {
    return uploading;
  }
  bool blocksInput(uint32_t timestamp) const override {
    return inputGate.blocks(timestamp, millis());
  }
  const char* phase() const {
    return names[uint8_t(state)];
  }
  void open(uint32_t now, bool release) override {
    if (uploading)
      return;
    if (state != OtaState::Off) {
      timer.reset(now);
      timer.update(now, WiFi.status() == WL_CONNECTED, false);
      expired = false;
      Console.println("OTA window renewed");
      return;
    }
    hw.allowMotion(false);
    if (release)
      hw.motor.releaseAllHardware();
    else
      hw.motor.brakeAllHardware();
    timer.reset(now);
    expired = false;
    retryCount = 0;
    lastRetry = lastStatus = now;
    WiFi.setHostname(NetworkConfig::OTA_HOSTNAME);
    WiFi.mode(WIFI_STA);
    WiFi.setAutoReconnect(false);
    WiFi.setSleep(false);
    WiFi.begin(NetworkConfig::WIFI_SSID, NetworkConfig::WIFI_PASSWORD);
    setState(OtaState::WifiConnecting);
    Console.printf("WiFi begin ssid=%s hostname=%s\n", NetworkConfig::WIFI_SSID,
                   NetworkConfig::OTA_HOSTNAME);
  }
  void close(const char* reason) override {
    if (uploading) {
      Console.println("WARN OTA upload busy; window close rejected");
      return;
    }
    if (isOff())
      return;
    Console.printf("OTA close reason=%s\n", reason);
    hw.allowMotion(false);
    stopListeners();
    WiFi.disconnect(true);
    WiFi.mode(WIFI_OFF);
    stopStart = millis();
    stopWarned = false;
    setState(OtaState::Stopping);
    confirmOff();
  }
  bool takeExpired() override {
    bool value = expired;
    expired = false;
    return value;
  }
  void update(uint32_t now) {
    if (state == OtaState::Off)
      return;
    if (state == OtaState::Stopping) {
      confirmOff();
      if (state == OtaState::Stopping && !stopWarned &&
          now - stopStart >= NetworkConfig::WIFI_OFF_TIMEOUT_MS) {
        stopWarned = true;
        hw.motor.releaseAllHardware();
        Console.println("ERROR WiFi OFF unconfirmed: ADC/motion remain blocked");
      }
      return;
    }
    bool connected = WiFi.status() == WL_CONNECTED;
    timer.update(now, connected, uploading);
    if (connected && !listeners) {
      setState(OtaState::WifiConnected);
      Console.printf("WiFi IP=%s\n", WiFi.localIP().toString().c_str());
      startListeners();
    }
    if (!connected && listeners && !uploading) {
      stopListeners();
      setState(OtaState::WifiConnecting);
    }
    if (connected && listeners) {
      ArduinoOTA.handle();
      if (!uploading) {
        remote.update(now);
        web.update(now);
        if (state == OtaState::OtaError)
          setState(OtaState::OtaReady);
      }
    }
    if (!connected && !uploading) {
      uint32_t backoff =
          NetworkConfig::WIFI_RETRY_MS *
          std::min(uint32_t(retryCount + 1), uint32_t(NetworkConfig::RETRY_BACKOFF_MAX));
      if (now - lastRetry >= backoff) {
        lastRetry = now;
        ++retryCount;
        if (retryCount % NetworkConfig::RETRY_BEGIN_EVERY == 0) {
          WiFi.disconnect(false);
          WiFi.begin(NetworkConfig::WIFI_SSID, NetworkConfig::WIFI_PASSWORD);
          Console.printf("WiFi retry=%u begin\n", retryCount);
        } else {
          WiFi.reconnect();
          Console.printf("WiFi retry=%u reconnect\n", retryCount);
        }
      }
    }
    if (now - lastStatus >= NetworkConfig::WIFI_STATUS_LOG_MS) {
      lastStatus = now;
      Console.printf("NET state=%s status=%d IP=%s left=%lus upload=%u retry=%u\n", phase(),
                     int(WiFi.status()), WiFi.localIP().toString().c_str(),
                     (unsigned long)(timer.remaining() / 1000), uploading, retryCount);
    }
    if (timer.expired() && !uploading) {
      setState(OtaState::WindowExpired);
      expired = true;
      close("five connected minutes elapsed");
    }
  }

 private:
  Hardware& hw;
  RemoteConsole& remote;
  HttpControl& web;
  WindowTimer timer;
  UploadInputGate inputGate{NetworkConfig::INPUT_RESUME_MS};
  OtaState state = OtaState::Off;
  bool uploading = false, listeners = false, expired = false, stopWarned = false;
  uint32_t lastRetry = 0, lastStatus = 0, stopStart = 0;
  uint16_t retryCount = 0;
  int lastProgress = -1;
  static constexpr const char* names[] = {"OTA_OFF",   "WIFI_CONNECTING", "WIFI_CONNECTED",
                                          "OTA_READY", "OTA_UPLOADING",   "OTA_ERROR",
                                          "STOPPING",  "WINDOW_EXPIRED"};
  void setState(OtaState next) {
    if (state != next) {
      Console.printf("NET %s -> %s\n", phase(), names[uint8_t(next)]);
      state = next;
    }
  }
  void confirmOff() {
    if (WiFi.getMode() == WIFI_OFF) {
      setState(OtaState::Off);
      hw.allowMotion(true);
    }
  }
  void stopListeners() {
    if (listeners) {
      remote.end();
      web.end();
      ArduinoOTA.end();
      listeners = false;
    }
  }
  void startListeners() {
    ArduinoOTA.setHostname(NetworkConfig::OTA_HOSTNAME);
    ArduinoOTA.setPort(NetworkConfig::OTA_PORT);
    ArduinoOTA.setPassword(NetworkConfig::OTA_PASSWORD);
    ArduinoOTA.setRebootOnSuccess(true);
    ArduinoOTA.onStart([this]() {
      uint32_t now = millis();
      timer.update(now, true, true);
      inputGate.begin(now);
      hw.allowMotion(false);
      hw.data.otaUploading = true;
      hw.motor.releaseAllHardware();
      uploading = true;
      lastProgress = -1;
      setState(OtaState::OtaUploading);
      Console.println("OTA START: motors released, ADC and all motion blocked");
    });
    ArduinoOTA.onProgress([this](unsigned int progress, unsigned int total) {
      int percent = total ? int(uint64_t(progress) * 100 / total) : 0;
      if (percent != lastProgress) {
        lastProgress = percent;
        Console.printf("OTA progress=%d%%\n", percent);
        Console.flushBudget();
      }
    });
    ArduinoOTA.onEnd([this]() {
      hw.motor.releaseAllHardware();
      Console.println("OTA END success; reboot pending");
      Console.flushBudget();
    });
    ArduinoOTA.onError([this](ota_error_t code) {
      hw.motor.releaseAllHardware();
      hw.data.otaUploading = false;
      inputGate.end(millis());
      uploading = false;
      timer.reset(millis());
      timer.update(millis(), WiFi.status() == WL_CONNECTED, false);
      setState(OtaState::OtaError);
      Console.printf(
          "OTA ERROR code=%u (0 auth,1 begin,2 connect,3 receive,4 end); full window restored\n",
          unsigned(code));
    });
    ArduinoOTA.begin();
    listeners = true;
    remote.begin();
    web.begin();
    setState(OtaState::OtaReady);
    Console.printf("OTA ready hostname=%s port=%u HTTP=%u\n", NetworkConfig::OTA_HOSTNAME,
                   NetworkConfig::OTA_PORT, NetworkConfig::HTTP_PORT);
  }
};
````

## src/services/RemoteConsole.h

````cpp
/** RemoteConsole：UART日志由Logger输出，Telnet只在认证后接收命令和实时日志。
 * 首行 AUTH <TELNET_PASSWORD>，10秒未通过关闭。屏蔽Telnet IAC协商，不回显密码。
 * 读写都有字节预算，不用readString或阻塞等待；只允许一个测试客户端。
 */
#pragma once
#include <WiFi.h>
#include "Logger.h"
#include "TelnetInputSource.h"
#include "../hardware/NetworkConfig.h"
class RemoteConsole {
 public:
  explicit RemoteConsole(TelnetInputSource& source)
      : input(source), server(NetworkConfig::TELNET_PORT) {}
  void begin() {
    server.begin();
    active = this;
    Console.setSink(&remoteSink);
    Console.printf("TELNET_READY port=%u AUTH required\n", NetworkConfig::TELNET_PORT);
  }
  void end() {
    client.stop();
    server.end();
    authenticated = false;
    if (active == this) {
      active = nullptr;
      Console.setSink(nullptr);
    }
  }
  void update(uint32_t now) {
    if (!client || !client.connected()) {
      auto incoming = server.accept();
      if (incoming) {
        client = incoming;
        client.setNoDelay(true);
        authenticated = false;
        lineSize = 0;
        acceptedAt = now;
        iac = 0;
        client.print("ToyDog AUTH <password>\r\n");
      } else
        return;
    }
    if (!authenticated && now - acceptedAt >= NetworkConfig::AUTH_TIMEOUT_MS) {
      client.stop();
      return;
    }
    for (uint8_t budget = 0; budget < kReadBudget && client.available(); ++budget) {
      uint8_t c = client.read();
      if (c == 255) {
        iac = 2;
        continue;
      }
      if (iac) {
        --iac;
        continue;
      }
      if (authenticated) {
        input.feed(c, now);
        continue;
      }
      if (c == '\r')
        continue;
      if (c == '\n') {
        line[lineSize] = '\0';
        authenticated =
            strncmp(line, "AUTH ", 5) == 0 && strcmp(line + 5, NetworkConfig::TELNET_PASSWORD) == 0;
        memset(line, 0, sizeof(line));
        lineSize = 0;
        if (authenticated) {
          client.print("AUTH OK\r\n");
          Console.println("TELNET authenticated");
        } else {
          client.print("AUTH FAILED\r\n");
          client.stop();
        }
        break;
      }
      if (c == 8 || c == 127) {
        if (lineSize)
          --lineSize;
        continue;
      }
      if (lineSize < sizeof(line) - 1)
        line[lineSize++] = char(c);
      else {
        client.stop();
        break;
      }
    }
  }

 private:
  static constexpr uint8_t kReadBudget = 32;
  TelnetInputSource& input;
  NetworkServer server;
  NetworkClient client;
  bool authenticated = false;
  uint32_t acceptedAt = 0;
  char line[128]{};
  size_t lineSize = 0;
  uint8_t iac = 0;
  static inline RemoteConsole* active = nullptr;
  static size_t remoteSink(const uint8_t* p, size_t n) {
    if (!active || !active->authenticated || !active->client.connected())
      return 0;
    int room = active->client.availableForWrite();
    return room > 0 ? active->client.write(p, std::min(n, size_t(room))) : 0;
  }
};
````

## src/services/RemoteControllerInputSource.h

````cpp
/** TODO：厂内遥控器协议、接收器引脚、CRC/重传尚未提供，不能猜测。
 * 接收驱动校验完整帧后调用submit(button,press,time)，不要在ISR操作电机。
 * 如果接收器使用ESP-NOW，它需要WiFi，与当前ADC2严格互斥策略不兼容。
 */
#pragma once
#include "IInputSource.h"
class RemoteControllerInputSource final : public BufferedInput {
 public:
  RemoteControllerInputSource() : BufferedInput(InputOrigin::Remote) {}
  void submit(ButtonId id, PressType press, uint32_t now) {
    push({id, press, now, InputOrigin::Remote});
  }
  void poll(uint32_t) override { /* TODO：在此轮询真实接收驱动；保留非阻塞接口。 */ }
};
````

## src/services/ResetService.h

````cpp
/** ResetService：唯一复位入口；沿用原捕获/刹车/时间算法，方向改为固定配置。
 * 不试转、不学习、不根据ADC增减重新翻转驱动极性；仍按圆环最短路径就近归中。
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
      homeDriveSign[i] = homeDesiredAdcSign[i] * HOME_ADC_RESPONSE_SIGN[i];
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
      if (HOME_ADC_RESPONSE_SIGN[i] != 1 && HOME_ADC_RESPONSE_SIGN[i] != -1)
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
           MIN_BRAKE_LEAD <= MAX_BRAKE_LEAD &&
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
        homeDriveSign[i], HOME_ADC_RESPONSE_SIGN[i], filteredSpeed[i], dynamicBrakeLead[i]);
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
        "RESET: fixed-direction nearest-path capture adcSign=%d,%d,%d,%d driveSign=%d,%d,%d,%d "
        "fixedResponse=%d,%d,%d,%d distance=%d,%d,%d,%d\n",
        homeDesiredAdcSign[0], homeDesiredAdcSign[1], homeDesiredAdcSign[2], homeDesiredAdcSign[3],
        homeDriveSign[0], homeDriveSign[1], homeDriveSign[2], homeDriveSign[3],
        HOME_ADC_RESPONSE_SIGN[0], HOME_ADC_RESPONSE_SIGN[1], HOME_ADC_RESPONSE_SIGN[2],
        HOME_ADC_RESPONSE_SIGN[3], previousCenterDistance[0], previousCenterDistance[1],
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
        "DIRECTION_FIXED homeResponse=%d,%d,%d,%d learning=OFF probe=OFF\n",
        HOME_ADC_RESPONSE_SIGN[0], HOME_ADC_RESPONSE_SIGN[1], HOME_ADC_RESPONSE_SIGN[2],
        HOME_ADC_RESPONSE_SIGN[3]);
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
````

## src/services/SerialInputSource.h

````cpp
/** UART兼容命令，每次最多读32字节，无等待。USB CDC需要单独避开GPIO19电机使能。 */
#pragma once
#include "IInputSource.h"
class SerialInputSource final : public BufferedInput {
 public:
  SerialInputSource() : BufferedInput(InputOrigin::Serial) {}
  void poll(uint32_t now) override {
    for (uint8_t i = 0; i < kReadBudget && Serial.available(); ++i)
      feed(uint8_t(Serial.read()), now);
  }

 private:
  static constexpr uint8_t kReadBudget = 32;
};
````

## src/services/TelnetInputSource.h

````cpp
/** Telnet认证由RemoteConsole完成，本类只缓冲认证后的字符。 */
#pragma once
#include "IInputSource.h"
class TelnetInputSource final : public BufferedInput {
 public:
  TelnetInputSource() : BufferedInput(InputOrigin::Telnet) {}
};
````

## src/services/UploadInputGate.h

````cpp
/** 上传输入隔离：丢弃上传期间积压的BLE指令；失败后30ms清空串口/网络缓冲。
 * 官方OTA同步handle返回后才继续主循环，不允许旧指令意外启动腿。纯时钟内核可主机测试。
 */
#pragma once
#include <cstdint>
class UploadInputGate {
 public:
  explicit UploadInputGate(uint32_t quietMs) : quiet(quietMs) {}
  void begin(uint32_t now) {
    active = true;
    start = now;
  }
  void end(uint32_t now) {
    if (active) {
      finish = now;
      intervalValid = true;
    }
    active = false;
    ended = now;
    quietValid = true;
  }
  bool blocks(uint32_t eventTime, uint32_t now) const {
    return active || (quietValid && now - ended < quiet) ||
           (intervalValid && eventTime - start <= finish - start);
  }

 private:
  uint32_t quiet, start = 0, finish = 0, ended = 0;
  bool active = false, intervalValid = false, quietValid = false;
};
````

## src/services/WebConsolePage.h

````cpp
// Generated by tools/embed_console.py; edit docs/console.html, then regenerate.
#pragma once
inline constexpr char kWebConsolePage[] = R"TOYDOGWEB(<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<title>ToyDog · 机械狗控制台</title>
<style>
:root{--ink:#17312b;--muted:#677c73;--green:#20654b;--lime:#d9ed9a;--paper:#f3f5ed;--line:#dce2d7;--red:#a83736;--sans:"Segoe UI","Microsoft YaHei",sans-serif}
*{box-sizing:border-box}body{margin:0;background:var(--paper);color:var(--ink);font:15px/1.6 var(--sans)}button,input,select{font:inherit}button{cursor:pointer;border:1px solid var(--line);border-radius:12px;background:white;color:var(--ink);padding:11px 16px;touch-action:manipulation}button:hover:enabled{border-color:var(--green);background:#edf3e6}button:active:enabled{transform:translateY(1px)}button:disabled{opacity:.43;cursor:not-allowed}button:focus-visible,input:focus-visible,select:focus-visible{outline:3px solid #91b460;outline-offset:3px}.primary{background:var(--green);color:white;border-color:var(--green)}.primary:hover:enabled{background:#184f3b}.small{font-size:13px;padding:6px 12px}header{border-bottom:1px solid var(--line);background:#fafbf6}.top{max-width:1240px;margin:auto;padding:20px 28px;display:flex;align-items:center;justify-content:space-between;gap:16px}.brand{display:flex;align-items:center;gap:12px}.mark{width:42px;height:42px;display:grid;place-items:center;background:var(--green);color:var(--lime);border-radius:13px}.brand strong{font-size:20px;letter-spacing:.5px}.brand small{display:block;color:var(--muted);font-size:11px;letter-spacing:2px}.badge{background:#e6ebdf;padding:6px 12px;border-radius:20px;font-size:12px;display:flex;gap:8px;align-items:center}.dot{width:7px;height:7px;background:#8c978d;border-radius:50%}.badge.online .dot{background:#27764b;box-shadow:0 0 0 4px #d8e8ce}main{max-width:1240px;margin:auto;padding:30px 28px 40px}.intro{display:flex;justify-content:space-between;align-items:end;gap:20px;margin-bottom:24px}.eyebrow{font-size:11px;font-weight:700;letter-spacing:2px;color:var(--green)}h1{font-size:30px;line-height:1.25;margin:6px 0 8px;letter-spacing:-.7px}p{margin:8px 0;color:var(--muted)}.grid{display:grid;grid-template-columns:340px 1fr;gap:20px}.card{border:1px solid var(--line);border-radius:20px;background:#fcfdf9;padding:23px}.card+.card{margin-top:18px}h2{margin:0;font-size:17px}h3{font-size:13px;margin:0 0 10px;color:var(--muted)}.card-head{display:flex;align-items:center;justify-content:space-between;margin-bottom:18px}.num{font:11px monospace;color:#8a988c}.tabs{display:flex;background:#edf0e7;border-radius:10px;padding:4px;margin:16px 0}.tabs button{flex:1;border:0;background:none;font-size:13px;padding:8px}.tabs button[aria-selected=true]{background:white;box-shadow:0 2px 5px #142e2510}.pane[hidden]{display:none}.connect-row{display:flex;gap:8px}.connect-row button:first-child{flex:1}.hint{font-size:12px;line-height:1.8;margin:12px 0}.status-box{padding:16px;border-radius:12px;background:#eaf0e1;margin-top:18px}.status-label{font-size:11px;color:var(--muted);letter-spacing:1px}.status-value{font-size:21px;font-weight:650;margin:5px 0}.detail{font-size:12px;color:var(--muted);overflow-wrap:anywhere}.state-grid{display:grid;grid-template-columns:1fr 1fr;gap:15px;margin-top:16px}.rule{border-top:1px solid var(--line);margin-top:16px;padding-top:12px;font-size:12px;color:var(--muted)}.pad{display:grid;grid-template-columns:repeat(3,1fr);grid-template-rows:repeat(3,64px);gap:9px;max-width:385px;margin:0 auto}.pad button{font-size:15px;font-weight:600;background:#edf2e5}.pad .up{grid-column:2}.pad .left{grid-row:2;grid-column:1}.pad .stop{grid-row:2;grid-column:2;background:var(--red);color:white;border-color:var(--red)}.pad .right{grid-row:2;grid-column:3}.pad .down{grid-row:3;grid-column:2}.pad .stop:hover:enabled,.emergency:hover:enabled{background:#902d2c}.kbd{font:10px monospace;border:1px solid #bec9b7;border-radius:4px;padding:2px 5px;margin-left:5px;opacity:.65}.motion-layout{display:grid;grid-template-columns:1fr 205px;gap:28px}.tools{display:flex;flex-direction:column;gap:9px}.tools button{text-align:left}.tools small{display:block;font-size:11px;color:var(--muted)}.emergency{background:var(--red);border-color:var(--red);color:white}.action-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}.action{min-height:83px;text-align:left;padding:14px 17px}.action strong{display:block;font-weight:600}.action span{font-size:11px;color:var(--muted)}.action .symbol{float:right;color:var(--green);font-size:23px}.action[disabled] .symbol{color:#87947e}.speed-row{display:flex;gap:8px;flex-wrap:wrap}.speed-row button{flex:1;white-space:nowrap}.note{background:#f0f2d6;border:1px solid #dde3b4;border-radius:12px;padding:12px 15px;font-size:12px;color:#656931;margin:16px 0}.log{font:12px/1.8 Consolas,"Microsoft YaHei",monospace;white-space:pre-wrap;overflow:auto;background:#172e27;color:#dfebdc;border-radius:13px;padding:16px;height:205px;overflow-wrap:anywhere}.footer{font-size:12px;color:var(--muted);margin-top:24px;display:flex;justify-content:space-between;gap:15px}.diagnostics{display:flex;gap:7px;flex-wrap:wrap}.diagnostics button{font-size:12px;padding:7px 10px}input{width:100%;border:1px solid var(--line);border-radius:9px;padding:10px 12px;background:white;color:var(--ink);margin:6px 0 10px}label{font-size:12px;color:var(--muted)}details{font-size:12px;color:var(--muted);margin-top:16px}summary{cursor:pointer;color:var(--green)}details ol{padding-left:19px}.message{font-size:13px;min-height:25px;color:var(--green);margin-top:14px;overflow-wrap:anywhere}.keyboard{font-size:12px;color:var(--muted)}.keyboard input{width:auto;margin-right:5px}.last-command{font-size:13px;color:var(--ink)}
@media(max-width:960px){.grid{grid-template-columns:290px 1fr}.motion-layout{grid-template-columns:1fr}.tools{display:grid;grid-template-columns:repeat(3,1fr)}.tools button{text-align:center}.action-grid{grid-template-columns:repeat(2,1fr)}}
@media(max-width:720px){.top{padding:16px 18px}.brand strong{font-size:17px}main{padding:23px 16px}.intro{display:block}h1{font-size:26px}.intro .keyboard{display:none}.grid{grid-template-columns:1fr}.card{padding:19px}.action-grid{grid-template-columns:repeat(3,1fr)}.action{padding:12px 10px;font-size:13px}.action .symbol{display:none}.footer{display:block}.pad{width:100%}.tools small{font-size:10px}}
@media(prefers-reduced-motion:no-preference){button{transition:background .15s,transform .15s,border-color .15s}}
@media(max-width:720px){.badge{flex-shrink:0}.grid{display:flex;flex-direction:column}.grid>aside,.grid>div{display:contents}.grid .card+.card{margin-top:0}.grid>aside>.card:nth-child(1){order:1}.grid>div>.card:nth-child(1){order:2}.grid>div>.card:nth-child(2){order:3}.grid>aside>.card:nth-child(2){order:4}.grid>aside>.card:nth-child(3){order:5}.grid>div>.card:nth-child(3){order:6}}
</style>
</head>
<body>
<header><div class="top"><div class="brand"><div class="mark" aria-hidden="true"><svg width="28" height="28" viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="2"><path d="M5 15h18v8H5zM23 15v-5h5v9h-5M8 23v5M19 23v5M5 16l-3-4"/><circle cx="26" cy="13" r=".7" fill="currentColor"/></svg></div><div><strong>ToyDog 控制台</strong><small>ROBOT DOG / GENERATION 02</small></div></div><div class="badge" id="badge"><i class="dot"></i><span id="connection">未连接设备</span></div></div></header>
<main>
<div class="intro"><div><div class="eyebrow">READY WHEN YOU ARE</div><h1>让每一个动作，都在掌控中。</h1><p>连接机械狗，选择动作，查看它回传的状态。</p></div><label class="keyboard"><input type="checkbox" id="keyboard">启用键盘 · 方向键移动 / Esc 停止</label></div>
<div class="grid">
<aside>
<section class="card"><div class="card-head"><h2>连接设备</h2><span class="num">01 / CONNECT</span></div>
<div class="tabs" role="tablist" aria-label="连接方式"><button role="tab" id="tab-ble" aria-selected="true" data-mode="ble">蓝牙</button><button role="tab" id="tab-serial" aria-selected="false" data-mode="serial">USB 串口</button><button role="tab" id="tab-wifi" aria-selected="false" data-mode="wifi">WiFi</button></div>
<div id="pane-ble" class="pane" role="tabpanel"><div class="connect-row"><button class="primary" id="connect-ble">连接 ToyDog-S3</button></div><p class="hint">无线控制推荐蓝牙。动作中可停止、切换动作和调速。首次连接需要在浏览器中选择设备。</p></div>
<div id="pane-serial" class="pane" role="tabpanel" hidden><button class="primary" id="connect-serial">选择 USB-TTL 串口</button><p class="hint">115200 波特率。接狗主板 GPIO43/44 和 GND，关闭 Arduino 串口监视器后连接。不要选择其他产品的串口。</p></div>
<div id="pane-wifi" class="pane" role="tabpanel" hidden><div id="wifi-address"><label for="address">机械狗 IP 或局域网主机名</label><input id="address" placeholder="192.168.0.123" autocomplete="off" spellcheck="false"><button id="open-wifi" class="primary">打开机械狗网页</button></div><button id="connect-wifi" class="primary" hidden>连接 WiFi 窗口</button><p class="hint">电脑与狗连接同一局域网。网页用户名 dog，密码为固件的 Telnet 密码。运动时 WiFi 关闭，网页无法打断；动作完成并重新联网后可再次连接。</p></div>
<div class="message" id="message" role="status" aria-live="polite">先开机，再选择连接方式。</div><button class="small" id="disconnect" disabled>断开连接</button>
<div class="status-box"><div class="status-label">设备回传状态</div><div class="status-value" id="phase">尚未收到状态</div><div class="detail" id="phase-detail">连接后显示；发送成功不代表动作完成。</div><div class="state-grid"><div><div class="status-label">通信方式</div><div id="transport">—</div></div><div><div class="status-label">状态更新</div><div id="freshness">—</div></div></div></div>
<div class="rule"><div class="status-label">最近发送</div><div class="last-command" id="last-command">—</div></div>
<details><summary>第一次怎么用？</summary><ol><li>支撑好机械狗，等待开机归中完成。</li><li>Windows Chrome / Edge 打开本页，电脑蓝牙开启，点击连接，选择 ToyDog-S3。</li><li>先点击「复位站立」，再试前进或打招呼。</li><li>「停止并归中」会刹车后执行归中；「保持刹车」不归中；「释放电机」会松腿。</li><li>每次点击只发一次。同动作再次点击会排队，异动作会打断并归中后执行。</li></ol></details>
</section>
<section class="card"><div class="card-head"><h2>速度调整</h2><span class="num">ACTIVE ACTION</span></div><div class="speed-row"><button data-cmd="1" data-speed="true">0.7×</button><button data-cmd="2" data-speed="true">1.0×</button><button data-cmd="3" data-speed="true">1.3×</button></div><div class="speed-row" style="margin-top:9px"><button data-cmd="-" data-speed="true">− 减速</button><button data-cmd="+" data-speed="true">＋ 加速</button></div><p class="hint">仅调整正在执行的动作，范围 0.4–3.0×。动作开始前设置无效；各动作保留自己的倍率。WiFi 运动时断线，调速请用蓝牙或串口。</p></section>
<section class="card"><div class="card-head"><h2>诊断工具</h2><span class="num">SERIAL LOG</span></div><div class="diagnostics"><button data-cmd="p" data-diag="true">读取 ADC</button><button data-cmd="v" data-diag="true">详细日志开关</button><button data-cmd="n" data-diag="true">噪声诊断</button><button data-cmd="?" data-diag="true">固件帮助</button></div><p class="hint">详细输出只在 USB 串口模式显示。噪声诊断先释放电机；WiFi 开启时 ADC 不能采样。</p></section>
</aside>
<div>
<section class="card"><div class="card-head"><h2>移动与停止</h2><span class="num">02 / DRIVE</span></div><div class="motion-layout"><div class="pad"><button class="up" data-cmd="w">↑ 前进</button><button class="left" data-cmd="l">← 左转</button><button class="stop" data-cmd="q">停止<br><small>并归中</small></button><button class="right" data-cmd="d">右转 →</button><button class="down" data-cmd="x">↓ 后退</button></div><div class="tools"><button data-cmd="r">复位站立<small>四腿归中并保持</small></button><button data-cmd="b">保持刹车<small>停止，不执行归中</small></button><button data-cmd="s">释放电机<small>松腿休眠，先支撑好</small></button></div></div><div class="note" id="safety-note">单次点击执行一次，按住不会连发。断开蓝牙或关闭网页不会自动停止动作。</div></section>
<section class="card"><div class="card-head"><h2>动作库</h2><span class="num">03 / ACTIONS</span></div><div class="action-grid" id="actions"></div><p class="hint">正常动作前后会自动归中；同动作重复点击最多排队 16 条。切换到另一个动作会清队列。</p></section>
<section class="card"><div class="card-head"><h2>操作记录</h2><div><button class="small" id="export-log">导出</button> <button class="small" id="clear-log">清空</button></div></div><div id="log" class="log" role="log" aria-label="连接、指令与串口日志"></div><div class="rule"><button class="small" data-cmd="o">打开 / 续期 OTA 窗口</button><p class="hint">此操作取消动作并释放电机，打开 5 分钟联网升级窗口。固件上传仍用 Arduino IDE / espota；本页不上传固件。</p></div></section>
</div>
</div>
<div class="footer"><span>ToyDog Unified · ESP32-S3 · 本地控制，无需云端账号</span><span>首次测试请支撑好机器狗，逐个验证动作。</span></div>
</main>
<script>
'use strict';
(() => {
const $ = id => document.getElementById(id);
const SERVICE='6e400001-b5a3-f393-e0a9-e50e24dcca9e', RX='6e400002-b5a3-f393-e0a9-e50e24dcca9e', TX='6e400003-b5a3-f393-e0a9-e50e24dcca9e';
const phases={BOOT_RESET:'开机归中',IDLE:'待机',WAIT_WIFI_OFF:'等待关闭 WiFi',RESET_BEFORE:'动作前归中',RUNNING:'动作执行中',RESET_AFTER:'动作后归中',OTA_MODE:'待机 / 联网升级窗口',FAULT:'设备故障',RELEASED:'电机已释放',MANUAL_BRAKE:'保持刹车',OTA_UPLOADING:'固件上传中'};
const actions=[['g','打招呼','挥爪问好','↗'],['u','撒尿','抬腿动作','⌁'],['h','倒立','前腿支撑','↟'],['j','蛙跳','蓄力起跳','↑'],['f','前翻滚','向前翻转','↷'],['k','后翻滚','向后翻转','↶'],['L','左翻滚','向左侧翻','↺'],['R','右翻滚','向右侧翻','↻']];
const names={r:'复位站立',w:'前进',x:'后退',l:'左转',d:'右转',q:'停止并归中',b:'保持刹车',s:'释放电机',o:'打开 / 续期 OTA',p:'读取 ADC',v:'详细日志开关',n:'噪声诊断','?':'固件帮助','+':'加速','-':'减速','1':'倍率 0.7×','2':'倍率 1.0×','3':'倍率 1.3×'};
for(const [cmd,label,desc,symbol] of actions){names[cmd]=label;const b=document.createElement('button');b.className='action';b.dataset.cmd=cmd;const icon=document.createElement('span');icon.className='symbol';icon.textContent=symbol;const title=document.createElement('strong');title.textContent=label;const sub=document.createElement('span');sub.textContent=desc;b.append(icon,title,sub);$('actions').append(b);}
const dance=document.createElement('button');dance.className='action';dance.disabled=true;dance.id='dance';dance.innerHTML='<strong>跳舞 · 暂不可用</strong><span>现有固件缺少动作源码</span>';$('actions').append(dance);
const embedded=location.protocol==='http:' && !['localhost','127.0.0.1','[::1]'].includes(location.hostname);
let selected=embedded?'wifi':'ble', link=null, connecting=false, disconnecting=false, generation=0, queue=[], pumping=false, phase='', phaseAt=0, logs=[], pollBusy=false, wifiPending=false;
const encoder=new TextEncoder(), decoder=new TextDecoder();
function log(message){const stamp=new Date().toLocaleTimeString('zh-CN',{hour12:false});logs.push(`[${stamp}] ${message}`);if(logs.length>300)logs.shift();$('log').textContent=logs.join('\n');$('log').scrollTop=$('log').scrollHeight;}
function message(text){$('message').textContent=text;}
function setPhase(value,detail=''){if(!phases[value])return;const changed=value!==phase;phase=value;phaseAt=Date.now();$('phase').textContent=phases[value];$('phase-detail').textContent=detail||value;if(changed)log('设备状态：'+phases[value]);refresh();}
function refresh(){const online=!!link;const stale=link?.kind==='ble' && (!phaseAt||Date.now()-phaseAt>3000);const uploading=phase==='OTA_UPLOADING';$('badge').classList.toggle('online',online);$('connection').textContent=online?`${link.label}${stale?' · 状态超时':''}`:connecting?'正在连接…':'未连接设备';$('transport').textContent=online?({ble:'蓝牙 BLE',serial:'USB 串口',wifi:'WiFi 窗口'}[link.kind]):'—';$('disconnect').disabled=!online||disconnecting;for(const b of document.querySelectorAll('[data-cmd]')){const c=b.dataset.cmd;const urgent='qbs'.includes(c);b.disabled=!online||disconnecting||uploading||(stale&&!urgent)||(b.dataset.diag==='true'&&link?.kind!=='serial')||(b.dataset.speed==='true'&&(link?.kind==='wifi'||phase!=='RUNNING'))||(link?.kind==='wifi'&&wifiPending);}
for(const b of document.querySelectorAll('[role=tab]'))b.disabled=online||connecting||disconnecting;
$('connect-ble').disabled=online||connecting||disconnecting||!window.isSecureContext||!navigator.bluetooth;
$('connect-serial').disabled=online||connecting||disconnecting||!window.isSecureContext||!navigator.serial;
$('connect-wifi').disabled=online||connecting||disconnecting||pollBusy;
if(online){$('freshness').textContent=phaseAt?`${Math.floor((Date.now()-phaseAt)/1000)} 秒前`:'等待回传';}else $('freshness').textContent='—';
$('safety-note').textContent=link?.kind==='wifi'?'WiFi 模式：动作、停止、刹车和释放命令会关闭连接。运动中网页无法停止，请使用蓝牙或串口。':'单次点击执行一次，按住不会连发。断开蓝牙或关闭网页不会自动停止动作。';}
function select(mode){selected=mode;for(const b of document.querySelectorAll('[role=tab]'))b.setAttribute('aria-selected',String(b.dataset.mode===mode));for(const m of ['ble','serial','wifi'])$('pane-'+m).hidden=m!==mode;refresh();}
function clearLink(reason){generation++;queue=[];link=null;phase='';phaseAt=0;wifiPending=false;$('phase').textContent='状态未知';$('phase-detail').textContent='连接断开不会自动停止动作。';message(reason);log(reason);refresh();}
async function disconnect(reason='已断开；设备不会因网页断开自动停止。'){
if(disconnecting)return;disconnecting=true;const old=link;clearLink(reason);refresh();try{if(old?.kind==='ble'){old.device.removeEventListener('gattserverdisconnected',old.onDisconnect);old.tx.removeEventListener('characteristicvaluechanged',old.onNotify);if(old.device.gatt.connected)old.device.gatt.disconnect();}if(old?.kind==='serial'){await old.reader?.cancel();await old.readTask;if(old.writer){try{await old.writer.abort();}catch(_){}old.writer.releaseLock();}await old.port.close();}}catch(e){log('断开清理：'+e.message);}finally{disconnecting=false;refresh();}}
function errorText(e){if(e.name==='NotFoundError')return '已取消设备选择。';if(e.name==='SecurityError'||e.name==='NotAllowedError')return '浏览器未授权；请使用 localhost 或 HTTPS 并允许设备访问。';return e.message||String(e);}
async function connectBle(){if(connecting||link)return;connecting=true;const attempt=++generation;let device,tx,onNotify,onDisconnect;refresh();message('选择 ToyDog-S3，正在建立蓝牙连接…');try{if(!window.isSecureContext||!navigator.bluetooth)throw Error('请用支持蓝牙的 Chrome / Edge，通过本机启动器打开。');device=await navigator.bluetooth.requestDevice({filters:[{services:[SERVICE]},{namePrefix:'ToyDog-S3'}],optionalServices:[SERVICE]});const server=await device.gatt.connect();const service=await server.getPrimaryService(SERVICE);const rx=await service.getCharacteristic(RX);tx=await service.getCharacteristic(TX);onNotify=e=>{if(link?.device===device)setPhase(decoder.decode(e.target.value).replace(/\0/g,'').trim());};onDisconnect=()=>{if(link?.device===device){tx.removeEventListener('characteristicvaluechanged',onNotify);device.removeEventListener('gattserverdisconnected',onDisconnect);clearLink('蓝牙已断开；重新连接后再操作。断线不等于停止。');}};
device.addEventListener('gattserverdisconnected',onDisconnect);tx.addEventListener('characteristicvaluechanged',onNotify);link={kind:'ble',label:device.name||'ToyDog-S3',device,rx,tx,onNotify,onDisconnect,write:bytes=>rx.properties.write?rx.writeValueWithResponse(bytes):rx.writeValueWithoutResponse(bytes)};await tx.startNotifications();if(!device.gatt.connected||generation!==attempt)throw Error('连接已中断，请重新连接。');try{const value=await tx.readValue();setPhase(decoder.decode(value).replace(/\0/g,'').trim());}catch(_){}message('蓝牙已连接。先复位站立，再逐个测试动作。');log('蓝牙连接：'+link.label);}catch(e){if(link?.device===device)clearLink('蓝牙连接失败：'+errorText(e));else message(errorText(e));if(onNotify)tx?.removeEventListener('characteristicvaluechanged',onNotify);if(onDisconnect)device?.removeEventListener('gattserverdisconnected',onDisconnect);if(device?.gatt.connected)device.gatt.disconnect();}finally{connecting=false;refresh();}}
function serialLine(line){log('设备 > '+line);const m=line.match(/MANAGER \S+ -> (\w+)/)||line.match(/STATUS manager=(\w+)/);if(m)setPhase(m[1]);if(line.includes('OTA START:'))setPhase('OTA_UPLOADING');if(line.includes('OTA ERROR'))setPhase('OTA_MODE');}
async function readSerial(session){const decode=new TextDecoder();let buffer='';try{while(link===session){const {value,done}=await session.reader.read();if(done)break;buffer+=decode.decode(value,{stream:true});const lines=buffer.split(/\r?\n/);buffer=lines.pop();for(const line of lines)if(line)serialLine(line);if(buffer.length>4096){serialLine(buffer.slice(0,4096));buffer='';}}}catch(e){if(link===session)log('串口读取失败：'+errorText(e));}finally{session.reader.releaseLock();session.reader=null;if(link===session){clearLink('串口已断开；检查接线后重新连接。');try{await session.writer.abort();}catch(_){}session.writer.releaseLock();try{await session.port.close();}catch(_){}}}}
async function connectSerial(){if(connecting||link)return;connecting=true;let port,session;refresh();try{if(!window.isSecureContext||!navigator.serial)throw Error('请用 Windows Chrome / Edge，通过本机启动器打开。');port=await navigator.serial.requestPort();await port.open({baudRate:115200,bufferSize:4096});session={kind:'serial',label:'主板串口 · 115200',port,reader:port.readable.getReader(),writer:port.writable.getWriter()};session.write=bytes=>session.writer.write(bytes);link=session;generation++;session.readTask=readSerial(session);message('串口已连接；操作记录显示设备完整日志。');log('USB 串口已连接 · 115200');}catch(e){message('串口连接失败：'+errorText(e));if(port&&!session)try{await port.close();}catch(_){}}finally{connecting=false;refresh();}}
async function wifiStatus(){if(!embedded||pollBusy||wifiPending)return;pollBusy=true;const session=link,attempt=generation;refresh();try{const res=await fetch('/status',{cache:'no-store',signal:AbortSignal.timeout(2500)});if(!res.ok)throw Error(res.status===401?'网页认证失败，请重新登录。':res.status===404?'板上仍是旧网页固件，请先升级本次固件。':'HTTP '+res.status);const data=await res.json();if(generation!==attempt||link!==session)return;if(!phases[data.phase])throw Error('设备状态格式不正确。');if(!link){link={kind:'wifi',label:'机械狗 WiFi',write:writeWifi};generation++;log('WiFi 窗口已连接');}setPhase(data.uploading?'OTA_UPLOADING':data.phase,`${data.phase} · 当前动作：${data.action||'无'} · 固件排队：${data.queue??0}`);message('WiFi 已连接；动作期间会断线，请用蓝牙 / 串口打断。');}catch(e){if(generation!==attempt)return;if(session&&link===session)clearLink('WiFi 不可达：'+errorText(e));else if(!session)message('WiFi 连接失败：'+errorText(e));}finally{pollBusy=false;refresh();}}
async function writeWifi(bytes){wifiPending=true;refresh();const cmd=String.fromCharCode(bytes[0]);try{const res=await fetch('/cmd',{method:'POST',headers:{'Content-Type':'text/plain'},body:cmd,signal:AbortSignal.timeout(3500)});const text=await res.text();if(res.status!==202)throw Error(text||'HTTP '+res.status);if(cmd!=='o')clearLink('指令已入队，WiFi 将关闭；执行情况请通过蓝牙 / 串口确认。');return text;}finally{wifiPending=false;refresh();}}
function send(cmd){if(!Object.hasOwn(names,cmd)||!link||disconnecting)return;const button=[...document.querySelectorAll('[data-cmd]')].find(b=>b.dataset.cmd===cmd);if(!button||button.disabled)return;const urgent='qbso'.includes(cmd);if(urgent){queue=[];}else if(queue.length>=8){message('发送等待过多，请稍后再点。');return;}queue.push({cmd,generation});pump();}
async function pump(){if(pumping)return;pumping=true;try{while(queue.length&&link){const job=queue.shift(),session=link;if(job.generation!==generation)continue;let timeout;try{await Promise.race([session.write(encoder.encode(job.cmd)),new Promise((_,reject)=>{timeout=setTimeout(()=>reject(Error('发送超时，结果未知；不会自动重发。')),4000);})]);clearTimeout(timeout);if(link!==session&&session.kind!=='wifi')continue;$('last-command').textContent=`${names[job.cmd]} · ${new Date().toLocaleTimeString('zh-CN',{hour12:false})}`;log(`发送 > ${names[job.cmd]} [${job.cmd}]${session.kind==='wifi'?' · HTTP 入队':' · 写入成功'}`);if(link===session)message('已发送「'+names[job.cmd]+'」；以设备回传为准。');}catch(e){clearTimeout(timeout);log('发送失败：'+errorText(e));queue=[];if(link===session)await disconnect('发送失败，结果未知：'+errorText(e));}}}finally{pumping=false;refresh();}}
for(const b of document.querySelectorAll('[data-cmd]'))b.addEventListener('click',()=>send(b.dataset.cmd));
for(const b of document.querySelectorAll('[role=tab]'))b.addEventListener('click',()=>select(b.dataset.mode));
$('connect-ble').onclick=connectBle;$('connect-serial').onclick=connectSerial;$('disconnect').onclick=()=>disconnect();$('connect-wifi').onclick=wifiStatus;
$('open-wifi').onclick=()=>{try{const raw=$('address').value.trim();if(!raw)throw Error('请填写机器狗 IP。');const url=new URL(raw.includes('://')?raw:'http://'+raw);if(url.protocol!=='http:'||url.username||url.password||url.search||url.hash||url.pathname!=='/')throw Error('请输入 IP / 主机名，使用 http://，不要附带密码或路径。');window.open(url.href,'_blank','noopener');}catch(e){message(errorText(e));}};
$('clear-log').onclick=()=>{logs=[];$('log').textContent='';};$('export-log').onclick=()=>{const url=URL.createObjectURL(new Blob([logs.join('\n')],{type:'text/plain;charset=utf-8'}));const a=document.createElement('a');a.href=url;a.download='ToyDog-log-'+new Date().toISOString().replace(/[:.]/g,'-')+'.txt';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);};
document.addEventListener('keydown',e=>{if(!$('keyboard').checked||e.repeat||e.ctrlKey||e.altKey||e.metaKey||e.isComposing||e.target.closest('input,textarea,select,button,[contenteditable=true]'))return;const cmd={ArrowUp:'w',ArrowDown:'x',ArrowLeft:'l',ArrowRight:'d',Escape:'q',' ':'b'}[e.key];if(cmd){e.preventDefault();send(cmd);}});
window.addEventListener('beforeunload',e=>{if(link){e.preventDefault();e.returnValue='';}});
if(embedded){$('wifi-address').hidden=true;$('connect-wifi').hidden=false;select('wifi');message('点击连接 WiFi 窗口；蓝牙 / USB 控制请用电脑上的本机启动器。');}else{select('ble');if(!window.isSecureContext)message('蓝牙 / 串口需要安全来源：请双击「打开网页控制台.cmd」。');else if(!navigator.bluetooth)message('此浏览器没有 Web Bluetooth，请换 Windows Chrome / Edge，或选择 USB 串口。');}
log('控制台已就绪。未连接时不发送任何动作。');setInterval(()=>{refresh();if(link?.kind==='wifi')wifiStatus();},1000);refresh();
})();
</script>
</body>
</html>
)TOYDOGWEB";
````

## src/services/WindowTimer.h

````cpp
/** 纯时间内核：连接/上传状态在边界先结算前一段，再切换，uint32_t差值支持millis回绕。 */
#pragma once
#include <cstdint>
class WindowTimer {
 public:
  explicit WindowTimer(uint32_t limit) : limitMs(limit) {}
  void reset(uint32_t now) {
    used = 0;
    last = now;
    running = false;
  }
  void update(uint32_t now, bool connected, bool uploading) {
    if (running) {
      uint32_t dt = now - last;
      used = dt >= limitMs - used ? limitMs : used + dt;
    }
    last = now;
    running = connected && !uploading;
  }
  uint32_t remaining() const {
    return limitMs - used;
  }
  bool expired() const {
    return used >= limitMs;
  }

 private:
  uint32_t limitMs, used = 0, last = 0;
  bool running = false;
};
````

