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

> 当前版本：2026-10-11独立定时版。前进/后退/左右转保持；其余八动作只按各腿时间、固定方向和PWM执行，不读取ADC纠偏。使用与标定说明见独立定时版_说明.md / docs/independent_time_version.md。下方为历史交付记录，以当前说明为准。

> 当前版本：2026-10-10原工程上的时间协调版，各腿独立轨迹，阶段按时间推进，保留原驱动与原复位。详见docs/time_control_version.md；下方旧版动作到位等待/旧指纹记录仅为历史参考。

# ESP32-S3机器狗统一工程交付文档
拿到工程后，先改网络凭据、核对GPIO19和串口接线，再用Arduino-ESP32 3.3.2串口编译烧录。全部12份已提供动作已迁移；跳舞/厂内遥控器协议缺失，明确留TODO。不能把首次编译成功等同于已下地验证；软件测试结果和上板验收在test_plan.md/build_report.md。

已完成目标编译：默认BLE固件1,246,955 bytes（4MB双OTA布局的61%），BLE关闭配置也能编译。主机回归及原码核对通过：40,000滤波候选、20,000归中场景、373保留函数、845字段初值。真实机械动作、BLE噪声/时延和OTA传输尚未上板验证。

## 你现在照着做
1. 解压ToyDogUnified_ESP32S3.zip；保持ToyDogUnified目录与ToyDogUnified.ino同名。src是固件，docs是中文文档，tests是可重跑软件回归，tools是构建脚本。
2. 核对四腿与两块DRV8833连接：0 LF={4,5}/POT14，1 RF={6,7}/POT13，2 LB={15,16}/POT12，3 RB={17,18}/POT11。nSLEEP=19，CENTER={1881,2763,2510,3050}。不要自行翻转方向/改中位来掩盖接线错误。
3. **GPIO19同时是S3原生USB D−，本工程必须关闭USB CDC。**若板上的USB口仅连芯片原生USB，则不能把它当正常串口；使用板载独立USB-UART口，或3.3V USB-UART适配器：适配器TX→GPIO44(RX0)、RX→GPIO43(TX0)、GND共地。不要把5V串口电平接到S3。原生USB插在19脚nSLEEP电路上会冲突，软件不能解决线路占用。
4. 复制src/hardware/LocalSecrets.example.h为LocalSecrets.h，改现场2.4GHz WiFi名称/密码，设置唯一固定hostname及非空OTA/Telnet密码。默认密码是示例，不能直接依赖连接成功。
5. 第一次先支撑机器狗，保留随时发s/q的UART。电机供电、S3地线和电位器电压按原已验证电路接法，先检查不超3.3V ADC输入。

## 安装、编译、第一次烧录
Arduino IDE安装Espressif的esp32板包，额外开发板URL：
`https://espressif.github.io/arduino-esp32/package_esp32_index.json`。
锁定版本3.3.2；本包只用板包自带WiFi、BLE、ArduinoOTA等库，不另装同名BLE库。选ESP32S3 Dev Module，USB CDC On Boot=Disabled，Flash Size=4MB（先确认实物至少4MB），Partition Scheme=No FS 4MB (2MB APP x2)，PSRAM=Disabled。项目内partitions.csv覆盖为4MB双OTA槽；别选Huge APP/No OTA。build_opt.h强制C++17并禁RTTI/异常。

打开ToyDogUnified.ino，点验证，再选择真实UART端口上传；串口监视器115200，发送字符?看帮助。没有自动进入下载时，断开电机供电、按住BOOT(GPIO0)、点EN后放BOOT，再上传。Windows的UART端口一般为COMx，Linux一般为/dev/ttyUSBx，按设备管理器/实际枚举选择，不照抄端口。

喜欢命令行可在解压父目录使用：

```bash
arduino-cli config init
arduino-cli core update-index --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core install esp32:esp32@3.3.2 --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
bash ToyDogUnified/tools/build_arduino.sh
arduino-cli upload --fqbn 'esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs' \
  --port <实际UART端口> --input-dir ToyDogUnified/build ToyDogUnified
```

Windows无需bash：从工程父目录直接运行：

