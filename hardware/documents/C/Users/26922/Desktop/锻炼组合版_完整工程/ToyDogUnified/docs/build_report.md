> 已直接合并到本工程目录：左右翻滚后支撑腿600 ADC、动作内全部超时告警取消，保持完整镜像。该目录本地蛙跳前腿抬幅600 ADC原样保留。本次仅合并源码，未重新编译固件；旧编译与全量测试记录对应此前蛙跳300 ADC版本。

> 当前版本：左右翻滚完全镜像；右翻滚RB/左翻滚LB第三阶段蹬伸600 ADC；动作内全部超时告警取消，超时静默刹车并正常归中；4秒蹬伸/600毫秒锁存/2秒回拉保留。最新蛙跳、倒立及其他动作源码原样保留。详见[当前说明](roll_rear_extended_silent.md)。以下旧版记录仅供历史查阅。

> 当前版本：左右翻滚第三阶段普通到位超时刹车结束并正常归中；PUSH-A支撑腿回拉上限独立2秒；全力蹬伸4秒/到顶刹车锁存600毫秒保留。最新蛙跳、倒立及其他动作源码原样保留。详见[当前说明](roll_timeout_recovery.md)。以下旧版记录仅供历史查阅。

> 当前版本：蛙跳前腿300 ADC小抬并原路回落；倒立前腿固定800/720目标、左右进度同步。详见[当前说明](frog_lift_handstand_sync.md)。以下旧版记录仅供历史查阅。

> 当前新工程：左右翻滚第三阶段255蹬伸，到顶锁存刹车600ms，不输出位置保持PWM；4秒冲刺上限与原回拉保留。蛙跳和其他已确认源码及最新本地调参保持。详见[当前说明](frog_reference_roll_peak_hold.md)，以下旧版记录仅供历史查阅。

> 当前新工程：蛙跳严格采用使用成蛙跳.h前两阶段；左右翻滚第三阶段255到点、4秒冲刺上限、双腿600ms稳定保持后回拉，未完成不跳段。已确认的其他源码保留。详见[当前说明](frog_reference_roll_peak_hold.md)，以下旧版记录仅供历史查阅。

> 当前版本：左右翻滚第三阶段255全力蹬伸，到ADC顶点立即独立255回拉，双腿结束/超时进入定时收尾。详见[当前说明](roll_full_power.md)。以下为历史记录。

> 当前版本：倒立四腿全阶段ADC控制，前腿顶起后主动拉回保持，后腿固定ADC中心周期摆动。阶段仍只按时间切换，打招呼与撒尿已确认代码保持。使用与调参见[当前说明](handstand_full_adc.md)。以下旧版本说明保留供查阅。

> 当前版本：倒立前腿跪下800／顶起888按各阶段实际ADC计行程，近终点减速、到位独立刹车；打招呼和撒尿已确认代码保持。标定与使用见[当前说明](handstand_front_adc.md)。以下旧版本说明保留供查阅。

> 当前版本：撒尿三条支撑腿ADC/PWM拉回保持，左后在固定初始ADC中心两侧抖动。已确认的打招呼原样保留，当前抬升200～220、保持160～210。使用见[当前说明](pee_support_hold.md)。以下旧版本说明保留供查阅。

> 当前版本：后腿抬升LIFT与保持HOLD分别有左右腿的MIN/MAX PWM数组，到位单腿切换，默认均160～210；行程600和5.5周期招手保留。见[当前调参说明](greet_rear_power_split.md)。以下旧版本记录保留供查阅。

> 当前版本：招手5个完整周期＋朝头半周期，共5.5周期。右前腿按时间/PWM执行，收尾刹车；上次右前腿ADC定位已撤销。后腿600/210/160保留。使用见[当前说明](greet_55_cycles.md)。以下旧版本说明为历史记录。

> 历史记录。当前后腿已由用户调为600/210/160；右前腿收尾改为回到第一次朝头招手最前端。见[greet_front_finish.md](greet_front_finish.md)。

> 历史记录。当前后腿RISE已采用ADC预设行程，默认64计数；保持同一目标，不再记录定时脉冲结束位置。见[greet_rise_adc.md](greet_rise_adc.md)。

> 历史记录。当前后腿已改为固定位置保持，RISE倍率1/5，纠正上限200；使用说明见[greet_position_hold.md](greet_position_hold.md)。不再使用恒定推力。

