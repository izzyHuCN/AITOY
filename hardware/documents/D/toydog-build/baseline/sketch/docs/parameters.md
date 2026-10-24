#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\parameters.md"
> 当前版本：2026-10-10原工程上的时间协调版，各腿独立轨迹，阶段按时间推进，保留原驱动与原复位。详见docs/time_control_version.md；下方旧版动作到位等待/旧指纹记录仅为历史参考。

# 参数与状态词典
固定方向版：`BoardConfig::HOME_ADC_RESPONSE_SIGN={-1,+1,-1,+1}`（LF/RF/LB/RB）只决定复位指令与ADC响应之间的极性换算；复位路径仍由实时ADC相对CENTER的最短环形误差决定。前/后翻滚只接受固定±1，不再支持0或学习回退。旧`DIRECTION_CONFIRM_MIN_DELTA`只为四份原动作validate表达式兼容保留，不执行学习。

右侧声明是默认值/公式。ADC是12位计数，PWM为8位力度，方向数组均按LF/RF/LB/RB。动作段的墙钟和倍率时间不能混用。私有小写字段多数是运行缓存，禁止当成配置参数改。

## BackRollAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `BR_FIXED_ADC_RESPONSE_SIGN` | `const int8_t BR_FIXED_ADC_RESPONSE_SIGN[4] ={-1, +1, -1, +1};` | 动作固定响应符号，只接受±1；默认值保留，不探测、不使用学习结果。 |
| `actionAdcResponseSign` | `int8_t actionAdcResponseSign[4] = {};` | 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。 |
| `stageTestHold` | `bool stageTestHold = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `char` | `const char *stageTestHoldName = "";` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `STAGE1_ON` | `bool STAGE1_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_ON` | `bool STAGE2_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_EXTRA_PUSH_ON` | `bool STAGE2_EXTRA_PUSH_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE3_ON` | `bool STAGE3_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE4_ON` | `bool STAGE4_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `LEG_LF` | `const int LEG_LF = 0, LEG_RF = 1, LEG_LB = 2, LEG_RB = 3;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `BODY_HEAD` | `const int BODY_HEAD = +1, BODY_TAIL = -1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 4000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `MAX_SPEED_ADC_S` | `const float MAX_SPEED_ADC_S = 100000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_TRAJECTORY_LOOKAHEAD_ADC` | `const int BR_TRAJECTORY_LOOKAHEAD_ADC = 140;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `BR_S1_A_SPAN_ADC` | `float BR_S1_A_SPAN_ADC = 100.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S1_B_SPAN_ADC` | `float BR_S1_B_SPAN_ADC = 600.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S1_SPEED_A` | `const float BR_S1_SPEED_A = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S1_SPEED_B` | `const float BR_S1_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S1_KP` | `const float BR_S1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `BR_S1_MIN_PWM` | `const int BR_S1_MIN_PWM = 230, BR_S1_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `BR_S1_DEADBAND_A` | `const int BR_S1_DEADBAND_A = 20, BR_S1_DEADBAND_B = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `BR_S1_MAX_MS` | `const uint32_t BR_S1_MAX_MS = 1500;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `BR_AFTER_WINDUP_PAUSE_MS` | `const uint32_t BR_AFTER_WINDUP_PAUSE_MS = 0;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `BR_S2_SPAN_A` | `float BR_S2_SPAN_A = 2000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S2_SPAN_B` | `float BR_S2_SPAN_B = 2200.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S2_SPEED_A` | `const float BR_S2_SPEED_A = 3500.0f, BR_S2_SPEED_B = 3500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S2_MIN_PWM` | `const int BR_S2_MIN_PWM = 200, BR_S2_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `BR_S2_DEADBAND` | `const int BR_S2_DEADBAND = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `BR_S2_DECEL_ZONE_ADC` | `const int BR_S2_DECEL_ZONE_ADC = 280;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `BR_S2_MAX_MS` | `const uint32_t BR_S2_MAX_MS = 2500;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `BR_S2_EXTRA_PUSH_A_ADC` | `float BR_S2_EXTRA_PUSH_A_ADC = 450.0f;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `BR_S2_EXTRA_PUSH_B_ADC` | `float BR_S2_EXTRA_PUSH_B_ADC = 0.0f;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `BR_S2_EXTRA_PUSH_SPEED_A` | `const float BR_S2_EXTRA_PUSH_SPEED_A = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S2_EXTRA_PUSH_SPEED_B` | `const float BR_S2_EXTRA_PUSH_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S2_EXTRA_PUSH_MIN_PWM` | `const int BR_S2_EXTRA_PUSH_MIN_PWM = 220, BR_S2_EXTRA_PUSH_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `BR_S2_EXTRA_PUSH_DB_ADC` | `const int BR_S2_EXTRA_PUSH_DB_ADC = 30;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `BR_S2_EXTRA_PUSH_DECEL_ADC` | `const int BR_S2_EXTRA_PUSH_DECEL_ADC = 220;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `BR_S2_EXTRA_PUSH_MAX_MS` | `const uint32_t BR_S2_EXTRA_PUSH_MAX_MS = 1200;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `BR_AFTER_FLIP_PUSH_PAUSE_MS` | `const uint32_t BR_AFTER_FLIP_PUSH_PAUSE_MS = 0;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `BR_S3_SPAN_A` | `float BR_S3_SPAN_A = 3000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S3_SPAN_B` | `float BR_S3_SPAN_B = 400.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `BR_S3_SPEED_A` | `const float BR_S3_SPEED_A = 4500.0f, BR_S3_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `BR_S3_MIN_PWM` | `const int BR_S3_MIN_PWM = 200, BR_S3_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `BR_S3_DEADBAND` | `const int BR_S3_DEADBAND = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `BR_S3_DECEL_ZONE_ADC` | `const int BR_S3_DECEL_ZONE_ADC = 280;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `BR_S3_MAX_MS` | `const uint32_t BR_S3_MAX_MS = 2500;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12, STALL_CHECK_PWM = 200;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `rStage` | `RollStage rStage = R_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stageMs` | `float stageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stageTrajectoryDurationMs` | `float stageTrajectoryDurationMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollADC` | `long rollADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollPrevAdc` | `int rollPrevAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollUnwrapReady` | `bool rollUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `rollMoveStart` | `long rollMoveStart[4] = {}, rollMoveGoal[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollMoveDir` | `int rollMoveDir[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `actionTargetLocked` | `bool actionTargetLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `stallT0` | `uint32_t stallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stallAdc` | `long stallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stallFlag` | `bool stallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |

## BackwardAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `PHASE_OFF` | `const float PHASE_OFF[4] = {0.0f, 0.5f, 0.5f, 0.0f};` | 四腿相位偏移，单位为一个步态周期的比例；保持原对角/同侧配合，不受幅度调参影响。 |
| `FRONT_ADD` | `const int FRONT_ADD = 350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `REAR_ADD` | `const int REAR_ADD = 200;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `END_MARGIN` | `const int END_MARGIN = 8;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `SWING` | `const float SWING = 0.8f;` | 步态幅度比例0..1；乘到前/后行程，调大幅度增加，与速度倍率分开。 |
| `FRONT_SPAN` | `const float FRONT_SPAN = (FRONT_ADD - END_MARGIN) * SWING;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `REAR_SPAN` | `const float REAR_SPAN = (REAR_ADD - END_MARGIN) * SWING;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FAST_SPEED` | `const float FAST_SPEED = 1500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `PUSH_SPEED` | `const float PUSH_SPEED = 800.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `PAUSE_MS` | `uint32_t PAUSE_MS = 150;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.9f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LEG_SWING_GAIN` | `const float LEG_SWING_GAIN[4] = {1.00f, 1.00f, 1.00f, 1.00f};` | 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。 |
| `GAIT_BACKWARD_BIAS` | `const float GAIT_BACKWARD_BIAS[4] = {0.0f, 0.0f, 0.0f, 0.0f};` | 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `stage` | `Stage stage[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitClockMs` | `float gaitClockMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `tReturn` | `float tReturn = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `tRear` | `float tRear = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `tPushForward` | `float tPushForward = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `cycleMs` | `float cycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `backwardAfterResetRequested` | `bool backwardAfterResetRequested = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |

## ForwardAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `PHASE_OFF` | `const float PHASE_OFF[4] = {0.0f, 0.5f, 0.5f, 0.0f};` | 四腿相位偏移，单位为一个步态周期的比例；保持原对角/同侧配合，不受幅度调参影响。 |
| `FRONT_ADD` | `const int FRONT_ADD = 350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `REAR_ADD` | `const int REAR_ADD = 200;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `END_MARGIN` | `const int END_MARGIN = 8;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `SWING` | `const float SWING = 0.8f;` | 步态幅度比例0..1；乘到前/后行程，调大幅度增加，与速度倍率分开。 |
| `FRONT_SPAN` | `const float FRONT_SPAN = (FRONT_ADD - END_MARGIN) * SWING;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `REAR_SPAN` | `const float REAR_SPAN = (REAR_ADD - END_MARGIN) * SWING;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FAST_SPEED` | `const float FAST_SPEED = 1500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `PUSH_SPEED` | `const float PUSH_SPEED = 800.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `PAUSE_MS` | `uint32_t PAUSE_MS = 150;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.9f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LEG_SWING_GAIN` | `const float LEG_SWING_GAIN[4] = {1.00f, 1.00f, 1.00f, 1.00f};` | 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。 |
| `GAIT_FORWARD_BIAS` | `const float GAIT_FORWARD_BIAS[4] = {0.0f, 0.0f, 0.0f, 0.0f};` | 各腿轨迹增益/ADC偏置，数组LF/RF/LB/RB；改变配合姿态，默认保持，不改speedScale。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `stage` | `Stage stage[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitClockMs` | `float gaitClockMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `tReturn` | `float tReturn = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `tFront` | `float tFront = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `tPush` | `float tPush = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `cycleMs` | `float cycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |

## FrogJumpAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_DEADBAND` | `const int LOCK_DEADBAND = 6;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_KP` | `const float LOCK_KP = 3.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LOCK_MIN_PWM` | `const int LOCK_MIN_PWM = 120;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LOCK_MAX_PWM` | `const int LOCK_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `SOFT_ADC_MIN` | `const int SOFT_ADC_MIN = 0;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `SOFT_ADC_MAX` | `const int SOFT_ADC_MAX = 4095;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 2000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `MAX_SPEED_ADC_S` | `const float MAX_SPEED_ADC_S = 100000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FJ_S1_REAR_SPAN_ADC` | `float FJ_S1_REAR_SPAN_ADC = 610.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FJ_S1_SPEED` | `const float FJ_S1_SPEED = 5000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FJ_S1_KP` | `const float FJ_S1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `FJ_S1_MIN_PWM` | `const int FJ_S1_MIN_PWM = 230, FJ_S1_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FJ_S1_DEADBAND` | `const int FJ_S1_DEADBAND = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FJ_S1_STALL_MIN_TRAVEL_ADC` | `const int FJ_S1_STALL_MIN_TRAVEL_ADC = 500;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FJ_S1_STALL_MAX_GOAL_ERROR_ADC` | `const int FJ_S1_STALL_MAX_GOAL_ERROR_ADC = 350;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `FJ_S1_MAX_MS` | `const uint32_t FJ_S1_MAX_MS = 1500;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FJ_S12_PAUSE_MS` | `uint32_t FJ_S12_PAUSE_MS = 80;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FJ_S2_REAR_TARGET_TRAVEL_ADC` | `int FJ_S2_REAR_TARGET_TRAVEL_ADC = 1200;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FJ_S2_FRONT_TARGET_TRAVEL_ADC` | `int FJ_S2_FRONT_TARGET_TRAVEL_ADC = 1300;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FJ_S2_KICK_DEADBAND` | `const int FJ_S2_KICK_DEADBAND = 35;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FJ_S2_WRONG_WAY_LIMIT_ADC` | `const int FJ_S2_WRONG_WAY_LIMIT_ADC = 120;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `FJ_S2_REAR_KP` | `const float FJ_S2_REAR_KP = 0.45f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `FJ_S2_REAR_MIN_PWM` | `const int FJ_S2_REAR_MIN_PWM = 150;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FJ_S2_REAR_PWM` | `const int FJ_S2_REAR_PWM = 240;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FJ_S2_FRONT_KP` | `const float FJ_S2_FRONT_KP = 0.50f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `FJ_S2_FRONT_MIN_PWM` | `const int FJ_S2_FRONT_MIN_PWM = 140;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FJ_S2_FRONT_PWM` | `int FJ_S2_FRONT_PWM = 230;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FJ_S2_REAR_MS` | `uint32_t FJ_S2_REAR_MS = 1000;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `FJ_S2_FRONT_MS` | `uint32_t FJ_S2_FRONT_MS = 800;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `FJ_S2_FRONT_DELAY_MS` | `const uint32_t FJ_S2_FRONT_DELAY_MS = 30;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `FJ_S2_REAR_HOLD_MS` | `uint32_t FJ_S2_REAR_HOLD_MS = 480;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FJ_TOTAL_MAX_MS` | `const uint32_t FJ_TOTAL_MAX_MS = 4500;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FJ_TIMEOUT_ABORT` | `const bool FJ_TIMEOUT_ABORT = false;` | 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。 |
| `FJ_STALL_ABORT` | `const bool FJ_STALL_ABORT = false;` | 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `STAGE1_ON` | `bool STAGE1_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_ON` | `bool STAGE2_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `fjStage` | `FjStage fjStage = FJ_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `testHold` | `bool testHold = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `fjStageWallStart` | `uint32_t fjStageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjStageMs` | `float fjStageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjMoveStartADC` | `int fjMoveStartADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjMoveDurMs` | `float fjMoveDurMs[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjMoveGoal` | `float fjMoveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjArrived` | `bool fjArrived[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `fjLockGoal` | `float fjLockGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjHoldGoal` | `float fjHoldGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjKickLastRawADC` | `int fjKickLastRawADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjKickTravelADC` | `int32_t fjKickTravelADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `fjKickLegDone` | `bool fjKickLegDone[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `fjKickLegStartWall` | `uint32_t fjKickLegStartWall[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjFrontTravelStarted` | `bool fjFrontTravelStarted = false;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjKickAllDoneWall` | `uint32_t fjKickAllDoneWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjStallT0` | `uint32_t fjStallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `fjStallAdc` | `int fjStallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `fjStallFlag` | `bool fjStallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `fjStallThisTick` | `bool fjStallThisTick[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |

## FrontRollAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `FR_FIXED_ADC_RESPONSE_SIGN` | `const int8_t FR_FIXED_ADC_RESPONSE_SIGN[4] ={-1, +1, -1, +1};` | 动作固定响应符号，只接受±1；默认值保留，不探测、不使用学习结果。 |
| `actionAdcResponseSign` | `int8_t actionAdcResponseSign[4] = {};` | 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。 |
| `trailingCenterCaptured` | `bool trailingCenterCaptured[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `LEG_LF` | `const int LEG_LF = 0;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RF` | `const int LEG_RF = 1;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_LB` | `const int LEG_LB = 2;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RB` | `const int LEG_RB = 3;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `GROUP_A_FIRST` | `const int GROUP_A_FIRST = LEG_LF;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `GROUP_A_LAST` | `const int GROUP_A_LAST = LEG_RF;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `GROUP_B_FIRST` | `const int GROUP_B_FIRST = LEG_LB;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `GROUP_B_LAST` | `const int GROUP_B_LAST = LEG_RB;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `BODY_HEAD` | `const int BODY_HEAD = +1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `BODY_TAIL` | `const int BODY_TAIL = -1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `FR_TRAJECTORY_TRACK_DEADBAND_ADC` | `const int FR_TRAJECTORY_TRACK_DEADBAND_ADC = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FR_TRAJECTORY_LOOKAHEAD_ADC` | `const int FR_TRAJECTORY_LOOKAHEAD_ADC = 140;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `FR_S1_A_SPAN_ADC` | `float FR_S1_A_SPAN_ADC = 650.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S1_B_SPAN_ADC` | `float FR_S1_B_SPAN_ADC = 400.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S1_SPEED_A` | `const float FR_S1_SPEED_A = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S1_SPEED_B` | `const float FR_S1_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S1_TIME_SCALE_A` | `float FR_S1_TIME_SCALE_A = 0.6f;` | 本阶段独立时间倍率，必须>0；调大缩短本组轨迹，与本动作speedScale共同作用。 |
| `FR_S1_TIME_SCALE_B` | `float FR_S1_TIME_SCALE_B = 0.6f;` | 本阶段独立时间倍率，必须>0；调大缩短本组轨迹，与本动作speedScale共同作用。 |
| `FR_S1_KP` | `const float FR_S1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `FR_S1_MIN_PWM` | `const int FR_S1_MIN_PWM = 230, FR_S1_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S1_DEADBAND` | `const int FR_S1_DEADBAND = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FR_AFTER_WINDUP_PAUSE_MS` | `const uint32_t FR_AFTER_WINDUP_PAUSE_MS = 500;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_S2_A_SPAN_ADC` | `float FR_S2_A_SPAN_ADC = 2280.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S2_B_SPAN_ADC` | `float FR_S2_B_SPAN_ADC = 1935.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S2_PWM_A` | `const int FR_S2_PWM_A = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S2_PWM_B` | `const int FR_S2_PWM_B = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S2_SPEED_A` | `const float FR_S2_SPEED_A = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S2_SPEED_B` | `const float FR_S2_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S2_APPROACH_PWM` | `const int FR_S2_APPROACH_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S2_DECEL_ZONE_ADC` | `const int FR_S2_DECEL_ZONE_ADC = 280;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `FR_S2_DEADBAND_ADC` | `int FR_S2_DEADBAND_ADC = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FR_S2_B_MS` | `uint32_t FR_S2_B_MS = 1600;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `FR_S2_A_MS` | `uint32_t FR_S2_A_MS = 1800;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `FR_S4_A_SPAN_ADC` | `float FR_S4_A_SPAN_ADC = 1365.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S4_B_SPAN_ADC` | `float FR_S4_B_SPAN_ADC = 2500.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S4_PWM_A` | `const int FR_S4_PWM_A = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S4_PWM_B` | `const int FR_S4_PWM_B = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S4_SPEED_A` | `const float FR_S4_SPEED_A = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S4_SPEED_B` | `const float FR_S4_SPEED_B = 4500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S4_APPROACH_PWM` | `const int FR_S4_APPROACH_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S4_DECEL_ZONE_ADC` | `const int FR_S4_DECEL_ZONE_ADC = 260;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `FR_S4_DEADBAND_ADC` | `int FR_S4_DEADBAND_ADC = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FR_S4_A_MS` | `uint32_t FR_S4_A_MS = 1400;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `FR_S4_B_MS` | `uint32_t FR_S4_B_MS = 1900;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `FR_S4_REAR_CATCHUP_MS` | `const uint32_t FR_S4_REAR_CATCHUP_MS = 200;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC` | `float FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC = 600.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM` | `const int FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM = 190;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM` | `const int FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM = 235;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC` | `const int FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC = 240;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `FR_AFTER_ROLL2_REAR_HEAD_DB_ADC` | `const int FR_AFTER_ROLL2_REAR_HEAD_DB_ADC = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FR_AFTER_ROLL2_REAR_HEAD_MAX_MS` | `const uint32_t FR_AFTER_ROLL2_REAR_HEAD_MAX_MS = 1000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_S4_PRE_KICK_CATCHUP_MS` | `const uint32_t FR_S4_PRE_KICK_CATCHUP_MS = 100;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_S4_PRE_KICK_PAUSE_MS` | `const uint32_t FR_S4_PRE_KICK_PAUSE_MS = 80;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_S34_REAR_EXTRA_SPAN_ADC` | `float FR_S34_REAR_EXTRA_SPAN_ADC = 200.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `FR_S34_REAR_START_DELAY_MS` | `const uint32_t FR_S34_REAR_START_DELAY_MS = 30;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `FR_S34_REAR_EXTRA_SPEED_ADC_S` | `const float FR_S34_REAR_EXTRA_SPEED_ADC_S = 3500.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `FR_S34_REAR_EXTRA_KP` | `const float FR_S34_REAR_EXTRA_KP = 1.2f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `FR_S34_REAR_EXTRA_MIN_PWM` | `const int FR_S34_REAR_EXTRA_MIN_PWM = 190;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S34_REAR_EXTRA_MAX_PWM` | `const int FR_S34_REAR_EXTRA_MAX_PWM = 235;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `FR_S34_PAUSE_MS` | `const uint32_t FR_S34_PAUSE_MS = 100;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `SOFT_ADC_MIN` | `const int SOFT_ADC_MIN = 0;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `SOFT_ADC_MAX` | `const int SOFT_ADC_MAX = 4095;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 4000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `MAX_SPEED_ADC_S` | `const float MAX_SPEED_ADC_S = 100000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `rStage` | `FRStage rStage = FR_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stageMs` | `float stageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `moveStartADC` | `long moveStartADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `moveGoal` | `long moveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `moveDurMs` | `float moveDurMs[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollMoveStart` | `long rollMoveStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollMoveGoal` | `long rollMoveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollMoveDir` | `int rollMoveDir[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `actionTargetLocked` | `bool actionTargetLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `stageTrajectoryDurationMs` | `float stageTrajectoryDurationMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pause34RearStarted` | `bool pause34RearStarted = false;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pause34RearStageStartMs` | `float pause34RearStageStartMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `roll2ReadyRearLocked` | `bool roll2ReadyRearLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `roll2ReadyBraking` | `bool roll2ReadyBraking = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `roll2ReadyBrakeStart` | `uint32_t roll2ReadyBrakeStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rearPreHomeGoal` | `long rearPreHomeGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rearPreHomeCenterGoal` | `long rearPreHomeCenterGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rearPreHomeLocked` | `bool rearPreHomeLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `frTimeKeyTarget` | `int frTimeKeyTarget = 0;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollADC` | `long rollADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollPrevAdc` | `int rollPrevAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollUnwrapReady` | `bool rollUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `stallT0` | `uint32_t stallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stallAdc` | `long stallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stallFlag` | `bool stallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |

## GreetAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 0.9f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 100;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 10;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_DEADBAND` | `const int LOCK_DEADBAND = 6;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_KP` | `const float LOCK_KP = 2.5f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LOCK_MIN_PWM` | `const int LOCK_MIN_PWM = 100;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LOCK_MAX_PWM` | `const int LOCK_MAX_PWM = 210;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `sitSpan` | `int sitSpan = 500;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `SIT_SPAN_MAX` | `const int SIT_SPAN_MAX = 700;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `SIT_SPEED` | `const float SIT_SPEED = 3200.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `SIT_KP` | `const float SIT_KP = 1.3f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `SIT_MIN_PWM` | `const int SIT_MIN_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SIT_MAX_PWM` | `const int SIT_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SIT_RAMP_MS` | `const uint32_t SIT_RAMP_MS = 120;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `SIT_DONE_DEADBAND` | `const int SIT_DONE_DEADBAND = 30;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `SIT_MAX_MS` | `const uint32_t SIT_MAX_MS = 1500;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `SIT_PAUSE_MS` | `const uint32_t SIT_PAUSE_MS = 500;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `riseForward` | `int riseForward = 180;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `RISE_FORWARD_MAX` | `const int RISE_FORWARD_MAX = 700;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `RISE_SPEED` | `const float RISE_SPEED = 900.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `RISE_KP` | `const float RISE_KP = 1.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `RISE_MIN_PWM` | `const int RISE_MIN_PWM = 230;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `RISE_MAX_PWM` | `const int RISE_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `RISE_DONE_DEADBAND` | `const int RISE_DONE_DEADBAND = 99;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `RISE_MAX_MS` | `const uint32_t RISE_MAX_MS = 3000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `RISE_PAUSE_MS` | `const uint32_t RISE_PAUSE_MS = 500;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `waveCycleMs` | `uint32_t waveCycleMs = 800;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `WAVE_CYCLES` | `const int WAVE_CYCLES = 5;` | 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。 |
| `waveExtra` | `int waveExtra = 300;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `waveFrontExtra` | `int waveFrontExtra = 300;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `waveBackForward` | `int waveBackForward = 50;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `WAVE_MAX_MS` | `const uint32_t WAVE_MAX_MS = 40000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `WAVE_TRANSITION_MS` | `const uint32_t WAVE_TRANSITION_MS = 250;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `WAVE_TRANSITION_MAX_MS` | `const uint32_t WAVE_TRANSITION_MAX_MS = 900;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `WAVE_TRANSITION_DEADBAND` | `const int WAVE_TRANSITION_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `SWEEP_MAX_MS` | `const uint32_t SWEEP_MAX_MS = 2000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `SWEEP_KP` | `const float SWEEP_KP = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `SWEEP_MIN_PWM` | `const int SWEEP_MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SWEEP_MAX_PWM` | `const int SWEEP_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SWEEP_DONE_DEADBAND` | `const int SWEEP_DONE_DEADBAND = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `FRONT_RESET_FORWARD_SPAN` | `const int FRONT_RESET_FORWARD_SPAN = 350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HOLD_LOCK_DEADBAND` | `const int HOLD_LOCK_DEADBAND = 10;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_LOCK_KP` | `const float HOLD_LOCK_KP = 1.8f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HOLD_LOCK_MIN_PWM` | `const int HOLD_LOCK_MIN_PWM = 60;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HOLD_LOCK_MAX_PWM` | `const int HOLD_LOCK_MAX_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `REAR_HOLD_KP` | `const float REAR_HOLD_KP = 3.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `REAR_HOLD_MIN_PWM` | `const int REAR_HOLD_MIN_PWM = 90;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `REAR_HOLD_MAX_PWM` | `const int REAR_HOLD_MAX_PWM = 210;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `REAR_HOLD_DEADBAND` | `const int REAR_HOLD_DEADBAND = 5;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `SOFT_ADC_MIN` | `const int SOFT_ADC_MIN = 60;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `SOFT_ADC_MAX` | `const int SOFT_ADC_MAX = 4035;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SYNC_PWM_GAP` | `const int SYNC_PWM_GAP = 60;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `PI_F` | `const float PI_F = 3.14159265f;` | 数学圆周率，弧度；固定常量，不用于调参。 |
| `gStage` | `GStage gStage = G_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stageMs` | `float stageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `sitDur` | `float sitDur = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `riseDur` | `float riseDur = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `waveDur` | `float waveDur = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `waveSpan` | `float waveSpan = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `sitStart` | `int sitStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `riseStart` | `int riseStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stallT0` | `uint32_t stallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stallAdc` | `int stallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stallFlag` | `bool stallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `pauseNext` | `GStage pauseNext = G_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `pauseDuration` | `uint32_t pauseDuration = 0;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `pauseHoldLB` | `float pauseHoldLB = 0.0f;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `pauseHoldRB` | `float pauseHoldRB = 0.0f;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `waveTransitionStart` | `float waveTransitionStart = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `sweepADC` | `long sweepADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `sweepPrevADC` | `int sweepPrevADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `sweepStart` | `long sweepStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `sweepGoal` | `long sweepGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `sweepTravel` | `long sweepTravel[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `sweepLocked` | `bool sweepLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `sweepUnwrapReady` | `bool sweepUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `riseStallWarned` | `bool riseStallWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `riseSettleActive` | `bool riseSettleActive[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rearHoldActive` | `bool rearHoldActive[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `RISE_SETTLE_MS` | `const uint32_t RISE_SETTLE_MS = 800;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `RISE_SETTLE_DB` | `const int RISE_SETTLE_DB = 3;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `RISE_SETTLE_DB_OFF` | `const int RISE_SETTLE_DB_OFF = 2;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `RISE_SETTLE_KP` | `const float RISE_SETTLE_KP = 2.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `RISE_SETTLE_MIN_PWM` | `const int RISE_SETTLE_MIN_PWM = 60;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `RISE_SETTLE_MAX_PWM` | `const int RISE_SETTLE_MAX_PWM = 180;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `riseTrim` | `int riseTrim[4] = {0, 0, 0, 0};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |

## HandstandAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `PI_F` | `const float PI_F = 3.14159265f;` | 数学圆周率，弧度；固定常量，不用于调参。 |
| `HS_TRACK_APPROACH_ZONE_ADC` | `const int HS_TRACK_APPROACH_ZONE_ADC = 180;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `HS_TRACK_NEAR_PWM` | `const int HS_TRACK_NEAR_PWM = 80;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ADC_PER_DEG` | `const float ADC_PER_DEG = 13.3f;` | ADC计数/角度的原日志估算系数；机械角度仍需标定，控制以ADC为准。 |
| `HS_S1_FRONT_SPAN_ADC` | `float HS_S1_FRONT_SPAN_ADC = 800.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HS_S1_SPEED` | `const float HS_S1_SPEED = 3000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `HS_S1_KP` | `const float HS_S1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S1_MIN_PWM` | `const int HS_S1_MIN_PWM = 230, HS_S1_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S1_DEADBAND` | `const int HS_S1_DEADBAND = 40;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S1_MAX_MS` | `const uint32_t HS_S1_MAX_MS = 1500;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `HS_S12_PAUSE_MS` | `uint32_t HS_S12_PAUSE_MS = 800;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `HS_S2_FRONT_SPAN_ADC` | `float HS_S2_FRONT_SPAN_ADC =888.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HS_S2_SPEED` | `const float HS_S2_SPEED = 720.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `HS_S2_KP` | `const float HS_S2_KP = 1.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S2_MIN_PWM` | `const int HS_S2_MIN_PWM = 150, HS_S2_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S2_TRACK_DEADBAND` | `const int HS_S2_TRACK_DEADBAND = 10;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S2_DEADBAND` | `const int HS_S2_DEADBAND = 40;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S2_RUN_MS` | `const uint32_t HS_S2_RUN_MS = 3000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `HS_S3A_REAR_SPAN_ADC` | `float HS_S3A_REAR_SPAN_ADC = 100.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HS_S3A_SPEED` | `const float HS_S3A_SPEED = 700.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `HS_S3A_KP` | `const float HS_S3A_KP = 1.2f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S3A_MIN_PWM` | `const int HS_S3A_MIN_PWM = 80, HS_S3A_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S3A_DEADBAND` | `const int HS_S3A_DEADBAND = 30;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S3A_MAX_MS` | `const uint32_t HS_S3A_MAX_MS = 1000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `HS_S3B_AMP_ADC` | `float HS_S3B_AMP_ADC = 500.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HS_S3B_AMP_MAX_ADC` | `const float HS_S3B_AMP_MAX_ADC = 900.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `HS_S3B_CYCLES` | `int HS_S3B_CYCLES = 5;` | 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。 |
| `HS_S3B_CYCLE_MS` | `uint32_t HS_S3B_CYCLE_MS = 900;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `HS_S3B_KP` | `const float HS_S3B_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S3B_MIN_PWM` | `const int HS_S3B_MIN_PWM = 80, HS_S3B_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S3B_DEADBAND` | `const int HS_S3B_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S4_FRONT_MS` | `uint32_t HS_S4_FRONT_MS = 800;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `HS_S4_FRONT_KP` | `const float HS_S4_FRONT_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S4_FRONT_MIN_PWM` | `const int HS_S4_FRONT_MIN_PWM = 180;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S4_FRONT_PWM` | `const int HS_S4_FRONT_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S4_FRONT_TRACK_DEADBAND` | `const int HS_S4_FRONT_TRACK_DEADBAND = 8;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S4_FRONT_SEAT_DEADBAND` | `const int HS_S4_FRONT_SEAT_DEADBAND = 25;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_S4_FRONT_WARN_MS` | `const uint32_t HS_S4_FRONT_WARN_MS = 5000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `HS_S3C_SPEED` | `float HS_S3C_SPEED = 300.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `HS_S3C_KP` | `const float HS_S3C_KP = 1.2f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `HS_S3C_MIN_PWM` | `const int HS_S3C_MIN_PWM = 80, HS_S3C_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `HS_S3C_DEADBAND` | `const int HS_S3C_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_SETTLE_MS` | `const uint32_t HS_SETTLE_MS = 300;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `HS_SETTLE_DEADBAND` | `const int HS_SETTLE_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HS_SETTLE_WARN_MS` | `const uint32_t HS_SETTLE_WARN_MS = 3000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `SOFT_ADC_MIN` | `const int SOFT_ADC_MIN = 0;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `SOFT_ADC_MAX` | `const int SOFT_ADC_MAX = 4095;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 2000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `MAX_SPEED_ADC_S` | `const float MAX_SPEED_ADC_S = 100000.0f;` | 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。 |
| `HS_TOTAL_MAX_MS` | `const uint32_t HS_TOTAL_MAX_MS = 15000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `STAGE1_ON` | `bool STAGE1_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_ON` | `bool STAGE2_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE3_ON` | `bool STAGE3_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE4_ON` | `bool STAGE4_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `gStage` | `HSStage gStage = HS_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `riseStartMs` | `uint32_t riseStartMs = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `riseFrontLocked` | `bool riseFrontLocked[2] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `waveCenterADC` | `float waveCenterADC[2] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `stageMs` | `float stageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `moveStartADC` | `float moveStartADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `moveGoal` | `float moveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `moveDurMs` | `float moveDurMs[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `holdGoal` | `float holdGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rearSeated` | `bool rearSeated[2] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `frontSeated` | `bool frontSeated[2] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `frontReturnStart` | `float frontReturnStart[2] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `frontReturnGoal` | `float frontReturnGoal[2] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `frontUnwrappedADC` | `float frontUnwrappedADC[2] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `frontPreviousADC` | `int frontPreviousADC[2] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `testHold` | `bool testHold = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `hsStart` | `uint32_t hsStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `settleStableStart` | `uint32_t settleStableStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stageTimeoutWarned` | `bool stageTimeoutWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `totalTimeoutWarned` | `bool totalTimeoutWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `actionRunLimitWarned` | `bool actionRunLimitWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stageLegCaptured` | `bool stageLegCaptured[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stallT0` | `uint32_t stallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `stallAdc` | `int stallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `stallFlag` | `bool stallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |

## PeeAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_DEADBAND` | `const int LOCK_DEADBAND = 6;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_KP` | `const float LOCK_KP = 2.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LOCK_MIN_PWM` | `const int LOCK_MIN_PWM = 80;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LOCK_MAX_PWM` | `const int LOCK_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SUPPORT_CAPTURE_DEADBAND` | `const int SUPPORT_CAPTURE_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `SUPPORT_CAPTURE_KP` | `const float SUPPORT_CAPTURE_KP = 1.5f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `SUPPORT_CAPTURE_MIN_PWM` | `const int SUPPORT_CAPTURE_MIN_PWM = 80;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SUPPORT_CAPTURE_MAX_PWM` | `const int SUPPORT_CAPTURE_MAX_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `SOFT_ADC_MIN` | `const int SOFT_ADC_MIN = 60;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `SOFT_ADC_MAX` | `const int SOFT_ADC_MAX = 4035;` | 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。 |
| `PEE_LUNGE_LF_AMP_ADC` | `const int PEE_LUNGE_LF_AMP_ADC = 200;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `PEE_LUNGE_RF_AMP_ADC` | `const int PEE_LUNGE_RF_AMP_ADC = 130;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `PEE_LUNGE_LB_AMP_ADC` | `const int PEE_LUNGE_LB_AMP_ADC = 5;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `PEE_LUNGE_RB_AMP_ADC` | `const int PEE_LUNGE_RB_AMP_ADC = 100;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `PEE_LUNGE_AMP_ADC` | `const int PEE_LUNGE_AMP_ADC[4] = {   PEE_LUNGE_LF_AMP_ADC,   PEE_LUNGE_RF_AMP_ADC,   PEE_LUNGE_LB_AMP_ADC,   PEE_LUNGE_RB_AMP_ADC };` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `LUNGE_KP` | `const float LUNGE_KP = 2.0f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LUNGE_MIN_PWM` | `const int LUNGE_MIN_PWM = 190, LUNGE_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LUNGE_DEADBAND` | `const int LUNGE_DEADBAND = 18;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LUNGE_MAX_MS` | `const uint32_t LUNGE_MAX_MS = 800;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `liftFront` | `int liftFront = 500;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `liftRear` | `int liftRear = 1160;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `LIFT_REAR_HARD_MAX` | `const int LIFT_REAR_HARD_MAX = 1500;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `LIFT_PREP_MS` | `const uint32_t LIFT_PREP_MS = 400;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `LIFT_PREP_MAX_MS` | `const uint32_t LIFT_PREP_MAX_MS = 1000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `LIFT_ENTRY_DEADBAND` | `const int LIFT_ENTRY_DEADBAND = 15;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `PEE_SWING_CYCLES` | `const int PEE_SWING_CYCLES = 3;` | 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。 |
| `swingCycleMs` | `uint32_t swingCycleMs = 700;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `SWING_HALF_TIMEOUT_MARGIN_MS` | `const uint32_t SWING_HALF_TIMEOUT_MARGIN_MS = 600;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `SWING_KP` | `const float SWING_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `SWING_MIN_PWM` | `const int SWING_MIN_PWM = 120, SWING_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `SWING_DEADBAND` | `const int SWING_DEADBAND = 5;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `RB_REAR_SEAT_DB` | `const int RB_REAR_SEAT_DB = 10;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `RB_REAR_MOVE_MS` | `const uint32_t RB_REAR_MOVE_MS = 400;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `RB_REAR_MAX_MS` | `const uint32_t RB_REAR_MAX_MS = 1200;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `LB_SHAKE_DURATION_MS` | `const uint32_t LB_SHAKE_DURATION_MS = 3000;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `LB_SHAKE_HALF_PERIOD_MS` | `const uint32_t LB_SHAKE_HALF_PERIOD_MS = 50;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `LB_SHAKE_BRAKE_MS` | `const uint32_t LB_SHAKE_BRAKE_MS = 10;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `LB_SHAKE_PWM` | `const int LB_SHAKE_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LB_SHAKE_HALF_AMPLITUDE_ADC` | `const int LB_SHAKE_HALF_AMPLITUDE_ADC = 25;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `LB_SHAKE_DEADBAND` | `const int LB_SHAKE_DEADBAND = 3;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `liftMid` | `float liftMid = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `liftHalfAmp` | `float liftHalfAmp = 0.0f;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `supportLocked` | `bool supportLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `lungeLocked` | `bool lungeLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `lungeApproachSign` | `int8_t lungeApproachSign[4] = {};` | 运行时冻结方向/响应符号；由当前动作入口确定，不修改板级接线映射。 |
| `swingToRear` | `bool swingToRear = true;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `swingCyclesDone` | `int swingCyclesDone = 0;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `swingSegmentStart` | `float swingSegmentStart = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `swingSegmentWallStart` | `uint32_t swingSegmentWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `lbShakeCenterADC` | `float lbShakeCenterADC = 0.0f;` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rbUnwrappedADC` | `long rbUnwrappedADC = 0;` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rbPreviousADC` | `int rbPreviousADC = 0;` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rbUnwrapReady` | `bool rbUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `rbTransitionStart` | `float rbTransitionStart = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `peeStage` | `PeeStage peeStage = PEE_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `peeStageWallStart` | `uint32_t peeStageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `peeStageMs` | `float peeStageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |

## RollLeftAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_DEADBAND` | `const int LOCK_DEADBAND = 6;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_KP` | `const float LOCK_KP = 2.5f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LOCK_MIN_PWM` | `const int LOCK_MIN_PWM = 100;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LOCK_MAX_PWM` | `const int LOCK_MAX_PWM = 210;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `LEG_LF` | `const int LEG_LF = 0;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RF` | `const int LEG_RF = 1;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_LB` | `const int LEG_LB = 2;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RB` | `const int LEG_RB = 3;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `BODY_HEAD` | `const int BODY_HEAD = +1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `BODY_TAIL` | `const int BODY_TAIL = -1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `ROLL1_SPAN_LF` | `float ROLL1_SPAN_LF = 75.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_RF` | `float ROLL1_SPAN_RF = 1080.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_LB` | `float ROLL1_SPAN_LB = 1080.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_RB` | `float ROLL1_SPAN_RB = 10.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_DIR` | `const int ROLL1_DIR[4] = {BODY_HEAD, BODY_HEAD, BODY_TAIL, BODY_TAIL};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL1_KP` | `const float ROLL1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL1_MIN_PWM` | `const int ROLL1_MIN_PWM = 200, ROLL1_MAX_PWM = 230;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL1_DEADBAND` | `const int ROLL1_DEADBAND = 25;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL1_DONE_DEADBAND` | `const int ROLL1_DONE_DEADBAND = 80;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL1_RF_DELAY_MS` | `const uint32_t ROLL1_RF_DELAY_MS = 100;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL1_STABLE_MS` | `const uint32_t ROLL1_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL1_MAX_MS` | `const uint32_t ROLL1_MAX_MS = 1000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL2_REAR_SPAN_LF` | `float ROLL2_REAR_SPAN_LF = 1000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL2_REAR_SPAN_RB` | `float ROLL2_REAR_SPAN_RB = 800.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL2_KP` | `const float ROLL2_KP = 1.2f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL2_MIN_PWM` | `const int ROLL2_MIN_PWM = 200, ROLL2_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL2_DEADBAND` | `const int ROLL2_DEADBAND = 35;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL2_DONE_DEADBAND` | `const int ROLL2_DONE_DEADBAND = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL2_STABLE_MS` | `const uint32_t ROLL2_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL2_HOLD_MS` | `uint32_t ROLL2_HOLD_MS = 400;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL2_MAX_MS` | `const uint32_t ROLL2_MAX_MS = 600;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL3_PUSH_DELTA_RF` | `long ROLL3_PUSH_DELTA_RF = +1105;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_PUSH_DELTA_LB` | `long ROLL3_PUSH_DELTA_LB = +520;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_RETURN_DELTA_RF` | `long ROLL3_RETURN_DELTA_RF = -1350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_RETURN_DELTA_LB` | `long ROLL3_RETURN_DELTA_LB = -1350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_PUSH_DIR_RF` | `const int ROLL3_PUSH_DIR_RF = BODY_HEAD;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_PUSH_DIR_LB` | `const int ROLL3_PUSH_DIR_LB = BODY_TAIL;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_RETURN_DIR_RF` | `const int ROLL3_RETURN_DIR_RF = BODY_TAIL;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_RETURN_DIR_LB` | `const int ROLL3_RETURN_DIR_LB = BODY_HEAD;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_KP` | `const float ROLL3_KP = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL3_MIN_PWM` | `const int ROLL3_MIN_PWM = 255, ROLL3_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL3_DEADBAND` | `const int ROLL3_DEADBAND = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL3_DONE_DEADBAND` | `const int ROLL3_DONE_DEADBAND =120;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL3_STABLE_MS` | `const uint32_t ROLL3_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL3_LB_DELAY_MS` | `const uint32_t ROLL3_LB_DELAY_MS = 80;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_LF_DELAY_MS` | `const uint32_t ROLL3_LF_DELAY_MS = 70;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_RB_DELAY_MS` | `const uint32_t ROLL3_RB_DELAY_MS = 70;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_HOLD_MS` | `uint32_t ROLL3_HOLD_MS = 300;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `ROLL3_PUSH_MAX_MS` | `const uint32_t ROLL3_PUSH_MAX_MS = 2000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `ROLL3_HOLD_MAX_MS` | `const uint32_t ROLL3_HOLD_MAX_MS = 1500;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `ROLL3_RETURN_MAX_MS` | `const uint32_t ROLL3_RETURN_MAX_MS = 1000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 4000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL_TOTAL_MAX_MS` | `const uint32_t ROLL_TOTAL_MAX_MS = 10000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `CONTINUE_ON_STAGE_TIMEOUT` | `const bool CONTINUE_ON_STAGE_TIMEOUT = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `ROLL_STALL_ABORT` | `const bool ROLL_STALL_ABORT = false;` | 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `STAGE1_ON` | `bool STAGE1_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_ON` | `bool STAGE2_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE3_ON` | `bool STAGE3_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `rStage` | `RollStage rStage = R_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `pushState` | `RollPushState pushState = P3_FINISHED;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `testHold` | `bool testHold = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStageMs` | `float rollStageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStableTiming` | `bool rollStableTiming = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollStableStartMs` | `float rollStableStartMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `roll2HoldStart` | `uint32_t roll2HoldStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `roll2HoldStarted` | `bool roll2HoldStarted = false;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pushStateStart` | `uint32_t pushStateStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollTotalWarned` | `bool rollTotalWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollADC` | `long rollADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollPrevAdc` | `int rollPrevAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollUnwrapReady` | `bool rollUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `moveGoal` | `long moveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `holdGoal` | `long holdGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `legArrived` | `bool legArrived[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `rollMoveLocked` | `bool rollMoveLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `pushStart` | `long pushStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pushGoal` | `long pushGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `returnGoal` | `long returnGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollStallT0` | `uint32_t rollStallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStallAdc` | `long rollStallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollStallFlag` | `bool rollStallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |

## RollRightAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `actionStartWall` | `uint32_t actionStartWall = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 4;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_DEADBAND` | `const int LOCK_DEADBAND = 6;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LOCK_KP` | `const float LOCK_KP = 2.5f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LOCK_MIN_PWM` | `const int LOCK_MIN_PWM = 100;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LOCK_MAX_PWM` | `const int LOCK_MAX_PWM = 210;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ACTION_RUN_MS` | `const uint32_t ACTION_RUN_MS = 0;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `speedScale` | `float speedScale = 1.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `LEG_LF` | `const int LEG_LF = 0;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RF` | `const int LEG_RF = 1;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_LB` | `const int LEG_LB = 2;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `LEG_RB` | `const int LEG_RB = 3;` | 固定腿号/分组边界，LF=0 RF=1 LB=2 RB=3；不调参。 |
| `BODY_HEAD` | `const int BODY_HEAD = +1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `BODY_TAIL` | `const int BODY_TAIL = -1;` | 身体朝向符号±1，用HEAD_SIGN换算到ADC方向；不可当成电气极性。 |
| `ROLL1_SPAN_LF` | `float ROLL1_SPAN_LF = 1080.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_RF` | `float ROLL1_SPAN_RF = 75.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_LB` | `float ROLL1_SPAN_LB = 10.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_SPAN_RB` | `float ROLL1_SPAN_RB = 1080.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL1_DIR` | `const int ROLL1_DIR[4] = {BODY_HEAD, BODY_HEAD, BODY_TAIL, BODY_TAIL};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL1_KP` | `const float ROLL1_KP = 1.4f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL1_MIN_PWM` | `const int ROLL1_MIN_PWM = 200, ROLL1_MAX_PWM = 230;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL1_DEADBAND` | `const int ROLL1_DEADBAND = 25;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL1_DONE_DEADBAND` | `const int ROLL1_DONE_DEADBAND = 80;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL1_LF_DELAY_MS` | `const uint32_t ROLL1_LF_DELAY_MS = 100;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL1_STABLE_MS` | `const uint32_t ROLL1_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL1_MAX_MS` | `const uint32_t ROLL1_MAX_MS = 1000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL2_REAR_SPAN_RF` | `float ROLL2_REAR_SPAN_RF = 1000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL2_REAR_SPAN_LB` | `float ROLL2_REAR_SPAN_LB = 800.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL2_KP` | `const float ROLL2_KP = 1.2f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL2_MIN_PWM` | `const int ROLL2_MIN_PWM = 200, ROLL2_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL2_DEADBAND` | `const int ROLL2_DEADBAND = 35;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL2_DONE_DEADBAND` | `const int ROLL2_DONE_DEADBAND = 45;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL2_STABLE_MS` | `const uint32_t ROLL2_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL2_HOLD_MS` | `uint32_t ROLL2_HOLD_MS = 400;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL2_MAX_MS` | `const uint32_t ROLL2_MAX_MS = 600;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `ROLL3_PUSH_DELTA_LF` | `long ROLL3_PUSH_DELTA_LF = +1105;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_PUSH_DELTA_RB` | `long ROLL3_PUSH_DELTA_RB = +520;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_RETURN_DELTA_LF` | `long ROLL3_RETURN_DELTA_LF = -1350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_RETURN_DELTA_RB` | `long ROLL3_RETURN_DELTA_RB = -1350;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL3_PUSH_DIR_LF` | `const int ROLL3_PUSH_DIR_LF = BODY_HEAD;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_PUSH_DIR_RB` | `const int ROLL3_PUSH_DIR_RB = BODY_TAIL;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_RETURN_DIR_LF` | `const int ROLL3_RETURN_DIR_LF = BODY_TAIL;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_RETURN_DIR_RB` | `const int ROLL3_RETURN_DIR_RB = BODY_HEAD;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `ROLL3_KP` | `const float ROLL3_KP = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `ROLL3_MIN_PWM` | `const int ROLL3_MIN_PWM = 255, ROLL3_MAX_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `ROLL3_DEADBAND` | `const int ROLL3_DEADBAND = 60;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL3_DONE_DEADBAND` | `const int ROLL3_DONE_DEADBAND =120;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `ROLL3_STABLE_MS` | `const uint32_t ROLL3_STABLE_MS = 100;` | 阶段时间轴毫秒；按dt×speedScale推进，倍率大实际时间短；调大延长本段，范围见validate。 |
| `ROLL3_RB_DELAY_MS` | `const uint32_t ROLL3_RB_DELAY_MS = 80;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_RF_DELAY_MS` | `const uint32_t ROLL3_RF_DELAY_MS = 70;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_LB_DELAY_MS` | `const uint32_t ROLL3_LB_DELAY_MS = 70;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `ROLL3_HOLD_MS` | `uint32_t ROLL3_HOLD_MS = 300;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `ROLL3_PUSH_MAX_MS` | `const uint32_t ROLL3_PUSH_MAX_MS = 2000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `ROLL3_HOLD_MAX_MS` | `const uint32_t ROLL3_HOLD_MAX_MS = 1500;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `ROLL3_RETURN_MAX_MS` | `const uint32_t ROLL3_RETURN_MAX_MS = 1000;` | 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。 |
| `MAX_SPAN_ADC` | `const float MAX_SPAN_ADC = 4000.0f;` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `ROLL_TOTAL_MAX_MS` | `const uint32_t ROLL_TOTAL_MAX_MS = 10000;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `CONTINUE_ON_STAGE_TIMEOUT` | `const bool CONTINUE_ON_STAGE_TIMEOUT = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `ROLL_STALL_ABORT` | `const bool ROLL_STALL_ABORT = false;` | 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。 |
| `STALL_WINDOW_MS` | `const uint32_t STALL_WINDOW_MS = 220;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `STALL_MOVE_MIN` | `const int STALL_MOVE_MIN = 12;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `STALL_CHECK_PWM` | `const int STALL_CHECK_PWM = 200;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `STAGE1_ON` | `bool STAGE1_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE2_ON` | `bool STAGE2_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `STAGE3_ON` | `bool STAGE3_ON = true;` | 分阶段实验开关；false会停在测试保持，必须取消后重启，默认true；不受speedScale影响。 |
| `rStage` | `RollStage rStage = R_DONE;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `pushState` | `RollPushState pushState = P3_FINISHED;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `testHold` | `bool testHold = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `stageWallStart` | `uint32_t stageWallStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStageMs` | `float rollStageMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStableTiming` | `bool rollStableTiming = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollStableStartMs` | `float rollStableStartMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `roll2HoldStart` | `uint32_t roll2HoldStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `roll2HoldStarted` | `bool roll2HoldStarted = false;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pushStateStart` | `uint32_t pushStateStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollTotalWarned` | `bool rollTotalWarned = false;` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollADC` | `long rollADC[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollPrevAdc` | `int rollPrevAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollUnwrapReady` | `bool rollUnwrapReady = false;` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `moveGoal` | `long moveGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `holdGoal` | `long holdGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `legArrived` | `bool legArrived[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `rollMoveLocked` | `bool rollMoveLocked[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |
| `pushStart` | `long pushStart[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `pushGoal` | `long pushGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `returnGoal` | `long returnGoal[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `rollStallT0` | `uint32_t rollStallT0[4] = {};` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `rollStallAdc` | `long rollStallAdc[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `rollStallFlag` | `bool rollStallFlag[4] = {};` | 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。 |

## TurnLeftAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `PHASE_OFF` | `const float PHASE_OFF[4] = {0.0f, 0.0f, 0.5f, 0.5f};` | 四腿相位偏移，单位为一个步态周期的比例；保持原对角/同侧配合，不受幅度调参影响。 |
| `LEFT_SIDE` | `const bool LEFT_SIDE[4] = {true, false, true, false};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `LEFT_REAR_OFFSET_ADC` | `const int LEFT_REAR_OFFSET_ADC[4] = {150, 0, 150, 0};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `LEFT_SWAY_AMPLITUDE_ADC` | `const float LEFT_SWAY_AMPLITUDE_ADC[4] = {150.0f, 0.0f, 100.0f, 0.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TURN_FRONT_SPAN` | `const float TURN_FRONT_SPAN[4] = {0.0f, 300.0f, 0.0f, 300.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TURN_REAR_SPAN` | `const float TURN_REAR_SPAN[4] = {0.0f, 100.0f, 0.0f, 100.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TO_CENTER_MS` | `const float TO_CENTER_MS = 200.0f;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `PAUSE_MS` | `uint32_t PAUSE_MS = 100;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `PUSH_MS` | `const float PUSH_MS = 150.0f;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `speedScale` | `float speedScale = 2.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `GAIT_START_BLEND_MS` | `const uint32_t GAIT_START_BLEND_MS = 0;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 160;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 8;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `MOVE_RESTART_DEADBAND` | `const int MOVE_RESTART_DEADBAND = 16;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_RESTART_DEADBAND` | `const int HOLD_RESTART_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `LEFT_MOVE_KP` | `const float LEFT_MOVE_KP = 2.3f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `LEFT_MOVE_MIN_PWM` | `const int LEFT_MOVE_MIN_PWM = 180;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `LEFT_MOVE_MAX_PWM` | `const int LEFT_MOVE_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_PWM_SLEW_STEP` | `const int GAIT_PWM_SLEW_STEP = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_REVERSE_BRAKE_TICKS` | `const uint8_t GAIT_REVERSE_BRAKE_TICKS = 2;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `stage` | `Stage stage[4] = {RIGHT_RETURN, RIGHT_RETURN, LEFT_HOLD, RIGHT_RETURN};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitClockMs` | `float gaitClockMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `halfCycleMs` | `float halfCycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `cycleMs` | `float cycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `turnStart` | `uint32_t turnStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `gaitAppliedCommand` | `int gaitAppliedCommand[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitTracking` | `bool gaitTracking[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitReverseBrakeTicks` | `uint8_t gaitReverseBrakeTicks[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |

## TurnRightAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `PHASE_OFF` | `const float PHASE_OFF[4] = {0.0f, 0.0f, 0.5f, 0.5f};` | 四腿相位偏移，单位为一个步态周期的比例；保持原对角/同侧配合，不受幅度调参影响。 |
| `RIGHT_SIDE` | `const bool RIGHT_SIDE[4] = {false, true, false, true};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `RIGHT_REAR_OFFSET_ADC` | `const int RIGHT_REAR_OFFSET_ADC[4] = {0, 150, 0, 150};` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `RIGHT_SWAY_AMPLITUDE_ADC` | `const float RIGHT_SWAY_AMPLITUDE_ADC[4] = {0.0f, 150.0f, 0.0f, 100.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TURN_FRONT_SPAN` | `const float TURN_FRONT_SPAN[4] = {300.0f, 0.0f, 300.0f, 0.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TURN_REAR_SPAN` | `const float TURN_REAR_SPAN[4] = {100.0f, 0.0f, 100.0f, 0.0f};` | ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。 |
| `TO_CENTER_MS` | `const float TO_CENTER_MS = 200.0f;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `PAUSE_MS` | `uint32_t PAUSE_MS = 100;` | 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。 |
| `PUSH_MS` | `const float PUSH_MS = 150.0f;` | 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。 |
| `speedScale` | `float speedScale = 2.0f;` | 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。 |
| `GAIT_START_BLEND_MS` | `const uint32_t GAIT_START_BLEND_MS = 0;` | 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。 |
| `GAIT_HOLD_FAST_PWM` | `const int GAIT_HOLD_FAST_PWM = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_SLOW_PWM` | `const int GAIT_HOLD_SLOW_PWM = 250;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_HOLD_ZONE_FAST` | `const int GAIT_HOLD_ZONE_FAST = 800;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_MID` | `const int GAIT_HOLD_ZONE_MID = 300;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `GAIT_HOLD_ZONE_SLOW` | `const int GAIT_HOLD_ZONE_SLOW = 100;` | ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。 |
| `KP_TRACK` | `const float KP_TRACK = 1.35f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `MIN_PWM` | `const int MIN_PWM = 160;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `MOVE_DEADBAND` | `const int MOVE_DEADBAND = 8;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `MOVE_RESTART_DEADBAND` | `const int MOVE_RESTART_DEADBAND = 16;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_DEADBAND` | `const int HOLD_DEADBAND = 12;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `HOLD_RESTART_DEADBAND` | `const int HOLD_RESTART_DEADBAND = 20;` | ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。 |
| `RIGHT_MOVE_KP` | `const float RIGHT_MOVE_KP = 2.3f;` | 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。 |
| `RIGHT_MOVE_MIN_PWM` | `const int RIGHT_MOVE_MIN_PWM = 180;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `RIGHT_MOVE_MAX_PWM` | `const int RIGHT_MOVE_MAX_PWM = 220;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_PWM_SLEW_STEP` | `const int GAIT_PWM_SLEW_STEP = 255;` | 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。 |
| `GAIT_REVERSE_BRAKE_TICKS` | `const uint8_t GAIT_REVERSE_BRAKE_TICKS = 2;` | 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `stage` | `Stage stage[4] = {LEFT_RETURN, RIGHT_HOLD, LEFT_RETURN, RIGHT_HOLD};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitClockMs` | `float gaitClockMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `halfCycleMs` | `float halfCycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `cycleMs` | `float cycleMs = 0.0f;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `turnStart` | `uint32_t turnStart = 0;` | 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。 |
| `gaitAppliedCommand` | `int gaitAppliedCommand[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitTracking` | `bool gaitTracking[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
| `gaitReverseBrakeTicks` | `uint8_t gaitReverseBrakeTicks[4] = {};` | 本动作运行缓存；不与其他动作共享，不作为全局调参值。 |