```text
arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs --output-dir ToyDogUnified/build ToyDogUnified
```

首次上传还写入bootloader/分区表，后续OTA只传应用.bin。默认工程不携带可直接刷的预编译映像，因为场地密码/硬件Flash模式需你先确认；build脚本会生成你的配置版本。

## 整体运行逻辑，用按钮怎样操作
开机释放等待1000ms、非阻塞唤醒、就近归中、硬刹车150ms、站立保持；空闲3秒开OTA窗口。按动作键后先关WiFi并确认OFF，再用同一复位算法归中、开始轨迹；正常结束仍用同一归中算法；队列下一段直接接在这次归中后，否则空闲。

同键：独立版本索引逐次轮转，运行中加入16条队列；当前提供动作仅V1，真实多版本需要新源码/实例。异键：立即取消当前动作、清队列、刹车，最新动作取代旧请求，复位后启动。无法在机械归中前硬跳到新姿态；“立即”指取消和停止输出的响应。

常用字符：r复位，w前进，x后退，l/d左/右转，L/R左/右翻滚，f/k前/后翻滚，g招呼，u撒尿，h倒立，j蛙跳，t跳舞待实现。q取消后归中，b保持刹车，s或空格持续释放，o开启/续期OTA。p看缓存ADC，v切日志，n在空闲/释放时测100tick批噪声，?帮助；±/123只调当前动作倍率。完整二进制按钮映射见button_map.md。

RELEASE不会自动归中，也不会自动抬高nSLEEP。手动b/s模式不会自动开WiFi；要刷机发o。上传中已释放电机，拒绝运动命令，上传优先于一切运动。

## 怎样修改和扩展
BoardConfig.h是硬件/复位唯一基准，NetworkConfig.h是网络唯一入口，各动作类保存自己的速度、幅度和状态。ResetService里有唯一归中算法；别把startHoming复制进新动作。IAction提供begin(now)、update(now,dt)、isFinished、cancel和validate；begin仅在公共复位完成后调用，update必须一次有限推进，结束只标完成。cancel立刻停止输出并作废时钟/阶段，由管理器再复位。

增加同类型V2时，建立静态V2对象、type与V1相同、version=2，在RobotDog setup按版本顺序registerAction。最多每类型4版本，容量可审查后扩大。没有实测Dance源码前，不注册TODO类，更不要把测试用FakeAction轨迹复制成真实舞蹈。厂内遥控器接入RemoteControllerInputSource::submit，先确认协议，不在ISR写电机。

## 注释和文件怎么读
README按任务要求顺序链接阅读总结、架构图、文件树、完整源代码、按钮、迁移、测试及假设。COMPLETE_SOURCE.md汇集每个文本文件的完整内容，可离线逐文件审查；src才是编译入口。parameters.md逐项列出参数/运行缓存声明及含义，右侧是默认值；大写常量和几个明确调参字段与小写运行缓存区分。注释全部重新生成审查，旧测试按键/旧归中方向文案已清理。头文件内联组合是C++工程，不是少交付.cpp。

保护行为不能混为一个“全局超时自动停”：有些原动作只告警、超时继续，有些进入FAULT释放，有些保留满刹车。下一段详细说明这些差异。不要擅自加全局堵转阈值改变已验证行为。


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


# 手机临时测试
优先用Nordic官方nRF Connect for Mobile（Android/iOS），不需要机器狗连WiFi。ESP32-S3只有BLE，经典蓝牙SPP的BluetoothSerial/经典蓝牙串口App连接方式不适用。

