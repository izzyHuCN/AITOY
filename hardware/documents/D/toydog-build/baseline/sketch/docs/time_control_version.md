#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\time_control_version.md"
# 时间协调版：原工程上的完整修改

本次先将实际工程ToyDogUnified_ESP32S3/ToyDogUnified恢复到统一关节控制升级前20261010_175453的完整备份，121个文件逐一SHA256一致，再修改动作时间调度。原电机驱动、ADC滤波、开机/动作前后复位、中心值、电气方向、网络和网页实现保留。没有使用之前被否定的JointController，也没有160的统一归中限幅或10秒归中改动。

## 执行方式

每条腿分别计算自己的目标、运动延迟、时长及保持，四条腿由同一动作时间轴推进。LegTimePlan只是轨迹规划，不接管电机PWM。保留各动作原来的力度/死区/刹车算法；到位的腿可自行停下，没到位的腿在自己的窗口内继续跟踪，到时间全局进入下一阶段。反馈不会延长其他腿或整个动作的时间。所有实际dt参与推进，原先40ms截断导致落后的时间不再丢弃。没有delay或等待到位的while。

左右翻同一时间表，右翻仍完整镜像左翻。阶段内按计划方向推进，目标越过后仅刹车，不反向追赶；下一段的计划换向保留。前/后翻A、B组分别按各自速度生成单腿轨迹；后翻的额外蹬腿按计划时长结束。打招呼的坐、起、前腿过渡及整圈扫腿按时间推进，前腿收尾不再取最慢后腿的实测进度。撒尿的六个半摆动不再等RB到位才换向。倒立的扑地、后腿返回和前腿整圈返回按计划窗口结束，不再无限等待配对腿。蛙跳坐段按原行程/速度，蹬腿保留各腿自己的运动限时和固定480ms保持；原始未接受ADC不用于蹬腿行程累计。前后走和转向原有四腿相位关系、幅度保持，前后走改用实际dt。

实际归中仍由原ResetService负责，归中完成后才允许开始动作。动作阶段执行结束不等于机械上每条腿一定完成了角度；本版按时推进并调用原实际位置复位。若负载大导致赶不上，要调那条腿的时间/速度/力度，而不是让其他腿一起停下来等。

## 时间表

以下为默认参数、10ms循环间隔下的阶段起始时间，单位毫秒；不包含动作前后的公共归中。循环间隔较长时，阶段在下一次tick切换。带speedScale的轨迹随倍率调整，原墙钟停顿/动作窗口保留。

```text
前进: GAIT=0 FINISHED=430
后退: GAIT=0 FINISHED=430
左转: GAIT=0 FINISHED=450
右转: GAIT=0 FINISHED=450
左翻滚: TIP=0 INERTIA=1000 PUSH-A=1600 PUSH-B=3600 PUSH-C=5100 DONE=6100 FINISHED=6100
右翻滚: TIP=0 INERTIA=1000 PUSH-A=1600 PUSH-B=3600 PUSH-C=5100 DONE=6100 FINISHED=6100
前翻滚: WINDUP=0 WINDUP_PAUSE=250 ROLL1=750 PAUSE34=1260 ROLL2_READY=1390 ROLL2=1570 ROLL2_REAR_WAIT=2130 REAR_HEAD_PREHOME=2330 DONE=3330 FINISHED=3330
后翻滚: WINDUP=0 FLIP=140 FLIP_ADC_PUSH=940 PIVOT=1040 DONE=1710 FINISHED=1710
打招呼: SIT=0 PAUSE1=160 RISE=660 RISE-SETTLE=1220 WAVE-PREP=2020 WAVE=2270 WAVE-RETURN=6270 PAUSE2=6520 SWEEP=7020 DONE=9020 FINISHED=9020
撒尿: STAGE1-LUNGE=0 STAGE2-PREP=800 STAGE2-LIFT=1200 STAGE3-RB-REAR=3300 STAGE3-LB-SHAKE=3700 DONE=6700 FINISHED=6700
倒立: POUNCE=0 PAUSE=270 RISE=1070 WAVE=4070 RETURN=8570 DONE=10240 FINISHED=10240
蛙跳: SIT=0 PAUSE=130 KICK=210 DONE=1690 FINISHED=1690

```