> 当前打招呼后腿支撑修改、使用与编译结果见[greet_rear_support.md](greet_rear_support.md)。RISE倍率保留当前1/5；下方为历史记录。

> 当前版本：2026-10-10原工程上的时间协调版，各腿独立轨迹，阶段按时间推进，保留原驱动与原复位。详见docs/time_control_version.md；下方旧版动作到位等待/旧指纹记录仅为历史参考。

# 最终构建与回归记录

本页保留 2026-10-04 的历史构建记录。2026-10-09 固定方向版的最新修改、回归与编译结果见 [fixed_direction.md](fixed_direction.md) 及顶层 `固定方向版固件/怎么用.md`。

日期：2026-10-04。没有连接实机。本记录是目标编译/链接与主机回归结果，不是机械下地、射频或OTA实测结果。

| 项目 | 结果 |
|---|---|
| Espressif板包 | Arduino-ESP32 3.3.2，ESP-IDF 5.5预编译库idf-release_v5.5-07e9bf49-v1 |
| 编译工具链 | xtensa-esp-elf-g++ 14.2.0（esp-14.2.0_20250730）；Arduino CLI 1.5.2-rc.1 |
| 目标 | esp32:esp32:esp32s3，CDCOnBoot=default关闭、USBMode=hwcdc、FlashSize=4M、PartitionScheme=no_fs |
| 标准 | build_opt.h最终参数-std=gnu++17 -fno-rtti -fno-exceptions（在核心默认编译参数之后应用） |
| 默认BLE开启 | 编译/链接成功，应用1,246,955 bytes，双OTA槽2,031,616 bytes，使用61% |
| 静态内存 | 89,404 bytes（27%），编译器统计余238,276；不等于BLE/WiFi初始化后的可用堆 |
| BLE关闭对照 | TOYDOG_BLE_ENABLED=0也目标编译成功；应用1,042,355 bytes（51%），静态81,344 bytes |
| 主机回归 | C++17、-Wall -Wextra -Werror、无RTTI/异常，全部通过 |
| 原码静态核对 | 373函数与845初值，运动类无重复归中/GPIO/ADC/delay入口，通过 |
| 网络密码保护 | 正常配置可编译，空OTA/Telnet密码均触发static_assert拒绝编译 |

实际目标编译命令（本地工具数据目录为测试环境配置，使用者按DELIVERY安装标准板包即可）：

```bash
arduino-cli compile --fqbn 'esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs' --build-path <构建目录> ToyDogUnified
```

编译原始输出：
```text
Sketch uses 1246955 bytes (61%) of program storage space. Maximum is 2031616 bytes.
Global variables use 89404 bytes (27%) of dynamic memory, leaving 238276 bytes for local variables. Maximum is 327680 bytes.
```

BLE关闭对照原始输出：
```text
Sketch uses 1042355 bytes (51%) of program storage space. Maximum is 2031616 bytes.
Global variables use 81344 bytes (24%) of dynamic memory, leaving 246336 bytes for local variables. Maximum is 327680 bytes.
```

主机原始输出：
```text
PASS: window, queue/version/interrupt, input/debounce, radio/PWM gate, 40000 reference filter candidates, 20000 reference homing cases, reset timing/timeout, electrical direction, 12 action validate/cancel
PASS: 373 original action functions, 845 retained field defaults, no duplicate homing/GPIO/ADC/delay in actions
PASS: valid NetworkConfig and rejection of empty OTA/Telnet passwords
```

其余覆盖还包括上传事件隔离、失败后30ms输入静默/回绕、窗口到期只复位一次、故障窗口不运动、ResetOptions完成后释放模式。原内核参考来自输入基准，40,000滤波候选+20,000归中控制场景；测试硬件读写与无线门用stub替换，不把这些数当真实ADC采样记录。

可重跑：
```bash
bash tests/run_native.sh
python3 tests/static_audit.py
python3 tests/check_config.py
bash tools/build_arduino.sh
```

软件检查不覆盖真实WiFi重连时延、BLE模拟噪声、OTA传输成功/失败、真实DRV8833电流及姿态；必须完成test_plan.md。没有附带可以直接烧录的默认密码固件，先编辑场地配置再构建。