## nRF Connect步骤
1. 确认首次UART烧录成功，打开手机蓝牙，授予App蓝牙/附近设备权限（系统若要求位置权限则按提示允许）。先吊起或支撑机器狗，准备UART的s/q作为后备。
2. 打开nRF Connect → Scan，找到ToyDog-S3 → Connect。不要在系统蓝牙设置里寻找经典串口配对码。
3. 找到Nordic UART Service或服务`6E400001-B5A3-F393-E0A9-E50E24DCCA9E`。
4. RX写特征`6E400002-B5A3-F393-E0A9-E50E24DCCA9E`点向上箭头/Write。选UTF-8/Text，输入单个`r`并Write；若使用Hex，输入`72`。这是复位，不会跑前进。
5. 再发`w`（Hex `77`）看前进；中途发`d`（Hex `64`）应立即取消前进、刹车、归中再右转。发`q`取消后归中；发`s`（Hex `73`）会一直松腿休眠。
6. TX通知特征`6E400003-B5A3-F393-E0A9-E50E24DCCA9E`开启通知，收到RUNNING/RESET_BEFORE/OTA_MODE等状态。完整动作名、版本、ADC及队列日志看UART或空闲认证Telnet。
7. 同键间隔至少30ms；没有真实多版本的动作目前都V1，同键会排同一V1。不要长按每毫秒发送；动作队列最多16条。
8. 最后发o，等待WiFi/OTA窗口；或发s保持释放。BLE断开后设备重新广播；重新Scan/Connect即可。

写1字节最清楚。也可写二进制按钮值，如FORWARD=81 Hex、RELEASE=91 Hex，完整表见button_map.md。UTF-8“前进”不会被解析成动作，必须发英文命令字符。

默认BLE是临时测试服务，不强制配对；设备附近有权限的手机都可能写命令，量产必须再加绑定/认证。官方ADC2文档指出WiFi冲突，没有提供“任意BLE电路都无噪声影响”的保证；本工程允许动作时BLE持续，但必须在真实电源、射频和接地条件下验证ADC噪声和打断时延。

如果实测BLE造成采样异常：先编译TOYDOG_BLE_ENABLED=0对照，用UART或不依赖WiFi的厂内遥控接收器作实时打断；不要改成ESP-NOW保持WiFi在线后仍采样ADC2。继续找硬件噪声根因，或另行批准换ADC1/外置ADC的硬件方案。

## BLE终端和Web Bluetooth
支持NUS的BLE终端可使用相同RX/TX UUID；“Serial Bluetooth Terminal”需明确选BLE设备和兼容NUS配置，不能用SPP模式。工程不依赖该App配置，nRF Connect步骤是主路径。

附web_bluetooth.html可在支持Web Bluetooth的Chrome环境使用。电脑可在docs目录运行`python3 -m http.server 8000 --bind 127.0.0.1`，访问`http://localhost:8000/web_bluetooth.html`后点连接；手机需受支持浏览器及HTTPS安全来源，不能把普通http://机器狗IP网页误当成Web Bluetooth安全页面。iOS浏览器支持差异大，直接使用nRF Connect。页面未被自动发布到互联网。

## WiFi浏览器备选
发o并等待OTA_READY，手机和狗在同一2.4GHz网络，浏览器打开`http://<日志IP>/`。Basic认证用户名dog、密码TELNET_PASSWORD。点动作按钮，页面先得到202响应，随后WiFi关闭、公共复位、动作；等待动作结束与3秒空闲，再刷新连接。

WiFi停止按钮只在窗口内可达，动作中无效。需要中断运动必须用BLE/串口/真实硬件接收器，不能依赖网页Stop。HTTP在本工程实际实现，WebSocket没有实现；官方资料作为备选评估，后续加WebSocket也不能绕过WiFi/ADC2分时限制。


# 每个动作怎么执行
所有正常开始先公共复位，正常结束后公共复位；以下只描述中间轨迹。动作的原私有辅助函数及默认声明保留；细项见parameters.md。不要把日志里“到时推进”误读成ADC已经到达。

