#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\migration.md"
# 6. 迁移说明及行为差异
以migration_manifest.json原始字节SHA256核对输入版本。动作函数仍各归各类，BoardConfig/AdcRingFilter/ResetService只保留最终复位基准的一份。原setup/loop/WiFi/Telnet/handleCommand统一迁移到RobotDog/InputManager/OtaService，原文件不作为Arduino编译单元。

| 原文件 | 新入口 |
|---|---|
| 复位最终over(2).txt | BoardConfig、MotorDriver、AdcRingFilter、ResetService |
| 复位最终+前进最终(2).txt | ForwardAction::beginWalk/runWalk |
| 复位最终+后退最终(2).txt | BackwardAction::beginBackward/runBackward |
| 复位最终+左转最终(2).txt | TurnLeftAction::beginTurn/runTurn |
| 复位最终+右转最终(2).txt | TurnRightAction::beginTurn/runTurn |
| 复位最终+左翻滚最终(2).txt | RollLeftAction::beginAction/runAction |
| 复位最终+右翻滚最终(2).txt | RollRightAction::beginAction/runAction |
| 复位over+前翻滚over(2).txt | FrontRollAction，保留后腿预摆；最终归中改为ResetService |
| 复位over+后翻滚over(2).txt | BackRollAction |
| 复位最终+打招呼1最终(2).txt | GreetAction，保留SWEEP_OUT |
| 复位最终+撒尿1最终.txt | PeeAction |
| 复位最终+倒立1最终(2).txt | HandstandAction，保留反向整圈RETURN |
| 复位最终+蛙跳1最终(2).txt | FrogJumpAction，移除旧错峰/强制方向复位扩展 |
| 跳舞文件缺失 | DanceActionV1 TODO，不注册执行 |

## 必要改变：原因、前后行为、风险与回退

| 项目/原因 | 原行为 → 本工程行为 | 风险及回退方法 |
|---|---|---|
| 用户要求统一复位 | 各动作有不同中位、尾部方向或蛙跳错峰复位 → 全部归中以over基准四腿就近捕获 | 尾部站立路径变化需下地验证。单动作RETURN/SWEEP/预摆仍保留；若要恢复专用复位须另行批准，不能悄悄恢复重复内核 |
| 旧电气方向差异 | 10份动作motorDir全-1，基准/前后翻滚为{+1,-1,+1,-1} → Board统一，旧动作u入口换算 | 电气PWM代数和主机测试一致；实物接线必须复核。错误处理不能通过随便翻HEAD_SIGN掩盖 |
| 原阻塞唤醒 | delay(2) → ResetService唤醒截止时间；动作开始已在归中保持唤醒，无需再等待 | tick量化至约10ms，不是新轨迹速度参数；回退阻塞delay会影响响应，不推荐 |
| 可完成的步态段 | 前进/后退/左右转连续循环 → 默认每指令一完整周期、后复位 | 不是宣称连续动作效果完全不变，步态生命周期变短。TOYDOG_GAIT_CYCLES=0恢复无限；同键版本无法在无限动作自然结束前执行 |
| 相邻动作边界 | 每文件独立1秒释放 → 跳过动作前后1秒；后复位也满足下一动作前条件 | 机械惯性刹车150ms仍保留，减少重复等待；需等待新动作安全姿态实测 |
| 原字符冲突 | 各文件w/g等启动本文件、幅值键含t/d等 → 一张统一按钮表，幅值编译期改，±/123仅当前倍率 | 操作员必须使用新表，不沿用独立测试文件按键。回退独立文件意味着失去统一调度，不建议 |
| 规范窗口 | 部分旧文件窗结束自动恢复/跑动作、不同等待时长 → 默认站立复位一次+重开，自动动作0 | 空闲行为更可预测；TOYDOG_AUTO_ACTION_AFTER_WINDOW=1明示启用前进；不改变5分钟connected-time原则 |
| 规范密码 | 原明文场地凭据/简单密码 → 场地密码占位、非空OTA/Telnet示例、LocalSecrets覆盖 | 必须配置才能连接；旧密码可以在本地覆盖，但不在公共代码分散保存 |
| 认证和非阻塞日志 | 混合串口/网络打印 → Logger固定缓存+认证Telnet，慢终端丢日志 | 时间更稳定但日志可能丢；v降日志、查droppedCount，不能靠日志保证硬实时 |
| 手机BLE/HTTP | 单文件串口/Telnet → BLE动作中可打断，HTTP窗口发一次命令 | BLE噪声/吞吐需实机；BLE_ENABLED=0可做对照回退。HTTP不能实时打断 |
| 上传优先 | 收到动作需关窗 → 上传未开始可关窗；已上传则拒绝运动命令 | 防止中途断开导致更新损坏，不承诺上传时处理运动输入；失败窗口仍可恢复 |

## 审核证据
static_audit.py对373个未改变的原动作函数做token指纹比对，对845项保留字段默认声明核对；只规范Serial→Console、GPIO唤醒门面和已删除会话字段赋值。16个已审查差异函数主要是finishAction完成标记、旧复位配置删除和日志文案更新；测试清单保留逐函数标记。8个旧structureParamsLocked/Adjustable辅助只服务原串口幅值调参锁，已删除，统一由validate和按钮协议取代。

复位和滤波控制公式另用原源码独立参考内核做60,000个输入差分测试；这说明测试输入上的软件公式一致，不能代替机械运动验证。Board所有常量以最终over为准；动作原幅值、速度、KP、保护策略未随封装重新优化。

近区保持PWM的120/60和统一调速命令倍率另命名于ActionPolicy，数值不变；数学0/1、四腿索引、毫秒换算及原validate边界维持原表达式，参数范围在词典说明。

所有原注释剥离后重新写模块职责、时间、参数单位/调参影响和生命周期说明。日志中旧w重试、幅值键提示、专用尾部方向描述已修正。声明右侧是原默认值，parameters.md解释每项参数和运行缓存；保留的不默认进入的辅助路径明确标注，不把它们写成默认阶段。
