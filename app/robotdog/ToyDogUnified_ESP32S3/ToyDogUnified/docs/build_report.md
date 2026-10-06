# 最终构建与回归记录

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