| 动作 | 阶段和关键原参数 | 时间/保护 |
|---|---|---|
| 前进 | RETURN_FORWARD → FRONT_TO_CENTER → CENTER_PAUSE → PUSH_BACK；对角相位{0,.5,.5,0}，前偏350/后偏200、SWING=.8，快1500/推800 ADC/s，停150，KP1.35、MIN_PWM200 | speed1.9，dt上限40；默认一周期后复位，轨迹保持原公式 |
| 后退 | 同四阶段波形，保留后退方向/目标公式及相位；前350/后200、SWING=.8，快1500/推800、停150、MIN_PWM200 | speed1.9，dt上限40；没有另行新增堵转终止行为 |
| 左转 | 原左转同侧/相位锁定、刹车和滞回控制；摆动腿行程数组保留，前300/后100，非摆动腿按原规则保持 | speed2.0，MIN_PWM160；未裁剪dt，不以重构改成对角前进 |
| 右转 | 原右转相反侧摆动/同侧配合，TURN_FRONT/REAR_SPAN保留；左右防抖及锁定阈值按原函数 | speed2.0，MIN_PWM160；未裁剪dt |
| 左翻滚 | TIP → INERTIA → PUSH(P3A/P3B/P3C)；初始LF75/RF1080/LB1080/RB10，连续ADC展开；后续对角支撑、推送、保持、返程 | speed1，ROLL1/2/3阶段稳定确认，第二段初始延时100ms；阶段超时默认继续，STALL_ABORT=false，总时限只告警 |
| 右翻滚 | 保留原右翻滚的镜像角色参数，不用翻转左类代替；TIP → INERTIA → PUSH，三段推送/保持/返回按本文件腿序 | speed1，自己的幅值和延时；同样保留默认继续/告警策略 |
| 前翻滚 | WINDUP → WINDUP_PAUSE → ROLL1 → PAUSE34后腿续推 → 预追赶/硬刹车 → ROLL2 → 后腿追赶 → 后腿朝头预摆 → 公共复位 | S1 A650/B400，暂停500ms；S2 A2280/B1935；S4 A1365/B2500；预摆600，硬刹车暂停80ms。理论时间推进，滞后腿不把整段卡成到位等待；堵转只告警 |
| 后翻滚 | WINDUP → FLIP → FLIP_ADC_PUSH → PIVOT → 公共复位；A前腿/B后腿分组，固定动作响应方向 | S1 A100/B600；S2 A2000/B2200；S3 A3000/B400；普通段理论时间或墙钟超时推进，额外ADC_PUSH等全腿锁定或超时。STAGE4=false保留测试硬保持，不触发结束复位 |
| 打招呼 | SIT → PAUSE → RISE → RISE_SETTLE → WAVE_PREP → WAVE五周期 → WAVE_RETURN → PAUSE → SWEEP_OUT → 公共复位 | sitSpan500，riseForward180，waveCycle800ms×5；SIT_PAUSE500ms，SETTLE800ms；RF挥爪，其他腿支撑。SWEEP_OUT是原动作收尾轨迹，仍保留；公共归中没有复制在类里 |
| 撒尿 | LUNGE蓄力弓背 → LIFT_PREP → RB_SWING三周期 → RB_REAR → LB_SHAKE → 公共复位 | 弓背LF/RF/LB/RB幅200/130/5/100；RB幅500..1160，周期700；准备400ms；LB甩动3000ms、±25ADC、半周期50ms/末10ms刹车、PWM255；摆腿连续ADC及原超时兜底 |
| 倒立 | POUNCE → PAUSE12 → RISE → WAVE → RETURN → 公共复位；源文件REARBACK/SETTLE辅助路径保留，默认流程不会先经过REARBACK | 前扑800、撑起888、暂停800ms、撑起固定3000ms；后腿幅500×5周期900ms；RETURN前腿反向整圈/后腿受控回归是动作轨迹，保留，不替换为就近归中。慢返程/总15秒原本只告警，继续跟踪 |
| 蛙跳 | SIT → PAUSE → KICK → 四腿刹车保持 → 公共复位；KICK用原始批候选累计连续行程 | 后腿坐610、速度5000，停80ms；后腿目标1200/前腿1300，前腿延迟30ms；时间兜底后1000/前800ms、反向累计保护120ADC、全腿停后保持480ms；总4500ms到期原策略满刹车，需人工取消，不自动假报完成 |
| 跳舞 | 未提供源码，不执行。DanceActionV1仅TODO接口，不登记进可执行版本表 | 不生成猜测参数/多版本；版本机制用FakeAction三版本真实调度测试 |

