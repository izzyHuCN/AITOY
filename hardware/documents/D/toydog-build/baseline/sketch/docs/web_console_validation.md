#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\web_console_validation.md"
# 网页控制台验证记录

日期：2026-10-09。没有连接真实机械狗，没有执行串口烧录或 OTA 上传。

## 已完成

- 单一离线页面 `docs/console.html`：蓝牙 NUS、115200 USB 串口、同源 WiFi 窗口控制；13 个已注册动作、q/b/s/o、运行中倍率和串口诊断；跳舞禁用。
- 顶层 `打开网页控制台.cmd` 启动本机服务并打开 Edge / Chrome；服务仅监听 `127.0.0.1`、仅提供控制台 HTML。
- 内置网页 `WebConsolePage.h` 由 HTML 生成；HTTP 从 Flash 分段发送，避免大页面复制进 RAM。新增认证后的只读 `/status` 快照接口。
- `RobotDog` 在主循环服务网络前更新状态快照；保持原 ADC2 / WiFi 互锁和全部原动作算法。
- `tests/check_config.py` 在临时目录测试实际 NetworkConfig 头文件，避免现场 LocalSecrets 覆盖测试传入的空密码宏。

## 验证结果

| 检查 | 结果 |
|---|---|
| Edge 无头浏览器 / Playwright | 通过：13 个动作的单字节映射；蓝牙状态与调速门控；停止清待发队列；键盘；状态超时；断线与写失败；串口日志与锁释放；WiFi 发送后离线 |
| 布局 | 1365px 桌面和 390px 手机截图已检查，手机没有水平溢出，移动 / 停止排在速度和诊断前 |
| 主机 HTTP C++ 测试 | 通过：完整 28KB 网页、7 字节短写、Content-Length、稳定状态快照、认证失败、响应完成后才入队、格式错误、读写超时、超长请求 |
| HTTP 内存 | `sizeof(HttpControl) < 4096`；网页不在响应 RAM 数组中 |
| 原有 C++ 主机回归 | 全部通过：滤波、归中、队列、打断、硬件互锁、上传输入隔离、12 个动作生命周期 |
| 原动作指纹 | 373 个函数、845 个参数初值通过静态核对 |
| NetworkConfig | 默认正常配置可编译，空 OTA / Telnet 密码拒绝编译 |
| HTML / 固件内置页面一致性 | `python tools/embed_console.py --check` 通过 |
| 本机服务 | HTTP 200、UTF-8 HTML 与源文件字节相同；任意源码路径请求返回 404 |
| ESP32-S3 目标编译 | Arduino-ESP32 3.3.11，4MB 双 OTA、USB CDC 关闭、BLE 开启；完整编译 / 链接通过。最终镜像大小和 SHA256 见顶层 `网页控制台固件/怎么用.md` |

串口 / BLE / WiFi 的浏览器验证使用模拟设备，没有访问真实串口和真实蓝牙。截图只用于界面验收，不代表实机动作完成。

## 重跑

在项目目录下，用本机已有工具执行：

```powershell
python tools/embed_console.py --check
python -X utf8 tests/static_audit.py
python -X utf8 tests/check_config.py
c++ -std=c++17 -O2 -Wall -Wextra -Werror -Itests/stubs tests/native_tests.cpp -o "$env:TEMP\native_tests.exe"
& "$env:TEMP\native_tests.exe"
c++ -std=c++17 -O2 -Wall -Wextra -Werror -Itests/http_stubs -Itests/stubs tests/http_tests.cpp -o "$env:TEMP\http_tests.exe"
& "$env:TEMP\http_tests.exe"

# 使用本机 bundled Playwright（换电脑时安装 Playwright 并确保 Edge 可启动）
$env:NODE_PATH = "$env:USERPROFILE\.cache\codex-runtimes\codex-primary-runtime\dependencies\node\node_modules"
node tests/console_browser_tests.cjs
```

编译：

```powershell
$cli = "D:\Arduino-setup\Arduino\Arduino IDE\resources\app\lib\backend\resources\arduino-cli.exe"
python tools/embed_console.py
& $cli compile --jobs 8 --fqbn "esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs" --output-dir "$env:TEMP\toydog_web_console_build" .
```

## 实机验收仍需执行

先支撑好狗，用网页连接 ToyDog-S3，依次验证复位、方向、打招呼等动作；运动中验证 q / b / s 的不同语义；验证 BLE 状态通知和串口日志；最后按原 OTA 操作流程更新，再测待机 WiFi 页面与运动断网 / 完成后联网。这些结果需要由实际设备确认。
