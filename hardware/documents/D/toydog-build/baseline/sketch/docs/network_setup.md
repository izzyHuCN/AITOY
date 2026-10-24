#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\network_setup.md"
# WiFi、OTA及Telnet配置和恢复
先复制src/hardware/LocalSecrets.example.h为同目录LocalSecrets.h，改SSID/路由器密码/OTA密码/Telnet密码。所有网络配置只在NetworkConfig.h及可选覆盖文件中。默认WiFi密码是CHANGE-ME-WIFI，必须修改；不复制输入代码中的场地明文密码到交付包。默认OTA/Telnet密码都是非空示例，也应改掉。宏-DTOYDOG_WIFI_SSID等可覆盖；不要在动作文件改网络。

每台设备的OTA_HOSTNAME必须在局域网唯一且固定，默认toydog-reset，第二台使用toydog-reset-02。名称不要有空格。使用2.4GHz路由器、手机/电脑同一网络，关闭AP隔离。项目用STA，不创建开放AP。

## 窗口行为
开机复位成功后保持刹车，空闲3秒开启窗口。正常动作结束、公共复位后也空闲3秒开启。BLE或UART发o可以立即取消并释放，打开或续期窗口。PWM/参数/归中故障仍开启恢复窗口，电机保持释放。

连接成功开始累计5分钟；断线或正在上传不计入；上传失败重新给完整5分钟。到期先关网络、只公共复位站立一次，空闲3秒重开，不自动跑动作。`TOYDOG_AUTO_ACTION_AFTER_WINDOW=1`才会让到期复位后运行下一版前进，默认0；修改前必须审查风险。

网络日志包含状态变化、WiFi.status、IP、剩余秒、重试次数和上传进度/错误码。断线先reconnect，连续每3次失败重新begin，间隔基础5000ms逐次增加、最大30000ms。无限断线不会强行运行动作。窗口关停未确认OFF时，运动/采样闸门保持关闭。

## Telnet
电脑：`telnet <日志IP> 23`，第一行输入`AUTH <你的TELNET_PASSWORD>`并回车，看到AUTH OK后才能输入命令和收到日志。10秒未认证或密码不对会断开。手机使用支持TCP/Telnet、可发送换行的终端App，填写同一IP/端口，用同样AUTH。若终端“发送字符”不带换行，认证阶段需要开启换行；认证后每个字符即可触发命令。

用户名不是系统账号，Telnet只需要AUTH密码；HTTP Basic则用户名dog、密码相同。均为局域网测试明文传输，不能开放公网端口。只有一个Telnet测试客户端，慢客户端可能丢远程日志，UART日志仍继续；v可关闭运动日志。

## ArduinoOTA上传
第一次必须UART上传含OTA分区的完整工程。以后开o窗口并等待日志OTA_READY，Arduino IDE端口菜单出现toydog-reset at <IP>后选它，上传时输入OTA_PASSWORD。默认UDP OTA端口3232，传输还需电脑防火墙允许该上传工具；发现不到名称时按日志IP上传，不必先改动作代码。

推荐命令行：先运行tools/build_arduino.sh，然后用官方espota.py：

```bash
python3 <Arduino数据目录>/packages/esp32/hardware/esp32/3.3.2/tools/espota.py \
  -i <日志IP> -p 3232 -a <你的OTA_PASSWORD> \
  -f build/ToyDogUnified.ino.bin
```

`build/ToyDogUnified.ino.bin`是应用镜像，OTA只传这个文件；不要传merged.bin、bootloader或partitions.bin。Arduino IDE“导出已编译的二进制”也可得到应用.bin。

PlatformIO环境若已有该项目配置，上传配置为`upload_protocol = espota`、`upload_port = <IP>`，`upload_flags = --auth=<OTA_PASSWORD>`，其构建核必须仍是Arduino-ESP32 3.x且保持本项目分区和引脚。标准PlatformIO espressif32发行版未必带3.x，因此本包主构建途径是已实际验证的Arduino CLI/IDE，不提供未经验证的PlatformIO编译配置。可以从PlatformIO终端调用上面的官方espota.py上传已验证的Arduino产物。

## 上传失败
上传开始立即释放电机；此后拒绝所有运动/归中/ADC命令。上传失败不会重启当前应用，日志OTA ERROR记录错误码0认证/1开始/2连接/3接收/4结束，并恢复完整窗口；检查密码、分区容量、供电/信号和防火墙后重传。断线则走重连。成功由官方库重启，重新执行开机复位。

若固件完全没启动、错误引脚损坏外设或电源不稳，软件不能保证OTA救回：断开电机供电，使用真实UART接口+BOOT/EN进入ROM下载模式，再串口刷回正确工程。GPIO19/20原生USB口接到nSLEEP电路时不可作为正常工作USB连接；本工程编译即拒绝开启USB CDC。

## 为什么WiFi期间不读电位器
GPIO11..14属于ADC2，官方驱动与WiFi有资源共用/仲裁约束。用户指定严格分时，本工程比驱动的仲裁策略更严格：WiFi开启时连诊断采样都禁止。p只显示缓存并明确注明；n要求先用s关窗释放，再开始。手机WiFi发动作后网络会断开，动作结束才重连，网页不能在动作中发送实时停止。

上传失败后额外静默30ms清理积压输入，上传期间带时间戳的BLE运动命令也会被丢弃；重新明确发送动作，避免失败返回后旧按钮意外执行。