## 调速与分阶段测试
倍率是每个实例自己的变量，不能从别的动作继承全局速度。`+/-`在0.4..3范围内改变当前实例，`1/2/3`设0.7/1.0/1.3，运行中的变动仍须validate。原代码中每个文件各不相同的幅值调参字符被去掉，避免这些字符与统一动作按钮冲突；改幅值请在类内声明处修改、编译、再低风险测试。

STAGE1/2/3/4及STAGE2_EXTRA_PUSH_ON是实验开关，不用于正式遥控切段。关掉后会留在原测试姿态，动作没有正常完成；同键请求会排队。需q取消归中、或s释放，再重发该动作。Frog总超时也保持刹车和输入响应，使用q/o/s恢复；不把原硬刹车擅自改成松腿。


# 常见问题排查

| 现象 | 按顺序检查 |
|---|---|
| 无UART口/开机串口消失 | 核对USB口是否原生USB；19脚已占nSLEEP，CDC必须关；用独立UART桥、BOOT/EN下载 |
| 连不上WiFi | LocalSecrets文件名/SSID/密码、2.4GHz、供电、AP隔离；看status/重试；用BLE o或UART o重开 |
| 找不到OTA端口 | 等OTA_READY，电脑同网，hostname唯一，mDNS/防火墙；按日志IP用espota.py，不等IDE自动发现 |
| OTA auth错误 | OTA_PASSWORD不是路由器或Telnet密码；上传日志错误0，核对本地覆盖值后重试 |
| OTA空间/开始/结束失败 | 必须双OTA分区，先UART重写正确分区；应用大小小于槽容量，不能上传merged.bin；看错误码与供电 |
| Telnet无日志/键不生效 | 连接窗口和IP/23端口；10秒内AUTH密码+回车；认证后才可用；动作开始正常断开 |
| 网页能发动作但不能停止 | WiFi运动时关闭，这是约束；用BLE/UART停止，动作结束再刷新 |
| BLE扫描不到 | 检查固件TOYDOG_BLE_ENABLED、手机权限/射频、ToyDog-S3名称；断连后重扫，不用Classic配对 |
| BLE写了没动作 | RX而非TX、UTF-8单字符或正确Hex，大小写；上传busy会拒绝；DANCE是TODO；看UART状态 |
| 同键不马上重启 | 同类型会排队，V1不是重新开始的热键；q取消归中后再发。测试保持也须先取消 |
| 动作中打断无效 | 必须BLE/UART/硬件输入，不能WiFi；看INPUT时间戳/队列、回调不得写PWM；测真实端到端时延 |
| ADC看起来不变 | WiFi窗口p是缓存；先s关窗后n/p，检查电位器脚/供电/地/接缝计数；不要开网强读 |
| 电机不动 | nSLEEP状态、PWM自检、配置validate、供电/电平，是否FAULT/RELEASE；o窗口中不会运动 |
| 复位超时 | 5秒会释放并开恢复窗；检查HOME_ADC_RESPONSE_SIGN固定响应符号、接线、ADC/机械卡死；确认参数后r重试，必要UART恢复 |
| 堵转告警但还动 | 原动作有warn-only/continue策略，本包保留；查看该动作参数和test_plan，q/o/s人工干预，勿宣称告警=自动停止 |
| 蛙跳总超时一直刹车 | 原总超时保留硬刹车等待；q取消归中或o释放开窗；不要靠排队键期待自动完成 |
| 日志缺失/卡时间 | 日志环形缓存满会丢，v关闭运动日志，检查dropped；BLE通知只返回短状态，不转发全量日志 |

最后按照test_plan.md逐项上板验收，特别是方向、统一收尾复位、BLE噪声、打断时延以及成功/失败OTA循环。源码缺失的跳舞和厂内接收协议待补齐后再验收，不以假动作替代。

上传失败后额外静默30ms清理积压输入，上传期间带时间戳的BLE运动命令也会被丢弃；重新明确发送动作，避免失败返回后旧按钮意外执行。

日志格式为`[millis][INFO/WARN/ERROR] 内容`；新增模块可用Logger::log显式指定Debug/Info/Warning/Error和setLevel过滤。原动作WARN/FAULT前缀自动归类，参数不改。