左右翻细分：TIP 1000ms（RF延迟100ms）；INERTIA 600ms（运动200ms，保留400ms保持）；PUSH-A 2000ms（LB延迟80ms）；PUSH-B 1500ms（LF延迟70ms，保留300ms保持）；PUSH-C 1000ms（RB延迟70ms）。右翻按镜像腿对应。原ROLL*_MAX_MS现在用作固定阶段窗口，ROLL*_STABLE_MS在移动窗口末尾保留刹车余量，不再用于四腿一起等待稳定。

## 单独调整一条腿

动作中的legTime[腿号].set(起点,终点,运动时长,启动延迟,平滑插值,固定方向)定义一条腿的时间轨迹。腿号LF=0、RF=1、LB=2、RB=3。角度仍取原动作参数和目标函数；方向±1是ADC方向，不是电气极性。各动作原KP、MIN/MAX_PWM、DEADBAND继续负责本腿跟踪，原驱动负责电气输出。转向/前后步态仍通过原四腿相位和幅度数组分别调参。

变更某腿时间时，应保证运动时长+启动延迟在对应动作阶段窗口内；延长阶段窗口会改变整体节奏。先观察哪个腿、哪个阶段跟不上，然后仅调整该腿。现场时长和原力度仍需实机验证，本版没有自动学习或改写校准。

## 使用

实际编译源：ToyDogUnified_ESP32S3/ToyDogUnified/ToyDogUnified.ino。完整工程包为时间协调版_完整工程.zip，当前固件在时间协调版固件/。

OTA上传ToyDogUnified.ino.bin，沿用原密码；当前故障状态也可通过蓝牙/串口o开启/续期OTA窗口。电脑和狗在同一局域网；无法联网时用Arduino IDE串口上传。merged.bin只用于UART完整镜像，不能用作OTA。Arduino-ESP323.3.11，ESP32S3 Dev Module，Flash4MB，no_fs双OTA，USB CDC On Boot Disabled，PSRAM Disabled。没有自动烧录。

重启后先确认原版归中能完成，再用原网页控制台逐个测试动作。网页入口与原按键不变。优先默认倍率，观察左右翻第三阶段、撒尿摆动衔接及倒立整圈返回。

## 验证与回退

859项当前原动作默认值、439个原规划/辅助函数、35个原硬件/复位/网络/调度等源文件审计保持；右翻严格镜像左翻。2304组、457944个控制时刻确认12动作在受阻/运动/负载不均/单腿卡住/噪声/提前到位六种反馈下，阶段与结束时间完全一致，覆盖四速度、10/17/45/80ms步长、计时溢出、取消/重启和500ms迟到tick。96组镜像、72组左右时间线，以及原复位、滤波、输入、网络和HTTP回归通过。测试参考中位改为引用当前BoardConfig，修复旧测试把右腿中位写死的差异；生产校准没有改动。未实机验证。

PowerShell运行工程tests/run_native.ps1。旧迁移函数指纹和reference_kernel仅供历史参考，当前检查以tests/time_control_audit.py和time_control_tests.cpp为准。

如需再次回到完全原版：原版固件在回退原版固件/；恢复原工程_完整备份.zip是121文件的完整原工程，也可使用统一关节控制升级备份/20261010_175453/ToyDogUnified/。回退前故障版完整保留在回退前完整备份/20261010_204030/；先前被否定的升级工程与固件另归档在已停用_统一控制试验版本/，避免混用。

编译完成：程序1474204字节（72%），RAM98364字节（30%），OTA应用1474352字节；Arduino本次编译的全部生产头文件剔除自动生成的#line路径映射后，与当前src文本逐文件核对一致。
