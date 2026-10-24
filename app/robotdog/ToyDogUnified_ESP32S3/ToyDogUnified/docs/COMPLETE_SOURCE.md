# 4. 完整工程源码与文件内容
以下逐文件给出完整内容。没有省略号占位；仅本代码书自身不递归包含。真正可编译源在工程目录src。

## README.md

````markdown
# ToyDogUnified：ESP32-S3机器狗统一工程
先读docs/DELIVERY.md，改场地网络、核对GPIO19/原生USB冲突，再首次UART烧录。Arduino-ESP32 3.3.2、C++17；12份动作迁移完成，Dance/厂内遥控器协议缺失保留TODO。

按任务要求的交付顺序：
1. [阅读总结](docs/reading_summary.md)
2. [架构设计、类图及状态机](docs/architecture.md)
3. [完整文件树](docs/file_tree.md)
4. [每个文本文件的完整代码/内容](docs/COMPLETE_SOURCE.md)（src为实际编译源；不是伪代码）
5. [按钮/串口/BLE映射](docs/button_map.md)
6. [迁移及原/新行为、风险、回退](docs/migration.md)
7. [软件结果与实机测试计划](docs/test_plan.md)、[最终构建报告](docs/build_report.md)
8. [未确定项和假设](docs/assumptions.md)
9. [通俗交付操作文档](docs/DELIVERY.md)

补充：[每个动作阶段](docs/actions.md)、[逐项参数/状态词典](docs/parameters.md)、[网络配置及OTA恢复](docs/network_setup.md)、[手机操作](docs/mobile_test.md)、[官方资料及方案评估](docs/official_sources.md)。

只读日志不能证明电机已经安全；没有实机验证结论。首次保持支撑并逐项执行test_plan.md。所有正常动作前后公共复位，RELEASE是持久人工释放；运动期间WiFi严格关闭，BLE/串口可接收打断；上传期间所有运动/ADC禁止。
````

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

## docs/DELIVERY.md

````markdown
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
| 复位超时 | 5秒会释放并开恢复窗；检查方向学习、接线、ADC/机械卡死；确认参数后r重试，必要UART恢复 |
| 堵转告警但还动 | 原动作有warn-only/continue策略，本包保留；查看该动作参数和test_plan，q/o/s人工干预，勿宣称告警=自动停止 |
| 蛙跳总超时一直刹车 | 原总超时保留硬刹车等待；q取消归中或o释放开窗；不要靠排队键期待自动完成 |
| 日志缺失/卡时间 | 日志环形缓存满会丢，v关闭运动日志，检查dropped；BLE通知只返回短状态，不转发全量日志 |

最后按照test_plan.md逐项上板验收，特别是方向、统一收尾复位、BLE噪声、打断时延以及成功/失败OTA循环。源码缺失的跳舞和厂内接收协议待补齐后再验收，不以假动作替代。

上传失败后额外静默30ms清理积压输入，上传期间带时间戳的BLE运动命令也会被丢弃；重新明确发送动作，避免失败返回后旧按钮意外执行。

日志格式为`[millis][INFO/WARN/ERROR] 内容`；新增模块可用Logger::log显式指定Debug/Info/Warning/Error和setLevel过滤。原动作WARN/FAULT前缀自动归类，参数不改。
````

## docs/actions.md

````markdown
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
````

## docs/architecture.md

````markdown
# 2. 架构设计
对象主要是静态成员，动作无new/delete或vector；虚函数实现统一生命周期。BLE/WiFi/ArduinoOTA官方库仍有自身内部分配，本工程不声称全系统无堆。实现采用头文件内联类，只有src/main.cpp定义Arduino入口，不需要为每个类额外建立空.cpp。

```mermaid
classDiagram
  direction TB
  RobotDog *-- ActionManager
  RobotDog *-- InputManager
  RobotDog *-- OtaService
  RobotDog *-- BleService
  ActionManager --> IAction
  ActionManager --> IResetControl
  ActionManager --> IOtaControl
  ResetService --|> IResetControl
  OtaService --|> IOtaControl
```

```mermaid
classDiagram
  direction TB
  ResetService --> Hardware
  Hardware *-- Leg
  Hardware *-- MotorDriver
  Hardware *-- AdcRingFilter
  InputManager --> IInputSource
  BleService --> BleInputSource
  BleInputSource --|> IInputSource
```


| 模块 | 职责/边界 |
|---|---|
| BoardConfig/NetworkConfig | 唯一硬件、复位和网络配置；动作参数在各自类内独立保存 |
| Hardware/Leg/MotorDriver | 共用ADC状态和唯一GPIO/PWM入口；禁网时才驱动，上传禁止唤醒 |
| AdcRingFilter | 原基准环形滤波；sampleAll闸门失败直接返回，不调用analogRead |
| ResetService | 唯一就近归中算法；原因只影响释放等待/完成保持，算法一致 |
| IAction/ActionSupport | begin/update/finished/cancel协议，旧电气方向兼容，不执行复位 |
| ActionManager | 每类型最多4个版本，16条固定队列、独立轮转索引、优先取消及统一前后复位 |
| InputManager | 最多5源/每源32条，跨源按时间排序，30ms同源同键去抖；安全键不限30ms |
| RemoteConsole/Logger | UART与认证Telnet、非阻塞有界日志；慢客户端丢日志并计数 |
| OtaService/WindowTimer | 无线门、状态日志、退避、已连接时间计时和上传释放 |
| BleService | 回调只入队/置标志；主循环200ms一次通知，动作期间保持BLE |
| FaultManager | 记录故障，统一释放并打开可重刷窗口；原告警策略仍由动作类决定 |

```mermaid
stateDiagram-v2
  [*] --> BOOT_RESET
  BOOT_RESET --> IDLE: 统一复位完成
  IDLE --> OTA_MODE: 空闲3秒
  OTA_MODE --> WAIT_WIFI_OFF: 动作或复位命令
  IDLE --> WAIT_WIFI_OFF: 动作或复位命令
  WAIT_WIFI_OFF --> RESET_BEFORE: 确认WIFI_OFF
  RESET_BEFORE --> RUNNING: 有待执行动作
  RESET_BEFORE --> IDLE: 只复位
  RUNNING --> RESET_AFTER: 正常完成
  RESET_AFTER --> RUNNING: 队列下一版本
  RESET_AFTER --> IDLE: 队列空
  RUNNING --> WAIT_WIFI_OFF: 异键取消并刹车
  RESET_BEFORE --> WAIT_WIFI_OFF: 最新异键取代请求
  BOOT_RESET --> FAULT: 初始化或归中失败
  RUNNING --> FAULT: 动作报告FAULT
  FAULT --> OTA_MODE: 恢复窗口仍可用
```
图中FAULT的恢复窗口在代码里保留ManagerState::Fault，网络子状态独立变化，以避免失去故障信息。BRAKE/RELEASE是持久人工模式，只有新明确命令才离开；不会自动归中或自动打开WiFi。

```mermaid
stateDiagram-v2
  [*] --> POWER_WAIT
  POWER_WAIT --> HOMING: 等待0或1000ms及非阻塞唤醒2ms
  HOMING --> FINAL_BRAKE: 四腿捕获
  HOMING --> FAULT: 5000ms超时
  FINAL_BRAKE --> CENTER_HOLD: 硬刹车150ms
  CENTER_HOLD --> POWER_WAIT: 下一复位请求
  HOMING --> MANUAL_BRAKE: abort
```
“立即”指收到有效指令就立即cancel及刹车，不指机械归中瞬间完成。新动作必须等待真实捕获和150ms惯性刹车。相邻动作边界的一次AfterAction复位也作为下一段的BeforeAction前置条件，不再重复释放两次。相邻轨迹没有额外1秒等待。

## 版本轮转与打断
registerAction按注册顺序决定同类型版本顺序，version用于日志及查重；例如将已验证Dance-1/2/3三个静态对象依次注册到Dance类型。没有原源码的版本不注册。每个按钮独立维护next，命令被队列容量拒绝时不推进next；异键清队列不重置已用版本索引。

同类型正在运行/等待复位时，下一版本入队；异类型立即取消当前、清队列、刹车、替换pending、公共复位后起动。多个源同批事件按timestamp先后处理，最后有效不同按钮决定pending。相同时间戳按源顺序稳定处理，厂内接收驱动应提供真实毫秒时间戳。每源缓冲满保留最新命令、记录overflow，16条动作队列满则明确拒绝，不 silently覆盖已排队轨迹。

安全键q/b/s/o直接清理动作。p/v/n/?及调速属于诊断/配置，不被解释成“另一个动作”而打断。上传已经开始时，除帮助/日志外拒绝所有指令，电机保持释放；上传优先于运动，不能在传输中关闭WiFi。

## 无线与运动闸门
OtaService.open先motionAllowed=false，再释放或硬刹车，然后启动STA。close先关监听器、disconnect(true)、mode(WIFI_OFF)，确认getMode()==WIFI_OFF才允许motionAllowed=true。3秒未确认则释放、记录错误，继续阻止采样；不以超时猜测网络已关。

采样闸门是motionAllowed && !otaUploading && WIFI_OFF。驱动非零PWM和wake有相同闸门。brakeAll可以在空闲WiFi窗口硬保持，但otaUploading=true时强制release，不能唤醒。故障窗口只做网络/输入/日志。

ArduinoOTA官方handle会同步处理上传，其内部可能等待网络包；本工程没有新增长delay/等待循环，但不将上传过程冒充可实时调度。上传开始前已释放，整个过程禁止动作/ADC；传输失败恢复窗口，成功由库重启并再次开机复位。运动期间不调用该handle。

上传失败后额外静默30ms清理积压输入，上传期间带时间戳的BLE运动命令也会被丢弃；重新明确发送动作，避免失败返回后旧按钮意外执行。

日志格式为`[millis][INFO/WARN/ERROR] 内容`；新增模块可用Logger::log显式指定Debug/Info/Warning/Error和setLevel过滤。原动作WARN/FAULT前缀自动归类，参数不改。
````

## docs/assumptions.md

````markdown
# 8. 未确定项与假设

| 项目 | 当前决定 | 需要补充/验证 |
|---|---|---|
| 跳舞源码 | TODO不执行，不假造Dance2/3 | 提供已验证各版本源码后注册 |
| 厂内遥控器 | RemoteControllerInputSource留submit/poll接口 | 协议、接收器引脚、电平、CRC、键ID、长按/丢包策略 |
| Flash/PSRAM | 按ESP32-S3至少4MB Flash、无PSRAM必需资源编译；4MB双OTA | 核对实际模块容量/Flash模式与供电；更大Flash可保留该4MB分区布局 |
| USB | GPIO19=nSLEEP，因此关闭原生USB CDC | 确认板载USB口是否UART桥；若仅原生USB，增加UART适配器，不能凭软件消除线路冲突 |
| 原方向差异 | 基准统一+旧动作命令兼容换算，公式保持原电气输出 | 由机械负责人确认各文件确实同一套接线/硬件，逐腿实测 |
| 连续步态边界 | 默认1周期/命令以满足正常结束及版本队列 | 用户若要求连续行走，设GAIT_CYCLES=0并接受同键队列不能自然出队 |
| 强制统一复位 | 原动作专用尾部/错峰归中全部去掉，轨迹收尾保留 | 重新验收新末尾站立效果，尤其蛙跳/前翻滚 |
| BLE/ADC2 | 无官方BLE抢ADC2的同类限制证据，允许持续BLE | 射频、地线、电源及真实ADC噪声/时延仍须验证；宏关BLE可做对照 |
| 安全与连接丢失 | 保留源文件超时/告警，不额外加手机断线自动停车 | 如量产要求deadman/失联停车，需要协议和明确行为设计，不能悄悄改变运动 |
| 网络凭据 | 新非空示例+本地覆盖，不在包内带场地WiFi密码 | 改LocalSecrets、唯一hostname、2.4GHz路由与防火墙 |
| 首次上传/恢复 | UART首次完整烧录，后续ArduinoOTA应用镜像 | 没有实机OTA或ROM救援测试结果，不保证错误硬件/供电能无线恢复 |
| 系统分配/时延 | 应用动作/队列静态，官方BLE/WiFi仍内部分配 | 实测剩余堆、OTA映像校验和10ms tick执行时间，记录最大值 |
````

## docs/build_report.md

````markdown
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
````

## docs/button_map.md

````markdown
# 5. 按钮与BLE映射

大小写敏感。串口/Telnet/BLE/HTTP使用同一字符，不再沿用每份独立源码里w=本动作等冲突含义。二进制ID不是直接发0..26，而是0x80+ButtonId序号；避免与ASCII及换行冲突。

| 按钮ID | 字符 | UTF-8/ASCII十六进制 | 二进制按钮字节 | 行为 |
|---|---|---|---|---|
| RESET | `r` | `0x72` | `0x80` | 复位一次并站立 |
| FORWARD | `w` | `0x77` | `0x81` | 前进V1 |
| BACKWARD | `x` | `0x78` | `0x82` | 后退V1 |
| TURN_LEFT | `l` | `0x6C` | `0x83` | 左转V1 |
| TURN_RIGHT | `d` | `0x64` | `0x84` | 右转V1 |
| ROLL_LEFT | `L` | `0x4C` | `0x85` | 左翻滚V1 |
| ROLL_RIGHT | `R` | `0x52` | `0x86` | 右翻滚V1 |
| FRONT_ROLL | `f` | `0x66` | `0x87` | 前翻滚V1 |
| BACK_ROLL | `k` | `0x6B` | `0x88` | 后翻滚V1 |
| GREET | `g` | `0x67` | `0x89` | 打招呼V1 |
| PEE | `u` | `0x75` | `0x8A` | 撒尿V1 |
| HANDSTAND | `h` | `0x68` | `0x8B` | 倒立V1 |
| FROG_JUMP | `j` | `0x6A` | `0x8C` | 蛙跳V1 |
| DANCE | `t` | `0x74` | `0x8D` | TODO：源码缺失，报告后不执行 |
| STOP | `q` | `0x71` | `0x8E` | 立即取消、刹车、公共复位 |
| OTA | `o` | `0x6F` | `0x8F` | 取消并释放、打开或续期OTA |
| BRAKE | `b` | `0x62` | `0x90` | 取消并持续满刹车，不复位 |
| RELEASE | `s` | `0x73` | `0x91` | 取消并持续休眠释放，不复位 |
| POSITION | `p` | `0x70` | `0x92` | 查看缓存ADC；WiFi开启时不采样 |
| LOG | `v` | `0x76` | `0x93` | 切换运动日志，每100ms输出 |
| NOISE | `n` | `0x6E` | `0x94` | 空闲/释放/刹车状态100 tick逐腿批噪声统计 |
| HELP | `?` | `0x3F` | `0x95` | 帮助；运行中附打印该动作参数 |
| SPEED_UP | `+` | `0x2B` | `0x96` | 当前动作倍率+0.1 |
| SPEED_DOWN | `-` | `0x2D` | `0x97` | 当前动作倍率-0.1 |
| SPEED_1 | `1` | `0x31` | `0x98` | 当前动作倍率0.7 |
| SPEED_2 | `2` | `0x32` | `0x99` | 当前动作倍率1.0 |
| SPEED_3 | `3` | `0x33` | `0x9A` | 当前动作倍率1.3 |

空格0x20也等价RELEASE。PressType::Up不触发动作，Down和Long均可执行；实际长按自动重复策略由厂内驱动负责。30ms去抖与16条队列容量都有限，不能用高频写包代替按钮。安全键始终可被主循环及时处理。

RemoteControllerInputSource::submit(ButtonId, PressType, timestamp)是厂内接收器接入点。先完成协议/CRC/完整帧检查，再入队；不要在ISR、BLE回调或接收任务写PWM。
````

## docs/file_tree.md

````markdown
# 3. 完整文件树
工程目录ToyDogUnified，共77个文件；Arduino只编译根.ino与src，tests/docs不进入固件。所有文件都包含在工程ZIP中。

| 目录 | 文件 |
|---|---|
| `.` | `README.md`<br>`ToyDogUnified.ino`<br>`build_opt.h`<br>`partitions.csv` |
| `docs` | `COMPLETE_SOURCE.md`<br>`DELIVERY.md`<br>`actions.md`<br>`architecture.md`<br>`assumptions.md`<br>`build_report.md`<br>`button_map.md`<br>`file_tree.md`<br>`migration.md`<br>`migration_manifest.json`<br>`mobile_test.md`<br>`network_setup.md`<br>`official_sources.md`<br>`parameters.md`<br>`reading_summary.md`<br>`test_plan.md`<br>`web_bluetooth.html` |
| `src` | `main.cpp` |
| `src/actions` | `ActionSupport.h`<br>`BackRollAction.h`<br>`BackwardAction.h`<br>`DanceActionV1.h`<br>`ForwardAction.h`<br>`FrogJumpAction.h`<br>`FrontRollAction.h`<br>`GreetAction.h`<br>`HandstandAction.h`<br>`IAction.h`<br>`PeeAction.h`<br>`ResetOnlyAction.h`<br>`RollLeftAction.h`<br>`RollRightAction.h`<br>`TurnLeftAction.h`<br>`TurnRightAction.h` |
| `src/app` | `ActionManager.h`<br>`ActionPolicy.h`<br>`RobotDog.h` |
| `src/hardware` | `AdcMath.h`<br>`AdcRingFilter.h`<br>`BoardConfig.h`<br>`ControlState.h`<br>`Hardware.h`<br>`HardwareAccess.h`<br>`Leg.h`<br>`LocalSecrets.example.h`<br>`MotorDriver.h`<br>`NetworkConfig.h` |
| `src/services` | `BleService.h`<br>`FaultManager.h`<br>`HttpControl.h`<br>`IInputSource.h`<br>`IOtaControl.h`<br>`IResetControl.h`<br>`InputEvent.h`<br>`InputManager.h`<br>`Logger.h`<br>`OtaService.h`<br>`RemoteConsole.h`<br>`RemoteControllerInputSource.h`<br>`ResetService.h`<br>`SerialInputSource.h`<br>`TelnetInputSource.h`<br>`UploadInputGate.h`<br>`WindowTimer.h` |
| `tests` | `check_config.py`<br>`motion_fingerprints.json`<br>`native_tests.cpp`<br>`reference_kernel.h`<br>`run_native.sh`<br>`static_audit.py` |
| `tests/stubs` | `Arduino.h`<br>`WiFi.h` |
| `tools` | `build_arduino.sh` |

```text
README.md
ToyDogUnified.ino
build_opt.h
docs/COMPLETE_SOURCE.md
docs/DELIVERY.md
docs/actions.md
docs/architecture.md
docs/assumptions.md
docs/build_report.md
docs/button_map.md
docs/file_tree.md
docs/migration.md
docs/migration_manifest.json
docs/mobile_test.md
docs/network_setup.md
docs/official_sources.md
docs/parameters.md
docs/reading_summary.md
docs/test_plan.md
docs/web_bluetooth.html
partitions.csv
src/actions/ActionSupport.h
src/actions/BackRollAction.h
src/actions/BackwardAction.h
src/actions/DanceActionV1.h
src/actions/ForwardAction.h
src/actions/FrogJumpAction.h
src/actions/FrontRollAction.h
src/actions/GreetAction.h
src/actions/HandstandAction.h
src/actions/IAction.h
src/actions/PeeAction.h
src/actions/ResetOnlyAction.h
src/actions/RollLeftAction.h
src/actions/RollRightAction.h
src/actions/TurnLeftAction.h
src/actions/TurnRightAction.h
src/app/ActionManager.h
src/app/ActionPolicy.h
src/app/RobotDog.h
src/hardware/AdcMath.h
src/hardware/AdcRingFilter.h
src/hardware/BoardConfig.h
src/hardware/ControlState.h
src/hardware/Hardware.h
src/hardware/HardwareAccess.h
src/hardware/Leg.h
src/hardware/LocalSecrets.example.h
src/hardware/MotorDriver.h
src/hardware/NetworkConfig.h
src/main.cpp
src/services/BleService.h
src/services/FaultManager.h
src/services/HttpControl.h
src/services/IInputSource.h
src/services/IOtaControl.h
src/services/IResetControl.h
src/services/InputEvent.h
src/services/InputManager.h
src/services/Logger.h
src/services/OtaService.h
src/services/RemoteConsole.h
src/services/RemoteControllerInputSource.h
src/services/ResetService.h
src/services/SerialInputSource.h
src/services/TelnetInputSource.h
src/services/UploadInputGate.h
src/services/WindowTimer.h
tests/check_config.py
tests/motion_fingerprints.json
tests/native_tests.cpp
tests/reference_kernel.h
tests/run_native.sh
tests/static_audit.py
tests/stubs/Arduino.h
tests/stubs/WiFi.h
tools/build_arduino.sh
```
````

## docs/migration.md

````markdown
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
````

## docs/migration_manifest.json

````json
[
  {
    "source": "复位最终+左翻滚最终(2).txt",
    "class": "RollLeftAction",
    "type": "RollLeft",
    "legacy_direction": true,
    "source_sha256": "4a63d951e16d2cf31a9e189af9f47e9696cc38f66636ab42c19b841973de14b8",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "longAbs",
      "bodyShift",
      "tipGoal",
      "rearGoal2",
      "initRollAdc",
      "updateRollAdc",
      "trackLegRoll",
      "lockLegRoll",
      "rollStallReset",
      "checkRollStall",
      "rollStallCheck",
      "rollLegSettled",
      "rollStableForMs",
      "beginPushState",
      "enterRollStage",
      "advanceRollStage",
      "runTip",
      "runInertia",
      "runPush",
      "rollStageName",
      "actionStageName",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+打招呼1最终(2).txt",
    "class": "GreetAction",
    "type": "Greet",
    "legacy_direction": true,
    "source_sha256": "7048fc1814c96d373731b93c5a4c20691bb7526e31b35b98566a98e8aa813a1e",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "rebuildTiming",
      "holdCenterLock",
      "holdRearPosition",
      "rearPWM",
      "driveRearPair",
      "rearInDeadband",
      "rampCeil",
      "checkStall",
      "stallReset",
      "stallAny",
      "initSweepADC",
      "updateSweepADC",
      "sweepProgress",
      "driveSweepLeg",
      "actionStageName",
      "enterStage",
      "enterPause",
      "runSit",
      "runRise",
      "riseTargetAdc",
      "runRiseSettle",
      "waveFrontOffset",
      "waveBackOffset",
      "holdWaveSupport",
      "runWaveTransition",
      "runWave",
      "trackResetFront",
      "runSweepOut",
      "beginAction",
      "runAction",
      "finishAction",
      "printConfigRangeHints",
      "actionConfigChecks",
      "actionConfigurationValid",
      "printActionParameters"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsLocked: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+后退最终(2).txt",
    "class": "BackwardAction",
    "type": "Backward",
    "legacy_direction": true,
    "source_sha256": "ecd9fd449986bc33ccc178e090fb6bafd99f98d22bedbadedb60c2e703ad2ab9",
    "migrated_functions": [
      "clampf",
      "rebuildTiming",
      "backwardOffset",
      "setState",
      "stateName",
      "beginBackward",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "runBackward",
      "actionConfigurationValid"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": []
  },
  {
    "source": "复位最终+右翻滚最终(2).txt",
    "class": "RollRightAction",
    "type": "RollRight",
    "legacy_direction": true,
    "source_sha256": "c0e549175acaa309219adfbd07ef13c82cf68d228c0c1feab2add80a3068b1aa",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "longAbs",
      "bodyShift",
      "tipGoal",
      "rearGoal2",
      "initRollAdc",
      "updateRollAdc",
      "trackLegRoll",
      "lockLegRoll",
      "rollStallReset",
      "checkRollStall",
      "rollStallCheck",
      "rollLegSettled",
      "rollStableForMs",
      "beginPushState",
      "enterRollStage",
      "advanceRollStage",
      "runTip",
      "runInertia",
      "runPush",
      "rollStageName",
      "actionStageName",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位over+前翻滚over(2).txt",
    "class": "FrontRollAction",
    "type": "FrontRoll",
    "legacy_direction": false,
    "source_sha256": "2ce4d1e1b922773fb3893ac08f9e40a7d506c6269e101656697473dbd704d7a9",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "freezeActionDirections",
      "driveActionAdcDirection",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "longAbs",
      "bodyShift",
      "windupGoal",
      "windupTarget",
      "initRollAdc",
      "updateRollAdc",
      "rollMovePWM",
      "armRollMoveFrom",
      "theoreticalRollTarget",
      "trajectoryCommandWithLookahead",
      "trackTheoreticalRollMove",
      "trackOneWayTheory",
      "trajectoryDurationMs",
      "lockLegCont",
      "stallReset",
      "checkStall",
      "stallCheck",
      "frStageName",
      "enterFRStage",
      "kickRoll1",
      "beginWindupPause",
      "runWindup",
      "runWindupPause",
      "beginPause34",
      "runFRRoll1",
      "beginRoll2",
      "trackRoll2ReadyRear",
      "runRoll2Ready",
      "beginRoll2Ready",
      "runFRPause34",
      "trackRearToRoll2Goal",
      "beginRoll2RearWait",
      "runRoll2RearWait",
      "finishRearHeadPreHome",
      "trackRearHeadPreHome",
      "runRearHeadPreHome",
      "beginRearHeadPreHome",
      "runFRRoll2",
      "actionStageName",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+左转最终(2).txt",
    "class": "TurnLeftAction",
    "type": "TurnLeft",
    "legacy_direction": true,
    "source_sha256": "59e47be7c779e148a8cc921a74ed90502a7e022381d891fb4db714ab04db1046",
    "migrated_functions": [
      "clampf",
      "rebuildTiming",
      "smooth",
      "startPoseTarget",
      "turnOffset",
      "setState",
      "stateName",
      "beginTurn",
      "gaitHoldPWM",
      "stopGaitLeg",
      "slewPwmMagnitude",
      "commandGaitTarget",
      "holdCenter",
      "swayLeftPose",
      "trackMoving",
      "runTurn",
      "actionConfigurationValid"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": []
  },
  {
    "source": "复位最终+撒尿1最终.txt",
    "class": "PeeAction",
    "type": "Pee",
    "legacy_direction": true,
    "source_sha256": "8a543879a25843d877de7113a615ae578664e16cb7718c79698d52075cd68766",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "rebuildTiming",
      "clampGoal",
      "lungeTarget",
      "rbRearGoal",
      "rbRearGoalContinuous",
      "initRbUnwrap",
      "updateRbUnwrap",
      "trackRbContinuous",
      "holdSupportLatched",
      "peeStageName",
      "actionStageName",
      "printPeeLiftLimit",
      "goalInsideSoftRange",
      "printConfigRangeHints",
      "actionConfigChecks",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+蛙跳1最终(2).txt",
    "class": "FrogJumpAction",
    "type": "FrogJump",
    "legacy_direction": true,
    "source_sha256": "dc84f08938c67ca80c79b826454eb48fb42e1d021e9c9f90b13d8e9862d3e3be",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "trackLeg",
      "lockLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "clampGoal",
      "sitGoal",
      "trackLegSit",
      "fjStallReset",
      "checkFjStall",
      "fjStallCheck",
      "enterFjSit",
      "enterFjPause",
      "beginKick",
      "kickAdcDir",
      "updateKickContinuousTravel",
      "controlKickLegClosedLoop",
      "stopSitForTest",
      "runSit",
      "runPause",
      "runKick",
      "fjStageName",
      "actionStageName",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+前进最终(2).txt",
    "class": "ForwardAction",
    "type": "Forward",
    "legacy_direction": true,
    "source_sha256": "aec901ee6a99aa726d8b09c0ea4d84c17a90975b4fb407a114c14dbe5338aa59",
    "migrated_functions": [
      "clampf",
      "rebuildTiming",
      "anatomicalOffset",
      "setState",
      "stateName",
      "beginWalk",
      "gaitHoldPWM",
      "holdPosition",
      "trackMoving",
      "runWalk",
      "actionConfigurationValid"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": []
  },
  {
    "source": "复位最终+倒立1最终(2).txt",
    "class": "HandstandAction",
    "type": "Handstand",
    "legacy_direction": true,
    "source_sha256": "1df5cfde361f78ae23178985c8b874c17206fb1d13b7efd77a044d11bdd9378c",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "lerpf",
      "smooth",
      "trackMoving",
      "trackLeg",
      "legError",
      "legDistanceTo",
      "legAt",
      "allLegsNear",
      "hsStageName",
      "actionStageName",
      "pounceGoal",
      "riseGoal",
      "waveMidGoal",
      "stageTarget",
      "trackLegHS",
      "resetStageLegCapture",
      "captureStageLeg",
      "stagePairCaptured",
      "legAtCenterCircular",
      "allLegsAtCenterCircular",
      "updateFrontContinuousADC",
      "trackFrontReturnContinuous",
      "checkStall",
      "stallReset",
      "stallCheck",
      "enterHSStage",
      "testStop",
      "runPounce",
      "runPause12",
      "runRise",
      "runRearBack",
      "runWave",
      "runReturn",
      "runSettle",
      "actionConfigurationValid",
      "printActionParameters",
      "beginAction",
      "runAction",
      "finishAction"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位over+后翻滚over(2).txt",
    "class": "BackRollAction",
    "type": "BackRoll",
    "legacy_direction": false,
    "source_sha256": "c295e5428660ca43d553793ef0595e9a307f0c582d1b43a350b82c543e2d1432",
    "migrated_functions": [
      "setState",
      "stateName",
      "clampf",
      "longAbs",
      "isGroupA",
      "bodyShift",
      "windupGoal",
      "flipGoal",
      "trajectoryDurationMs",
      "freezeActionDirections",
      "driveActionAdcDirection",
      "initRollAdc",
      "updateRollAdc",
      "stallReset",
      "stallCheck",
      "armMove",
      "theoreticalRollTarget",
      "trajectoryCommandWithLookahead",
      "rollMovePWM",
      "trackTheoryMove",
      "actionStageName",
      "outputCurrentStage",
      "holdForDisabledStage",
      "rollStageEnabled",
      "rollStageSwitchName",
      "enterRollStage",
      "stageFinished",
      "beginAction",
      "finishAction",
      "runAction",
      "actionConfigurationValid",
      "printActionParameters"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": [
      "structureParamsAdjustable: obsolete legacy UART parameter lock, replaced by unified buttons and validate"
    ]
  },
  {
    "source": "复位最终+右转最终(2).txt",
    "class": "TurnRightAction",
    "type": "TurnRight",
    "legacy_direction": true,
    "source_sha256": "15262a1c073c491cb3c2161dbbd9dada363924169cd0224520f43cc5aaa43847",
    "migrated_functions": [
      "clampf",
      "rebuildTiming",
      "smooth",
      "startPoseTarget",
      "turnOffset",
      "setState",
      "stateName",
      "beginTurn",
      "gaitHoldPWM",
      "stopGaitLeg",
      "slewPwmMagnitude",
      "commandGaitTarget",
      "holdCenter",
      "swayRightPose",
      "trackMoving",
      "runTurn",
      "actionConfigurationValid"
    ],
    "hash_basis": "original bytes",
    "removed_helpers": []
  }
]
````

## docs/mobile_test.md

````markdown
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
````

## docs/network_setup.md

````markdown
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
````

## docs/official_sources.md

````markdown
# 官方资料与方案评估
查阅日期2026-10-04；实际构建锁定Arduino-ESP32 3.3.2（ESP-IDF 5.5库），不是声称“所有3.x小版本”已测。当前latest网页用于能力和接口参考，版本源码用于编译验证。以下结论中适配取舍是工程判断，ADC/BLE实物噪声不是文档保证。

| 官方资料 | 提取结论及采用方式 |
|---|---|
| [S3 USB Serial/JTAG](https://docs.espressif.com/projects/esp-idf/en/v5.5/esp32s3/api-guides/usb-serial-jtag-console.html) | 原生USB固定占GPIO19/20，不能与nSLEEP同线工作；项目关闭CDC并使用UART |
| [S3 Bluetooth overview](https://docs.espressif.com/projects/esp-idf/en/v5.2/esp32s3/api-guides/bluetooth.html) | S3支持LE而不支持Classic；拒绝BluetoothSerial/SPP作为手机方案 |
| [Arduino BLE](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/ble.html)及[3.3.2 BLE UART](https://github.com/espressif/arduino-esp32/blob/3.3.2/libraries/BLE/examples/UART/UART.ino) | GATT外设/写回调/Notify/NUS UUID；代码使用内置BLE库，无第三方NimBLE依赖 |
| [S3 BLE](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-reference/bluetooth/bt_le.html)及[NimBLE host](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-reference/bluetooth/nimble/index.html) | NimBLE可作后续减资源实现，但本包不混用NimBLE和Bluedroid API；换栈需重新测试 |
| [Arduino Bluetooth API](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/bluetooth.html) | BluetoothSerial只适合有经典蓝牙硬件支持的目标，不能套用到S3 |
| [Arduino WiFi](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/wifi.html) | STA、hostname、模式、状态/重连；单独窗口而非动作中在线 |
| [S3 ADC oneshot](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-reference/peripherals/adc_oneshot.html) | ADC2与WiFi共用，驱动仲裁及超时读取限制；本工程按用户要求完全互斥，更严格。没有从这里推断“BLE任何电路都零噪声” |
| [ArduinoOTA 3.3.2 BasicOTA](https://github.com/espressif/arduino-esp32/blob/3.3.2/libraries/ArduinoOTA/examples/BasicOTA/BasicOTA.ino)及[ArduinoOTA实现](https://github.com/espressif/arduino-esp32/blob/3.3.2/libraries/ArduinoOTA/src/ArduinoOTA.cpp) | hostname/password/start/progress/end/error/handle；同步上传前释放、失败恢复计时；需双应用分区 |
| [OTA Web Update](https://docs.espressif.com/projects/arduino-esp32/en/latest/ota_web_update.html) | 首次串口、同网和IP发现的基本要求；本包使用ArduinoOTA，HTTP页面只发按钮，未实现Web上传固件 |
| [Espressif WebServer例程](https://github.com/espressif/arduino-esp32/tree/3.3.2/libraries/WebServer/examples) | HTTP局域网备选；为有界轮询本包使用NetworkServer增量解析，不用readString阻塞解析 |
| [IDF WebSocket例程](https://github.com/espressif/esp-idf/tree/master/examples/protocols/http_server/ws_echo_server) | 官方WebSocket实现可参考，但仍基于WiFi，不能满足本接线下运动中实时打断；当前实际交付HTTP |
| [S3 ESP-NOW](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-reference/network/esp_now.html) | 需要启动WiFi；适合ESP芯片间专用遥控，但冲突当前ADC2分时约束，普通手机也不是通用ESP-NOW发送端 |
| [RainMaker get started](https://rainmaker.espressif.com/docs/get-started.html) | 带配网/节点/云连接及控制链；本阶段一次本地手机测试没有必要引入云栈，持续WiFi也与动作分时矛盾（工程判断） |
| [S3 ESP-WIFI-MESH](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-reference/network/esp-wifi-mesh.html) | 基于WiFi多节点网络；单狗临时手机控制复杂度不合适，也不能绕开ADC2约束（工程判断） |
| [Nordic nRF Connect for Mobile](https://www.nordicsemi.com/Products/Development-tools/nRF-Connect-for-mobile)及[NUS](https://nrfconnectdocs.nordicsemi.com/ncs/latest/nrf/libraries/bluetooth/services/nus.html) | 可扫描/连接/写特征/通知；手机推荐先选Text单字符或Hex ASCII |
| [Chrome Web Bluetooth](https://developer.chrome.com/docs/capabilities/bluetooth) | 支持环境、GATT写/通知，安全来源和用户手势要求；不是任何手机浏览器都可用 |
| [BLE Terminal作者项目](https://github.com/kai-morich/SimpleBluetoothLeTerminal) | 支持自定义BLE串口profile的独立路径，必须选BLE/NUS；不能拿Classic SPP模式连接S3 |

本包推荐BLE+UART：有机会在WiFi关闭时保持即时输入。是否满足实物要求由B02/H05测试记录决定。WiFi HTTP、ESP-NOW、RainMaker和Mesh都不能直接满足“WiFi OFF期间手机实时打断”；以后若更换ADC接线或加外置ADC，应另建经过验证的并发网络方案。
````

## docs/parameters.md

````markdown
# 参数与状态词典
右侧声明是默认值/公式。ADC是12位计数，PWM为8位力度，方向数组均按LF/RF/LB/RB。动作段的墙钟和倍率时间不能混用。私有小写字段多数是运行缓存，禁止当成配置参数改。

## BackRollAction.h

| 名称 | 默认声明 | 含义、单位和调参影响 |
|---|---|---|
| `HEAD_SIGN` | `const int HEAD_SIGN[4] = {+1, -1, +1, -1};` | 朝头/朝尾的ADC符号，数组LF/RF/LB/RB；值只能±1，不随speedScale变化。 |
| `GAIT_DT_MAX_MS` | `const uint32_t GAIT_DT_MAX_MS = 40;` | 单次阶段dt裁剪上限（真实ms），避免卡顿后轨迹一次跳太远；随后乘speedScale，默认40。 |
| `target` | `float target[4] = {};` | 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。 |
| `BR_FIXED_ADC_RESPONSE_SIGN` | `const int8_t BR_FIXED_ADC_RESPONSE_SIGN[4] ={-1, +1, -1, +1};` | 动作固定响应符号±1，0才使用复位学习结果；默认值保留，不在动作中探测。 |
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
| `FR_FIXED_ADC_RESPONSE_SIGN` | `const int8_t FR_FIXED_ADC_RESPONSE_SIGN[4] ={-1, +1, -1, +1};` | 动作固定响应符号±1，0才使用复位学习结果；默认值保留，不在动作中探测。 |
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
````

## docs/reading_summary.md

````markdown
# 1. 阅读总结
本次读入1份任务书、1份最终复位代码及12份动作代码。源码中未找到跳舞文件；遥控器协议也未提供。完整代码逐函数阅读后，以《复位最终over(2).txt》作为唯一硬件、ADC和复位基准。输入文件的原始字节SHA256、函数清单在migration_manifest.json。

## 硬件及运动体系

| 项目 | 采用值 |
|---|---|
| 主控/驱动 | ESP32-S3，Arduino-ESP32 3.3.2验证；两块DRV8833 |
| 腿序 | 0 LF左前、1 RF右前、2 LB左后、3 RB右后 |
| IN1/IN2 | {4,5}、{6,7}、{15,16}、{17,18} |
| 电位器 | {14,13,12,11}，ADC2，12位0..4095 |
| nSLEEP | GPIO19；低=休眠释放，高=驱动使能 |
| 中位 | {1881,2763,2510,3050} |
| 基准方向 | SGN={-1,-1,-1,-1}，motorDir={+1,-1,+1,-1} |
| PWM | 20kHz，8位0..255；硬刹车双路255，释放双路0+nSLEEP低 |
| 调度 | 输入每loop轮询；运动tick=10ms |

旧动作中的motorDir与基准有差异：除前/后翻滚外，其余10份动作使用全-1。ActionSupport做入口符号换算，保持这些动作相同命令的实际电气PWM；统一复位始终使用基准映射。HEAD_SIGN和前/后翻滚固定响应方向逐文件保留，没有用自动学习改写动作映射。

## 复位体系
16次/腿采样，环形解包后两端各去2样本，均值归一化；接缝450/3645，跨缝最大1000、连续2批确认；正常步进上限300，大跳恢复距离1200/连续步700/2次确认。HOMING未确认方向时不恢复大跳，确认后要求期望方向。保留中位原始批候选紧急捕获。

每腿按圆环最短路径选择方向，半圈平手取+1；方向变化达到10 ADC后学习驱动响应。速度滤波系数0.35，动态刹车提前量40+2.50×速度、限制90..230；快PWM255，近区300/PWM200。越中位、到容差40、原始候选紧急捕获或提前刹车等捕获条件保持原顺序。最后硬刹车150ms，保持不主动回拉。归中墙钟上限5000ms，超时释放进入故障。

## 动作与时间
前进/后退四阶段步态，左/右转按本文件同侧/相位锁定策略，左右翻滚分阶段连续ADC跟踪，前/后翻滚理论轨迹与真实跟踪分离，打招呼/撒尿/倒立/蛙跳各保留独立状态机。完整阶段说明见actions.md。

前进、后退初始speedScale=1.9，左/右转=2.0，其余=1.0。前/后退dt裁剪40ms；左右转仍用未裁剪dt。大部分分段动作dt裁剪40ms后累加stageMs×speedScale，停顿、堵转窗口、超时按now差值计算。不能把所有“_MS”参数统一除以倍率。

## 关键风险和处理
1. WiFi、ADC2严格分时，采样和驱动都有第二道闸门；关闭无线必须确认WIFI_OFF。
2. 运动中WiFi不可通信，BLE/串口才承担打断；官方ADC2/WiFi仲裁描述不能当作本机可以同时采样的许可。
3. S3不支持经典蓝牙SPP，不能使用BluetoothSerial；采用BLE NUS写特征。
4. GPIO19与原生USB D−冲突，关闭USB CDC；必须使用UART桥/板载独立USB-UART接口。
5. 原文件若只告警或超时继续，本工程保留该行为，并未擅自改成自动停机；实机验证不能省略。
6. 原连续步态没有“结束”，为了版本队列默认一条指令执行一周期，之后统一复位。可用TOYDOG_GAIT_CYCLES=0恢复连续模式，此时同键队列会等到打断，见迁移风险。
7. 阶段测试保持不算动作完成，避免调度器立即复位破坏测试姿态；用q/b/s取消后再重发。
````

## docs/test_plan.md

````markdown
# 7. 测试计划与实际结果
## 已执行的软件检查
主机构建使用C++17、-fno-rtti、-fno-exceptions、-Wall -Wextra -Werror。运行`bash tests/run_native.sh`、`python3 tests/check_config.py`与`python3 tests/static_audit.py`可重跑。目标编译使用Espressif Arduino-ESP32 3.3.2、ESP32-S3、4MB双OTA槽、禁用USB CDC；最终大小和编译结果见build_report.md。

| 已执行项目 | 覆盖内容 |
|---|---|
| 版本/队列 | FakeAction Dance1→2→3循环，其他键索引独立、16条满拒绝，异键立即cancel+清队列 |
| 生命周期 | boot等待、Before/After归中；相邻边界共用一次复位；RELEASE持续1000 tick不自动归中 |
| 打断/无线门 | 等待WIFI_OFF期间不复位，上传时拒绝复位/动作，WiFi/PWM失败驱动/ADC双闸 |
| 上传输入隔离 | 上传期间事件丢弃、失败后30ms静默、时间戳/millis回绕；失败不意外启动旧指令 |
| 网络配置 | OTA/Telnet空密码在编译期被拒绝 |
| 时间 | connected/upload/disconnect预算、5分钟到期、重置及millis回绕 |
| 输入 | 30ms同键去抖、异键、紧急清旧缓冲、ASCII/二进制解析 |
| ADC参考 | 40,000候选与原滤波一致；接缝确认、大跳恢复、环形锚点 |
| 复位参考 | 20,000随机控制场景与原controlHomeLeg的输出/学习/刹车/捕获字段一致；1000ms上电等待、150ms最终刹车、5000ms超时释放 |
| 动作 | 12类默认validate、begin/update/cancel；电气方向代数；373函数及845初值核对 |

没有板子，下面均为待执行。BLE/WiFi射频、电机电流、真实机械姿态、无线成功/失败升级及遥控时延没有被“主机测试通过”代替。

## 上板验收表

| 编号 | 操作 | 合格标准/记录 |
|---|---|---|
| H01 | 先核对驱动接线、ADC供电、19脚用途、Flash容量；支撑机器狗第一次UART启动 | nSLEEP低起步，POWER_WAIT1000→HOMING→FINAL_BRAKE150→CENTER_HOLD；无主动回拉抖动 |
| H02 | 四腿分别跨0/4095、半圈、接近中位、故意反向响应 | 就近、学习方向正确，接缝不会跳反；用逻辑分析仪记录PWM及ADC |
| H03 | 12动作逐个执行，分别保留原基准视频对照 | 幅值/方向/阶段时间匹配；新统一末尾归中站立可接受；每类单独签字 |
| H04 | 同键以≥50ms连续3次；再在测试注册表放入3个真实已验证版本 | 本版本完整执行→归中→下一版本；version索引各键独立 |
| H05 | 每个动作的每个阶段中发异键；同时测试Before/After/boot归中中异键 | 首个处理事件立即刹车/取消，旧PWM不再续写；最新pending优先；记录BLE端到端P50/P95/最坏时延 |
| H06 | 发s、b、q各一次，等待10秒；stage开关关闭后再取消重启 | s始终低nSLEEP，b保持255，q归中；测试保持不会自动归中/开WiFi |
| H07 | OTA窗口p/n，运行中检测WiFi模式，上传中逻辑分析GPIO/PWM | 窗口ADC读次数0；运动时WiFi OFF；上传nSLEEP低且无PWM驱动/刹车唤醒 |
| N01 | 路由器开/关/换信号，连续失败 | 断线暂停预算，reconnect/begin退避日志正确、最终可恢复，密码不写日志 |
| N02 | 保持连接5分钟、断线2分钟、模拟长上传 | 只连接未上传时间计入；到期仅归中站一次、3秒后新窗口；默认不动作 |
| N03 | 连续至少20次小改固件OTA成功、错误密码、断网中断、映像过大 | 成功重启能复位并再发现；失败保留完整窗口；记录错误码/路由/供电 |
| N04 | 未认证Telnet尝试命令/日志、错误AUTH/超时/正确AUTH | 认证前无业务命令/日志、错/超时关闭；正确后可发按钮，动作会断网络 |
| N05 | 浏览器Basic认证，POST动作、动作中网页STOP、结束刷新 | 动作先202后关WiFi；网页动作中STOP不可达，BLE/串口可达 |
| B01 | Android/iOS nRF Connect逐键、TX通知、断开重连 | UUID/ASCII/Hex正确，BLE运动中保持连接，重连恢复广播 |
| B02 | 同供电同姿态测BLE开/关的ADC批噪声/原始样本，WiFi始终OFF | 记录每腿原始/批候选RMS、峰峰值、异常拒绝计数；不得只看一个p值就认定无影响 |
| F01 | PWM初始化/参数失败编译测试固件、断电位器/限时卡住腿 | 故障明确日志并按原策略处理；真正FAULT释放+恢复OTA可刷；告警继续策略经审批可接受 |
| F02 | 故意归中超时和动作总超时 | 归中FAULT释放；Frog原总超时满刹车等指令；Handstand/侧滚原只告警继续不得误判已停 |
| R01 | 外设接收器提供实际协议、CRC、重复帧/丢帧/长按 | IInputSource统一事件、去抖及最新指令优先，ISR不写PWM；量产版本需专项验收 |

建议先悬空、再低风险站立、最后下地翻滚/蛙跳，过程由原运动代码负责人观察与签字。不要用“编译无错误”判断电机方向已经实物正确。
````

## docs/web_bluetooth.html

````html
<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ToyDog BLE测试</title><style>body{font:18px sans-serif;max-width:800px;margin:30px auto;padding:16px}button{font-size:18px;padding:14px;margin:6px}#status{white-space:pre-wrap;background:#eef;padding:16px}</style><h1>ToyDog BLE测试</h1><p>在支持Web Bluetooth的安全来源中使用。单次点击发一个键；动作中可发异键打断。设备必须先完成上板验证。</p><button id="connect">连接ToyDog-S3</button><button id="disconnect">断开BLE</button><div id="buttons"></div><p id="status">待连接</p><script>
const service='6e400001-b5a3-f393-e0a9-e50e24dcca9e',rxid='6e400002-b5a3-f393-e0a9-e50e24dcca9e',txid='6e400003-b5a3-f393-e0a9-e50e24dcca9e';let device,rx;const status=document.querySelector('#status');
document.querySelector('#connect').onclick=async()=>{try{if(!navigator.bluetooth)throw Error('此浏览器不支持Web Bluetooth，请用nRF Connect');device=await navigator.bluetooth.requestDevice({filters:[{services:[service]}]});device.addEventListener('gattserverdisconnected',()=>{rx=null;status.textContent='BLE已断开，请重新连接'});const server=await device.gatt.connect();const s=await server.getPrimaryService(service);rx=await s.getCharacteristic(rxid);let tx=await s.getCharacteristic(txid);await tx.startNotifications();tx.addEventListener('characteristicvaluechanged',e=>status.textContent=new TextDecoder().decode(e.target.value));status.textContent='已连接，先点复位';}catch(e){status.textContent=String(e)}};
document.querySelector('#disconnect').onclick=()=>{if(device?.gatt.connected)device.gatt.disconnect()};
const keys=[['r','复位'],['w','前进'],['x','后退'],['l','左转'],['d','右转'],['L','左翻滚'],['R','右翻滚'],['f','前翻滚'],['k','后翻滚'],['g','打招呼'],['u','撒尿'],['h','倒立'],['j','蛙跳'],['q','停止后复位'],['b','保持刹车'],['s','释放'],['o','OTA']];for(const[c,label]of keys){let b=document.createElement('button');b.textContent=label;b.onclick=async()=>{try{if(!rx)throw Error('请先连接');await rx.writeValueWithResponse(new TextEncoder().encode(c));status.textContent='已发送 '+label;}catch(e){status.textContent=String(e)}};document.querySelector('#buttons').appendChild(b)}
</script></html>
````

## partitions.csv

````csv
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
#include "../hardware/HardwareAccess.h"
#include <cmath>
#include <algorithm>
using std::isfinite;
class ActionSupport : public IAction, protected HardwareAccess {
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
  void startLifecycle() {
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
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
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
  bool isTestHold() const override {
    return stageTestHold;
  }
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
  float BR_S1_A_SPAN_ADC = 100.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S1_B_SPAN_ADC = 600.0f;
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
  const uint32_t BR_AFTER_WINDUP_PAUSE_MS = 0;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_A = 2000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S2_SPAN_B = 2200.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S2_SPEED_A = 3500.0f, BR_S2_SPEED_B = 3500.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int BR_S2_MIN_PWM = 200, BR_S2_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int BR_S2_DEADBAND = 45;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int BR_S2_DECEL_ZONE_ADC = 280;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t BR_S2_MAX_MS = 2500;
  // 原动作参数，默认见声明；合法范围由validate约束，调参前核对使用它的轨迹/保护函数。
  float BR_S2_EXTRA_PUSH_A_ADC = 450.0f;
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
  const uint32_t BR_AFTER_FLIP_PUSH_PAUSE_MS = 0;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_A = 3000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float BR_S3_SPAN_B = 400.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float BR_S3_SPEED_A = 4500.0f, BR_S3_SPEED_B = 4500.0f;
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
  /** longAbs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long longAbs(long value) {
    return value < 0 ? -value : value;
  }
  /** isGroupA：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool isGroupA(int i) {
    return i == LEG_LF || i == LEG_RF;
  }
  /** bodyShift：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long bodyShift(int i, int bodyDir, long span) {
    return (long)HEAD_SIGN[i] * bodyDir * span;
  }
  /** windupGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long windupGoal(int i) {
    return CENTER[i] + bodyShift(i, isGroupA(i) ? BODY_TAIL : BODY_HEAD,
                                 lroundf(isGroupA(i) ? BR_S1_A_SPAN_ADC : BR_S1_B_SPAN_ADC));
  }
  /** flipGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long flipGoal(int i) {
    return CENTER[i] + bodyShift(i, isGroupA(i) ? BODY_HEAD : BODY_TAIL,
                                 lroundf(isGroupA(i) ? BR_S2_SPAN_A : BR_S2_SPAN_B));
  }
  /** trajectoryDurationMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float trajectoryDurationMs(long span, float speed) {
    return speed > 0.0f ? 1000.0f * (float)longAbs(span) / speed : 0.0f;
  }
  /** freezeActionDirections：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void freezeActionDirections() {
    for (int i = 0; i < 4; i++)
      actionAdcResponseSign[i] = BR_FIXED_ADC_RESPONSE_SIGN[i];
  }
  /** driveActionAdcDirection：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveActionAdcDirection(int i, int desiredAdcSign, int pwm) {
    if (desiredAdcSign == 0 || pwm <= 0 || actionAdcResponseSign[i] == 0) {
      brakeLeg(i);
      return;
    }
    int dir = desiredAdcSign > 0 ? +1 : -1;
    int command = dir * actionAdcResponseSign[i] * constrain(pwm, 0, MAX_PWM);
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = rollADC[i];
      stallFlag[i] = false;
    }
  }
  /** stallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (abs(electricalPWM[i]) < STALL_CHECK_PWM || stallT0[i] == 0) {
        stallT0[i] = now;
        stallAdc[i] = rollADC[i];
        continue;
      }
      if (now - stallT0[i] < STALL_WINDOW_MS)
        continue;
      if (longAbs(rollADC[i] - stallAdc[i]) < STALL_MOVE_MIN && !stallFlag[i]) {
        stallFlag[i] = true;
        if (Console.availableForWrite() >= 80)
          Console.printf("WARN stall leg=%d stage=%s; trajectory continues\n", i,
                         actionStageName());
      }
      stallT0[i] = now;
      stallAdc[i] = rollADC[i];
    }
  }
  /** armMove：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void armMove(int i, long from, long goal, int bodyDir) {
    rollMoveStart[i] = from;
    rollMoveGoal[i] = goal;
    rollMoveDir[i] = HEAD_SIGN[i] * bodyDir;
    actionTargetLocked[i] = goal == from;
    target[i] = (float)from;
  }
  /** theoreticalRollTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long theoreticalRollTarget(int i) {
    float phase = stageTrajectoryDurationMs > 0.0f
                      ? clampf(stageMs / stageTrajectoryDurationMs, 0.0f, 1.0f)
                      : 1.0f;
    return rollMoveStart[i] + lroundf((float)(rollMoveGoal[i] - rollMoveStart[i]) * phase);
  }
  /** trajectoryCommandWithLookahead：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long trajectoryCommandWithLookahead(long theory, long goal, int dir) {
    long command = theory + (long)dir * BR_TRAJECTORY_LOOKAHEAD_ADC;
    if ((goal - command) * (long)dir < 0)
      command = goal;
    return command;
  }
  /** rollMovePWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int rollMovePWM(long remaining, int approach, int maximum, int decel, int db) {
    if (remaining >= decel || decel <= db)
      return maximum;
    float phase = clampf((float)(remaining - db) / (float)(decel - db), 0.0f, 1.0f);
    return approach + lroundf((float)(maximum - approach) * phase);
  }
  /** trackTheoryMove：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackTheoryMove(int i, int minPwm, int maxPwm, int decel, int db, float kp) {
    int dir = rollMoveDir[i];
    long command = trajectoryCommandWithLookahead(theoreticalRollTarget(i), rollMoveGoal[i], dir);
    target[i] = (float)command;
    long finalRemaining = (rollMoveGoal[i] - rollADC[i]) * (long)dir;
    if (finalRemaining <= db)
      actionTargetLocked[i] = true;
    if (actionTargetLocked[i]) {
      brakeLeg(i);
      return;
    }
    long lag = (command - rollADC[i]) * (long)dir;
    long driveLag = std::max(lag, (long)db + 1L);
    int pwm = kp > 0.0f ? constrain((int)lroundf(kp * (float)driveLag), minPwm, maxPwm)
                        : rollMovePWM(driveLag, minPwm, maxPwm, decel, db);
    driveActionAdcDirection(i, dir, pwm);
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    if (stageTestHold)
      return "TEST_HOLD";
    switch (rStage) {
      case R_WINDUP:
        return "WINDUP";
      case R_WINDUP_PAUSE:
        return "WINDUP_PAUSE";
      case R_FLIP:
        return "FLIP";
      case R_FLIP_PUSH:
        return "FLIP_ADC_PUSH";
      case R_FLIP_PAUSE:
        return "FLIP_PAUSE";
      case R_PIVOT:
        return "PIVOT";
      default:
        return "DONE";
    }
  }
  /** outputCurrentStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void outputCurrentStage() {
    if (stageTestHold) {
      brakeAllHardware();
      return;
    }
    if (rStage == R_WINDUP_PAUSE || rStage == R_FLIP_PAUSE || rStage == R_DONE) {
      brakeAllHardware();
      return;
    }
    for (int i = 0; i < 4; i++) {
      switch (rStage) {
        case R_WINDUP:
          trackTheoryMove(i, BR_S1_MIN_PWM, BR_S1_MAX_PWM, 0,
                          isGroupA(i) ? BR_S1_DEADBAND_A : BR_S1_DEADBAND_B, BR_S1_KP);
          break;
        case R_FLIP:
          trackTheoryMove(i, BR_S2_MIN_PWM, BR_S2_MAX_PWM, BR_S2_DECEL_ZONE_ADC, BR_S2_DEADBAND,
                          0.0f);
          break;
        case R_FLIP_PUSH:
          trackTheoryMove(i, BR_S2_EXTRA_PUSH_MIN_PWM, BR_S2_EXTRA_PUSH_MAX_PWM,
                          BR_S2_EXTRA_PUSH_DECEL_ADC, BR_S2_EXTRA_PUSH_DB_ADC, 0.0f);
          break;
        case R_PIVOT:
          trackTheoryMove(i, BR_S3_MIN_PWM, BR_S3_MAX_PWM, BR_S3_DECEL_ZONE_ADC, BR_S3_DEADBAND,
                          0.0f);
          break;
        default:
          brakeLeg(i);
          break;
      }
    }
  }
  /** holdForDisabledStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdForDisabledStage(const char* name, uint32_t now) {
    stageTestHold = true;
    stageTestHoldName = name;

    rStage = R_DONE;
    brakeAllHardware();
    setState(ST_ACTION_DONE, now);
    if (Console.availableForWrite() >= 120)
      Console.printf(
          "TEST HOLD: %s disabled; brake255, no later stage/reset; enable and restart action "
          "button\n",
          name);
  }
  /** rollStageEnabled：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollStageEnabled(RollStage next) {
    switch (next) {
      case R_WINDUP:
        return STAGE1_ON;
      case R_FLIP:
        return STAGE2_ON;
      case R_FLIP_PUSH:
        return STAGE2_EXTRA_PUSH_ON;
      case R_PIVOT:
        return STAGE3_ON;
      default:
        return true;
    }
  }
  /** rollStageSwitchName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* rollStageSwitchName(RollStage next) {
    switch (next) {
      case R_WINDUP:
        return "STAGE1_ON / WINDUP";
      case R_FLIP:
        return "STAGE2_ON / FLIP";
      case R_FLIP_PUSH:
        return "STAGE2_EXTRA_PUSH_ON / FLIP_ADC_PUSH";
      case R_PIVOT:
        return "STAGE3_ON / PIVOT";
      default:
        return "STAGE";
    }
  }
  /** enterRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterRollStage(RollStage next, uint32_t now) {
    if (!rollStageEnabled(next)) {
      holdForDisabledStage(rollStageSwitchName(next), now);
      return;
    }
    long oldGoal[4];
    for (int i = 0; i < 4; i++)
      oldGoal[i] = rollMoveGoal[i];
    rStage = next;
    stageWallStart = now;
    stageMs = 0.0f;
    stageTrajectoryDurationMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++) {
      long from = oldGoal[i], goal = from;
      int bodyDir = BODY_TAIL;
      float speed = 4500.0f;
      switch (next) {
        case R_WINDUP:
          from = CENTER[i];
          goal = windupGoal(i);
          bodyDir = isGroupA(i) ? BODY_TAIL : BODY_HEAD;
          speed = isGroupA(i) ? BR_S1_SPEED_A : BR_S1_SPEED_B;
          break;
        case R_FLIP:
          goal = flipGoal(i);
          bodyDir = isGroupA(i) ? BODY_HEAD : BODY_TAIL;
          speed = isGroupA(i) ? BR_S2_SPEED_A : BR_S2_SPEED_B;
          break;
        case R_FLIP_PUSH:
          bodyDir = isGroupA(i) ? BODY_HEAD : BODY_TAIL;
          goal = from +
                 bodyShift(i, bodyDir,
                           lroundf(isGroupA(i) ? BR_S2_EXTRA_PUSH_A_ADC : BR_S2_EXTRA_PUSH_B_ADC));
          speed = isGroupA(i) ? BR_S2_EXTRA_PUSH_SPEED_A : BR_S2_EXTRA_PUSH_SPEED_B;
          break;
        case R_PIVOT:
          goal = from + bodyShift(i, BODY_TAIL, lroundf(isGroupA(i) ? BR_S3_SPAN_A : BR_S3_SPAN_B));
          speed = isGroupA(i) ? BR_S3_SPEED_A : BR_S3_SPEED_B;
          break;
        default:
          continue;
      }
      armMove(i, from, goal, bodyDir);
      stageTrajectoryDurationMs =
          std::max(stageTrajectoryDurationMs, trajectoryDurationMs(goal - from, speed));
    }
    outputCurrentStage();
    if (Console.availableForWrite() >= 100)
      Console.printf("BACKROLL stage=%s theory=%.0fms scale=%.2f\n", actionStageName(),
                     stageTrajectoryDurationMs, speedScale);
  }
  /** stageFinished：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stageFinished(uint32_t now, uint32_t maxMs) {
    if (stageMs >= stageTrajectoryDurationMs)
      return true;
    if (now - stageWallStart < maxMs)
      return false;
    if (Console.availableForWrite() >= 100)
      Console.printf("WARN %s wall timeout: continue next stage\n", actionStageName());
    return true;
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    stageTestHold = false;
    stageTestHoldName = "";
    hw.motor.wake();
    freezeActionDirections();
    initRollAdc();
    for (int i = 0; i < 4; i++)
      rollMoveGoal[i] = CENTER[i];
    setState(ST_ACTING, now);
    enterRollStage(R_WINDUP, now);
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    if (trailingReset && !STAGE4_ON) {
      holdForDisabledStage("STAGE4_ON / FINAL_RESET", millis());
      return;
    }
    rStage = R_DONE;
    rollUnwrapReady = false;
    stallReset();
    if (trailingReset) {
      markFinished();
      return;
    }
    brakeAllHardware();
    setState(ST_ACTION_DONE, millis());
    markFinished();
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    if (stageTestHold) {
      brakeAllHardware();
      return;
    }
    stageMs += (float)std::min(dt, GAIT_DT_MAX_MS) * speedScale;
    updateRollAdc();
    outputCurrentStage();
    stallCheck(now);
    switch (rStage) {
      case R_WINDUP:
        if (stageFinished(now, BR_S1_MAX_MS))
          enterRollStage(BR_AFTER_WINDUP_PAUSE_MS > 0 ? R_WINDUP_PAUSE : R_FLIP, now);
        break;
      case R_WINDUP_PAUSE:
        if (now - stageWallStart >= BR_AFTER_WINDUP_PAUSE_MS)
          enterRollStage(R_FLIP, now);
        break;
      case R_FLIP:
        if (stageFinished(now, BR_S2_MAX_MS)) {
          if (BR_S2_EXTRA_PUSH_A_ADC > 0.0f || BR_S2_EXTRA_PUSH_B_ADC > 0.0f)
            enterRollStage(R_FLIP_PUSH, now);
          else
            enterRollStage(BR_AFTER_FLIP_PUSH_PAUSE_MS > 0 ? R_FLIP_PAUSE : R_PIVOT, now);
        }
        break;
      case R_FLIP_PUSH: {
        bool allLocked = true;
        for (int i = 0; i < 4; i++)
          allLocked = allLocked && actionTargetLocked[i];
        bool timeout = now - stageWallStart >= BR_S2_EXTRA_PUSH_MAX_MS;
        if (timeout && !allLocked && Console.availableForWrite() >= 100)
          Console.println(
              "WARN FLIP_ADC_PUSH timeout: continue PIVOT without claiming ADC reached");
        if (allLocked || timeout)
          enterRollStage(BR_AFTER_FLIP_PUSH_PAUSE_MS > 0 ? R_FLIP_PAUSE : R_PIVOT, now);
      } break;
      case R_FLIP_PAUSE:
        if (now - stageWallStart >= BR_AFTER_FLIP_PUSH_PAUSE_MS)
          enterRollStage(R_PIVOT, now);
        break;
      case R_PIVOT:
        if (stageFinished(now, BR_S3_MAX_MS))
          finishAction(true);
        break;
      case R_DONE:
        break;
    }
  }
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    if (state != ST_ACTING) {
      Console.printf(
          "STAGE switches: S1=%d S2=%d S2_EXTRA=%d S3=%d S4_RESET=%d | testHold=%d blocked=%s\n",
          STAGE1_ON, STAGE2_ON, STAGE2_EXTRA_PUSH_ON, STAGE3_ON, STAGE4_ON, stageTestHold,
          stageTestHoldName);
    }
    if (state == ST_ACTING) {
      if (Console.availableForWrite() >= 100)
        Console.printf("BACKROLL stage=%s scale=%.2f theory=%.0f/%.0fms\n", actionStageName(),
                       speedScale, stageMs, stageTrajectoryDurationMs);
      return;
    }
    Console.printf("BACKROLL response=%d,%d,%d,%d | scale=%.2f | lookahead=%d ADC\n",
                   BR_FIXED_ADC_RESPONSE_SIGN[0], BR_FIXED_ADC_RESPONSE_SIGN[1],
                   BR_FIXED_ADC_RESPONSE_SIGN[2], BR_FIXED_ADC_RESPONSE_SIGN[3], speedScale,
                   BR_TRAJECTORY_LOOKAHEAD_ADC);
    Console.printf(
        "S1 front-tail=%.0f rear-head=%.0f ADC | pwm=%d..%d | speedA=%.0f speedB=%.0f | "
        "pause=%lums\n",
        BR_S1_A_SPAN_ADC, BR_S1_B_SPAN_ADC, BR_S1_MIN_PWM, BR_S1_MAX_PWM, BR_S1_SPEED_A,
        BR_S1_SPEED_B, (unsigned long)BR_AFTER_WINDUP_PAUSE_MS);
    Console.printf(
        "S2 center offsets front-head=%.0f rear-tail=%.0f ADC | pwm=%d..%d | speedA=%.0f "
        "speedB=%.0f\n",
        BR_S2_SPAN_A, BR_S2_SPAN_B, BR_S2_MIN_PWM, BR_S2_MAX_PWM, BR_S2_SPEED_A, BR_S2_SPEED_B);
    Console.printf(
        "S2 extra ADC push front=%.0f rear=%.0f (front head/rear tail) | pwm=%d..%d | "
        "pause=%lums\n",
        BR_S2_EXTRA_PUSH_A_ADC, BR_S2_EXTRA_PUSH_B_ADC, BR_S2_EXTRA_PUSH_MIN_PWM,
        BR_S2_EXTRA_PUSH_MAX_PWM, (unsigned long)BR_AFTER_FLIP_PUSH_PAUSE_MS);
    Console.printf(
        "S3 tail strokes front=%.0f rear=%.0f ADC | pwm=%d..%d | speedA=%.0f speedB=%.0f\n",
        BR_S3_SPAN_A, BR_S3_SPAN_B, BR_S3_MIN_PWM, BR_S3_MAX_PWM, BR_S3_SPEED_A, BR_S3_SPEED_B);
    Console.println(
        "No position pullback/probing/stall-arrived; same-pair theory phase; final reset=nearest "
        "all four");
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
    travelledPhaseMs += float(std::min(dt, GAIT_DT_MAX_MS)) * speedScale;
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
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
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
    travelledPhaseMs += float(std::min(dt, GAIT_DT_MAX_MS)) * speedScale;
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
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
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
/** FrogJumpAction：蛙跳动作；参数值和阶段公式从 复位最终+蛙跳1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
#include "../app/ActionPolicy.h"
class FrogJumpAction final : public ActionSupport {
 public:
  explicit FrogJumpAction(Hardware& hardware) : ActionSupport(hardware, true) {}
  const char* name() const override {
    return "蛙跳";
  }
  ActionType type() const override {
    return ActionType::FrogJump;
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
    if (state == ST_MANUAL_BRAKE) {
      fault = true;
      finished = true;
    }
  }
  /** 输出本动作实际参数/时间计划，不改变PWM，日志缓存可丢弃。 */
  void printParameters() override {
    printActionParameters();
  }
  const char* phase() override {
    return state == ST_MANUAL_BRAKE ? "TIMEOUT-BRAKE" : actionStageName();
  }
  bool isTestHold() const override {
    return testHold || state == ST_MANUAL_BRAKE;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    fjStageMs = 0;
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
    ST_MANUAL_BRAKE,
    ST_FAULT
  };
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float target[4] = {};

  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t actionStartWall = 0;
  // 阶段枚举；动作不调用公共复位。
  enum FjStage { FJ_SIT, FJ_S12_PAUSE, FJ_KICK, FJ_DONE };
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
  const float LOCK_KP = 3.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MIN_PWM = 120;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int LOCK_MAX_PWM = 255;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t ACTION_RUN_MS = 0;
  // 本动作独立速度倍率；默认见右侧，调大缩短轨迹时间，墙钟超时/停顿不自动缩短；范围见validate。
  float speedScale = 1.0f;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MIN = 0;
  // 12位ADC目标软限位0..4095；仅校验，不改变原驱动公式，不受speedScale影响。
  const int SOFT_ADC_MAX = 4095;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const float MAX_SPAN_ADC = 2000.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float MAX_SPEED_ADC_S = 100000.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float FJ_S1_REAR_SPAN_ADC = 610.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float FJ_S1_SPEED = 5000.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S1_KP = 1.4f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S1_MIN_PWM = 230, FJ_S1_MAX_PWM = 255;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FJ_S1_DEADBAND = 60;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  const int FJ_S1_STALL_MIN_TRAVEL_ADC = 500;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FJ_S1_STALL_MAX_GOAL_ERROR_ADC = 350;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FJ_S1_MAX_MS = 1500;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t FJ_S12_PAUSE_MS = 80;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int FJ_S2_REAR_TARGET_TRAVEL_ADC = 1200;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  int FJ_S2_FRONT_TARGET_TRAVEL_ADC = 1300;
  // ADC停止/捕获容差，非负且小于该段行程；调大更早停，调小更精确但易抖；不随speedScale变。
  const int FJ_S2_KICK_DEADBAND = 35;
  // ADC分区/提前量/校验边界；默认见声明，调大改变捕获/减速时机或允许范围；不直接受speedScale影响。
  const int FJ_S2_WRONG_WAY_LIMIT_ADC = 120;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S2_REAR_KP = 0.45f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_REAR_MIN_PWM = 150;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_REAR_PWM = 240;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float FJ_S2_FRONT_KP = 0.50f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int FJ_S2_FRONT_MIN_PWM = 140;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  int FJ_S2_FRONT_PWM = 230;
  // 毫秒参数，默认/公式见声明；用于阶段规划时才受speedScale影响，详细使用位置见参数词典。
  uint32_t FJ_S2_REAR_MS = 1000;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  uint32_t FJ_S2_FRONT_MS = 800;
  // 毫秒参数；本段墙钟或轨迹用途见调用处及时间词典，不能统一除以speedScale；调大延长对应段。
  const uint32_t FJ_S2_FRONT_DELAY_MS = 30;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  uint32_t FJ_S2_REAR_HOLD_MS = 480;
  // 真实墙钟毫秒阈值；不随speedScale变，调大延长停顿/保护等待；范围和用途见validate及调用处。
  const uint32_t FJ_TOTAL_MAX_MS = 4500;
  // 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。
  const bool FJ_TIMEOUT_ABORT = false;
  // 保护策略开关；false/true语义见对应if，保留原告警/中止选择；更改会改变实测安全行为。
  const bool FJ_STALL_ABORT = false;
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
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  FjStage fjStage = FJ_DONE;
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool testHold = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjStageWallStart = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float fjStageMs = 0.0f;
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int fjMoveStartADC[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  float fjMoveDurMs[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjMoveGoal[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool fjArrived[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjLockGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  float fjHoldGoal[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int fjKickLastRawADC[4] = {};
  // 运行时位置/目标缓存；环形解包累计量可超出0..4095，begin按本次实测位置初始化。
  int32_t fjKickTravelADC[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool fjKickLegDone[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjKickLegStartWall[4] = {};
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  bool fjFrontTravelStarted = false;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjKickAllDoneWall = 0;
  // 运行时计时缓存；墙钟用uint32_t差值，阶段时钟由update累加；begin/cancel重置推进状态。
  uint32_t fjStallT0[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  int fjStallAdc[4] = {};
  // 运行时锁定/到达/测试标志；只在本动作内使用，下次begin重新初始化。
  bool fjStallFlag[4] = {};
  // 本动作运行缓存；不与其他动作共享，不作为全局调参值。
  bool fjStallThisTick[4] = {};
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
        return "FAULT";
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
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** clampGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampGoal(float goal) {
    return clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
  }
  /** sitGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float sitGoal(int i) {
    return clampGoal((float)CENTER[i] + HEAD_SIGN[i] * FJ_S1_REAR_SPAN_ADC);
  }
  /** trackLegSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegSit(int i, float goal) {
    goal = clampGoal(goal);
    target[i] = goal;
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)FJ_S1_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(FJ_S1_KP * fabsf(error)), FJ_S1_MIN_PWM, FJ_S1_MAX_PWM);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** fjStallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void fjStallReset() {
    for (int i = 0; i < 4; i++) {
      fjStallT0[i] = 0;
      fjStallAdc[i] = 0;
      fjStallFlag[i] = false;
      fjStallThisTick[i] = false;
    }
  }
  /** checkFjStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkFjStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
      return false;
    }
    if (fjStallT0[i] == 0) {
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
      return false;
    }
    if (now - fjStallT0[i] >= STALL_WINDOW_MS) {
      if (abs(adc[i] - fjStallAdc[i]) < STALL_MOVE_MIN)
        return true;
      fjStallT0[i] = now;
      fjStallAdc[i] = adc[i];
    }
    return false;
  }
  /** fjStallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void fjStallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      fjStallThisTick[i] = checkFjStall(i, now);
      if (fjStallThisTick[i] && !fjStallFlag[i]) {
        fjStallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d adc=%d)\n", i, electricalPWM[i], adc[i]);
      }
    }
  }
  /** enterFjSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterFjSit(uint32_t now) {
    fjStage = FJ_SIT;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    for (int i = 0; i < 4; i++) {
      fjMoveStartADC[i] = adc[i];
      fjMoveGoal[i] = (float)adc[i];
      fjMoveDurMs[i] = 0.0f;
      fjArrived[i] = false;
      fjLockGoal[i] = (float)adc[i];
    }
    for (int i = 2; i < 4; i++) {
      fjMoveGoal[i] = sitGoal(i);
      float span = fabsf(fjMoveGoal[i] - (float)fjMoveStartADC[i]);
      fjMoveDurMs[i] = FJ_S1_SPEED > 0.0f ? 1000.0f * span / FJ_S1_SPEED : 0.0f;
    }
    Console.printf(
        "ACTION stage: SIT rear legs head-side span=%.0f ADC, front legs lock at center\n",
        FJ_S1_REAR_SPAN_ADC);
    Console.printf("SIT goals: LB=%d RB=%d speed=%.0f(ADC/s) dur=%.0fms(base) wallMax=%lums\n",
                   (int)fjMoveGoal[2], (int)fjMoveGoal[3], FJ_S1_SPEED, fjMoveDurMs[2],
                   (unsigned long)FJ_S1_MAX_MS);
  }
  /** enterFjPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterFjPause(uint32_t now) {
    fjStage = FJ_S12_PAUSE;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    for (int i = 2; i < 4; i++) {
      if (!fjArrived[i])
        fjLockGoal[i] = (float)adc[i];
    }
    for (int i = 0; i < 2; i++) {
      fjLockGoal[i] = (float)CENTER[i];
    }
    brakeAllHardware();
    Console.printf("ACTION stage: PAUSE %lums (four legs locked, wall clock)\n",
                   (unsigned long)FJ_S12_PAUSE_MS);
  }
  /** beginKick：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginKick(uint32_t now) {
    fjStage = FJ_KICK;
    fjStageWallStart = now;
    fjStageMs = 0.0f;
    fjStallReset();
    fjFrontTravelStarted = false;
    fjKickAllDoneWall = 0;
    for (int i = 0; i < 4; i++) {
      fjKickLastRawADC[i] = adcBatchCandidate[i];
      fjKickTravelADC[i] = 0;
      fjKickLegDone[i] = false;
      fjKickLegStartWall[i] = (i < 2) ? 0 : now;
    }
    brakeAllHardware();
    Console.printf(
        "ACTION stage: KICK ADC closed-loop rear target=%d db=%d pwm=%d..%d max=%lums | front "
        "target=%d delay=%lums pwm=%d..%d max=%lums\n",
        FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_KICK_DEADBAND, FJ_S2_REAR_MIN_PWM, FJ_S2_REAR_PWM,
        (unsigned long)FJ_S2_REAR_MS, FJ_S2_FRONT_TARGET_TRAVEL_ADC,
        (unsigned long)FJ_S2_FRONT_DELAY_MS, FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM,
        (unsigned long)FJ_S2_FRONT_MS);
  }
  /** kickAdcDir：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int kickAdcDir(int i) {
    return (i < 2) ? HEAD_SIGN[i] : -HEAD_SIGN[i];
  }
  /** updateKickContinuousTravel：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateKickContinuousTravel() {
    for (int i = 0; i < 4; i++) {
      if (i < 2 && !fjFrontTravelStarted)
        continue;
      int raw = adcBatchCandidate[i];
      int delta = circularSignedDelta(raw, fjKickLastRawADC[i]);
      fjKickLastRawADC[i] = raw;
      if (abs(delta) <= ADC_RECOVERY_MAX_STEP) {
        fjKickTravelADC[i] += (int32_t)(kickAdcDir(i) * delta);
      }
    }
  }
  /** controlKickLegClosedLoop：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void controlKickLegClosedLoop(int i, int targetTravel, float kp, int minPwm, int maxPwm,
                                uint32_t maxMs, uint32_t now, const char* tag) {
    if (fjKickLegDone[i]) {
      brakeLeg(i);
      return;
    }
    int32_t travel = fjKickTravelADC[i];
    int32_t remaining = (int32_t)targetTravel - travel;
    if (travel <= -(int32_t)FJ_S2_WRONG_WAY_LIMIT_ADC) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("WARN: KICK %s ch%d wrong-way travel=%ld, hard brake\n", tag, i, (long)travel);
      return;
    }
    if (remaining <= (int32_t)FJ_S2_KICK_DEADBAND) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("KICK %s ch%d arrived travel=%ld target=%d remain=%ld @%lums\n", tag, i,
                     (long)travel, targetTravel, (long)remaining,
                     (unsigned long)(now - fjStageWallStart));
      return;
    }
    if (now - fjKickLegStartWall[i] >= maxMs) {
      fjKickLegDone[i] = true;
      brakeLeg(i);
      Console.printf("WARN: KICK %s ch%d ADC target timeout travel=%ld target=%d, hard brake\n",
                     tag, i, (long)travel, targetTravel);
      return;
    }
    int pwm = constrain((int)lroundf(kp * (float)remaining), minPwm, maxPwm);
    driveADC(i, kickAdcDir(i) * pwm);
  }
  /** stopSitForTest：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stopSitForTest(uint32_t now) {
    testHold = true;
    fjStage = FJ_DONE;
    fjStageWallStart = now;
    fjStallReset();
    fjHoldGoal[0] = (float)CENTER[0];
    fjHoldGoal[1] = (float)CENTER[1];
    fjHoldGoal[2] = fjArrived[2] ? fjLockGoal[2] : (float)adc[2];
    fjHoldGoal[3] = fjArrived[3] ? fjLockGoal[3] : (float)adc[3];
    brakeAllHardware();
    Console.println(
        "TEST STOP: switch 2 is off; hold sit pose (p reads ADC, send same action after cancelling "
        "to retry)");
    printPosition("TEST STOP");
  }
  /** runSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSit(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    for (int i = 2; i < 4; i++) {
      if (fjArrived[i]) {
        brakeLeg(i);
        continue;
      }
      int traveled = std::max(0, HEAD_SIGN[i] * circularSignedDelta(adc[i], fjMoveStartADC[i]));
      int goalError = (int)fabsf(fjMoveGoal[i] - (float)adc[i]);
      if (fjStallThisTick[i] && traveled >= FJ_S1_STALL_MIN_TRAVEL_ADC &&
          goalError <= FJ_S1_STALL_MAX_GOAL_ERROR_ADC) {
        fjArrived[i] = true;
        fjLockGoal[i] = (float)adc[i];
        brakeLeg(i);
        Console.printf("SIT ch%d knee grounded: travel=%d goalErr=%d @%lums\n", i, traveled,
                       goalError, (unsigned long)(now - fjStageWallStart));
        continue;
      }
      float t = fjMoveDurMs[i] > 0.0f ? clampf(fjStageMs / fjMoveDurMs[i], 0.0f, 1.0f) : 1.0f;
      float goal = (float)fjMoveStartADC[i] + (fjMoveGoal[i] - (float)fjMoveStartADC[i]) * t;
      trackLegSit(i, goal);
      if ((int)fabsf(fjMoveGoal[i] - (float)adc[i]) <= FJ_S1_DEADBAND) {
        fjArrived[i] = true;
        fjLockGoal[i] = fjMoveGoal[i];
        brakeLeg(i);
        Console.printf("SIT arrived ch%d goal=%d t=%lums\n", i, (int)fjMoveGoal[i],
                       (unsigned long)(now - fjStageWallStart));
      }
    }
    if (fjArrived[2] && fjArrived[3]) {
      if (!STAGE2_ON) {
        stopSitForTest(now);
        return;
      }
      Console.println("SIT done: rear legs seated, go PAUSE in the same tick");
      enterFjPause(now);
      return;
    }
    if (now - fjStageWallStart >= FJ_S1_MAX_MS) {
      if (FJ_TIMEOUT_ABORT) {
        enterFault("SIT ADC target timeout");
        return;
      }
      if (!STAGE2_ON) {
        stopSitForTest(now);
        return;
      }
      Console.println("WARN: SIT timeout, force PAUSE");
      enterFjPause(now);
    }
  }
  /** runPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPause(uint32_t now) {
    brakeAllHardware();
    if (now - fjStageWallStart >= FJ_S12_PAUSE_MS) {
      beginKick(now);
      Console.println("PAUSE done: rear kick starts now; front starts after configured delay");
    }
  }
  /** runKick：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runKick(uint32_t now) {
    uint32_t t = now - fjStageWallStart;
    if (!fjFrontTravelStarted && t >= FJ_S2_FRONT_DELAY_MS) {
      fjFrontTravelStarted = true;
      for (int i = 0; i < 2; i++) {
        fjKickLastRawADC[i] = adcBatchCandidate[i];
        fjKickTravelADC[i] = 0;
        fjKickLegStartWall[i] = now;
      }
      Console.printf("KICK front ADC closed-loop starts @%lums\n", (unsigned long)t);
    }
    updateKickContinuousTravel();
    for (int i = 2; i < 4; i++) {
      controlKickLegClosedLoop(i, FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_REAR_KP, FJ_S2_REAR_MIN_PWM,
                               FJ_S2_REAR_PWM, FJ_S2_REAR_MS, now, "REAR");
    }
    if (!fjFrontTravelStarted) {
      brakeLeg(0);
      brakeLeg(1);
    } else {
      for (int i = 0; i < 2; i++) {
        controlKickLegClosedLoop(i, FJ_S2_FRONT_TARGET_TRAVEL_ADC, FJ_S2_FRONT_KP,
                                 FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM, FJ_S2_FRONT_MS, now,
                                 "FRONT");
      }
    }
    bool allDone = fjKickLegDone[0] && fjKickLegDone[1] && fjKickLegDone[2] && fjKickLegDone[3];
    if (!allDone)
      return;
    brakeAllHardware();
    if (fjKickAllDoneWall == 0) {
      fjKickAllDoneWall = now;
      Console.printf("KICK all legs stopped; hard-brake hold %lums\n",
                     (unsigned long)FJ_S2_REAR_HOLD_MS);
    }
    if (now - fjKickAllDoneWall >= FJ_S2_REAR_HOLD_MS) {
      Console.println("KICK done: final nearest-path homing now");
      finishAction(true);
    }
  }
  /** fjStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* fjStageName() {
    if (testHold)
      return "TEST-HOLD";
    switch (fjStage) {
      case FJ_SIT:
        return "SIT";
      case FJ_S12_PAUSE:
        return "PAUSE";
      case FJ_KICK:
        return "KICK";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return fjStageName();
  }
  /** actionConfigurationValid：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool actionConfigurationValid() {
    for (int i = 0; i < 4; i++) {
      if (HEAD_SIGN[i] != 1 && HEAD_SIGN[i] != -1)
        return false;
      if (CENTER[i] < SOFT_ADC_MIN || CENTER[i] > SOFT_ADC_MAX)
        return false;
    }
    if (!isfinite(FJ_S1_REAR_SPAN_ADC) || FJ_S1_REAR_SPAN_ADC < 200.0f ||
        FJ_S1_REAR_SPAN_ADC > 1600.0f)
      return false;
    if (!isfinite(FJ_S1_SPEED) || FJ_S1_SPEED <= 0.0f || FJ_S1_SPEED > MAX_SPEED_ADC_S)
      return false;
    if (FJ_S1_DEADBAND < 1 || FJ_S1_DEADBAND >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_STALL_MIN_TRAVEL_ADC < 0 || FJ_S1_STALL_MIN_TRAVEL_ADC >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_STALL_MAX_GOAL_ERROR_ADC < FJ_S1_DEADBAND ||
        FJ_S1_STALL_MAX_GOAL_ERROR_ADC >= (int)FJ_S1_REAR_SPAN_ADC)
      return false;
    if (FJ_S1_KP <= 0.0f || FJ_S1_MIN_PWM <= 0 || FJ_S1_MIN_PWM > FJ_S1_MAX_PWM ||
        FJ_S1_MAX_PWM > MAX_PWM)
      return false;
    if (FJ_S1_MAX_MS < 200 || FJ_S1_MAX_MS > 5000)
      return false;
    if (FJ_S12_PAUSE_MS > 1000)
      return false;
    if (!isfinite(FJ_S2_REAR_KP) || FJ_S2_REAR_KP <= 0.0f || FJ_S2_REAR_MIN_PWM <= 0 ||
        FJ_S2_REAR_MIN_PWM > FJ_S2_REAR_PWM || FJ_S2_REAR_PWM > MAX_PWM)
      return false;
    if (FJ_S2_REAR_MS < 50 || FJ_S2_REAR_MS > 3000)
      return false;
    if (FJ_S2_REAR_HOLD_MS > 1000)
      return false;
    if (FJ_S2_FRONT_MS < 50 || FJ_S2_FRONT_MS > 3000)
      return false;
    if (FJ_S2_FRONT_DELAY_MS > 1000)
      return false;
    if (!isfinite(FJ_S2_FRONT_KP) || FJ_S2_FRONT_KP <= 0.0f || FJ_S2_FRONT_MIN_PWM <= 0 ||
        FJ_S2_FRONT_MIN_PWM > FJ_S2_FRONT_PWM || FJ_S2_FRONT_PWM > MAX_PWM)
      return false;
    if (FJ_S2_REAR_TARGET_TRAVEL_ADC <= FJ_S2_KICK_DEADBAND ||
        FJ_S2_REAR_TARGET_TRAVEL_ADC >= ADC_PERIOD / 2 ||
        FJ_S2_FRONT_TARGET_TRAVEL_ADC <= FJ_S2_KICK_DEADBAND ||
        FJ_S2_FRONT_TARGET_TRAVEL_ADC >= ADC_PERIOD / 2 || FJ_S2_KICK_DEADBAND < 1 ||
        FJ_S2_KICK_DEADBAND > 300 || FJ_S2_WRONG_WAY_LIMIT_ADC <= 0 ||
        FJ_S2_WRONG_WAY_LIMIT_ADC > 500)
      return false;
    if (FJ_TOTAL_MAX_MS < 2000 || FJ_TOTAL_MAX_MS > 30000)
      return false;
    uint32_t kickWorstMs = std::max(FJ_S2_REAR_MS, FJ_S2_FRONT_DELAY_MS + FJ_S2_FRONT_MS);
    if (FJ_S1_MAX_MS + FJ_S12_PAUSE_MS + kickWorstMs + FJ_S2_REAR_HOLD_MS >= FJ_TOTAL_MAX_MS)
      return false;
    if (speedScale < 0.05f || speedScale > 5.0f || !isfinite(speedScale))
      return false;
    if (STALL_WINDOW_MS < 50 || STALL_WINDOW_MS > 1000)
      return false;
    if (STALL_MOVE_MIN < 0 || STALL_CHECK_PWM < 0 || STALL_CHECK_PWM > MAX_PWM)
      return false;
    if (LOCK_DEADBAND < 0 || LOCK_KP <= 0.0f || LOCK_MIN_PWM <= 0 || LOCK_MIN_PWM > LOCK_MAX_PWM ||
        LOCK_MAX_PWM > MAX_PWM)
      return false;
    if (SOFT_ADC_MIN < 0 || SOFT_ADC_MAX >= ADC_PERIOD || SOFT_ADC_MIN >= SOFT_ADC_MAX)
      return false;
    if (MAX_SPAN_ADC <= 0.0f || MAX_SPAN_ADC >= (float)ADC_PERIOD)
      return false;
    for (int i = 2; i < 4; i++) {
      float goal = sitGoal(i);
      if (goal < (float)SOFT_ADC_MIN || goal > (float)SOFT_ADC_MAX)
        return false;
    }
    return true;
  }
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION sit: rearSpan=%.0f ADC(~%.0f deg @13.3ADC/deg) kp=%.2f pwm=%d..%d db=%d "
        "wallMax=%lums\n",
        FJ_S1_REAR_SPAN_ADC, FJ_S1_REAR_SPAN_ADC / 13.3f, FJ_S1_KP, FJ_S1_MIN_PWM, FJ_S1_MAX_PWM,
        FJ_S1_DEADBAND, (unsigned long)FJ_S1_MAX_MS);
    Console.printf(
        "ACTION sit goals: LB=%d RB=%d (calibrate until the knee just touches ground) speed=%.0f "
        "dur@scale=%.0fms\n",
        (int)sitGoal(2), (int)sitGoal(3), FJ_S1_SPEED,
        speedScale > 0.0f ? 1000.0f * FJ_S1_REAR_SPAN_ADC / FJ_S1_SPEED / speedScale : 0.0f);
    Console.printf("ACTION pause: %lums (wall clock, four legs locked at sit pose)\n",
                   (unsigned long)FJ_S12_PAUSE_MS);
    Console.printf(
        "ACTION kick ADC loop: rear target=%d kp=%.2f pwm=%d..%d db=%d max=%lums | front target=%d "
        "kp=%.2f delay=%lums pwm=%d..%d max=%lums\n",
        FJ_S2_REAR_TARGET_TRAVEL_ADC, FJ_S2_REAR_KP, FJ_S2_REAR_MIN_PWM, FJ_S2_REAR_PWM,
        FJ_S2_KICK_DEADBAND, (unsigned long)FJ_S2_REAR_MS, FJ_S2_FRONT_TARGET_TRAVEL_ADC,
        FJ_S2_FRONT_KP, (unsigned long)FJ_S2_FRONT_DELAY_MS, FJ_S2_FRONT_MIN_PWM, FJ_S2_FRONT_PWM,
        (unsigned long)FJ_S2_FRONT_MS);
    Console.printf("ACTION kick safety: wrongWay=%d ADC, all-done brakeHold=%lums\n",
                   FJ_S2_WRONG_WAY_LIMIT_ADC, (unsigned long)FJ_S2_REAR_HOLD_MS);
    Console.println("ACTION final reset: shared nearest path, all four together");
    Console.printf(
        "ACTION lock: db=%d kp=%.2f pwm=%d..%d | guard timeoutAbort=%d stallAbort=%d "
        "stallWin=%lums stallMove<%d stallPwm>=%d totalMax=%lums(wall)\n",
        LOCK_DEADBAND, LOCK_KP, LOCK_MIN_PWM, LOCK_MAX_PWM, FJ_TIMEOUT_ABORT ? 1 : 0,
        FJ_STALL_ABORT ? 1 : 0, (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN, STALL_CHECK_PWM,
        (unsigned long)FJ_TOTAL_MAX_MS);
    Console.printf(
        "ACTION soft=%d..%d maxSpan=%.0f maxSpeed=%.0f (self-check only, no drive clamp)\n",
        SOFT_ADC_MIN, SOFT_ADC_MAX, MAX_SPAN_ADC, MAX_SPEED_ADC_S);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d (0 = stop before that stage, hold pose)\n",
        STAGE1_ON, STAGE2_ON);
    Console.printf("ACTION now: stage=%s scale=%.2f adc=%d,%d,%d,%d stageMs=%.0f wall=%lums\n",
                   actionStageName(), speedScale, adc[0], adc[1], adc[2], adc[3], fjStageMs,
                   (unsigned long)(millis() - fjStageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    fjStageMs = 0.0f;
    testHold = false;
    fjKickAllDoneWall = 0;
    fjStallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      fjMoveStartADC[i] = adc[i];
      fjMoveGoal[i] = (float)adc[i];
      fjMoveDurMs[i] = 0.0f;
      fjArrived[i] = false;
      fjLockGoal[i] = (float)adc[i];
      fjHoldGoal[i] = (float)adc[i];
      fjKickTravelADC[i] = 0;
      fjKickLegDone[i] = false;
      fjKickLegStartWall[i] = 0;
    }
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      fjStage = FJ_DONE;
      fjStageWallStart = now;
      for (int i = 0; i < 4; i++)
        fjHoldGoal[i] = (float)CENTER[i];
      brakeAllHardware();
      Console.println("TEST STOP: switch 1 is off, frog jump not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    Console.printf("ACTION start: frog jump rearSpan=%.0f frontPwm=%d scale=%.2f totalMax=%lums\n",
                   FJ_S1_REAR_SPAN_ADC, FJ_S2_FRONT_PWM, speedScale,
                   (unsigned long)FJ_TOTAL_MAX_MS);
    enterFjSit(now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    fjStageMs += (float)limitedDt * speedScale;
    fjStallCheck(now);
    if (testHold) {
      brakeAllHardware();
      return;
    }
    switch (fjStage) {
      case FJ_SIT:
        runSit(now);
        break;
      case FJ_S12_PAUSE:
        runPause(now);
        break;
      case FJ_KICK:
        runKick(now);
        break;
      case FJ_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (FJ_STALL_ABORT) {
      for (int i = 0; i < 4; i++) {
        if (fjStallFlag[i]) {
          enterFault("leg stall detected");
          return;
        }
      }
    }
    if (now - actionStartWall >= FJ_TOTAL_MAX_MS) {
      fjStage = FJ_DONE;

      brakeAllHardware();
      setState(ST_MANUAL_BRAKE, now);
      Console.println("ACTION timeout: full hardware brake");
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    fjStage = FJ_DONE;
    testHold = false;
    fjStallReset();
    if (trailingReset) {
      Console.println("ACTION done: all legs enter final nearest-path homing now");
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
````

## src/actions/FrontRollAction.h

````cpp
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
````

## src/actions/GreetAction.h

````cpp
/** GreetAction：打招呼动作；参数值和阶段公式从 复位最终+打招呼1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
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
  const int RISE_MIN_PWM = 230;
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
  // 完整往复周期数，正整数；调大延长动作，单周期时间另由CYCLE_MS和speedScale确定。
  const int WAVE_CYCLES = 5;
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
        return "FAULT";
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
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    sitDur = 1000.0f * (float)sitSpan / SIT_SPEED;
    riseDur = 1000.0f * (float)sitSpan / RISE_SPEED;
    waveSpan = (float)(sitSpan + waveExtra);
    waveDur = (float)(WAVE_CYCLES * waveCycleMs);
  }
  /** holdCenterLock：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdCenterLock(int i) {
    target[i] = (float)CENTER[i];
    int e = CENTER[i] - adc[i];
    if (abs(e) <= HOLD_LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int u = constrain((int)(HOLD_LOCK_KP * abs(e)), HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM);
    adcCommand[i] = e > 0 ? u : -u;
    driveADC(i, adcCommand[i]);
  }
  /** holdRearPosition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdRearPosition(int i, float goal) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)(target[i] - (float)adc[i]);
    int errAbs = abs(e);
    if (!rearHoldActive[i] && errAbs <= REAR_HOLD_DEADBAND) {
      brakeLeg(i);
      return;
    }
    if (rearHoldActive[i] && errAbs <= REAR_HOLD_DEADBAND / 2) {
      rearHoldActive[i] = false;
      brakeLeg(i);
      return;
    }
    rearHoldActive[i] = true;
    int u = constrain((int)(REAR_HOLD_KP * errAbs), REAR_HOLD_MIN_PWM, REAR_HOLD_MAX_PWM);
    adcCommand[i] = u = e > 0 ? u : -u;
    driveADC(i, u);
  }
  /** rearPWM：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rearPWM(int i, float goal, float kp, int minPwm, int maxPwm, int deadband, int& u) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)(target[i] - (float)adc[i]);
    if (abs(e) <= deadband) {
      brakeLeg(i);
      u = 0;
      return true;
    }
    u = constrain((int)(kp * abs(e)), minPwm, maxPwm);
    u = e > 0 ? u : -u;
    return false;
  }
  /** driveRearPair：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveRearPair(float goalLB, float goalRB, float kp, int minPwm, int maxPwm, int deadband) {
    int u2, u3;
    bool b2 = rearPWM(2, goalLB, kp, minPwm, maxPwm, deadband, u2);
    bool b3 = rearPWM(3, goalRB, kp, minPwm, maxPwm, deadband, u3);
    if (!b2 && !b3) {
      int a2 = abs(u2), a3 = abs(u3);
      if (a2 > a3 + SYNC_PWM_GAP) {
        u2 = u2 > 0 ? (a3 + SYNC_PWM_GAP) : -(a3 + SYNC_PWM_GAP);
      } else if (a3 > a2 + SYNC_PWM_GAP) {
        u3 = u3 > 0 ? (a2 + SYNC_PWM_GAP) : -(a2 + SYNC_PWM_GAP);
      }
    }
    if (!b2)
      driveADC(2, u2);
    if (!b3)
      driveADC(3, u3);
  }
  /** rearInDeadband：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rearInDeadband(float goalLB, float goalRB, int deadband) {
    return abs((int)(clampf(goalLB, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX)) - adc[2]) <=
               deadband &&
           abs((int)(clampf(goalRB, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX)) - adc[3]) <=
               deadband;
  }
  /** rampCeil：原阶段/轨迹步骤；主循环调用，有限执行。 */
  int rampCeil(float ms, uint32_t rampMs, int lo, int hi) {
    if (ms >= (float)rampMs)
      return hi;
    return lo + (int)((hi - lo) * ms / (float)rampMs);
  }
  /** checkStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (stallT0[i] == 0) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (now - stallT0[i] >= STALL_WINDOW_MS) {
      if (abs(adc[i] - stallAdc[i]) < STALL_MOVE_MIN)
        return true;
      stallT0[i] = now;
      stallAdc[i] = adc[i];
    }
    return false;
  }
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = 0;
      stallFlag[i] = false;
    }
  }
  /** stallAny：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stallAny(uint32_t now) {
    for (int i = 2; i <= 3; i++) {
      if (checkStall(i, now))
        stallFlag[i] = true;
    }
    return stallFlag[2] || stallFlag[3];
  }
  /** initSweepADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void initSweepADC() {
    for (int i = 0; i < 4; i++) {
      sweepADC[i] = adc[i];
      sweepPrevADC[i] = adc[i];
      sweepStart[i] = sweepADC[i];
      sweepGoal[i] = sweepADC[i];
      sweepTravel[i] = 0;
      sweepLocked[i] = false;
    }
    for (int i = 2; i <= 3; i++) {
      int direction = HEAD_SIGN[i];
      int travel =
          direction > 0 ? normalizeADC(CENTER[i] - adc[i]) : normalizeADC(adc[i] - CENTER[i]);
      if (travel <= SWEEP_DONE_DEADBAND)
        travel += ADC_PERIOD;
      sweepTravel[i] = travel;
      sweepGoal[i] = sweepStart[i] + (long)direction * travel;
    }
    sweepUnwrapReady = true;
  }
  /** updateSweepADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateSweepADC() {
    if (!sweepUnwrapReady) {
      initSweepADC();
      return;
    }
    for (int i = 0; i < 4; i++) {
      sweepADC[i] += circularSignedDelta(adc[i], sweepPrevADC[i]);
      sweepPrevADC[i] = adc[i];
    }
  }
  /** sweepProgress：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float sweepProgress(int i) {
    if (sweepTravel[i] <= 0)
      return 1.0f;
    long moved = (sweepADC[i] - sweepStart[i]) * HEAD_SIGN[i];
    return clampf((float)moved / (float)sweepTravel[i], 0.0f, 1.0f);
  }
  /** driveSweepLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void driveSweepLeg(int i) {
    target[i] = (float)CENTER[i];
    if (sweepLocked[i]) {
      brakeLeg(i);
      return;
    }
    long remaining = (sweepGoal[i] - sweepADC[i]) * HEAD_SIGN[i];
    if (remaining <= SWEEP_DONE_DEADBAND) {
      sweepLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(SWEEP_KP * (float)remaining), SWEEP_MIN_PWM, SWEEP_MAX_PWM);
    adcCommand[i] = HEAD_SIGN[i] * pwm;
    driveADC(i, adcCommand[i]);
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    switch (gStage) {
      case G_SIT:
        return "SIT";
      case G_PAUSE:
        return pauseNext == G_RISE ? "PAUSE1" : "PAUSE2";
      case G_RISE:
        return "RISE";
      case G_RISE_SETTLE:
        return "RISE-SETTLE";
      case G_WAVE_PREP:
        return "WAVE-PREP";
      case G_WAVE:
        return "WAVE";
      case G_WAVE_RETURN:
        return "WAVE-RETURN";
      case G_SWEEP_OUT:
        return "SWEEP";
      default:
        return "DONE";
    }
  }
  /** enterStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterStage(GStage s, uint32_t now) {
    gStage = s;
    stageWallStart = now;
    stageMs = 0.0f;
    stallReset();
    for (int i = 0; i < 4; i++)
      rearHoldActive[i] = false;
    Console.printf("ACTION stage: %s\n", actionStageName());
    switch (s) {
      case G_SIT:
        sitStart[2] = adc[2];
        sitStart[3] = adc[3];
        break;
      case G_RISE:
        riseStart[2] = adc[2];
        riseStart[3] = adc[3];
        riseStallWarned = false;
        break;
      case G_RISE_SETTLE:
        for (int i = 0; i < 4; i++)
          riseSettleActive[i] = false;
        break;
      case G_WAVE_PREP:
      case G_WAVE_RETURN:
        waveTransitionStart = (float)adc[1];
        break;
      case G_SWEEP_OUT:
        initSweepADC();
        Console.printf("ACTION sweep: continuous goals LB=%ld RB=%ld, timeout=%lums\n",
                       sweepGoal[2], sweepGoal[3], (unsigned long)SWEEP_MAX_MS);
        break;
      default:
        break;
    }
  }
  /** enterPause：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterPause(GStage next, uint32_t ms, uint32_t now, float holdLB, float holdRB) {
    gStage = G_PAUSE;
    stageWallStart = now;
    stageMs = 0.0f;
    pauseNext = next;
    pauseDuration = ms;
    pauseHoldLB = holdLB;
    pauseHoldRB = holdRB;
    stallReset();
    for (int i = 0; i < 4; i++)
      rearHoldActive[i] = false;
    Console.printf("ACTION stage: %s\n", actionStageName());
  }
  /** runSit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSit(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    float t = clampf(stageMs / sitDur, 0.0f, 1.0f);
    float sitLB = (float)CENTER[2] + HEAD_SIGN[2] * (float)sitSpan;
    float sitRB = (float)CENTER[3] + HEAD_SIGN[3] * (float)sitSpan;
    float goalLB = lerpf((float)sitStart[2], sitLB, t);
    float goalRB = lerpf((float)sitStart[3], sitRB, t);
    int ceilPwm = rampCeil(stageMs, SIT_RAMP_MS, SIT_MIN_PWM, SIT_MAX_PWM);
    driveRearPair(goalLB, goalRB, SIT_KP, SIT_MIN_PWM, ceilPwm, SIT_DONE_DEADBAND);
    if (rearInDeadband(sitLB, sitRB, SIT_DONE_DEADBAND)) {
      Console.println("SIT done (target reached)");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
    if (stallAny(now)) {
      Console.println("SIT done (knee grounded, stall)");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
    if (now - stageWallStart >= SIT_MAX_MS) {
      Console.println("WARN: SIT timeout, assume sat");
      enterPause(G_RISE, SIT_PAUSE_MS, now, sitLB, sitRB);
      return;
    }
  }
  /** runRise：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRise(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    float t = clampf(stageMs / riseDur, 0.0f, 1.0f);
    float riseLB = riseTargetAdc(2);
    float riseRB = riseTargetAdc(3);
    float goalLB = lerpf((float)riseStart[2], riseLB, t);
    float goalRB = lerpf((float)riseStart[3], riseRB, t);
    driveRearPair(goalLB, goalRB, RISE_KP, RISE_MIN_PWM, RISE_MAX_PWM, RISE_DONE_DEADBAND);
    if (rearInDeadband(riseLB, riseRB, RISE_DONE_DEADBAND)) {
      Console.println("RISE done (forward hold) -> settle & calibrate");
      enterStage(G_RISE_SETTLE, now);
      return;
    }
    if (stallAny(now)) {
      if (!riseStallWarned) {
        riseStallWarned = true;
        Console.println("WARN: RISE stall detected; continue until target or timeout");
      }
    }
    if (now - stageWallStart >= RISE_MAX_MS) {
      Console.println("WARN: RISE timeout; continue to settle");
      enterStage(G_RISE_SETTLE, now);
      return;
    }
  }
  /** riseTargetAdc：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseTargetAdc(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * ((float)riseForward + (float)riseTrim[i]);
  }
  /** runRiseSettle：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRiseSettle(uint32_t now) {
    holdCenterLock(0);
    holdCenterLock(1);
    for (int i = 2; i <= 3; i++) {
      int e = (int)lroundf(riseTargetAdc(i)) - adc[i];
      int errAbs = abs(e);
      if (!riseSettleActive[i] && errAbs <= RISE_SETTLE_DB) {
        brakeLeg(i);
        continue;
      }
      if (riseSettleActive[i] && errAbs <= RISE_SETTLE_DB_OFF) {
        riseSettleActive[i] = false;
        brakeLeg(i);
        continue;
      }
      riseSettleActive[i] = true;
      int u = constrain((int)(RISE_SETTLE_KP * errAbs), RISE_SETTLE_MIN_PWM, RISE_SETTLE_MAX_PWM);
      int cmd = e > 0 ? u : -u;
      adcCommand[i] = cmd;
      driveADC(i, cmd);
    }
    if (now - stageWallStart >= RISE_SETTLE_MS) {
      Console.printf(
          "SETTLE done: LB tgt=%d adc=%d err=%d | RB tgt=%d adc=%d err=%d (trim LB=%d RB=%d)\n",
          (int)lroundf(riseTargetAdc(2)), adc[2], (int)lroundf(riseTargetAdc(2)) - adc[2],
          (int)lroundf(riseTargetAdc(3)), adc[3], (int)lroundf(riseTargetAdc(3)) - adc[3],
          riseTrim[2], riseTrim[3]);
      enterStage(G_WAVE_PREP, now);
    }
  }
  /** waveFrontOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveFrontOffset() {
    return waveSpan + (float)waveFrontExtra;
  }
  /** waveBackOffset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveBackOffset() {
    return fminf((float)waveBackForward, waveFrontOffset() - 1.0f);
  }
  /** holdWaveSupport：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdWaveSupport() {
    holdCenterLock(0);
    holdRearPosition(2, riseTargetAdc(2));
    holdRearPosition(3, riseTargetAdc(3));
  }
  /** runWaveTransition：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWaveTransition(uint32_t now, bool returnToCenter) {
    holdWaveSupport();
    float goal =
        returnToCenter ? (float)CENTER[1] : (float)CENTER[1] + HEAD_SIGN[1] * waveBackOffset();
    float ratio = smooth(stageMs / (float)WAVE_TRANSITION_MS);
    trackMoving(1, lerpf(waveTransitionStart, goal, ratio));
    bool trajectoryDone = stageMs >= (float)WAVE_TRANSITION_MS;
    bool positionDone = fabsf(goal - (float)adc[1]) <= WAVE_TRANSITION_DEADBAND;
    bool timedOut = now - stageWallStart >= WAVE_TRANSITION_MAX_MS;
    if ((trajectoryDone && positionDone) || timedOut) {
      if (timedOut && !positionDone) {
        Console.println("WARN: wave transition timeout; continue");
      }
      if (returnToCenter) {
        enterPause(G_SWEEP_OUT, RISE_PAUSE_MS, now, riseTargetAdc(2), riseTargetAdc(3));
      } else {
        enterStage(G_WAVE, now);
      }
    }
  }
  /** runWave：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWave(uint32_t now) {
    holdWaveSupport();
    float phase = 2.0f * PI_F * stageMs / (float)waveCycleMs;
    float wave01 = 0.5f - 0.5f * cosf(phase);
    float offset = lerpf(waveBackOffset(), waveFrontOffset(), wave01);
    trackMoving(1, (float)CENTER[1] + HEAD_SIGN[1] * offset);
    if (stageMs >= waveDur) {
      Console.println("WAVE done");
      enterStage(G_WAVE_RETURN, now);
      return;
    }
    if (now - stageWallStart >= WAVE_MAX_MS) {
      Console.println("WARN: WAVE timeout; return to center");
      enterStage(G_WAVE_RETURN, now);
    }
  }
  /** trackResetFront：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackResetFront(int i, float goal) {
    target[i] = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    int e = (int)lroundf(target[i]) - adc[i];
    if (abs(e) <= HOLD_LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int u = constrain((int)(HOLD_LOCK_KP * abs(e)), HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM);
    adcCommand[i] = e > 0 ? u : -u;
    driveADC(i, adcCommand[i]);
  }
  /** runSweepOut：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSweepOut(uint32_t now) {
    updateSweepADC();
    float phase = fminf(sweepProgress(2), sweepProgress(3));
    float offset;
    if (phase < 0.25f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN * smooth(phase / 0.25f);
    } else if (phase < 0.65f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN;
    } else if (phase < 0.85f) {
      offset = (float)FRONT_RESET_FORWARD_SPAN * (1.0f - smooth((phase - 0.65f) / 0.20f));
    } else {
      offset = 0.0f;
    }
    trackResetFront(0, (float)CENTER[0] + HEAD_SIGN[0] * offset);
    trackResetFront(1, (float)CENTER[1] + HEAD_SIGN[1] * offset);
    driveSweepLeg(2);
    driveSweepLeg(3);
    if (sweepLocked[2] && sweepLocked[3]) {
      Console.printf("SWEEP done: LB=%ld RB=%ld; start final reset\n", sweepADC[2], sweepADC[3]);
      finishAction(true);
      return;
    }
    if (now - stageWallStart >= SWEEP_MAX_MS) {
      Console.println("WARN: SWEEP timeout; start final reset");
      brakeLeg(2);
      brakeLeg(3);
      finishAction(true);
      return;
    }
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    rebuildTiming();
    hw.motor.wake();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)CENTER[i];
      rearHoldActive[i] = false;
      riseSettleActive[i] = false;
      sweepLocked[i] = false;
    }
    sweepUnwrapReady = false;
    enterStage(G_SIT, now);
    actionStartWall = now;
    setState(ST_ACTING, now);
    Console.printf("ACTION start: greet sit=%d riseFwd=%d waveCycle=%lums x%d scale=%.2f\n",
                   sitSpan, riseForward, (unsigned long)waveCycleMs, WAVE_CYCLES, speedScale);
    Console.printf(
        "ACTION timing: sit=%.1fms rise=%.1fms wave=%.1fms (divided by scale) | pause1=%lums "
        "pause2=%lums sweepMax=%lums\n",
        sitDur / speedScale, riseDur / speedScale, waveDur / speedScale,
        (unsigned long)SIT_PAUSE_MS, (unsigned long)RISE_PAUSE_MS, (unsigned long)SWEEP_MAX_MS);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    stageMs += (float)limitedDt * speedScale;
    switch (gStage) {
      case G_SIT:
        runSit(now);
        break;
      case G_PAUSE:
        holdCenterLock(0);
        holdCenterLock(1);
        holdRearPosition(2, pauseHoldLB);
        holdRearPosition(3, pauseHoldRB);
        if (now - stageWallStart >= pauseDuration) {
          enterStage(pauseNext, now);
        }
        break;
      case G_RISE:
        runRise(now);
        break;
      case G_RISE_SETTLE:
        runRiseSettle(now);
        break;
      case G_WAVE_PREP:
        runWaveTransition(now, false);
        break;
      case G_WAVE:
        runWave(now);
        break;
      case G_WAVE_RETURN:
        runWaveTransition(now, true);
        break;
      case G_SWEEP_OUT:
        runSweepOut(now);
        break;
      case G_DONE:
        brakeAllHardware();
        break;
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    gStage = G_DONE;
    pauseNext = G_DONE;
    sweepUnwrapReady = false;
    stallReset();
    if (trailingReset) {
      Console.println("ACTION done: trailing reset (skip 1s power wait)");
      markFinished();
      return;
    }
    brakeAllHardware();
    setState(ST_ACTION_DONE, millis());
    Console.println("ACTION done: full brake (standing)");
    printPosition("ACTION end");
    markFinished();
  }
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf("ACTION greet: sitSpan=%d (LB %d RB %d) riseFwd=%d (LB %d RB %d)\n", sitSpan,
                   CENTER[2] + HEAD_SIGN[2] * sitSpan, CENTER[3] + HEAD_SIGN[3] * sitSpan,
                   riseForward, (int)lroundf(riseTargetAdc(2)), (int)lroundf(riseTargetAdc(3)));
    Console.printf(
        "ACTION wave: cycle=%lums x%d total=%lums (divided by scale) base=%d frontExtra=%d "
        "backFwd=%d RF front=%d RF back=%d\n",
        (unsigned long)waveCycleMs, WAVE_CYCLES, (unsigned long)(WAVE_CYCLES * waveCycleMs),
        sitSpan + waveExtra, waveFrontExtra, waveBackForward,
        CENTER[1] + HEAD_SIGN[1] * (sitSpan + waveExtra + waveFrontExtra),
        CENTER[1] + HEAD_SIGN[1] * waveBackForward);
    Console.printf("ACTION sweep: continuous ADC kp=%.2f pwm=%d..%d db=%d max=%lums frontSpan=%d\n",
                   SWEEP_KP, SWEEP_MIN_PWM, SWEEP_MAX_PWM, SWEEP_DONE_DEADBAND,
                   (unsigned long)SWEEP_MAX_MS, FRONT_RESET_FORWARD_SPAN);
    Console.printf(
        "ACTION traj-ms: sit=%.1f rise=%.1f wave=%.1f | actual: sit=%.1f rise=%.1f wave=%.1f "
        "(scale=%.2f, ramp=%lums on stageMs axis)\n",
        sitDur, riseDur, waveDur, sitDur / speedScale, riseDur / speedScale, waveDur / speedScale,
        speedScale, (unsigned long)SIT_RAMP_MS);
    Console.printf(
        "ACTION wall-ms: pause1=%lu pause2=%lu sweepMax=%lu sitMax=%lu riseMax=%lu waveMax=%lu "
        "(not scaled)\n",
        (unsigned long)SIT_PAUSE_MS, (unsigned long)RISE_PAUSE_MS, (unsigned long)SWEEP_MAX_MS,
        (unsigned long)SIT_MAX_MS, (unsigned long)RISE_MAX_MS, (unsigned long)WAVE_MAX_MS);
    Console.printf(
        "ACTION hold: frontLock=%.2f/%d..%d/%ddb rearHold=%.2f/%d..%d/%ddb holdDB=%d soft=%d..%d\n",
        HOLD_LOCK_KP, HOLD_LOCK_MIN_PWM, HOLD_LOCK_MAX_PWM, HOLD_LOCK_DEADBAND, REAR_HOLD_KP,
        REAR_HOLD_MIN_PWM, REAR_HOLD_MAX_PWM, REAR_HOLD_DEADBAND, HOLD_DEADBAND, SOFT_ADC_MIN,
        SOFT_ADC_MAX);
    Console.printf(
        "ACTION protect: stall=%lums/%d/pwm%d syncGap=%d sitDB=%d riseDB=%d trackKP=%.2f "
        "trackPWM=%d..%d moveDB=%d runLimit=%lums\n",
        (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN, STALL_CHECK_PWM, SYNC_PWM_GAP,
        SIT_DONE_DEADBAND, RISE_DONE_DEADBAND, KP_TRACK, MIN_PWM, MAX_PWM, MOVE_DEADBAND,
        (unsigned long)ACTION_RUN_MS);
    Console.printf(
        "ACTION settle: ms=%lums db=%d/%d kp=%.2f pwm=%d..%d | LB tgt=%d RB tgt=%d (trim LB=%d "
        "RB=%d riseForward=%d)\n",
        (unsigned long)RISE_SETTLE_MS, RISE_SETTLE_DB, RISE_SETTLE_DB_OFF, RISE_SETTLE_KP,
        RISE_SETTLE_MIN_PWM, RISE_SETTLE_MAX_PWM, (int)lroundf(riseTargetAdc(2)),
        (int)lroundf(riseTargetAdc(3)), riseTrim[2], riseTrim[3], riseForward);
    Console.printf(
        "ACTION direction: goal = CENTER[i] + HEAD_SIGN[i] * amplitude (positive = head side); "
        "stage=%s\n",
        actionStageName());
  }
};
````

## src/actions/HandstandAction.h

````cpp
/** HandstandAction：倒立动作；参数值和阶段公式从 复位最终+倒立1最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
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
  bool isTestHold() const override {
    return testHold;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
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
  float HS_S2_FRONT_SPAN_ADC = 888.0f;
  // 名义轨迹速度ADC/s，必须>0；调大缩短轨迹，实际时间还受speedScale影响，墙钟限时不变。
  const float HS_S2_SPEED = 720.0f;
  // 位置比例力度（PWM/ADC）；必须>0，调大纠偏更强，易冲过头；不直接受speedScale缩放。
  const float HS_S2_KP = 1.0f;
  // 8位PWM力度0..255，MIN不得大于MAX；调大推力/发热增加，默认见声明；speedScale不直接缩放PWM。
  const int HS_S2_MIN_PWM = 150, HS_S2_MAX_PWM = 255;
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
        return "FAULT";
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
  /** trackLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLeg(int i, float from, float to, float speedPerSec, float elapsedMs) {
    float span = fabsf(to - from);
    float durationMs = speedPerSec > 0.0f ? 1000.0f * span / speedPerSec : 0.0f;
    float t = durationMs > 0.0f ? elapsedMs / durationMs : 1.0f;
    trackMoving(i, lerpf(from, to, clampf(t, 0.0f, 1.0f)));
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
  /** hsStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* hsStageName(HSStage s) {
    switch (s) {
      case HS_S1_POUNCE:
        return "POUNCE";
      case HS_S12_PAUSE:
        return "PAUSE";
      case HS_S2_RISE:
        return "RISE";
      case HS_S3A_REARBACK:
        return "REARBACK";
      case HS_S3B_WAVE:
        return "WAVE";
      case HS_S4_RETURN:
        return "RETURN";
      case HS_SETTLE:
        return "SETTLE";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    if (testHold)
      return "TEST-HOLD";
    return hsStageName(gStage);
  }
  /** pounceGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float pounceGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC);
  }
  /** riseGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float riseGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S1_FRONT_SPAN_ADC + HS_S2_FRONT_SPAN_ADC);
  }
  /** waveMidGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float waveMidGoal(int i) {
    return (float)CENTER[i] + HEAD_SIGN[i] * (-HS_S3A_REAR_SPAN_ADC);
  }
  /** stageTarget：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float stageTarget(float startADC, float goalADC, float durMs) {
    if (durMs <= 0.0f)
      return goalADC;
    float t = clampf(stageMs / durMs, 0.0f, 1.0f);
    return startADC + (goalADC - startADC) * t;
  }
  /** trackLegHS：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegHS(int i, float goal, float kp, int minPwm, int maxPwm, int deadband) {
    goal = clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
    target[i] = goal;
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)deadband) {
      brakeLeg(i);
      return;
    }
    float errorAbs = fabsf(error);
    int floorPwm = minPwm;
    if (errorAbs < (float)HS_TRACK_APPROACH_ZONE_ADC) {
      float denominator = (float)(HS_TRACK_APPROACH_ZONE_ADC - deadband);
      float ratio = denominator > 0.0f
                        ? clampf((errorAbs - (float)deadband) / denominator, 0.0f, 1.0f)
                        : 1.0f;
      floorPwm = (int)lroundf(lerpf((float)HS_TRACK_NEAR_PWM, (float)minPwm, ratio));
    }
    int proportionalPwm = (int)lroundf(kp * errorAbs);
    int pwm = constrain(std::max(proportionalPwm, floorPwm), HS_TRACK_NEAR_PWM, maxPwm);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** resetStageLegCapture：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void resetStageLegCapture() {
    for (int i = 0; i < 4; i++)
      stageLegCaptured[i] = false;
  }
  /** captureStageLeg：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool captureStageLeg(int i, float goal, int deadband, const char* stageName) {
    if (!stageLegCaptured[i] && fabsf(goal - (float)adc[i]) <= (float)deadband) {
      stageLegCaptured[i] = true;
      brakeLeg(i);
      Console.printf("%s capture: leg=%d adc=%d goal=%d\n", stageName, i, adc[i],
                     (int)lroundf(goal));
    }
    return stageLegCaptured[i];
  }
  /** stagePairCaptured：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool stagePairCaptured(int first, int second) {
    return stageLegCaptured[first] && stageLegCaptured[second];
  }
  /** legAtCenterCircular：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool legAtCenterCircular(int i, int deadband) {
    return circularAbsoluteDistance(adc[i], CENTER[i]) <= deadband;
  }
  /** allLegsAtCenterCircular：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool allLegsAtCenterCircular(int deadband) {
    for (int i = 0; i < 4; i++) {
      if (!legAtCenterCircular(i, deadband))
        return false;
    }
    return true;
  }
  /** updateFrontContinuousADC：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateFrontContinuousADC(int i) {
    int delta = circularSignedDelta(adc[i], frontPreviousADC[i]);
    frontUnwrappedADC[i] += (float)delta;
    frontPreviousADC[i] = adc[i];
  }
  /** trackFrontReturnContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackFrontReturnContinuous(int i, uint32_t elapsed) {
    if (frontSeated[i]) {
      brakeLeg(i);
      return;
    }
    updateFrontContinuousADC(i);
    int direction = -HEAD_SIGN[i];
    float remaining = direction * (frontReturnGoal[i] - frontUnwrappedADC[i]);
    if (remaining <= (float)HS_S4_FRONT_SEAT_DEADBAND) {
      frontSeated[i] = true;
      brakeLeg(i);
      Console.printf("RETURN: front leg %d captured adc=%d center=%d remaining=%.1f\n", i, adc[i],
                     CENTER[i], remaining);
      return;
    }
    float ratio = HS_S4_FRONT_MS > 0 ? (float)elapsed / (float)HS_S4_FRONT_MS : 1.0f;
    float continuousTarget = lerpf(frontReturnStart[i], frontReturnGoal[i], smooth(ratio));
    target[i] = (float)normalizeADC((int)lroundf(continuousTarget));
    float forwardError = direction * (continuousTarget - frontUnwrappedADC[i]);
    if (forwardError <= (float)HS_S4_FRONT_TRACK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(HS_S4_FRONT_KP * forwardError), HS_S4_FRONT_MIN_PWM, HS_S4_FRONT_PWM);
    adcCommand[i] = direction * pwm;
    driveADC(i, adcCommand[i]);
  }
  /** checkStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (stallT0[i] == 0) {
      stallT0[i] = now;
      stallAdc[i] = adc[i];
      return false;
    }
    if (now - stallT0[i] >= STALL_WINDOW_MS) {
      if (abs(adc[i] - stallAdc[i]) < STALL_MOVE_MIN)
        return true;
      stallT0[i] = now;
      stallAdc[i] = adc[i];
    }
    return false;
  }
  /** stallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallReset() {
    for (int i = 0; i < 4; i++) {
      stallT0[i] = 0;
      stallAdc[i] = 0;
      stallFlag[i] = false;
    }
  }
  /** stallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void stallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkStall(i, now) && !stallFlag[i]) {
        stallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d adc=%d)\n", i, electricalPWM[i], adc[i]);
      }
    }
  }
  /** enterHSStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterHSStage(HSStage s, uint32_t now) {
    gStage = s;
    stageWallStart = now;
    stageMs = 0.0f;
    stageTimeoutWarned = false;
    resetStageLegCapture();
    stallReset();
    switch (s) {
      case HS_S1_POUNCE:
        for (int i = 0; i < 4; i++) {
          moveStartADC[i] = (float)adc[i];
          if (i < 2) {
            moveGoal[i] = pounceGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S1_SPEED;
          } else {
            moveGoal[i] = (float)CENTER[i];
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf("ACTION stage: %s (front legs %.0f ADC tail-side, rear legs PWM255 brake)\n",
                       hsStageName(s), HS_S1_FRONT_SPAN_ADC);
        break;
      case HS_S12_PAUSE:
        Console.printf("ACTION stage: %s (wall %.0fms, four-leg PWM255 brake)\n", hsStageName(s),
                       (float)HS_S12_PAUSE_MS);
        break;
      case HS_S2_RISE:
        riseStartMs = now;
        riseFrontLocked[0] = false;
        riseFrontLocked[1] = false;
        for (int i = 0; i < 4; i++) {
          if (i < 2) {
            moveStartADC[i] = (float)adc[i];
            moveGoal[i] = riseGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S2_SPEED;
          } else {
            moveGoal[i] = (float)CENTER[i];
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf(
            "ACTION stage: %s (front legs %.0f ADC head-side; rear full brake; fixed %lums from "
            "entry)\n",
            hsStageName(s), HS_S2_FRONT_SPAN_ADC, (unsigned long)HS_S2_RUN_MS);
        break;
      case HS_S3A_REARBACK:
        brakeLeg(0);
        brakeLeg(1);
        for (int i = 0; i < 4; i++) {
          if (i >= 2) {
            moveStartADC[i] = (float)adc[i];
            moveGoal[i] = waveMidGoal(i);
            moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S3A_SPEED;
          } else {
            moveGoal[i] = riseGoal(i);
            moveDurMs[i] = 0.0f;
          }
        }
        Console.printf(
            "ACTION stage: %s (rear legs %.0f ADC tail-side = swing mid, front legs PWM255 "
            "brake)\n",
            hsStageName(s), HS_S3A_REAR_SPAN_ADC);
        break;
      case HS_S3B_WAVE:
        waveCenterADC[0] = (float)adc[2];
        waveCenterADC[1] = (float)adc[3];
        Console.printf(
            "ACTION stage: %s (direct swing center=%.0f,%.0f amp=%.0f ADC, %d cycles x %lums)\n",
            hsStageName(s), waveCenterADC[0], waveCenterADC[1], HS_S3B_AMP_ADC, HS_S3B_CYCLES,
            (unsigned long)HS_S3B_CYCLE_MS);
        break;
      case HS_S4_RETURN:
        for (int i = 2; i < 4; i++) {
          moveStartADC[i] = (float)adc[i];
          moveGoal[i] = (float)CENTER[i];
          moveDurMs[i] = 1000.0f * fabsf(moveGoal[i] - moveStartADC[i]) / HS_S3C_SPEED;
        }
        rearSeated[0] = rearSeated[1] = false;
        frontSeated[0] = frontSeated[1] = false;
        for (int i = 0; i < 2; i++) {
          int direction = -HEAD_SIGN[i];
          int distance =
              direction > 0 ? normalizeADC(CENTER[i] - adc[i]) : normalizeADC(adc[i] - CENTER[i]);
          if (distance == 0)
            distance = ADC_PERIOD;
          frontReturnStart[i] = (float)adc[i];
          frontUnwrappedADC[i] = (float)adc[i];
          frontPreviousADC[i] = adc[i];
          frontReturnGoal[i] = frontReturnStart[i] + direction * (float)distance;
          target[i] = (float)adc[i];
        }
        Console.printf(
            "ACTION stage: RETURN (front reverse full-turn %.0fms reference, then startup "
            "homing)\n",
            (float)HS_S4_FRONT_MS);
        Console.printf("RETURN front continuous: LF %.0f->%.0f dir=%d | RF %.0f->%.0f dir=%d\n",
                       frontReturnStart[0], frontReturnGoal[0], -HEAD_SIGN[0], frontReturnStart[1],
                       frontReturnGoal[1], -HEAD_SIGN[1]);
        break;
      case HS_SETTLE:
        settleStableStart = 0;
        Console.printf(
            "ACTION stage: %s (four legs truly centered and stable %.0fms, then full brake)\n",
            hsStageName(s), (float)HS_SETTLE_MS);
        break;
      default:
        break;
    }
  }
  /** testStop：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void testStop(uint32_t now, float g0, float g1, float g2, float g3) {
    testHold = true;
    gStage = HS_DONE;
    stageWallStart = now;
    holdGoal[0] = g0;
    holdGoal[1] = g1;
    holdGoal[2] = g2;
    holdGoal[3] = g3;
    Console.println("TEST STOP: four-leg PWM255 brake only; no position correction");
    printPosition("TEST STOP");
  }
  /** runPounce：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPounce(uint32_t now) {
    brakeLeg(2);
    brakeLeg(3);
    for (int i = 0; i < 2; i++) {
      if (stageLegCaptured[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S1_KP,
                 HS_S1_MIN_PWM, HS_S1_MAX_PWM, HS_S1_DEADBAND);
      captureStageLeg(i, moveGoal[i], HS_S1_DEADBAND, "POUNCE");
    }
    const bool bothCaptured = stagePairCaptured(0, 1);
    const bool forceAdvance = now - stageWallStart >= HS_S1_MAX_MS;
    if (bothCaptured || forceAdvance) {
      brakeLeg(0);
      brakeLeg(1);
      if (forceAdvance && !bothCaptured) {
        Console.printf("POUNCE %lums timeout: captured=%d,%d; force PAUSE\n",
                       (unsigned long)HS_S1_MAX_MS, stageLegCaptured[0] ? 1 : 0,
                       stageLegCaptured[1] ? 1 : 0);
      }
      if (!STAGE2_ON) {
        testStop(now, pounceGoal(0), pounceGoal(1), (float)CENTER[2], (float)CENTER[3]);
        return;
      }
      if (bothCaptured) {
        Console.println("POUNCE done: 扑地到位，停顿后进入阶段2");
      } else {
        Console.println("POUNCE timeout: 硬刹车，停顿后强制进入阶段2");
      }
      enterHSStage(HS_S12_PAUSE, now);
      return;
    }
  }
  /** runPause12：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPause12(uint32_t now) {
    brakeAllHardware();
    if (now - stageWallStart >= HS_S12_PAUSE_MS) {
      Console.println("PAUSE done: 进入阶段2 撑起");
      enterHSStage(HS_S2_RISE, now);
    }
  }
  /** runRise：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRise(uint32_t now) {
    brakeLeg(2);
    brakeLeg(3);
    for (int i = 0; i < 2; i++) {
      if (riseFrontLocked[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S2_KP,
                 HS_S2_MIN_PWM, HS_S2_MAX_PWM, HS_S2_TRACK_DEADBAND);
      if (fabsf(moveGoal[i] - (float)adc[i]) <= (float)HS_S2_DEADBAND) {
        riseFrontLocked[i] = true;
        brakeLeg(i);
        Console.printf("RISE hard-lock: leg=%d adc=%d goal=%d\n", i, adc[i],
                       (int)lroundf(moveGoal[i]));
      }
    }
    if (now - riseStartMs >= HS_S2_RUN_MS) {
      if (!STAGE3_ON) {
        testStop(now, riseGoal(0), riseGoal(1), (float)adc[2], (float)adc[3]);
        return;
      }
      Console.printf("RISE fixed %lums complete: locked=%d,%d; start WAVE immediately\n",
                     (unsigned long)HS_S2_RUN_MS, riseFrontLocked[0] ? 1 : 0,
                     riseFrontLocked[1] ? 1 : 0);
      enterHSStage(HS_S3B_WAVE, now);
      return;
    }
  }
  /** runRearBack：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runRearBack(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    for (int i = 2; i < 4; i++) {
      if (stageLegCaptured[i]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S3A_KP,
                 HS_S3A_MIN_PWM, HS_S3A_MAX_PWM, HS_S3A_DEADBAND);
      captureStageLeg(i, moveGoal[i], HS_S3A_DEADBAND, "REARBACK");
    }
    if (stagePairCaptured(2, 3)) {
      Console.println("REARBACK done: 两后腿到达摆动中线");
      enterHSStage(HS_S3B_WAVE, now);
      return;
    }
    if (!stageTimeoutWarned && now - stageWallStart >= HS_S3A_MAX_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: REARBACK slow; continue ADC tracking until both rear legs arrive");
    }
  }
  /** runWave：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runWave(uint32_t now) {
    brakeLeg(0);
    brakeLeg(1);
    float waveTotalMs = (float)HS_S3B_CYCLES * (float)HS_S3B_CYCLE_MS;
    if (stageMs >= waveTotalMs) {
      if (!STAGE4_ON) {
        testStop(now, riseGoal(0), riseGoal(1), waveCenterADC[0], waveCenterADC[1]);
        return;
      }
      Console.println("WAVE five cycles complete: enter reverse full-turn RETURN immediately");
      enterHSStage(HS_S4_RETURN, now);
      return;
    }
    float phase = 2.0f * PI_F * stageMs / (float)HS_S3B_CYCLE_MS;
    for (int i = 2; i < 4; i++) {
      float goal = waveCenterADC[i - 2] + HS_S3B_AMP_ADC * sinf(phase);
      trackLegHS(i, goal, HS_S3B_KP, HS_S3B_MIN_PWM, HS_S3B_MAX_PWM, HS_S3B_DEADBAND);
    }
  }
  /** runReturn：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runReturn(uint32_t now) {
    uint32_t elapsed = now - stageWallStart;
    trackFrontReturnContinuous(0, elapsed);
    trackFrontReturnContinuous(1, elapsed);
    for (int i = 2; i < 4; i++) {
      if (rearSeated[i - 2]) {
        brakeLeg(i);
        continue;
      }
      trackLegHS(i, stageTarget(moveStartADC[i], moveGoal[i], moveDurMs[i]), HS_S3C_KP,
                 HS_S3C_MIN_PWM, HS_S3C_MAX_PWM, HS_S3C_DEADBAND);
      if (legAtCenterCircular(i, HS_S3C_DEADBAND)) {
        rearSeated[i - 2] = true;
        brakeLeg(i);
      }
    }
    if (frontSeated[0] && frontSeated[1] && rearSeated[0] && rearSeated[1]) {
      Console.println("RETURN complete: reverse full-turn finished; start startup-style homing");
      finishAction(true);
      return;
    }
    if (!stageTimeoutWarned && elapsed >= HS_S4_FRONT_WARN_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: RETURN slow; continue until full-turn and rear return are complete");
    }
  }
  /** runSettle：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runSettle(uint32_t now) {
    brakeAllHardware();
    if (allLegsAtCenterCircular(HS_SETTLE_DEADBAND)) {
      if (settleStableStart == 0)
        settleStableStart = now;
    } else {
      settleStableStart = 0;
    }
    if (settleStableStart != 0 && now - settleStableStart >= HS_SETTLE_MS) {
      Console.println("SETTLE done: 四腿中位顶死结束，满刹车收尾");
      finishAction(false);
    } else if (!stageTimeoutWarned && now - stageWallStart >= HS_SETTLE_WARN_MS) {
      stageTimeoutWarned = true;
      Console.println("WARN: SETTLE slow; continue center control until all four legs are stable");
    }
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION pounce: frontSpan=%.0f ADC (~%.0fdeg tail-side) speed=%.0f ADC/s kp=%.2f "
        "pwm=%d..%d db=%d max=%lums (wall)\n",
        HS_S1_FRONT_SPAN_ADC, HS_S1_FRONT_SPAN_ADC / ADC_PER_DEG, HS_S1_SPEED, HS_S1_KP,
        HS_S1_MIN_PWM, HS_S1_MAX_PWM, HS_S1_DEADBAND, (unsigned long)HS_S1_MAX_MS);
    Console.printf(
        "ACTION pause12: %lums (wall) | rise: frontSpan=%.0f ADC (~%.0fdeg head-side) speed=%.0f "
        "ADC/s kp=%.2f pwm=%d..%d trackDB=%d arriveDB=%d fixedRun=%lums (from entry)\n",
        (unsigned long)HS_S12_PAUSE_MS, HS_S2_FRONT_SPAN_ADC, HS_S2_FRONT_SPAN_ADC / ADC_PER_DEG,
        HS_S2_SPEED, HS_S2_KP, HS_S2_MIN_PWM, HS_S2_MAX_PWM, HS_S2_TRACK_DEADBAND, HS_S2_DEADBAND,
        (unsigned long)HS_S2_RUN_MS);
    Console.printf("ACTION goals: pounce=%d,%d rise=%d,%d | waveCenter=captured at WAVE entry\n",
                   (int)lroundf(pounceGoal(0)), (int)lroundf(pounceGoal(1)),
                   (int)lroundf(riseGoal(0)), (int)lroundf(riseGoal(1)));
    Console.printf(
        "ACTION wave: amp=%.0f/%.0fmax ADC (peak-peak %.0f, ~%.1fdeg) cycles=%d cycle=%lums "
        "(actual %.1fms, total %.1fms @scale) kp=%.2f pwm=%d..%d db=%d\n",
        HS_S3B_AMP_ADC, HS_S3B_AMP_MAX_ADC, 2.0f * HS_S3B_AMP_ADC, HS_S3B_AMP_ADC / ADC_PER_DEG,
        HS_S3B_CYCLES, (unsigned long)HS_S3B_CYCLE_MS, (float)HS_S3B_CYCLE_MS / speedScale,
        (float)HS_S3B_CYCLES * (float)HS_S3B_CYCLE_MS / speedScale, HS_S3B_KP, HS_S3B_MIN_PWM,
        HS_S3B_MAX_PWM, HS_S3B_DEADBAND);
    Console.printf(
        "ACTION return: front full-turn ref=%lums kp=%.2f pwm=%d..%d trackDB=%d seatDB=%d "
        "warn=%lums | rear speed=%.0f ADC/s pwm=%d..%d db=%d\n",
        (unsigned long)HS_S4_FRONT_MS, HS_S4_FRONT_KP, HS_S4_FRONT_MIN_PWM, HS_S4_FRONT_PWM,
        HS_S4_FRONT_TRACK_DEADBAND, HS_S4_FRONT_SEAT_DEADBAND, (unsigned long)HS_S4_FRONT_WARN_MS,
        HS_S3C_SPEED, HS_S3C_MIN_PWM, HS_S3C_MAX_PWM, HS_S3C_DEADBAND);
    Console.println(
        "ACTION after RETURN: startup nearest-path homing + center-cross capture + full brake");
    Console.printf(
        "ACTION hold: arrival/static legs use PWM255 electrical brake only | soft=%d..%d "
        "maxSpan=%.0f\n",
        SOFT_ADC_MIN, SOFT_ADC_MAX, MAX_SPAN_ADC);
    Console.printf("ACTION anti-shake: approachZone=%d ADC nearPWM=%d per-leg capture=ON\n",
                   HS_TRACK_APPROACH_ZONE_ADC, HS_TRACK_NEAR_PWM);
    Console.printf(
        "ACTION guard: totalWarn=%lums (wall, no abort) stallWarnOnly=1 window=%lums move<%d "
        "pwm>=%d\n",
        (unsigned long)HS_TOTAL_MAX_MS, (unsigned long)STALL_WINDOW_MS, STALL_MOVE_MIN,
        STALL_CHECK_PWM);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d stage3=%d stage4=%d (0 = stop before that "
        "stage, hold pose)\n",
        STAGE1_ON, STAGE2_ON, STAGE3_ON, STAGE4_ON);
    Console.printf("ACTION now: stage=%s scale=%.2f runLimit=%lums dtLimit=%lums wall=%lums\n",
                   actionStageName(), speedScale, (unsigned long)ACTION_RUN_MS,
                   (unsigned long)GAIT_DT_MAX_MS, (unsigned long)(millis() - hsStart));
    Console.println(
        "ACTION timing: RISE entry starts independent 3s timer | 3s -> WAVE regardless of arrival "
        "| 5 cycles -> RETURN -> homing");
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    stallReset();
    testHold = false;
    frontSeated[0] = frontSeated[1] = false;
    rearSeated[0] = rearSeated[1] = false;
    riseFrontLocked[0] = riseFrontLocked[1] = false;
    riseStartMs = 0;
    waveCenterADC[0] = waveCenterADC[1] = 0.0f;
    totalTimeoutWarned = false;
    actionRunLimitWarned = false;
    settleStableStart = 0;
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      moveStartADC[i] = (float)adc[i];
      moveGoal[i] = (float)CENTER[i];
      moveDurMs[i] = 0.0f;
      holdGoal[i] = (float)CENTER[i];
    }
    hsStart = now;
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      gStage = HS_DONE;
      stageWallStart = now;
      Console.println("TEST STOP: stage1 switch off, handstand not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    if (!STAGE2_ON || !STAGE3_ON || !STAGE4_ON) {
      Console.printf(
          "WARN: test switches not all on (stage1=%d stage2=%d stage3=%d stage4=%d); the action "
          "stops before the disabled stage\n",
          STAGE1_ON ? 1 : 0, STAGE2_ON ? 1 : 0, STAGE3_ON ? 1 : 0, STAGE4_ON ? 1 : 0);
    }
    Console.printf(
        "ACTION start: handstand S1=%.0f S2=%.0f S3Bamp=%.0f cycles=%d riseRun=%lums "
        "returnRef=%lums scale=%.2f totalMax=%lums\n",
        HS_S1_FRONT_SPAN_ADC, HS_S2_FRONT_SPAN_ADC, HS_S3B_AMP_ADC, HS_S3B_CYCLES,
        (unsigned long)HS_S2_RUN_MS, (unsigned long)HS_S4_FRONT_MS, speedScale,
        (unsigned long)HS_TOTAL_MAX_MS);
    enterHSStage(HS_S1_POUNCE, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    stageMs += (float)limitedDt * speedScale;
    if (testHold) {
      brakeAllHardware();
      return;
    }
    stallCheck(now);
    switch (gStage) {
      case HS_S1_POUNCE:
        runPounce(now);
        break;
      case HS_S12_PAUSE:
        runPause12(now);
        break;
      case HS_S2_RISE:
        runRise(now);
        break;
      case HS_S3A_REARBACK:
        runRearBack(now);
        break;
      case HS_S3B_WAVE:
        runWave(now);
        break;
      case HS_S4_RETURN:
        runReturn(now);
        break;
      case HS_SETTLE:
        runSettle(now);
        break;
      case HS_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (!totalTimeoutWarned && now - hsStart >= HS_TOTAL_MAX_MS) {
      totalTimeoutWarned = true;
      Console.println("WARN: handstand total time exceeded; continue closed-loop action");
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    gStage = HS_DONE;
    testHold = false;
    frontSeated[0] = frontSeated[1] = false;
    rearSeated[0] = rearSeated[1] = false;
    if (trailingReset) {
      Console.println("ACTION done: start startup-style homing (skip 1s power wait)");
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

## src/actions/PeeAction.h

````cpp
/** PeeAction：撒尿动作；参数值和阶段公式从 复位最终+撒尿1最终.txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
 * 调参只修改本类参数；所有生命周期复位由ActionManager统一执行。
 */
#pragma once
#include "ActionSupport.h"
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
  const int PEE_LUNGE_RF_AMP_ADC = 130;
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
        return "FAULT";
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
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** rebuildTiming：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rebuildTiming() {
    liftMid = 0.5f * (float)(liftFront + liftRear);
    liftHalfAmp = 0.5f * (float)(liftRear - liftFront);
  }
  /** clampGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float clampGoal(float goal) {
    return clampf(goal, (float)SOFT_ADC_MIN, (float)SOFT_ADC_MAX);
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
  /** rbRearGoalContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  float rbRearGoalContinuous(float rearOff) {
    return (float)CENTER[3] + HEAD_SIGN[3] * (-rearOff);
  }
  /** initRbUnwrap：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void initRbUnwrap() {
    rbUnwrappedADC = adc[3];
    rbPreviousADC = adc[3];
    rbUnwrapReady = true;
  }
  /** updateRbUnwrap：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void updateRbUnwrap() {
    if (!rbUnwrapReady) {
      initRbUnwrap();
      return;
    }
    rbUnwrappedADC += circularSignedDelta(adc[3], rbPreviousADC);
    rbPreviousADC = adc[3];
  }
  /** trackRbContinuous：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool trackRbContinuous(float continuousGoal, int deadband) {
    target[3] = (float)normalizeADC((int)lroundf(continuousGoal));
    float error = continuousGoal - (float)rbUnwrappedADC;
    if (fabsf(error) <= (float)deadband) {
      brakeLeg(3);
      return true;
    }
    int pwm = constrain((int)(SWING_KP * fabsf(error)), SWING_MIN_PWM, SWING_MAX_PWM);
    adcCommand[3] = error > 0.0f ? pwm : -pwm;
    driveADC(3, adcCommand[3]);
    return false;
  }
  /** holdSupportLatched：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void holdSupportLatched(int i, float goal) {
    target[i] = goal;
    if (supportLocked[i]) {
      brakeLeg(i);
      return;
    }
    float error = goal - (float)adc[i];
    if (fabsf(error) <= (float)SUPPORT_CAPTURE_DEADBAND) {
      supportLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(SUPPORT_CAPTURE_KP * fabsf(error)), SUPPORT_CAPTURE_MIN_PWM,
                        SUPPORT_CAPTURE_MAX_PWM);
    adcCommand[i] = error > 0.0f ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** peeStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* peeStageName(PeeStage s) {
    switch (s) {
      case PEE_LUNGE:
        return "STAGE1-LUNGE";
      case PEE_LIFT_PREP:
        return "STAGE2-PREP";
      case PEE_LIFT:
        return "STAGE2-LIFT";
      case PEE_RB_REAR:
        return "STAGE3-RB-REAR";
      case PEE_LB_SHAKE:
        return "STAGE3-LB-SHAKE";
      case PEE_HOME:
        return "STAGE4-HOME";
      default:
        return "DONE";
    }
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return peeStageName(peeStage);
  }
  /** printPeeLiftLimit：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printPeeLiftLimit() {
    int capLow = SOFT_ADC_MAX - CENTER[3];
    int capHigh = ADC_PERIOD + SOFT_ADC_MIN - CENTER[3];
    int tgtFront = (int)lroundf(rbRearGoal((float)liftFront));
    int tgtRear = (int)lroundf(rbRearGoal((float)liftRear));
    Console.printf(
        "ACTION lift limit: liftRear=%d (可用 0~%d 或 %d~%d；目标环形归一化后=%d) | liftFront=%d "
        "(目标 %d) | halfAmp=%.1f\n",
        liftRear, capLow, capHigh, LIFT_REAR_HARD_MAX, tgtRear, liftFront, tgtFront, liftHalfAmp);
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION lunge: amp LF/RF/LB/RB=%d/%d/%d/%d kp=%.2f pwm=%d..%d captureDB=%d max=%lums\n",
        PEE_LUNGE_AMP_ADC[0], PEE_LUNGE_AMP_ADC[1], PEE_LUNGE_AMP_ADC[2], PEE_LUNGE_AMP_ADC[3],
        LUNGE_KP, LUNGE_MIN_PWM, LUNGE_MAX_PWM, LUNGE_DEADBAND, (unsigned long)LUNGE_MAX_MS);
    Console.printf("ACTION lunge targets: LF=%d RF=%d LB=%d RB=%d\n", (int)lroundf(lungeTarget(0)),
                   (int)lroundf(lungeTarget(1)), (int)lroundf(lungeTarget(2)),
                   (int)lroundf(lungeTarget(3)));
    Console.printf(
        "ACTION lift: front=%d rear=%d cycles=%d cycle=%lums (actual %.1fms, total %.1fms) kp=%.2f "
        "pwm=%d..%d db=%d\n",
        liftFront, liftRear, PEE_SWING_CYCLES, (unsigned long)swingCycleMs,
        (float)swingCycleMs / speedScale,
        (float)PEE_SWING_CYCLES * (float)swingCycleMs / speedScale, SWING_KP, SWING_MIN_PWM,
        SWING_MAX_PWM, SWING_DEADBAND);
    Console.printf(
        "ACTION lift RB: front goal=%d rear goal=%d ADC (mid=%.1f half=%.1f) seatDB=%d\n",
        (int)lroundf(rbRearGoal((float)liftFront)), (int)lroundf(rbRearGoal((float)liftRear)),
        liftMid, liftHalfAmp, RB_REAR_SEAT_DB);
    Console.printf("ACTION transitions: liftPrep=%lu/%lums liftEntryDB=%d rbRear=%lu/%lums\n",
                   (unsigned long)LIFT_PREP_MS, (unsigned long)LIFT_PREP_MAX_MS,
                   LIFT_ENTRY_DEADBAND, (unsigned long)RB_REAR_MOVE_MS,
                   (unsigned long)RB_REAR_MAX_MS);
    int lbShakeCenter = (int)lroundf(lungeTarget(2));
    Console.printf(
        "ACTION LB shake: center=%d range=%d..%d amp=%d db=%d pwm=%d halfPeriod=%lums brake=%lums "
        "duration=%lums (%.1fHz)\n",
        lbShakeCenter, lbShakeCenter - LB_SHAKE_HALF_AMPLITUDE_ADC,
        lbShakeCenter + LB_SHAKE_HALF_AMPLITUDE_ADC, LB_SHAKE_HALF_AMPLITUDE_ADC, LB_SHAKE_DEADBAND,
        LB_SHAKE_PWM, (unsigned long)LB_SHAKE_HALF_PERIOD_MS, (unsigned long)LB_SHAKE_BRAKE_MS,
        (unsigned long)LB_SHAKE_DURATION_MS, 500.0f / (float)LB_SHAKE_HALF_PERIOD_MS);
    Console.printf("ACTION support: captureDB=%d kp=%.2f pwm=%d..%d then full-brake soft=%d..%d\n",
                   SUPPORT_CAPTURE_DEADBAND, SUPPORT_CAPTURE_KP, SUPPORT_CAPTURE_MIN_PWM,
                   SUPPORT_CAPTURE_MAX_PWM, SOFT_ADC_MIN, SOFT_ADC_MAX);
    Console.printf("ACTION limits: scale=%.2f runLimit=%lums dtLimit=%lums stage=%s\n", speedScale,
                   (unsigned long)ACTION_RUN_MS, (unsigned long)GAIT_DT_MAX_MS, actionStageName());
    printPeeLiftLimit();
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    rebuildTiming();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)adc[i];
      supportLocked[i] = false;
      lungeLocked[i] = false;
      float error = clampGoal(lungeTarget(i)) - (float)adc[i];
      lungeApproachSign[i] = error >= 0.0f ? 1 : -1;
    }
    initRbUnwrap();
    swingToRear = true;
    swingCyclesDone = 0;
    swingSegmentStart = (float)rbUnwrappedADC;
    swingSegmentWallStart = now;
    peeStage = PEE_LUNGE;
    peeStageWallStart = now;
    peeStageMs = 0.0f;
    actionStartWall = now;
    setState(ST_ACTING, now);
    Console.printf(
        "ACTION start: pee lungeAmp=%d/%d/%d/%d lift=%d..%d cycles=%d cycle=%lums "
        "LBshake=%dPWM/%lums scale=%.2f\n",
        PEE_LUNGE_AMP_ADC[0], PEE_LUNGE_AMP_ADC[1], PEE_LUNGE_AMP_ADC[2], PEE_LUNGE_AMP_ADC[3],
        liftFront, liftRear, PEE_SWING_CYCLES, (unsigned long)swingCycleMs, LB_SHAKE_PWM,
        (unsigned long)LB_SHAKE_DURATION_MS, speedScale);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    peeStageMs += (float)limitedDt * speedScale;
    updateRbUnwrap();
    switch (peeStage) {
      case PEE_LUNGE: {
        bool allReached = true;
        for (int i = 0; i < 4; i++) {
          float finalGoal = clampGoal(lungeTarget(i));
          target[i] = finalGoal;
          int error = (int)lroundf(finalGoal) - adc[i];
          bool crossed =
              (error > 0 && lungeApproachSign[i] < 0) || (error < 0 && lungeApproachSign[i] > 0);
          if (!lungeLocked[i] && (abs(error) <= LUNGE_DEADBAND || crossed)) {
            lungeLocked[i] = true;
          }
          if (lungeLocked[i]) {
            brakeLeg(i);
            continue;
          }
          allReached = false;
          int pwm = constrain((int)(LUNGE_KP * (float)abs(error)), LUNGE_MIN_PWM, LUNGE_MAX_PWM);
          adcCommand[i] = error > 0 ? pwm : -pwm;
          driveADC(i, adcCommand[i]);
        }
        if (allReached) {
          for (int i = 0; i < 3; i++) {
            supportLocked[i] = true;
          }
          rbTransitionStart = (float)rbUnwrappedADC;
          Console.println("ACTION stage: LIFT-PREP (lunge reached)");
          peeStage = PEE_LIFT_PREP;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        } else if (now - peeStageWallStart >= LUNGE_MAX_MS) {
          brakeAllHardware();
          for (int i = 0; i < 3; i++) {
            supportLocked[i] = true;
          }
          rbTransitionStart = (float)rbUnwrappedADC;
          Console.println("WARN: LUNGE timeout; continue to LIFT-PREP");
          peeStage = PEE_LIFT_PREP;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LIFT_PREP: {
        for (int i = 0; i < 3; i++) {
          holdSupportLatched(i, clampGoal(lungeTarget(i)));
        }
        uint32_t elapsed = now - peeStageWallStart;
        float ratio = smooth((float)elapsed / (float)LIFT_PREP_MS);
        float frontGoal = rbRearGoalContinuous((float)liftFront);
        bool reached =
            trackRbContinuous(lerpf(rbTransitionStart, frontGoal, ratio), LIFT_ENTRY_DEADBAND);
        if (elapsed >= LIFT_PREP_MS && reached) {
          Console.println("ACTION stage: LIFT (RB front reached)");
          swingToRear = true;
          swingCyclesDone = 0;
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStage = PEE_LIFT;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        } else if (elapsed >= LIFT_PREP_MAX_MS) {
          Console.println("WARN: LIFT-PREP timeout; start swing");
          swingToRear = true;
          swingCyclesDone = 0;
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStage = PEE_LIFT;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LIFT: {
        for (int i = 0; i < 3; i++) {
          holdSupportLatched(i, clampGoal(lungeTarget(i)));
        }
        float halfMs = 0.5f * (float)swingCycleMs;
        float ratio = smooth(peeStageMs / halfMs);
        float endpoint = rbRearGoalContinuous(swingToRear ? (float)liftRear : (float)liftFront);
        bool reached = trackRbContinuous(lerpf(swingSegmentStart, endpoint, ratio), SWING_DEADBAND);
        bool halfDone = ratio >= 1.0f && reached;
        uint32_t halfTimeoutMs =
            (uint32_t)lroundf(halfMs / speedScale) + SWING_HALF_TIMEOUT_MARGIN_MS;
        bool halfTimeout = now - swingSegmentWallStart >= halfTimeoutMs;
        if (halfDone || halfTimeout) {
          if (halfTimeout && !reached) {
            Console.println("WARN: STAGE2 half-swing timeout; reverse anyway");
          }
          if (swingToRear) {
            swingToRear = false;
            Console.printf("ACTION STAGE2: rear reached, cycle %d/%d\n", swingCyclesDone + 1,
                           PEE_SWING_CYCLES);
          } else {
            swingCyclesDone++;
            if (swingCyclesDone >= PEE_SWING_CYCLES) {
              rbTransitionStart = (float)rbUnwrappedADC;
              Console.println("ACTION stage: STAGE3-RB-REAR");
              peeStage = PEE_RB_REAR;
              peeStageWallStart = now;
              peeStageMs = 0.0f;
              break;
            }
            swingToRear = true;
            Console.printf("ACTION STAGE2: cycle %d/%d complete\n", swingCyclesDone,
                           PEE_SWING_CYCLES);
          }
          swingSegmentStart = (float)rbUnwrappedADC;
          swingSegmentWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_RB_REAR: {
        brakeLeg(0);
        brakeLeg(1);
        brakeLeg(2);
        uint32_t elapsed = now - peeStageWallStart;
        float ratio = smooth((float)elapsed / (float)RB_REAR_MOVE_MS);
        float rearGoal = rbRearGoalContinuous((float)liftRear);
        bool reached =
            trackRbContinuous(lerpf(rbTransitionStart, rearGoal, ratio), RB_REAR_SEAT_DB);
        if ((elapsed >= RB_REAR_MOVE_MS && reached) || elapsed >= RB_REAR_MAX_MS) {
          if (!reached)
            Console.println("WARN: RB-REAR timeout; brake RB");
          brakeLeg(3);
          lbShakeCenterADC = clampGoal(lungeTarget(2));
          target[2] = lbShakeCenterADC;
          Console.printf("ACTION stage: LB-SHAKE center=%d range=%d..%d (RB locked)\n",
                         (int)lroundf(lbShakeCenterADC),
                         (int)lroundf(lbShakeCenterADC - LB_SHAKE_HALF_AMPLITUDE_ADC),
                         (int)lroundf(lbShakeCenterADC + LB_SHAKE_HALF_AMPLITUDE_ADC));
          peeStage = PEE_LB_SHAKE;
          peeStageWallStart = now;
          peeStageMs = 0.0f;
        }
        break;
      }
      case PEE_LB_SHAKE: {
        brakeLeg(0);
        brakeLeg(1);
        brakeLeg(3);
        uint32_t elapsed = now - peeStageWallStart;
        if (elapsed >= LB_SHAKE_DURATION_MS) {
          brakeLeg(2);
          Console.println("ACTION stage: HOME (trailing reset)");
          peeStage = PEE_HOME;
          finishAction(true);
          break;
        }
        uint32_t halfPosition = elapsed % LB_SHAKE_HALF_PERIOD_MS;
        bool positiveHalf = ((elapsed / LB_SHAKE_HALF_PERIOD_MS) & 1U) == 0U;
        float shakeGoal = lbShakeCenterADC + (positiveHalf ? (float)LB_SHAKE_HALF_AMPLITUDE_ADC
                                                           : -(float)LB_SHAKE_HALF_AMPLITUDE_ADC);
        shakeGoal = clampGoal(shakeGoal);
        target[2] = shakeGoal;
        int shakeError = (int)lroundf(shakeGoal) - adc[2];
        if (halfPosition >= LB_SHAKE_HALF_PERIOD_MS - LB_SHAKE_BRAKE_MS ||
            abs(shakeError) <= LB_SHAKE_DEADBAND) {
          brakeLeg(2);
        } else {
          int shakeCommand = shakeError > 0 ? LB_SHAKE_PWM : -LB_SHAKE_PWM;
          adcCommand[2] = shakeCommand;
          driveADC(2, shakeCommand);
        }
        break;
      }
      case PEE_HOME:
        brakeAllHardware();
        break;
      case PEE_DONE:
        brakeAllHardware();
        break;
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    peeStage = PEE_DONE;
    rbUnwrapReady = false;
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
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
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
  bool isTestHold() const override {
    return testHold;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    rollStableTiming = false;
    roll2HoldStarted = false;
    rollStageMs = 0;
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
  float ROLL1_SPAN_LF = 75.0f;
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
  long ROLL3_PUSH_DELTA_LB = +520;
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
  uint32_t ROLL3_HOLD_MS = 300;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_PUSH_MAX_MS = 2000;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_HOLD_MAX_MS = 1500;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_RETURN_MAX_MS = 1000;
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
        return "FAULT";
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
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** tipGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long tipGoal(int i) {
    float span = (i == LEG_LF)   ? ROLL1_SPAN_LF
                 : (i == LEG_RF) ? ROLL1_SPAN_RF
                 : (i == LEG_LB) ? ROLL1_SPAN_LB
                                 : ROLL1_SPAN_RB;
    return (long)CENTER[i] + bodyShift(i, ROLL1_DIR[i], lroundf(span));
  }
  /** rearGoal2：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long rearGoal2(int i) {
    float span = (i == LEG_LF) ? ROLL2_REAR_SPAN_LF : ROLL2_REAR_SPAN_RB;
    return (long)CENTER[i] + bodyShift(i, BODY_TAIL, lroundf(span));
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
  /** trackLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegRoll(int i, long goal, float kp, int minPwm, int maxPwm, int deadband) {
    target[i] = (float)goal;
    if (rollMoveLocked[i]) {
      brakeLeg(i);
      return;
    }
    long error = goal - rollADC[i];
    if (longAbs(error) <= (long)deadband) {
      rollMoveLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int scaledMin = constrain((int)lroundf((float)minPwm * speedScale), 120, MAX_PWM);
    int scaledMax = constrain((int)lroundf((float)maxPwm * speedScale), scaledMin, MAX_PWM);
    int pwm = constrain((int)(kp * (float)longAbs(error) * speedScale), scaledMin, scaledMax);
    adcCommand[i] = error > 0 ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** lockLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void lockLegRoll(int i, long goal) {
    target[i] = (float)goal;
    brakeLeg(i);
  }
  /** rollStallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallReset() {
    for (int i = 0; i < 4; i++) {
      rollStallT0[i] = 0;
      rollStallAdc[i] = 0;
      rollStallFlag[i] = false;
    }
  }
  /** checkRollStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkRollStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (rollStallT0[i] == 0) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (now - rollStallT0[i] >= STALL_WINDOW_MS) {
      if (longAbs(rollADC[i] - rollStallAdc[i]) < (long)STALL_MOVE_MIN)
        return true;
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
    }
    return false;
  }
  /** rollStallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkRollStall(i, now) && !rollStallFlag[i]) {
        rollStallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d rollADC=%ld)\n", i, electricalPWM[i], rollADC[i]);
      }
    }
  }
  /** rollLegSettled：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollLegSettled(int i, long goal, int doneDeadband) {
    return rollMoveLocked[i] || longAbs(goal - rollADC[i]) <= (long)doneDeadband;
  }
  /** rollStableForMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollStableForMs(float nowMs, bool condition, uint32_t requiredMs) {
    if (!condition) {
      rollStableTiming = false;
      return false;
    }
    if (!rollStableTiming) {
      rollStableTiming = true;
      rollStableStartMs = nowMs;
    }
    return nowMs - rollStableStartMs >= (float)requiredMs;
  }
  /** beginPushState：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginPushState(RollPushState s, uint32_t now) {
    pushState = s;
    pushStateStart = now;
    rollStableTiming = false;
    rollStallReset();
    for (int i = 0; i < 4; i++)
      rollMoveLocked[i] = false;
    if (s == P3_RETURN_AND_RB) {
      rollMoveLocked[LEG_LF] = true;
      rollMoveLocked[LEG_LB] = true;
    } else if (s == P3_FINISHED) {
      for (int i = 0; i < 4; i++)
        rollMoveLocked[i] = true;
    }
    if (s == P3_PUSH_OUT) {
      Console.println("ACTION stage: PUSH-A (push out RF head-side, LB delayed tail-side)");
    } else if (s == P3_HOLD_AND_LF) {
      Console.println("ACTION stage: PUSH-B (hold RF/LB, LF back to center)");
    } else if (s == P3_RETURN_AND_RB) {
      Console.println("ACTION stage: PUSH-C (reverse RF, brake-lock LB, RB back to center)");
    }
  }
  /** enterRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterRollStage(RollStage s, uint32_t now) {
    rStage = s;
    stageWallStart = now;
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      legArrived[i] = false;
      rollMoveLocked[i] = false;
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
    }
    switch (s) {
      case R_TIP:
        Console.println("ACTION stage: TIP (continuous ADC targets, may cross 0/4095)");
        for (int i = 0; i < 4; i++) {
          moveGoal[i] = tipGoal(i);
          holdGoal[i] = moveGoal[i];
        }
        break;
      case R_INERTIA:
        Console.println("ACTION stage: INERTIA (RF/LB lock, LF/RB swing tail-side)");
        moveGoal[LEG_RF] = holdGoal[LEG_RF] = tipGoal(LEG_RF);
        moveGoal[LEG_LB] = holdGoal[LEG_LB] = tipGoal(LEG_LB);
        moveGoal[LEG_LF] = holdGoal[LEG_LF] = rearGoal2(LEG_LF);
        moveGoal[LEG_RB] = holdGoal[LEG_RB] = rearGoal2(LEG_RB);
        break;
      case R_PUSH:
        for (int i = 0; i < 4; i++)
          pushStart[i] = rollADC[i];
        pushGoal[LEG_RF] =
            pushStart[LEG_RF] + bodyShift(LEG_RF, ROLL3_PUSH_DIR_RF, longAbs(ROLL3_PUSH_DELTA_RF));
        pushGoal[LEG_LB] =
            pushStart[LEG_LB] + bodyShift(LEG_LB, ROLL3_PUSH_DIR_LB, longAbs(ROLL3_PUSH_DELTA_LB));
        returnGoal[LEG_RF] = pushGoal[LEG_RF] +
                             bodyShift(LEG_RF, ROLL3_RETURN_DIR_RF, longAbs(ROLL3_RETURN_DELTA_RF));
        returnGoal[LEG_LB] = pushGoal[LEG_LB];
        holdGoal[LEG_RF] = tipGoal(LEG_RF);
        holdGoal[LEG_LB] = tipGoal(LEG_LB);
        holdGoal[LEG_LF] = rearGoal2(LEG_LF);
        holdGoal[LEG_RB] = rearGoal2(LEG_RB);
        Console.printf("P3 start: RF=%ld LB=%ld push RF=%ld LB=%ld return RF=%ld LB=%ld\n",
                       pushStart[LEG_RF], pushStart[LEG_LB], pushGoal[LEG_RF], pushGoal[LEG_LB],
                       returnGoal[LEG_RF], returnGoal[LEG_LB]);
        beginPushState(P3_PUSH_OUT, now);
        break;
      default:
        break;
    }
  }
  /** advanceRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void advanceRollStage(RollStage next, RollStage done, uint32_t now) {
    bool nextEnabled = (next == R_INERTIA) ? STAGE2_ON : (next == R_PUSH) ? STAGE3_ON : true;
    if (!nextEnabled) {
      testHold = true;
      rStage = R_DONE;
      pushState = P3_FINISHED;
      rollStallReset();
      Console.printf(
          "TEST STOP: stage%d done, switch for stage%d is off; hold pose (use b/s to intervene)\n",
          (int)done + 1, (int)next + 1);
      printPosition("TEST STOP");
      return;
    }
    enterRollStage(next, now);
  }
  /** runTip：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runTip(uint32_t now) {
    uint32_t tipElapsed = now - stageWallStart;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_RF && tipElapsed < ROLL1_RF_DELAY_MS) {
        brakeLeg(i);
        continue;
      }
      trackLegRoll(i, moveGoal[i], ROLL1_KP, ROLL1_MIN_PWM, ROLL1_MAX_PWM, ROLL1_DEADBAND);
    }
    for (int i = 0; i < 4; i++) {
      if (i == LEG_RF && tipElapsed < ROLL1_RF_DELAY_MS)
        continue;
      if (!legArrived[i] && longAbs(moveGoal[i] - rollADC[i]) <= (long)ROLL1_DEADBAND) {
        legArrived[i] = true;
        Console.printf("TIP arrived ch%d goal=%ld t=%lums\n", i, moveGoal[i],
                       (unsigned long)(now - stageWallStart));
      }
    }
    bool settled = true;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_RF && tipElapsed < ROLL1_RF_DELAY_MS) {
        settled = false;
        continue;
      }
      if (!rollLegSettled(i, moveGoal[i], ROLL1_DONE_DEADBAND))
        settled = false;
    }
    if (rollStableForMs(rollStageMs, settled, ROLL1_STABLE_MS)) {
      Console.println("TIP done: four legs settled, go stage2 immediately");
      advanceRollStage(R_INERTIA, R_TIP, now);
      return;
    }
    if (now - stageWallStart >= ROLL1_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: TIP timeout, force stage2 (continue-on-timeout)");
        advanceRollStage(R_INERTIA, R_TIP, now);
      } else {
        enterFault("TIP ADC target timeout");
      }
    }
  }
  /** runInertia：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runInertia(uint32_t now) {
    lockLegRoll(LEG_RF, holdGoal[LEG_RF]);
    lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
    trackLegRoll(LEG_LF, moveGoal[LEG_LF], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    trackLegRoll(LEG_RB, moveGoal[LEG_RB], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    bool lfOk = rollLegSettled(LEG_LF, moveGoal[LEG_LF], ROLL2_DONE_DEADBAND);
    bool rbOk = rollLegSettled(LEG_RB, moveGoal[LEG_RB], ROLL2_DONE_DEADBAND);
    if (!roll2HoldStarted && rollStableForMs(rollStageMs, lfOk && rbOk, ROLL2_STABLE_MS)) {
      roll2HoldStarted = true;
      roll2HoldStart = now;
      Console.printf("INERTIA settled: hold %lums for the body to keep rolling\n",
                     (unsigned long)ROLL2_HOLD_MS);
    }
    if (roll2HoldStarted && now - roll2HoldStart >= ROLL2_HOLD_MS && lfOk && rbOk) {
      Console.println("INERTIA done: go stage3");
      advanceRollStage(R_PUSH, R_INERTIA, now);
      return;
    }
    if (now - stageWallStart >= ROLL2_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: INERTIA timeout, force stage3 (continue-on-timeout)");
        advanceRollStage(R_PUSH, R_INERTIA, now);
      } else {
        enterFault("INERTIA ADC target timeout");
      }
    }
  }
  /** runPush：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPush(uint32_t now) {
    uint32_t t = now - pushStateStart;
    if (pushState == P3_PUSH_OUT) {
      trackLegRoll(LEG_RF, pushGoal[LEG_RF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      if (t < ROLL3_LB_DELAY_MS) {
        lockLegRoll(LEG_LB, pushStart[LEG_LB]);
      } else {
        trackLegRoll(LEG_LB, pushGoal[LEG_LB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      lockLegRoll(LEG_LF, holdGoal[LEG_LF]);
      lockLegRoll(LEG_RB, holdGoal[LEG_RB]);
      bool rfOk = rollLegSettled(LEG_RF, pushGoal[LEG_RF], ROLL3_DONE_DEADBAND);
      bool lbOk = rollLegSettled(LEG_LB, pushGoal[LEG_LB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, rfOk && lbOk, ROLL3_STABLE_MS)) {
        Console.printf("P3A reached: RF=%ld LB=%ld\n", rollADC[LEG_RF], rollADC[LEG_LB]);
        beginPushState(P3_HOLD_AND_LF, now);
        return;
      }
      if (t >= ROLL3_PUSH_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3A timeout, continue P3B (continue-on-timeout)");
          beginPushState(P3_HOLD_AND_LF, now);
        } else {
          enterFault("P3A push ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_HOLD_AND_LF) {
      lockLegRoll(LEG_RF, pushGoal[LEG_RF]);
      lockLegRoll(LEG_LB, pushGoal[LEG_LB]);
      lockLegRoll(LEG_RB, holdGoal[LEG_RB]);
      if (t < ROLL3_LF_DELAY_MS) {
        lockLegRoll(LEG_LF, holdGoal[LEG_LF]);
      } else {
        trackLegRoll(LEG_LF, (long)CENTER[LEG_LF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool rfOk = longAbs(pushGoal[LEG_RF] - rollADC[LEG_RF]) <= (long)ROLL3_DONE_DEADBAND;
      bool lbOk = longAbs(pushGoal[LEG_LB] - rollADC[LEG_LB]) <= (long)ROLL3_DONE_DEADBAND;
      bool lfOk = longAbs((long)CENTER[LEG_LF] - rollADC[LEG_LF]) <= (long)ROLL3_DONE_DEADBAND;
      bool holdElapsed = t >= ROLL3_HOLD_MS;
      if (rollStableForMs(rollStageMs, holdElapsed && rfOk && lbOk && lfOk, ROLL3_STABLE_MS)) {
        Console.printf("P3B reached: RF=%ld LB=%ld LF=%d\n", rollADC[LEG_RF], rollADC[LEG_LB],
                       adc[LEG_LF]);
        beginPushState(P3_RETURN_AND_RB, now);
        return;
      }
      if (t >= ROLL3_HOLD_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3B timeout, continue P3C (continue-on-timeout)");
          beginPushState(P3_RETURN_AND_RB, now);
        } else {
          enterFault("P3B hold/LF ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_RETURN_AND_RB) {
      trackLegRoll(LEG_RF, returnGoal[LEG_RF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      lockLegRoll(LEG_LB, pushGoal[LEG_LB]);
      lockLegRoll(LEG_LF, (long)CENTER[LEG_LF]);
      if (t < ROLL3_RB_DELAY_MS) {
        lockLegRoll(LEG_RB, holdGoal[LEG_RB]);
      } else {
        trackLegRoll(LEG_RB, (long)CENTER[LEG_RB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool rfOk = rollLegSettled(LEG_RF, returnGoal[LEG_RF], ROLL3_DONE_DEADBAND);
      bool rbOk = rollLegSettled(LEG_RB, (long)CENTER[LEG_RB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, rfOk && rbOk, ROLL3_STABLE_MS)) {
        pushState = P3_FINISHED;
        for (int i = 0; i < 4; i++)
          brakeLeg(i);
        Console.printf("P3C reached: RF=%ld LB=%ld RB=%d; trailing reset\n", rollADC[LEG_RF],
                       rollADC[LEG_LB], adc[LEG_RB]);
        finishAction(true);
        return;
      }
      if (t >= ROLL3_RETURN_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3C timeout, trailing reset anyway");
          pushState = P3_FINISHED;
          for (int i = 0; i < 4; i++)
            brakeLeg(i);
          finishAction(true);
        } else {
          enterFault("P3C return/RB ADC timeout");
        }
      }
      return;
    }
    brakeAllHardware();
  }
  /** rollStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* rollStageName() {
    if (testHold)
      return "TEST-HOLD";
    if (rStage == R_TIP)
      return "TIP";
    if (rStage == R_INERTIA)
      return "INERTIA";
    if (rStage == R_PUSH) {
      switch (pushState) {
        case P3_PUSH_OUT:
          return "PUSH-A";
        case P3_HOLD_AND_LF:
          return "PUSH-B";
        case P3_RETURN_AND_RB:
          return "PUSH-C";
        default:
          return "PUSH";
      }
    }
    return "DONE";
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return rollStageName();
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION tip: span LF=%.0f RF=%.0f LB=%.0f RB=%.0f ADC | dir LF=%d RF=%d LB=%d RB=%d (+1 "
        "head)\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, ROLL1_DIR[LEG_LF],
        ROLL1_DIR[LEG_RF], ROLL1_DIR[LEG_LB], ROLL1_DIR[LEG_RB]);
    Console.printf(
        "ACTION tip goals: LF=%ld RF=%ld LB=%ld RB=%ld | kp=%.2f pwm=%d..%d db=%d doneDB=%d "
        "rfDelay=%lums stable=%lums max=%lums\n",
        tipGoal(LEG_LF), tipGoal(LEG_RF), tipGoal(LEG_LB), tipGoal(LEG_RB), ROLL1_KP, ROLL1_MIN_PWM,
        ROLL1_MAX_PWM, ROLL1_DEADBAND, ROLL1_DONE_DEADBAND, (unsigned long)ROLL1_RF_DELAY_MS,
        (unsigned long)ROLL1_STABLE_MS, (unsigned long)ROLL1_MAX_MS);
    Console.printf(
        "ACTION inertia: rearSpan LF=%.0f RB=%.0f ADC | goals LF=%ld RB=%ld | kp=%.2f pwm=%d..%d "
        "db=%d doneDB=%d\n",
        ROLL2_REAR_SPAN_LF, ROLL2_REAR_SPAN_RB, rearGoal2(LEG_LF), rearGoal2(LEG_RB), ROLL2_KP,
        ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND, ROLL2_DONE_DEADBAND);
    Console.printf(
        "ACTION inertia time: stable=%lums hold=%lums max=%lums | hold goals RF=%ld LB=%ld\n",
        (unsigned long)ROLL2_STABLE_MS, (unsigned long)ROLL2_HOLD_MS, (unsigned long)ROLL2_MAX_MS,
        holdGoal[LEG_RF], holdGoal[LEG_LB]);
    Console.printf(
        "ACTION push: delta RF=%ld LB=%ld | return RF=%ld (LB return=%ld reserved; P3C brake-locks "
        "LB)\n",
        ROLL3_PUSH_DELTA_RF, ROLL3_PUSH_DELTA_LB, ROLL3_RETURN_DELTA_RF, ROLL3_RETURN_DELTA_LB);
    Console.printf(
        "ACTION push ctrl: kp=%.2f pwm=%d..%d db=%d doneDB=%d stable=%lums | P3A/P3B brake-latch "
        "only | P3C RF/RB move, LB brake-lock\n",
        ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM, ROLL3_DEADBAND, ROLL3_DONE_DEADBAND,
        (unsigned long)ROLL3_STABLE_MS);
    Console.printf(
        "ACTION push time (wall clock): lbDelay=%lums lfDelay=%lums rbDelay=%lums hold=%lums "
        "pushMax=%lums holdMax=%lums returnMax=%lums\n",
        (unsigned long)ROLL3_LB_DELAY_MS, (unsigned long)ROLL3_LF_DELAY_MS,
        (unsigned long)ROLL3_RB_DELAY_MS, (unsigned long)ROLL3_HOLD_MS,
        (unsigned long)ROLL3_PUSH_MAX_MS, (unsigned long)ROLL3_HOLD_MAX_MS,
        (unsigned long)ROLL3_RETURN_MAX_MS);
    Console.printf(
        "ACTION guard: continueOnTimeout=%d stallAbort=%d stallWindow=%lums stallMove<%d "
        "stallPwm>=%d totalMax=%lums\n",
        CONTINUE_ON_STAGE_TIMEOUT ? 1 : 0, ROLL_STALL_ABORT ? 1 : 0, (unsigned long)STALL_WINDOW_MS,
        STALL_MOVE_MIN, STALL_CHECK_PWM, (unsigned long)ROLL_TOTAL_MAX_MS);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d stage3=%d (0 = stop before that stage, hold "
        "pose)\n",
        STAGE1_ON, STAGE2_ON, STAGE3_ON);
    Console.printf(
        "ACTION now: stage=%s scale=%.2f rollADC=%ld,%ld,%ld,%ld stageMs=%.0f wall=%lums\n",
        actionStageName(), speedScale, rollADC[LEG_LF], rollADC[LEG_RF], rollADC[LEG_LB],
        rollADC[LEG_RB], rollStageMs, (unsigned long)(millis() - stageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    initRollAdc();
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    pushState = P3_FINISHED;
    rollTotalWarned = false;
    testHold = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)rollADC[i];
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
      legArrived[i] = false;
      rollMoveLocked[i] = false;
    }
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      rStage = R_DONE;
      stageWallStart = now;
      for (int i = 0; i < 4; i++)
        holdGoal[i] = (long)CENTER[i];
      Console.println("TEST STOP: stage1 switch off, roll not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    Console.printf(
        "ACTION start: roll left tip spans LF=%.0f RF=%.0f LB=%.0f RB=%.0f scale=%.2f "
        "totalMax=%lums\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, speedScale,
        (unsigned long)ROLL_TOTAL_MAX_MS);
    enterRollStage(R_TIP, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    rollStageMs += (float)limitedDt * speedScale;
    updateRollAdc();
    rollStallCheck(now);
    if (testHold) {
      for (int i = 0; i < 4; i++)
        lockLegRoll(i, holdGoal[i]);
      return;
    }
    switch (rStage) {
      case R_TIP:
        runTip(now);
        break;
      case R_INERTIA:
        runInertia(now);
        break;
      case R_PUSH:
        runPush(now);
        break;
      case R_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (ROLL_STALL_ABORT) {
      for (int i = 0; i < 4; i++) {
        if (rollStallFlag[i]) {
          enterFault("leg stall detected");
          return;
        }
      }
    }
    if (!rollTotalWarned && now - actionStartWall >= ROLL_TOTAL_MAX_MS) {
      rollTotalWarned = true;
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: roll total timeout, keep current stage");
      } else {
        enterFault("roll total timeout");
      }
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    rStage = R_DONE;
    pushState = P3_FINISHED;
    testHold = false;
    rollUnwrapReady = false;
    rollStallReset();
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
````

## src/actions/RollRightAction.h

````cpp
/** RollRightAction：右翻滚动作；参数值和阶段公式从 复位最终+右翻滚最终(2).txt 迁移。
 * 输入：统一滤波ADC；输出：Leg PWM/刹车；update每10ms，时间轴不混用。
 * 时间：阶段轨迹按dt×本动作speedScale；墙钟停顿/保护按now差值，不能只凭_MS后缀判断。
 * *_SPAN/DELTA=ADC行程，KP=比例力度，*_PWM=0..255，*_DEADBAND=停止容差。
 * 安全：满刹车为双路255；保留原告警/超时推进，具体保护策略见本类参数与交付文档。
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
  bool isTestHold() const override {
    return testHold;
  }
  /** 立即刹车并作废当前阶段；下一次begin从动作起点重新初始化，速度/调参保留。 */
  void cancel() override {
    ActionSupport::cancel();
    state = ST_MANUAL_BRAKE;
    stateStart = millis();
    testHold = false;
    rollStableTiming = false;
    roll2HoldStarted = false;
    rollStageMs = 0;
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
  float ROLL1_SPAN_LF = 1080.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RF = 75.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_LB = 10.0f;
  // ADC行程/偏置，默认与方向见声明；调大摆幅增加，目标必须通过validate软限位校验；不直接受speedScale影响。
  float ROLL1_SPAN_RB = 1080.0f;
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
  long ROLL3_PUSH_DELTA_RB = +520;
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
  uint32_t ROLL3_HOLD_MS = 300;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_PUSH_MAX_MS = 2000;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_HOLD_MAX_MS = 1500;
  // 保护/告警墙钟毫秒；不随speedScale变；到时处理按原函数（继续/告警/刹车）保留。
  const uint32_t ROLL3_RETURN_MAX_MS = 1000;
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
        return "FAULT";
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
    float error = goal - (float)adc[i];
    float errorAbs = fabsf(error);
    if (errorAbs <= LOCK_DEADBAND) {
      brakeLeg(i);
      return;
    }
    int pwm = constrain((int)(LOCK_KP * errorAbs), LOCK_MIN_PWM, LOCK_MAX_PWM);
    int command = error > 0.0f ? pwm : -pwm;
    adcCommand[i] = command;
    driveADC(i, command);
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
  /** tipGoal：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long tipGoal(int i) {
    float span = (i == LEG_LF)   ? ROLL1_SPAN_LF
                 : (i == LEG_RF) ? ROLL1_SPAN_RF
                 : (i == LEG_LB) ? ROLL1_SPAN_LB
                                 : ROLL1_SPAN_RB;
    return (long)CENTER[i] + bodyShift(i, ROLL1_DIR[i], lroundf(span));
  }
  /** rearGoal2：原阶段/轨迹步骤；主循环调用，有限执行。 */
  long rearGoal2(int i) {
    float span = (i == LEG_RF) ? ROLL2_REAR_SPAN_RF : ROLL2_REAR_SPAN_LB;
    return (long)CENTER[i] + bodyShift(i, BODY_TAIL, lroundf(span));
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
  /** trackLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void trackLegRoll(int i, long goal, float kp, int minPwm, int maxPwm, int deadband) {
    target[i] = (float)goal;
    if (rollMoveLocked[i]) {
      brakeLeg(i);
      return;
    }
    long error = goal - rollADC[i];
    if (longAbs(error) <= (long)deadband) {
      rollMoveLocked[i] = true;
      brakeLeg(i);
      return;
    }
    int scaledMin = constrain((int)lroundf((float)minPwm * speedScale), 120, MAX_PWM);
    int scaledMax = constrain((int)lroundf((float)maxPwm * speedScale), scaledMin, MAX_PWM);
    int pwm = constrain((int)(kp * (float)longAbs(error) * speedScale), scaledMin, scaledMax);
    adcCommand[i] = error > 0 ? pwm : -pwm;
    driveADC(i, adcCommand[i]);
  }
  /** lockLegRoll：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void lockLegRoll(int i, long goal) {
    target[i] = (float)goal;
    brakeLeg(i);
  }
  /** rollStallReset：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallReset() {
    for (int i = 0; i < 4; i++) {
      rollStallT0[i] = 0;
      rollStallAdc[i] = 0;
      rollStallFlag[i] = false;
    }
  }
  /** checkRollStall：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool checkRollStall(int i, uint32_t now) {
    if (abs(electricalPWM[i]) < STALL_CHECK_PWM) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (rollStallT0[i] == 0) {
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
      return false;
    }
    if (now - rollStallT0[i] >= STALL_WINDOW_MS) {
      if (longAbs(rollADC[i] - rollStallAdc[i]) < (long)STALL_MOVE_MIN)
        return true;
      rollStallT0[i] = now;
      rollStallAdc[i] = rollADC[i];
    }
    return false;
  }
  /** rollStallCheck：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void rollStallCheck(uint32_t now) {
    for (int i = 0; i < 4; i++) {
      if (checkRollStall(i, now) && !rollStallFlag[i]) {
        rollStallFlag[i] = true;
        Console.printf("WARN stall ch%d (pwm=%d rollADC=%ld)\n", i, electricalPWM[i], rollADC[i]);
      }
    }
  }
  /** rollLegSettled：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollLegSettled(int i, long goal, int doneDeadband) {
    return rollMoveLocked[i] || longAbs(goal - rollADC[i]) <= (long)doneDeadband;
  }
  /** rollStableForMs：原阶段/轨迹步骤；主循环调用，有限执行。 */
  bool rollStableForMs(float nowMs, bool condition, uint32_t requiredMs) {
    if (!condition) {
      rollStableTiming = false;
      return false;
    }
    if (!rollStableTiming) {
      rollStableTiming = true;
      rollStableStartMs = nowMs;
    }
    return nowMs - rollStableStartMs >= (float)requiredMs;
  }
  /** beginPushState：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginPushState(RollPushState s, uint32_t now) {
    pushState = s;
    pushStateStart = now;
    rollStableTiming = false;
    rollStallReset();
    for (int i = 0; i < 4; i++)
      rollMoveLocked[i] = false;
    if (s == P3_RETURN_AND_LB) {
      rollMoveLocked[LEG_RF] = true;
      rollMoveLocked[LEG_RB] = true;
    } else if (s == P3_FINISHED) {
      for (int i = 0; i < 4; i++)
        rollMoveLocked[i] = true;
    }
    if (s == P3_PUSH_OUT) {
      Console.println("ACTION stage: PUSH-A (push out LF head-side, RB delayed tail-side)");
    } else if (s == P3_HOLD_AND_RF) {
      Console.println("ACTION stage: PUSH-B (hold LF/RB, RF back to center)");
    } else if (s == P3_RETURN_AND_LB) {
      Console.println("ACTION stage: PUSH-C (reverse LF, brake-lock RB, LB back to center)");
    }
  }
  /** enterRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void enterRollStage(RollStage s, uint32_t now) {
    rStage = s;
    stageWallStart = now;
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      legArrived[i] = false;
      rollMoveLocked[i] = false;
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
    }
    switch (s) {
      case R_TIP:
        Console.println("ACTION stage: TIP (continuous ADC targets, may cross 0/4095)");
        for (int i = 0; i < 4; i++) {
          moveGoal[i] = tipGoal(i);
          holdGoal[i] = moveGoal[i];
        }
        break;
      case R_INERTIA:
        Console.println("ACTION stage: INERTIA (LF/RB lock, RF/LB swing tail-side)");
        moveGoal[LEG_LF] = holdGoal[LEG_LF] = tipGoal(LEG_LF);
        moveGoal[LEG_RB] = holdGoal[LEG_RB] = tipGoal(LEG_RB);
        moveGoal[LEG_RF] = holdGoal[LEG_RF] = rearGoal2(LEG_RF);
        moveGoal[LEG_LB] = holdGoal[LEG_LB] = rearGoal2(LEG_LB);
        break;
      case R_PUSH:
        for (int i = 0; i < 4; i++)
          pushStart[i] = rollADC[i];
        pushGoal[LEG_LF] =
            pushStart[LEG_LF] + bodyShift(LEG_LF, ROLL3_PUSH_DIR_LF, longAbs(ROLL3_PUSH_DELTA_LF));
        pushGoal[LEG_RB] =
            pushStart[LEG_RB] + bodyShift(LEG_RB, ROLL3_PUSH_DIR_RB, longAbs(ROLL3_PUSH_DELTA_RB));
        returnGoal[LEG_LF] = pushGoal[LEG_LF] +
                             bodyShift(LEG_LF, ROLL3_RETURN_DIR_LF, longAbs(ROLL3_RETURN_DELTA_LF));
        returnGoal[LEG_RB] = pushGoal[LEG_RB];
        holdGoal[LEG_LF] = tipGoal(LEG_LF);
        holdGoal[LEG_RB] = tipGoal(LEG_RB);
        holdGoal[LEG_RF] = rearGoal2(LEG_RF);
        holdGoal[LEG_LB] = rearGoal2(LEG_LB);
        Console.printf("P3 start: LF=%ld RB=%ld push LF=%ld RB=%ld return LF=%ld RB=%ld\n",
                       pushStart[LEG_LF], pushStart[LEG_RB], pushGoal[LEG_LF], pushGoal[LEG_RB],
                       returnGoal[LEG_LF], returnGoal[LEG_RB]);
        beginPushState(P3_PUSH_OUT, now);
        break;
      default:
        break;
    }
  }
  /** advanceRollStage：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void advanceRollStage(RollStage next, RollStage done, uint32_t now) {
    bool nextEnabled = (next == R_INERTIA) ? STAGE2_ON : (next == R_PUSH) ? STAGE3_ON : true;
    if (!nextEnabled) {
      testHold = true;
      rStage = R_DONE;
      pushState = P3_FINISHED;
      rollStallReset();
      Console.printf(
          "TEST STOP: stage%d done, switch for stage%d is off; hold pose (use b/s to intervene)\n",
          (int)done + 1, (int)next + 1);
      printPosition("TEST STOP");
      return;
    }
    enterRollStage(next, now);
  }
  /** runTip：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runTip(uint32_t now) {
    uint32_t tipElapsed = now - stageWallStart;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS) {
        brakeLeg(i);
        continue;
      }
      trackLegRoll(i, moveGoal[i], ROLL1_KP, ROLL1_MIN_PWM, ROLL1_MAX_PWM, ROLL1_DEADBAND);
    }
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS)
        continue;
      if (!legArrived[i] && longAbs(moveGoal[i] - rollADC[i]) <= (long)ROLL1_DEADBAND) {
        legArrived[i] = true;
        Console.printf("TIP arrived ch%d goal=%ld t=%lums\n", i, moveGoal[i],
                       (unsigned long)(now - stageWallStart));
      }
    }
    bool settled = true;
    for (int i = 0; i < 4; i++) {
      if (i == LEG_LF && tipElapsed < ROLL1_LF_DELAY_MS) {
        settled = false;
        continue;
      }
      if (!rollLegSettled(i, moveGoal[i], ROLL1_DONE_DEADBAND))
        settled = false;
    }
    if (rollStableForMs(rollStageMs, settled, ROLL1_STABLE_MS)) {
      Console.println("TIP done: four legs settled, go stage2 immediately");
      advanceRollStage(R_INERTIA, R_TIP, now);
      return;
    }
    if (now - stageWallStart >= ROLL1_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: TIP timeout, force stage2 (continue-on-timeout)");
        advanceRollStage(R_INERTIA, R_TIP, now);
      } else {
        enterFault("TIP ADC target timeout");
      }
    }
  }
  /** runInertia：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runInertia(uint32_t now) {
    lockLegRoll(LEG_LF, holdGoal[LEG_LF]);
    lockLegRoll(LEG_RB, holdGoal[LEG_RB]);
    trackLegRoll(LEG_RF, moveGoal[LEG_RF], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    trackLegRoll(LEG_LB, moveGoal[LEG_LB], ROLL2_KP, ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND);
    bool rfOk = rollLegSettled(LEG_RF, moveGoal[LEG_RF], ROLL2_DONE_DEADBAND);
    bool lbOk = rollLegSettled(LEG_LB, moveGoal[LEG_LB], ROLL2_DONE_DEADBAND);
    if (!roll2HoldStarted && rollStableForMs(rollStageMs, rfOk && lbOk, ROLL2_STABLE_MS)) {
      roll2HoldStarted = true;
      roll2HoldStart = now;
      Console.printf("INERTIA settled: hold %lums for the body to keep rolling\n",
                     (unsigned long)ROLL2_HOLD_MS);
    }
    if (roll2HoldStarted && now - roll2HoldStart >= ROLL2_HOLD_MS && rfOk && lbOk) {
      Console.println("INERTIA done: go stage3");
      advanceRollStage(R_PUSH, R_INERTIA, now);
      return;
    }
    if (now - stageWallStart >= ROLL2_MAX_MS) {
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: INERTIA timeout, force stage3 (continue-on-timeout)");
        advanceRollStage(R_PUSH, R_INERTIA, now);
      } else {
        enterFault("INERTIA ADC target timeout");
      }
    }
  }
  /** runPush：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runPush(uint32_t now) {
    uint32_t t = now - pushStateStart;
    if (pushState == P3_PUSH_OUT) {
      trackLegRoll(LEG_LF, pushGoal[LEG_LF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      if (t < ROLL3_RB_DELAY_MS) {
        lockLegRoll(LEG_RB, pushStart[LEG_RB]);
      } else {
        trackLegRoll(LEG_RB, pushGoal[LEG_RB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      lockLegRoll(LEG_RF, holdGoal[LEG_RF]);
      lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      bool lfOk = rollLegSettled(LEG_LF, pushGoal[LEG_LF], ROLL3_DONE_DEADBAND);
      bool rbOk = rollLegSettled(LEG_RB, pushGoal[LEG_RB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, lfOk && rbOk, ROLL3_STABLE_MS)) {
        Console.printf("P3A reached: LF=%ld RB=%ld\n", rollADC[LEG_LF], rollADC[LEG_RB]);
        beginPushState(P3_HOLD_AND_RF, now);
        return;
      }
      if (t >= ROLL3_PUSH_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3A timeout, continue P3B (continue-on-timeout)");
          beginPushState(P3_HOLD_AND_RF, now);
        } else {
          enterFault("P3A push ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_HOLD_AND_RF) {
      lockLegRoll(LEG_LF, pushGoal[LEG_LF]);
      lockLegRoll(LEG_RB, pushGoal[LEG_RB]);
      lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      if (t < ROLL3_RF_DELAY_MS) {
        lockLegRoll(LEG_RF, holdGoal[LEG_RF]);
      } else {
        trackLegRoll(LEG_RF, (long)CENTER[LEG_RF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool lfOk = longAbs(pushGoal[LEG_LF] - rollADC[LEG_LF]) <= (long)ROLL3_DONE_DEADBAND;
      bool rbOk = longAbs(pushGoal[LEG_RB] - rollADC[LEG_RB]) <= (long)ROLL3_DONE_DEADBAND;
      bool rfOk = longAbs((long)CENTER[LEG_RF] - rollADC[LEG_RF]) <= (long)ROLL3_DONE_DEADBAND;
      bool holdElapsed = t >= ROLL3_HOLD_MS;
      if (rollStableForMs(rollStageMs, holdElapsed && lfOk && rbOk && rfOk, ROLL3_STABLE_MS)) {
        Console.printf("P3B reached: LF=%ld RB=%ld RF=%d\n", rollADC[LEG_LF], rollADC[LEG_RB],
                       adc[LEG_RF]);
        beginPushState(P3_RETURN_AND_LB, now);
        return;
      }
      if (t >= ROLL3_HOLD_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3B timeout, continue P3C (continue-on-timeout)");
          beginPushState(P3_RETURN_AND_LB, now);
        } else {
          enterFault("P3B hold/RF ADC timeout");
        }
      }
      return;
    }
    if (pushState == P3_RETURN_AND_LB) {
      trackLegRoll(LEG_LF, returnGoal[LEG_LF], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                   ROLL3_DEADBAND);
      lockLegRoll(LEG_RB, pushGoal[LEG_RB]);
      lockLegRoll(LEG_RF, (long)CENTER[LEG_RF]);
      if (t < ROLL3_LB_DELAY_MS) {
        lockLegRoll(LEG_LB, holdGoal[LEG_LB]);
      } else {
        trackLegRoll(LEG_LB, (long)CENTER[LEG_LB], ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM,
                     ROLL3_DEADBAND);
      }
      bool lfOk = rollLegSettled(LEG_LF, returnGoal[LEG_LF], ROLL3_DONE_DEADBAND);
      bool lbOk = rollLegSettled(LEG_LB, (long)CENTER[LEG_LB], ROLL3_DONE_DEADBAND);
      if (rollStableForMs(rollStageMs, lfOk && lbOk, ROLL3_STABLE_MS)) {
        pushState = P3_FINISHED;
        for (int i = 0; i < 4; i++)
          brakeLeg(i);
        Console.printf("P3C reached: LF=%ld RB=%ld LB=%d; trailing reset\n", rollADC[LEG_LF],
                       rollADC[LEG_RB], adc[LEG_LB]);
        finishAction(true);
        return;
      }
      if (t >= ROLL3_RETURN_MAX_MS) {
        if (CONTINUE_ON_STAGE_TIMEOUT) {
          Console.println("WARN: P3C timeout, trailing reset anyway");
          pushState = P3_FINISHED;
          for (int i = 0; i < 4; i++)
            brakeLeg(i);
          finishAction(true);
        } else {
          enterFault("P3C return/LB ADC timeout");
        }
      }
      return;
    }
    brakeAllHardware();
  }
  /** rollStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* rollStageName() {
    if (testHold)
      return "TEST-HOLD";
    if (rStage == R_TIP)
      return "TIP";
    if (rStage == R_INERTIA)
      return "INERTIA";
    if (rStage == R_PUSH) {
      switch (pushState) {
        case P3_PUSH_OUT:
          return "PUSH-A";
        case P3_HOLD_AND_RF:
          return "PUSH-B";
        case P3_RETURN_AND_LB:
          return "PUSH-C";
        default:
          return "PUSH";
      }
    }
    return "DONE";
  }
  /** actionStageName：原阶段/轨迹步骤；主循环调用，有限执行。 */
  const char* actionStageName() {
    return rollStageName();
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
  /** printActionParameters：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void printActionParameters() {
    Console.printf(
        "ACTION tip: span LF=%.0f RF=%.0f LB=%.0f RB=%.0f ADC | dir LF=%d RF=%d LB=%d RB=%d (+1 "
        "head)\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, ROLL1_DIR[LEG_LF],
        ROLL1_DIR[LEG_RF], ROLL1_DIR[LEG_LB], ROLL1_DIR[LEG_RB]);
    Console.printf(
        "ACTION tip goals: LF=%ld RF=%ld LB=%ld RB=%ld | kp=%.2f pwm=%d..%d db=%d doneDB=%d "
        "lfDelay=%lums stable=%lums max=%lums\n",
        tipGoal(LEG_LF), tipGoal(LEG_RF), tipGoal(LEG_LB), tipGoal(LEG_RB), ROLL1_KP, ROLL1_MIN_PWM,
        ROLL1_MAX_PWM, ROLL1_DEADBAND, ROLL1_DONE_DEADBAND, (unsigned long)ROLL1_LF_DELAY_MS,
        (unsigned long)ROLL1_STABLE_MS, (unsigned long)ROLL1_MAX_MS);
    Console.printf(
        "ACTION inertia: rearSpan RF=%.0f LB=%.0f ADC | goals RF=%ld LB=%ld | kp=%.2f pwm=%d..%d "
        "db=%d doneDB=%d\n",
        ROLL2_REAR_SPAN_RF, ROLL2_REAR_SPAN_LB, rearGoal2(LEG_RF), rearGoal2(LEG_LB), ROLL2_KP,
        ROLL2_MIN_PWM, ROLL2_MAX_PWM, ROLL2_DEADBAND, ROLL2_DONE_DEADBAND);
    Console.printf(
        "ACTION inertia time: stable=%lums hold=%lums max=%lums | hold goals LF=%ld RB=%ld\n",
        (unsigned long)ROLL2_STABLE_MS, (unsigned long)ROLL2_HOLD_MS, (unsigned long)ROLL2_MAX_MS,
        holdGoal[LEG_LF], holdGoal[LEG_RB]);
    Console.printf(
        "ACTION push: delta LF=%ld RB=%ld | return LF=%ld (RB return=%ld reserved; P3C brake-locks "
        "RB)\n",
        ROLL3_PUSH_DELTA_LF, ROLL3_PUSH_DELTA_RB, ROLL3_RETURN_DELTA_LF, ROLL3_RETURN_DELTA_RB);
    Console.printf(
        "ACTION push ctrl: kp=%.2f pwm=%d..%d db=%d doneDB=%d stable=%lums | P3A/P3B brake-latch "
        "only | P3C LF/LB move, RB brake-lock\n",
        ROLL3_KP, ROLL3_MIN_PWM, ROLL3_MAX_PWM, ROLL3_DEADBAND, ROLL3_DONE_DEADBAND,
        (unsigned long)ROLL3_STABLE_MS);
    Console.printf(
        "ACTION push time (wall clock): rbDelay=%lums rfDelay=%lums lbDelay=%lums hold=%lums "
        "pushMax=%lums holdMax=%lums returnMax=%lums\n",
        (unsigned long)ROLL3_RB_DELAY_MS, (unsigned long)ROLL3_RF_DELAY_MS,
        (unsigned long)ROLL3_LB_DELAY_MS, (unsigned long)ROLL3_HOLD_MS,
        (unsigned long)ROLL3_PUSH_MAX_MS, (unsigned long)ROLL3_HOLD_MAX_MS,
        (unsigned long)ROLL3_RETURN_MAX_MS);
    Console.printf(
        "ACTION guard: continueOnTimeout=%d stallAbort=%d stallWindow=%lums stallMove<%d "
        "stallPwm>=%d totalMax=%lums\n",
        CONTINUE_ON_STAGE_TIMEOUT ? 1 : 0, ROLL_STALL_ABORT ? 1 : 0, (unsigned long)STALL_WINDOW_MS,
        STALL_MOVE_MIN, STALL_CHECK_PWM, (unsigned long)ROLL_TOTAL_MAX_MS);
    Console.printf(
        "ACTION test switches: stage1=%d stage2=%d stage3=%d (0 = stop before that stage, hold "
        "pose)\n",
        STAGE1_ON, STAGE2_ON, STAGE3_ON);
    Console.printf(
        "ACTION now: stage=%s scale=%.2f rollADC=%ld,%ld,%ld,%ld stageMs=%.0f wall=%lums\n",
        actionStageName(), speedScale, rollADC[LEG_LF], rollADC[LEG_RF], rollADC[LEG_LB],
        rollADC[LEG_RB], rollStageMs, (unsigned long)(millis() - stageWallStart));
  }
  /** beginAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void beginAction(uint32_t now) {
    hw.motor.wake();
    initRollAdc();
    rollStageMs = 0.0f;
    rollStableTiming = false;
    rollStableStartMs = 0.0f;
    roll2HoldStart = 0;
    roll2HoldStarted = false;
    pushState = P3_FINISHED;
    rollTotalWarned = false;
    testHold = false;
    rollStallReset();
    for (int i = 0; i < 4; i++) {
      target[i] = (float)rollADC[i];
      moveGoal[i] = rollADC[i];
      holdGoal[i] = rollADC[i];
      legArrived[i] = false;
      rollMoveLocked[i] = false;
    }
    actionStartWall = now;
    setState(ST_ACTING, now);
    if (!STAGE1_ON) {
      testHold = true;
      rStage = R_DONE;
      stageWallStart = now;
      for (int i = 0; i < 4; i++)
        holdGoal[i] = (long)CENTER[i];
      Console.println("TEST STOP: stage1 switch off, roll not started; hold center pose");
      printPosition("ACTION start");
      return;
    }
    Console.printf(
        "ACTION start: roll right tip spans LF=%.0f RF=%.0f LB=%.0f RB=%.0f scale=%.2f "
        "totalMax=%lums\n",
        ROLL1_SPAN_LF, ROLL1_SPAN_RF, ROLL1_SPAN_LB, ROLL1_SPAN_RB, speedScale,
        (unsigned long)ROLL_TOTAL_MAX_MS);
    enterRollStage(R_TIP, now);
    printPosition("ACTION start");
  }
  /** runAction：原阶段/轨迹步骤；主循环调用，有限执行。 */
  void runAction(uint32_t now, uint32_t dt) {
    uint32_t limitedDt = std::min(dt, GAIT_DT_MAX_MS);
    rollStageMs += (float)limitedDt * speedScale;
    updateRollAdc();
    rollStallCheck(now);
    if (testHold) {
      for (int i = 0; i < 4; i++)
        lockLegRoll(i, holdGoal[i]);
      return;
    }
    switch (rStage) {
      case R_TIP:
        runTip(now);
        break;
      case R_INERTIA:
        runInertia(now);
        break;
      case R_PUSH:
        runPush(now);
        break;
      case R_DONE:
        brakeAllHardware();
        break;
    }
    if (state != ST_ACTING)
      return;
    if (ROLL_STALL_ABORT) {
      for (int i = 0; i < 4; i++) {
        if (rollStallFlag[i]) {
          enterFault("leg stall detected");
          return;
        }
      }
    }
    if (!rollTotalWarned && now - actionStartWall >= ROLL_TOTAL_MAX_MS) {
      rollTotalWarned = true;
      if (CONTINUE_ON_STAGE_TIMEOUT) {
        Console.println("WARN: roll total timeout, keep current stage");
      } else {
        enterFault("roll total timeout");
      }
    }
  }
  /** finishAction：结束清理并通知调度器；此处不执行复位。 */
  void finishAction(bool trailingReset) {
    rStage = R_DONE;
    pushState = P3_FINISHED;
    testHold = false;
    rollUnwrapReady = false;
    rollStallReset();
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
      if (s.state == ST_HOMING && !s.homeDirectionConfirmed[i]) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      int8_t candidateDirection = delta > 0 ? +1 : -1;
      int expectedAdcDirection = 0;
      if (s.state == ST_HOMING && !s.homeLocked[i] && s.homeDirectionConfirmed[i] &&
          s.learnedAdcResponseSign[i] != 0) {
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
  static inline constexpr int CENTER[4] = {1881, 2763, 2510, 3050};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int SGN[4] = {-1, -1, -1, -1};
  // 基准电气极性换算；不跟随自动学习改写。
  static inline constexpr int motorDir[4] = {+1, -1, +1, -1};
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
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr int DIRECTION_CONFIRM_MIN_DELTA = 10;
  // 基准ADC/方向/滤波阈值；参数关系见configurationValid。
  static inline constexpr uint8_t DIRECTION_REVERSE_BRAKE_TICKS = 1;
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
  int8_t learnedAdcResponseSign[4] = {};
  bool homeDirectionConfirmed[4] = {};
  uint8_t directionBrakeTicks[4] = {};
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
  decltype(ControlState::learnedAdcResponseSign)& learnedAdcResponseSign;
  decltype(ControlState::homeDirectionConfirmed)& homeDirectionConfirmed;
  decltype(ControlState::directionBrakeTicks)& directionBrakeTicks;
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
        learnedAdcResponseSign(hardware.data.learnedAdcResponseSign),
        homeDirectionConfirmed(hardware.data.homeDirectionConfirmed),
        directionBrakeTicks(hardware.data.directionBrakeTicks),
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
/** HttpControl：WiFi窗口内的浏览器备选控制，增量解析、有界缓冲、2秒超时。
 * Basic用户名dog，密码复用TELNET_PASSWORD。仅POST /cmd单字符，先响应再入队。
 * 无readString/阻塞等待；WiFi关闭后网页不能打断动作。没有实现WebSocket，避免误导。
 */
#pragma once
#include <WiFi.h>
#include <mbedtls/base64.h>
#include "IInputSource.h"
#include "../hardware/NetworkConfig.h"
class HttpControl {
 public:
  explicit HttpControl(BufferedInput& input) : source(input), server(NetworkConfig::HTTP_PORT) {}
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
    if (now - accepted >= kTimeoutMs) {
      client.stop();
      reset();
      return;
    }
    if (responseSize) {
      int room = client.availableForWrite();
      if (room > 0) {
        size_t n = std::min(size_t(room), std::min(kWriteBudget, responseSize - sent));
        sent += client.write(reinterpret_cast<uint8_t*>(response + sent), n);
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
      snprintf(response, sizeof(response),
               "HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic "
               "realm=\"ToyDog\"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
      responseSize = strlen(response);
      return;
    }
    if (strncmp(request, "GET / HTTP/", 11) == 0) {
      reply("200 OK", page, "text/html; charset=utf-8");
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
  static constexpr size_t kReadBudget = 64, kWriteBudget = 128;
  static constexpr uint32_t kTimeoutMs = 2000;
  BufferedInput& source;
  NetworkServer server;
  NetworkClient client;
  char auth[224]{}, request[768]{}, response[4096]{};
  size_t size = 0, responseSize = 0, sent = 0;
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
    size = responseSize = sent = 0;
    command = 0;
    request[0] = '\0';
  }
  void reply(const char* code, const char* body, const char* type = "text/plain; charset=utf-8") {
    snprintf(response, sizeof(response),
             "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %u\r\nConnection: close\r\n\r\n%s",
             code, type, unsigned(strlen(body)), body);
    responseSize = strlen(response);
  }
  static constexpr const char* page =
      R"HTML(<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ToyDog窗口控制</title><style>body{font:18px sans-serif;max-width:760px;margin:24px auto;padding:16px}button{font-size:18px;margin:6px;padding:16px}#msg{padding:16px;background:#eef}</style><h1>ToyDog WiFi窗口控制</h1><p>发送动作后WiFi会关闭。动作期间请用BLE或串口打断；本页面的停止按钮届时无效。</p><div id="keys"></div><p id="msg">待命</p><script>const keys=[['r','复位'],['w','前进'],['x','后退'],['l','左转'],['d','右转'],['L','左翻滚'],['R','右翻滚'],['f','前翻滚'],['k','后翻滚'],['g','打招呼'],['u','撒尿'],['h','倒立'],['j','蛙跳'],['q','停止后复位'],['b','保持刹车'],['s','释放'],['o','续开OTA']];for(const[c,label]of keys){let b=document.createElement('button');b.textContent=label;b.onclick=async()=>{try{let r=await fetch('/cmd',{method:'POST',body:c});document.querySelector('#msg').textContent=await r.text()}catch(e){document.querySelector('#msg').textContent='连接关闭：请用BLE/串口；动作结束后重新打开页面'}};document.querySelector('#keys').appendChild(b)}</script></html>)HTML";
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
/** ResetService：唯一复位入口；控制算法与复位最终over(2).txt一致。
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
      if (homeDesiredAdcSign[i] == 0) {
        homeDriveSign[i] = 0;
        homeDirectionConfirmed[i] = true;
      } else if (learnedAdcResponseSign[i] != 0) {
        homeDriveSign[i] = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
        homeDirectionConfirmed[i] = true;
      } else {
        homeDriveSign[i] = homeDesiredAdcSign[i];
        homeDirectionConfirmed[i] = false;
      }
      directionBrakeTicks[i] = 0;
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
        homeDriveSign[i], learnedAdcResponseSign[i], filteredSpeed[i], dynamicBrakeLead[i]);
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
    } else if (directionBrakeTicks[i] > 0) {
      brakeLeg(i);
      directionBrakeTicks[i]--;
    } else if (!homeDirectionConfirmed[i] && abs(delta) >= DIRECTION_CONFIRM_MIN_DELTA) {
      int observedAdcSign = delta > 0 ? +1 : -1;
      learnedAdcResponseSign[i] = observedAdcSign * homeDriveSign[i];
      int correctedDriveSign = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
      homeDirectionConfirmed[i] = true;
      if (correctedDriveSign != homeDriveSign[i]) {
        int oldDriveSign = homeDriveSign[i];
        homeDriveSign[i] = correctedDriveSign;
        directionBrakeTicks[i] = DIRECTION_REVERSE_BRAKE_TICKS;
        brakeLeg(i);
        Console.printf(
            "HOME direction corrected leg=%d adcDelta=%d desiredAdcSign=%d oldDrive=%d newDrive=%d "
            "response=%d\n",
            i, delta, homeDesiredAdcSign[i], oldDriveSign, homeDriveSign[i],
            learnedAdcResponseSign[i]);
      } else {
        Console.printf(
            "HOME direction confirmed leg=%d adcDelta=%d desiredAdcSign=%d driveSign=%d "
            "response=%d\n",
            i, delta, homeDesiredAdcSign[i], homeDriveSign[i], learnedAdcResponseSign[i]);
      }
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
        "RESET: nearest-path capture started adcSign=%d,%d,%d,%d driveSign=%d,%d,%d,%d "
        "response=%d,%d,%d,%d distance=%d,%d,%d,%d\n",
        homeDesiredAdcSign[0], homeDesiredAdcSign[1], homeDesiredAdcSign[2], homeDesiredAdcSign[3],
        homeDriveSign[0], homeDriveSign[1], homeDriveSign[2], homeDriveSign[3],
        learnedAdcResponseSign[0], learnedAdcResponseSign[1], learnedAdcResponseSign[2],
        learnedAdcResponseSign[3], previousCenterDistance[0], previousCenterDistance[1],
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
        "DIRECTION_AUTO_CONFIRM minDelta=%d reverseBrakeTicks=%u learnedResponse=%d,%d,%d,%d\n",
        DIRECTION_CONFIRM_MIN_DELTA, DIRECTION_REVERSE_BRAKE_TICKS, learnedAdcResponseSign[0],
        learnedAdcResponseSign[1], learnedAdcResponseSign[2], learnedAdcResponseSign[3]);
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

## tests/check_config.py

````python
#!/usr/bin/env python3
"""网络配置正例及空密码编译拒绝测试；使用本地C++17编译器。"""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory() as directory:
    source=Path(directory)/"config.cpp"
    source.write_text('#include "src/hardware/NetworkConfig.h"\nint main(){}')
    arguments=["c++","-std=c++17","-I"+str(ROOT),"-I"+str(ROOT/"tests/stubs"),"-fsyntax-only",str(source)]
    assert subprocess.run(arguments,capture_output=True).returncode==0
    for name in ("TOYDOG_OTA_PASSWORD","TOYDOG_TELNET_PASSWORD"):
        result=subprocess.run(arguments+['-D'+name+'=""'],capture_output=True,text=True)
        assert result.returncode!=0 and "password cannot be empty" in result.stderr
print("PASS: valid NetworkConfig and rejection of empty OTA/Telnet passwords")
````

## tests/motion_fingerprints.json

````json
{
  "functions": [
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "lockLeg",
      "token_sha256": "35817765dd3fa680b16e0c169cb5f3258c8a933e014b83b8511ffeb3130b7765"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "longAbs",
      "token_sha256": "33f928a06f1d84573d6847be2835bf13953b7c3e3fa6a8480973b1965c293b80"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "bodyShift",
      "token_sha256": "cefb7e0fd0948d662bce469ebc53eebb466e030954f4aa2263cc23ce93c856c1"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "tipGoal",
      "token_sha256": "277d4969ef7ac73b8d78fc345b3163c93c4edd2bc442d1d1cc90ce19e2e1fd8e"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rearGoal2",
      "token_sha256": "93f92a64b020cad1c20744ca7d4d88c76bf55e67b2c7393dc8c49a2e6ba0f9e6"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "initRollAdc",
      "token_sha256": "b122886896055655f68ebd23d7ea830766457c04bf4253970f3a90ab3530bacb"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "updateRollAdc",
      "token_sha256": "dd9eb29a0ab23c3a0ca6f2e29be7eb8dff9fa658887ebb4051e58203f858cc52"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "trackLegRoll",
      "token_sha256": "0a4e9ea2843c3dd1722aec38281a0b5f70d6143d15c71d2cb6cae4d223b43a08"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "lockLegRoll",
      "token_sha256": "5e9e26bb271d45c3ef20292c4b3fa563b1446d83bc3f93ae00401f46c65cded6"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rollStallReset",
      "token_sha256": "75786d95021242c67c6e20abf927a7b1902bf6d60f3c29b0dbe13927282877af"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "checkRollStall",
      "token_sha256": "7e44ad7a6a43645b574b8095d962dacb4f7e7e8ef1a9f53ab4c6265d7e601ac6"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rollStallCheck",
      "token_sha256": "b59013ca92dcc61632155f29ec60735223da333f16a3063221fc56632f325637"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rollLegSettled",
      "token_sha256": "188373b67039e12105cf0f79207787a15b7db667da9e0515fd2fb50e67fd99d7"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rollStableForMs",
      "token_sha256": "cbacdca7aeef464731a27fc4fd12488af92150176ac0c4d900711a101449b993"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "beginPushState",
      "token_sha256": "15a21a1f5dadfd588453872daf79fdabfa065dd9111882e22f2527f384022bf3"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "enterRollStage",
      "token_sha256": "b9c3ed73d0f7d60f6f95502043f68e5f01c6980dba768c4c25b697383e47de0c"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "runTip",
      "token_sha256": "25ee19d7848e4fe09cd748ed4b6261883e4b4de77c03fda974c10ddcd7d87e80"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "runInertia",
      "token_sha256": "1fa309fc49ef076bd2a4e8ba1cfa63b0aff882e4ca9b28a63a14124c5b6fb356"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "runPush",
      "token_sha256": "86d35de38cf94d7790fc979c4bf271c0fc4af48ff45aa44942564a4f1e94a284"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "rollStageName",
      "token_sha256": "57dc205e8d6433ab4056434667f49d058d4b38f6861a87f9022f470072fc05a3"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "actionStageName",
      "token_sha256": "ead8e388bc7fc4883624ad2af718945062a39b4c5877e4aace4408be3b84bda9"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "eca8d93fd0b1ff6e6e089a5aaa7ef4ac04f96e7121f297908db9bce856313f2a"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "printActionParameters",
      "token_sha256": "8d785611c2c55c8728bfc43d89ea65773907e72129cb54ff46739dcb9c5ade9c"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "beginAction",
      "token_sha256": "87c1abb54752b9d16bc43df4f1b8c9c82b9f41e0f2edef0539946e747310b3e7"
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "function": "runAction",
      "token_sha256": "279754167036e820542b7128f149c733d4f8579e9f6afea34feaeb9b0bed23fc"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "lockLeg",
      "token_sha256": "35817765dd3fa680b16e0c169cb5f3258c8a933e014b83b8511ffeb3130b7765"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "rebuildTiming",
      "token_sha256": "79daf758a91c9c1f17dae5e54e0fad368c3a7460aeab507e17628ff8f5646eaa"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "holdCenterLock",
      "token_sha256": "b032479319bab349cf8c981f9ef4a4c4c7e1e50abc6a74afccf1420b8533ed15"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "holdRearPosition",
      "token_sha256": "7cf8dd5b272a19352c64c4b0eb4a734b623f43089bc1d567b67bac06932ba286"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "rearPWM",
      "token_sha256": "5456ec2eb3654287aaf9dcff40e7546a2b1f25b0b69c1686f6294bf86d37c6dc"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "driveRearPair",
      "token_sha256": "fa85f466c248596bde08d203d7899e447c4a8371864ae24377c08cc3a4220195"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "rearInDeadband",
      "token_sha256": "620f2db4b242991e71afa6d1df173bb007ac99590ce7b6a24ae39a0c4bb22895"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "rampCeil",
      "token_sha256": "751c6c3755f4b745847f2402db0c6144a40931918c3cc606f26a51c0588ac417"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "checkStall",
      "token_sha256": "dd082e868966f72f03041e3827dab87f1a5dca6eb8b82e6b837256a1624d0851"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "stallReset",
      "token_sha256": "23aa5f24b3dfc1f8b6f5ae72538622f3819e04ce1f52d76a50f7d83666c6fedb"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "stallAny",
      "token_sha256": "b09a80bc432ed03bd718866b37fdf1bec26a667060651599d7daf2da13c05008"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "initSweepADC",
      "token_sha256": "4bb5df4ff1fd966d5c9f905a19a2bb90279e792039d1261eb40e8fc228012e85"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "updateSweepADC",
      "token_sha256": "4cac7d43958f20b302b1eb172f8a9f3dc505d2bde7b7a0c043ec43940af83ea4"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "sweepProgress",
      "token_sha256": "1924c127423f44bfe9e77856dd8758c30df1c44642775d3559d50d5f6643c476"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "driveSweepLeg",
      "token_sha256": "e028c7076f5264400ab44fa77ccae4c70605e7b7cd8d247d3177c81ca7147dcc"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "actionStageName",
      "token_sha256": "d5535db3118b10a73629d0bf85cbba4208ac0f9eb23dc182f6056c634c1b549d"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "enterStage",
      "token_sha256": "5451ab9be3ab22aaa56d4c67aaa461667c065d6897f215360b650612743a4127"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "enterPause",
      "token_sha256": "4ae4e4ef1f3c1729fce90142e7734b98854dd1b123bbf388020c399b6582349d"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runSit",
      "token_sha256": "ae5e74e032c5fd101167a58ea494ece62f8c6d86d508542c636b50330ede136c"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runRise",
      "token_sha256": "18ab6e312306fe96cde308e51941458585491e7769c1f3d111d70119f83447a0"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "riseTargetAdc",
      "token_sha256": "04f0188a54e4eda2b0f859842e3b998cd14987d515d5a1f4749b39cdb87d91ee"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runRiseSettle",
      "token_sha256": "255393c26e90824da757f8e2a5b4c1dec8af36764ae20c724934fdc8a2257c9b"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "waveFrontOffset",
      "token_sha256": "7b0a93e07ec7d08de7ea00489648a17178b073ad5af89117cbf62ac7e0f05d11"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "waveBackOffset",
      "token_sha256": "8f0c1932fac86f26be01b0aaa0387716b2597b02f02ed3caa87a78c3ef854288"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "holdWaveSupport",
      "token_sha256": "aae0a9b2e1a39d0284877ae26d43f430a756862863551403b81ddc141a16e046"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runWaveTransition",
      "token_sha256": "529ac0a7c6f3a6000f38b95f8a35943365820ee0c0f0641d5a31fa2499242246"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runWave",
      "token_sha256": "331cf65a75192bc22450eccb80a8a4fe7f10d53c5ad283e0b67c5ca05a154b2d"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "trackResetFront",
      "token_sha256": "b9a3a116da8143093922963fb12ad3a9ed6a2c4e1b5de94b8088aac1d1da05fe"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runSweepOut",
      "token_sha256": "bcbcaac15363c1082a164ce07f668f8b737e0c30381c12e2ff46ffd7380741e8"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "beginAction",
      "token_sha256": "9d36c453529ba0c2feae9015c01a9efc6b94bec21a4c4a6d6e584d8db3baec9f"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "runAction",
      "token_sha256": "070fe9fe676b9951b67a030236e800cb68763532301ca2357ada38c85ed7f84d"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "printConfigRangeHints",
      "token_sha256": "404e5bbfa1c9a83cedf0a03ef55919d983f9151f1f6cd05b3dfb06b006ab9e41"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "actionConfigChecks",
      "token_sha256": "b485d451c4241ff84055986542e2991aef3119974db62746baa400d9ff1808e5"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "44703483acbc5e81a3a33bde3a803dabdbb4db5b2961a48a5e86fb9c3a8c7cd6"
    },
    {
      "file": "src/actions/GreetAction.h",
      "function": "printActionParameters",
      "token_sha256": "b17a87f36372cf7e6bf0d1308ca8a3a0582589aea7bdf47ae718755074424638"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "rebuildTiming",
      "token_sha256": "c1590f596c98b561728e6177fa90afa8a2be5a430cecbdc9c3b27811290020e0"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "backwardOffset",
      "token_sha256": "8a4c9a4050d022f4f4434998e347e73b0e3bfbd6b4e0c279d69d290dc49f8b74"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "stateName",
      "token_sha256": "d4578660dcf295e7db34149c58e2acdfedb60f1b72f620049c51d241a82cb622"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "beginBackward",
      "token_sha256": "11af07ebe5407f2a2396176be5db2e1b330441b43ee99f0b057713e9472c7ef9"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "runBackward",
      "token_sha256": "45667ebc03ce15298b04434cd6c9dba712bc7524f08abdd8fcf91bce320787e5"
    },
    {
      "file": "src/actions/BackwardAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "e94805f7067f1a16c84322a2e86a609280c7532f8a4af12cdbee74fc2b02a6d4"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "lockLeg",
      "token_sha256": "35817765dd3fa680b16e0c169cb5f3258c8a933e014b83b8511ffeb3130b7765"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "longAbs",
      "token_sha256": "33f928a06f1d84573d6847be2835bf13953b7c3e3fa6a8480973b1965c293b80"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "bodyShift",
      "token_sha256": "cefb7e0fd0948d662bce469ebc53eebb466e030954f4aa2263cc23ce93c856c1"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "tipGoal",
      "token_sha256": "277d4969ef7ac73b8d78fc345b3163c93c4edd2bc442d1d1cc90ce19e2e1fd8e"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rearGoal2",
      "token_sha256": "b6cf94c1857800d75ee0aff33338afd98fa9ff133b6f02d8a133070c9d112469"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "initRollAdc",
      "token_sha256": "b122886896055655f68ebd23d7ea830766457c04bf4253970f3a90ab3530bacb"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "updateRollAdc",
      "token_sha256": "dd9eb29a0ab23c3a0ca6f2e29be7eb8dff9fa658887ebb4051e58203f858cc52"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "trackLegRoll",
      "token_sha256": "0a4e9ea2843c3dd1722aec38281a0b5f70d6143d15c71d2cb6cae4d223b43a08"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "lockLegRoll",
      "token_sha256": "5e9e26bb271d45c3ef20292c4b3fa563b1446d83bc3f93ae00401f46c65cded6"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rollStallReset",
      "token_sha256": "75786d95021242c67c6e20abf927a7b1902bf6d60f3c29b0dbe13927282877af"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "checkRollStall",
      "token_sha256": "7e44ad7a6a43645b574b8095d962dacb4f7e7e8ef1a9f53ab4c6265d7e601ac6"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rollStallCheck",
      "token_sha256": "b59013ca92dcc61632155f29ec60735223da333f16a3063221fc56632f325637"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rollLegSettled",
      "token_sha256": "188373b67039e12105cf0f79207787a15b7db667da9e0515fd2fb50e67fd99d7"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rollStableForMs",
      "token_sha256": "cbacdca7aeef464731a27fc4fd12488af92150176ac0c4d900711a101449b993"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "beginPushState",
      "token_sha256": "6a1b275d0d781ee72bf9496c8b58ad870377497ec8dc8ebbb01452cd1cce6b76"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "enterRollStage",
      "token_sha256": "21f285e7a38d97bafe5663247a80fdf2729d8b86f7c798d58ee718a7cca328e2"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "runTip",
      "token_sha256": "0da323416698b8b9cfea013a28d8025759f0c91df90b98cdfa9805582204a641"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "runInertia",
      "token_sha256": "17ac31f8f33d718aa78b8ae1b0bbbe03a760cb73094c6766a21fadfb1219d151"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "runPush",
      "token_sha256": "f538d28d3727aad8b31dc372df1cd0d37839a36e6a95141d80d87609d213873c"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "rollStageName",
      "token_sha256": "63569b4d6c51ef48396908dbae44a6d29c0bada680cecd4eb8e097b27e8a0867"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "actionStageName",
      "token_sha256": "ead8e388bc7fc4883624ad2af718945062a39b4c5877e4aace4408be3b84bda9"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "861d9ebc5e0bb60fc4006304332392057cc3300d513e1af66065e6999b8e2ad9"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "printActionParameters",
      "token_sha256": "7675f8e8fbb3c7bbb745952a6c78ac97f0db666a3609a8e0f95da84128f7c783"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "beginAction",
      "token_sha256": "d089bc4bfae601d367ea50230de274ef70784c3383a54a6a95c6f279d9397f80"
    },
    {
      "file": "src/actions/RollRightAction.h",
      "function": "runAction",
      "token_sha256": "279754167036e820542b7128f149c733d4f8579e9f6afea34feaeb9b0bed23fc"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "stateName",
      "token_sha256": "c4025bc3cc85bc6d7dc84f9e5dd7f35cc0271d2ea431ed62c90dd96b9f9bcbf7"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "freezeActionDirections",
      "token_sha256": "3cc8e1c24ae23be0b961e07e9e617299ee1d8b59401af572629d1fb857bd7165"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "driveActionAdcDirection",
      "token_sha256": "22b07949f267aaa7e9f070030ee423b650e6ac204e2ef546da713df75fc9b2ae"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "holdPosition",
      "token_sha256": "66ad7c991ec805bfd68e084c2d1dbc02a7e9a14e918849d785f4ae08dc0f2529"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackMoving",
      "token_sha256": "1972c202e7d9acd7a49edb3196f27a63b2f0d3a2d61b1e6967e9a3d53477e7fb"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "lockLeg",
      "token_sha256": "5e16660407d7e697ed507c238c440c24d91e2dd34bc857b31c7adca42efd50d0"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "longAbs",
      "token_sha256": "33f928a06f1d84573d6847be2835bf13953b7c3e3fa6a8480973b1965c293b80"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "bodyShift",
      "token_sha256": "cefb7e0fd0948d662bce469ebc53eebb466e030954f4aa2263cc23ce93c856c1"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "windupGoal",
      "token_sha256": "ede951282651f911ce78edb7ae977398fda7c74f4b01e7aed745e0b288059f45"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "windupTarget",
      "token_sha256": "bf8c161d7f6f768b3bd468980c247e3dd20f5312ef31d8bb5ff974618f774ae6"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "initRollAdc",
      "token_sha256": "b122886896055655f68ebd23d7ea830766457c04bf4253970f3a90ab3530bacb"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "updateRollAdc",
      "token_sha256": "dd9eb29a0ab23c3a0ca6f2e29be7eb8dff9fa658887ebb4051e58203f858cc52"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "rollMovePWM",
      "token_sha256": "651dd0506f058e324d1ec096f03eddb65268163eee077b1590b57a170867cae5"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "armRollMoveFrom",
      "token_sha256": "d5e7b0da002b04a98c47f0e1bafdf69b3c75a72603298bb37e80259faaa1bf77"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "theoreticalRollTarget",
      "token_sha256": "a7375aa0120306c9115afcc33270ed81a9076d2628920928f9f241a27ee36614"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trajectoryCommandWithLookahead",
      "token_sha256": "51b94a2213e758e0810af56bc705ca290bd723f714bf42f2be2e1e8d019c058f"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackTheoreticalRollMove",
      "token_sha256": "102622f5579895aaa0c43775d205a43d0ccb03fb1978ea3addb2e1f427f1e2c3"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackOneWayTheory",
      "token_sha256": "e93079a2549e9a951fc285b45290bc78f2c360ec31bb00658d649d2a60f5bc14"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trajectoryDurationMs",
      "token_sha256": "5980183bb1cf2c153b5b40b8b5ca314b5829270866c52c595966f53a2696bad3"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "lockLegCont",
      "token_sha256": "85eb42e7b76601b10942ccb012ea6188a99658da0b4ca5bf31aaceffec29d77d"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "stallReset",
      "token_sha256": "23aa5f24b3dfc1f8b6f5ae72538622f3819e04ce1f52d76a50f7d83666c6fedb"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "checkStall",
      "token_sha256": "456ae476df76b06c1c2bd4c5050af5ccdea60880d2f1344e0fc316c0cf465e83"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "stallCheck",
      "token_sha256": "a0aae952b04d6ae8e3d38ddb59953c51cc1d63d601c43a40c5547d33a5c67472"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "frStageName",
      "token_sha256": "53c72dbeda05c98b8a19bcb8f5e37cec097508e4b2fd81c5db130b8ff52d6813"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "enterFRStage",
      "token_sha256": "a985666cd89a55d6abbc56932ccbacb6ad75eba632a27314ccf9346d628e4e40"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "kickRoll1",
      "token_sha256": "5a2d61289c2df2c83ea0d683e3a30bc8fd90fe8c84bbba3d9ab5297d8725e5d3"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginWindupPause",
      "token_sha256": "9cee67b989e1c23be501e04bcddbcb0d0aa238d07a77a6d6504bb110a54a54c5"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runWindup",
      "token_sha256": "2e17ebe4f766c73569b9504d53814f733ed24a8718a39972caff1ddb8fc9e04d"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runWindupPause",
      "token_sha256": "ab0c4c2b602650d4cb7ad955e47ae31333518fcc565350861c5e0b613e22d57c"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginPause34",
      "token_sha256": "f40107d8eaace7d86d3fb373da1ec139643c1e0e6d0e24507cbe15fb6261ae67"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runFRRoll1",
      "token_sha256": "f1a7c192df5258ad2013137732850b4eea88c1cce599ebc87ce41675eaf96115"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginRoll2",
      "token_sha256": "35a249734bc4ab997156a775cf81897a0ad331beab9d118cde31479c52277694"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackRoll2ReadyRear",
      "token_sha256": "56af505c387eba3e1b9cdfa0f18d708e5eed54fe676a6d743aae1ee2d2c57c60"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runRoll2Ready",
      "token_sha256": "ad24a7f8e64931473d00a1a6c910f0fa1988067565f6d3ed20d0a516b1e50aac"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginRoll2Ready",
      "token_sha256": "c3ab465c62cf37e7266cb892df0c045876dce9384238ee51baa5f53117fa66f9"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runFRPause34",
      "token_sha256": "2f05ad19ff73435d92238b3e45611967561027a1c7ad6b6f986b956237b79950"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackRearToRoll2Goal",
      "token_sha256": "395d03cf6a7401c5f5270eb2f4a47f5a882aa14e694b59b1a2926e3503af2271"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginRoll2RearWait",
      "token_sha256": "4bff5477efc6fc996985d2677670d4262f24d814e256ee5598cdd420a61d6eb1"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runRoll2RearWait",
      "token_sha256": "39c292cbf47179fc6a0e732bb36ee734c66025ef779ba6675acc1487c3284ea3"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "trackRearHeadPreHome",
      "token_sha256": "df6300ed521d4134cffc815146a9264b3222e31510bfe69e4d5e8ef5ff21056f"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runRearHeadPreHome",
      "token_sha256": "00be5455675721a8d6474f4577eb1eb2965f38b98b92d2d20487e3e9aed19e6c"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginRearHeadPreHome",
      "token_sha256": "57b8581992eb7ace0f82be9cab91bf1fc8e95c927ff7b83ee36de88835822fe9"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runFRRoll2",
      "token_sha256": "a8b18d7ee07242f9ae6e7c3be4dbf42d9c535583c9b972383fd05d838666762d"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "actionStageName",
      "token_sha256": "8f527cc53c5c43c0ccacf3b6ca2a4ae6b7ed0fc5d18581e23fe0de73f7bea616"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "b3b226989b6ad9ba6278b38969951616094103eaa7aa414b49809a26767b14e9"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "beginAction",
      "token_sha256": "0e77a770dbf291b5e14dc4c2ab6454245764b942373358cc88f104d06178105b"
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "function": "runAction",
      "token_sha256": "38f72985ece8c65b0a597bf4038324619a3aeb0d4fd7f23435ce646530dbca3f"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "rebuildTiming",
      "token_sha256": "d1a490ddd54421795d6a4d0f806941633bd875d41dfc57440e8f5c115a88d7c3"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "smooth",
      "token_sha256": "79fb8c94ef94c375b7944ae361715376d80d51625ea5e18169e3bd6696217c68"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "startPoseTarget",
      "token_sha256": "7ef959fff75a0bcce60d115254328d9570fe876a9606363c31f88688034a7e1b"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "turnOffset",
      "token_sha256": "30d3c5854b26484d715ef5d5c2e0c9b1dbffff4d5ab7fcc6935bb105411c85c4"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "stateName",
      "token_sha256": "19d97a9a56786721dbb9f1c711ff9a5e62a188a0cb49a72f31d6a1c11a3709ad"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "beginTurn",
      "token_sha256": "fc0ebfc467d7cbc175404e0b227cb6903fb30950e7961a8a5fe8ca6861d8e5cb"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "stopGaitLeg",
      "token_sha256": "9990275494dbefd199e451c1181bdad508e1a3600e44556e69f3459ac18e8ca7"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "slewPwmMagnitude",
      "token_sha256": "41bddbfd60add4f61661ecd6eeb7b7a57193962c763a4440ab204f520a86b693"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "commandGaitTarget",
      "token_sha256": "15a050877206ce95e1dbce06f97eab2cd566938605c48fa7c94782c78519b404"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "holdCenter",
      "token_sha256": "a25467f59c31f4f3ac66e532fb7659d9ef70bd52065145be9c8f22943a608e1e"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "swayLeftPose",
      "token_sha256": "34c6a2f61f367473b5bb130f94d2379eb43dc5eacffc4cc819f36b9e9897d94a"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "trackMoving",
      "token_sha256": "9da8491cd1201484d4d3eb5f5002e5bdc6b4896d4be81abc1e63a6b54378c5bf"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "runTurn",
      "token_sha256": "32c840656389df988c07e7b0a6cd8e548351f0aa7137d8213da83afdf143cc42"
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "c0724f34d3416886596cd31fb047add726ea7015e09edb8c0a5fa582b38ebe1a"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "lockLeg",
      "token_sha256": "35817765dd3fa680b16e0c169cb5f3258c8a933e014b83b8511ffeb3130b7765"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "rebuildTiming",
      "token_sha256": "5f61c24606ff3a42efa6b1c066309fe341f81ebfe74e0867f78ce9508f8a003c"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "clampGoal",
      "token_sha256": "f9a9e84c242f5fab5baa77ff222d9c4b05bcbd17fee141e0b97e29e2f3d6acef"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "lungeTarget",
      "token_sha256": "70006eb841fba1b600e1a25520c2f1e19f17dabeb7c81f395b5682a4dae12c88"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "rbRearGoal",
      "token_sha256": "c7cb02c66c236247b8939b8bd827ca46289f842a26820a19762b87878769460c"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "rbRearGoalContinuous",
      "token_sha256": "080e3f6c3853a8c905a98775b613f4b55c1337180239eb4f846c4fd3921b80d9"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "initRbUnwrap",
      "token_sha256": "95361665ed376877dc87a5730dbf9eb6acba7a0cab6f6368e2ec4e9862eff4a5"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "updateRbUnwrap",
      "token_sha256": "d6fa6ada8df62fab0dc1a89ae318a77f3f0b5286269f29073eedf1b1295386cf"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "trackRbContinuous",
      "token_sha256": "3d3fdd25e6c9164c5a25ad7d5aeedaf65c303ff36ad6de4599c797517ea0c5e0"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "holdSupportLatched",
      "token_sha256": "5ad0c96b34811f8df0967d50b1090509c1f1ff7c9fe61898f4d015800ab582fa"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "peeStageName",
      "token_sha256": "54620378a8a32d785cfe32b95329cf772d2e46791c667a5d49dc68edafd4ba47"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "actionStageName",
      "token_sha256": "24f5dffaf87916ed005725a4bfa469f28b436414f3e4f0a7ad3c1550ba80fc33"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "printPeeLiftLimit",
      "token_sha256": "80fbca413426b9137aad4c2dea35ee32b80c2f5b3573a71015814a3999ffb43c"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "goalInsideSoftRange",
      "token_sha256": "94af763bd0e6582a24e82a5e936c83281cfbb3841adae26f58ca3a9dec89c02d"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "printConfigRangeHints",
      "token_sha256": "db1ddb8b48c32478c5e041445310631dd933b0ba4e82db563082dc142119e31b"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "actionConfigChecks",
      "token_sha256": "7aae411effdcc925b89a3e5a2d59f56ed7fed5d5e97f3b4cfca05ea5f5b133fd"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "44703483acbc5e81a3a33bde3a803dabdbb4db5b2961a48a5e86fb9c3a8c7cd6"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "printActionParameters",
      "token_sha256": "e904823c86d99ebf8a981865d018a11710bf65b4fbc43c707038e00d42cb153d"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "beginAction",
      "token_sha256": "ee4a01564625f617fa7a7639343376b4213c87cb41367551b4c834a684885891"
    },
    {
      "file": "src/actions/PeeAction.h",
      "function": "runAction",
      "token_sha256": "a11891a34a82d43bbf7127568ebe52c0acbbef03deab6f1cac8f4d942b6afbc3"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "lockLeg",
      "token_sha256": "35817765dd3fa680b16e0c169cb5f3258c8a933e014b83b8511ffeb3130b7765"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "clampGoal",
      "token_sha256": "f9a9e84c242f5fab5baa77ff222d9c4b05bcbd17fee141e0b97e29e2f3d6acef"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "sitGoal",
      "token_sha256": "2d2d4c9a3b2b1de538f828abc0eb47ba807ba0117440a48b72f2a6782c00acdf"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "trackLegSit",
      "token_sha256": "ac5826c4a95b84db3e9d4907957ecfdbbdef859bb6602951f66515400cbd5b45"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "fjStallReset",
      "token_sha256": "668370e27b0d9c0ad1a5f46a87afdd7b4b1056e3f72bbf71dadf3ede1ab0d537"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "checkFjStall",
      "token_sha256": "4572480d6eda0f2123d2c4390e0bed1e3c01928fba11e7fd495c8f14f71b219c"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "fjStallCheck",
      "token_sha256": "b6a09662a7670e65b0cedb247ed557300405da4cb901ac7228dce653fd16098b"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "enterFjSit",
      "token_sha256": "675785bbfcc122a36362d5dec28ca93a795f611e22d92e7a29b3d70ff26eccc8"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "enterFjPause",
      "token_sha256": "72ef6202a0a5f9494f9bb65c9aac2f3bb0a68b3eddb7e684b76b9b5b75f53a15"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "beginKick",
      "token_sha256": "470614e93b69582f8f4c91cce1cd59eeef69b52455b8f6d4356f887c6823055d"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "kickAdcDir",
      "token_sha256": "5aff7630f03ee1fd94559d3b2991580630d79250ae193ad3d926735a06373ae1"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "updateKickContinuousTravel",
      "token_sha256": "54b729454c2fa411a8e6deefb89727eebaa53bbb936b6e6a75a66a25511728db"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "controlKickLegClosedLoop",
      "token_sha256": "010f5840c5580c3b3e525b541b698b410003613b3d695ec3059d5cc2aff5a63b"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "runSit",
      "token_sha256": "ceb3078c3920b318fde65fb2390833adffcb4c80a80f2c5564621decf9a00feb"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "runPause",
      "token_sha256": "464a19bf6f525fba389371784c98c3f5d9f1bc292c78a77e1ab91dc6f4c722ff"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "runKick",
      "token_sha256": "3154d82fca2f7058799efcc55321b55856a2cc3fa756ee3a546e75e5879abb47"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "fjStageName",
      "token_sha256": "b708147bd81833db571f19aba4133c376ddbee9c464409d53ba52e79e6f89f3e"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "actionStageName",
      "token_sha256": "d9840eca34eac863fc8762c2ee56293d3d7f99b2c222cbf2e05b4467b341a3ad"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "beginAction",
      "token_sha256": "dd62825dd03902cef15b6c196410abf825c7b5a676b754d578e999f7058532fe"
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "function": "runAction",
      "token_sha256": "7c1ff081f3b149a848fa7ffa219cf18087bd247d8328cba7ea38fd5b64e4b60f"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "rebuildTiming",
      "token_sha256": "6cbb8cd0e2aa87d6742c4edf6e501fbd656ddce8cfd3427f88eaad16c5a09bdf"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "anatomicalOffset",
      "token_sha256": "105f90ffb5e89ab1cf21345f48806c9360004a355251565d36fdf75ecdfd4a8d"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "stateName",
      "token_sha256": "7229c8c9b6b78c48abc9e282e70e262f06a78fffd8b7b1b80be09b2576e000e5"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "beginWalk",
      "token_sha256": "c56f64ff3d75b5395812c78527cea380f116b3469c979b6507517d61d1059eae"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "holdPosition",
      "token_sha256": "4fa07c7fd714a40b8b996153019a59c12da7718fc046fa72257e6bbf63ca1153"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "runWalk",
      "token_sha256": "0e9cc5f0ccd7f579593e9f2acc5cfccfbe7ed591d70654e5ae6feac66e1a5486"
    },
    {
      "file": "src/actions/ForwardAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "64b10d4d20ec78b489f52bd4ac0f77669b95886779a468836e5ffaf6644a8dcc"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "stateName",
      "token_sha256": "bd74bf1e92fcb010dd2d0d28c2ad7575b9f4a6e571871e595a857d881b936268"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "lerpf",
      "token_sha256": "42a1a3d2657df85bdbf0e9dc027b587375d95c2745ec7fd74ae72d995fc6a228"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "smooth",
      "token_sha256": "3bc0a0614110ad252cda9a118c7d19b8113fff76f8952ac1a5f30920a69e0127"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "trackMoving",
      "token_sha256": "b263bb5355753a5e8990a25b6899eebcfc128ac573df4b59606feeba6c26f296"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "trackLeg",
      "token_sha256": "24f278d3b258ab772bdd4c1ac48c292a1f3e2d81497b032bb4516c7ebe4c1f42"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "legError",
      "token_sha256": "596c0dc14c77b38a70f3cd15b282c58d3053d27a0f34b34c57d62a1ec62214c5"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "legDistanceTo",
      "token_sha256": "fe3c546f91db368c50d223e495e8ae5c868a7d8c06e52462b13e871a44428f23"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "legAt",
      "token_sha256": "b68560d97ca4617990aace72a34830ca6ec38f1a2f6790b752cf502a70ebdc76"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "allLegsNear",
      "token_sha256": "bf9f6741a45c44f06f2f94fcff2ee1ab46794190c9555a065acf26ecc8d8a3bf"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "hsStageName",
      "token_sha256": "146b3647f06af14e00c96e50292d023e38376887f2c4cccf3ca399ac82d0fce9"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "actionStageName",
      "token_sha256": "94de6f7638f60cf7540963b55567ebfd17a2afefa8af84796c14e2f35bb19c4b"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "pounceGoal",
      "token_sha256": "5463f16a743a49c059c0a7e78a0bb0dd49621deffdf01194bb95b90e2e5e22ea"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "riseGoal",
      "token_sha256": "f39ef90e4c4ee420874ecfde5bbbb40eb1ec60151ed62241a187017e1fbadb80"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "waveMidGoal",
      "token_sha256": "959f33c8025517a38d0cbacd51af4a02c8eb283683532324fda6e142bfce888b"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "stageTarget",
      "token_sha256": "6e3393cfab804a2e3d7b68e8ae05e9aed8870a58a8290ea60550ccad3d4c503d"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "trackLegHS",
      "token_sha256": "4d06b61d91e993d267bb509a32a777b9baec628b8c6572b3e0adaa37d5af9703"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "resetStageLegCapture",
      "token_sha256": "4c0bd8f034e9afe0630e184babbf05e83f7644c22777a48a67ba91ed001e93d6"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "captureStageLeg",
      "token_sha256": "2fbe27604c129936b4e50ee10e645e6df9bfecccac088460b1c36ec6eeea4c46"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "stagePairCaptured",
      "token_sha256": "a759aeb13748ba802cf73ccdce81c0060600026447d836aaf63b02775f72ed0a"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "legAtCenterCircular",
      "token_sha256": "2ed78f86c6cb1ea39c6350d4b11fee44d91c934cdc5a11a9c551a2a4c65b9093"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "allLegsAtCenterCircular",
      "token_sha256": "e662eb7d74c1af7de4ad672d3e56a98bcaf1993babd1854d778f21cdd88dde57"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "updateFrontContinuousADC",
      "token_sha256": "065a7d37e1c8d39605017cfcc481958180d0fc41019ed8a0154ad40ac6fa6f51"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "trackFrontReturnContinuous",
      "token_sha256": "16e791a5bcbf9749a467374df9e97f589ccd19e1993d6ece005fd814b3c068ca"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "checkStall",
      "token_sha256": "dd082e868966f72f03041e3827dab87f1a5dca6eb8b82e6b837256a1624d0851"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "stallReset",
      "token_sha256": "23aa5f24b3dfc1f8b6f5ae72538622f3819e04ce1f52d76a50f7d83666c6fedb"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "stallCheck",
      "token_sha256": "c32c26272d158b592050efbf89b884d6c5bc658e08d2e0bfec4a9601178da89f"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "enterHSStage",
      "token_sha256": "bab3cc92b7eaf528933c2aee533cfe210b6491594c1296bc0cbb03f76ea336f2"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "testStop",
      "token_sha256": "09f379ed696b63bd6178cf2e8a74f1c8ecea864a203f813971621333ca0ea227"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runPounce",
      "token_sha256": "2cd0803c0fc52c0c922a5258f5b3dcb24c431a04f290056f3b0ece4e99422358"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runPause12",
      "token_sha256": "6a1eb49b907943afe27e1e20af11007b6a7947ca0bfe3ba47d70ea186f184833"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runRise",
      "token_sha256": "553f640e1962c17fbf43710c9bedbfbadf1028b8aef23cf3c421e7953dcc47be"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runRearBack",
      "token_sha256": "e48b25e72f7e54c099d6665726f08365220a5360db0258ffea682d3622fb9b41"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runWave",
      "token_sha256": "f5f01611d8ebe8b80147c5523899db27f78dbd0a5b9a12600a25d6aa2f46069f"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runReturn",
      "token_sha256": "a86bedba800cf6268652768c27790826163e8eb963774f33f2a28fe70a927e03"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runSettle",
      "token_sha256": "02557196b59e0de84d7edc963b7eddee90a0ba6b9cc2e004dbe6438462806bf6"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "9c5bad54fe1b81c8f95370d9ccd1c0ac88e715907d8087d1ec58647cbc6ef845"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "printActionParameters",
      "token_sha256": "0765afadcac01489253d64393efab71fae75f7adf8c69d8580c7c94cdd72df27"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "beginAction",
      "token_sha256": "111b22278904cbde5fc75d18741d575761445376eea6c879580c926f93f372cb"
    },
    {
      "file": "src/actions/HandstandAction.h",
      "function": "runAction",
      "token_sha256": "943225013cb5a0b8fea793814048bd90f881069781e6ca55b7f5772000c7f88d"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "stateName",
      "token_sha256": "c4025bc3cc85bc6d7dc84f9e5dd7f35cc0271d2ea431ed62c90dd96b9f9bcbf7"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "longAbs",
      "token_sha256": "33f928a06f1d84573d6847be2835bf13953b7c3e3fa6a8480973b1965c293b80"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "isGroupA",
      "token_sha256": "a78f3b750d7b143b28b429aadc3687cad79cc2683d2d056bb95b46d12789ae0b"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "bodyShift",
      "token_sha256": "bd25ef1ed72b80478ad509b372654431fde7a76cbff2100148f83d19debb8e35"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "windupGoal",
      "token_sha256": "a776f5419d8d4dd7423c47ac0a51cd7df78b67e815359231d3118bed76b1061e"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "flipGoal",
      "token_sha256": "def0e3e7d6298a115e4fea86cb1ff6f327a4fdc998492b33d418d4ad3424bff9"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "trajectoryDurationMs",
      "token_sha256": "a774b7b239aef66cc4cf2436fae3a53d74f8ee99967de52b6588270ea750edb3"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "freezeActionDirections",
      "token_sha256": "2387f31ebb0859717fd65c00680d7f4d180d0dbad76314d1c43227245112cfa3"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "driveActionAdcDirection",
      "token_sha256": "11fb40a7ae14e8b33914021beb05634efadfd329b3077146b2ca6285de0bfa9b"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "initRollAdc",
      "token_sha256": "b122886896055655f68ebd23d7ea830766457c04bf4253970f3a90ab3530bacb"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "updateRollAdc",
      "token_sha256": "dd9eb29a0ab23c3a0ca6f2e29be7eb8dff9fa658887ebb4051e58203f858cc52"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "stallReset",
      "token_sha256": "48e837f79b68798df44ffd8a771a0a35ffb5963a38d29ecf8e4c9c54f202ba17"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "stallCheck",
      "token_sha256": "9134a52a38de98c302db5a30662f133a0389fb71a2a53f96ea209347148b66fa"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "armMove",
      "token_sha256": "ec1ce5af3fc71024263f4cb4c2cf2f852a5b93e61e5639c465df372337a8bcab"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "theoreticalRollTarget",
      "token_sha256": "ccca67e4097c46b25f68aa2a7baee7d549e05a4595a812f888c268bcf6711cb3"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "trajectoryCommandWithLookahead",
      "token_sha256": "00c0e254137745245d6551aa5850b6aead46edc024c72327384445169cb305dc"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "rollMovePWM",
      "token_sha256": "889bbcf254ec29035eeccd17e13f5b047192054a67e00e808711c522dcff2000"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "trackTheoryMove",
      "token_sha256": "35430d5907ecf5749d7383f7df66242c23f55a0f8810da6aa36d44be6c6e54ea"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "actionStageName",
      "token_sha256": "4bb761319a85179a3d5a09e9981e3e7fe79dd8b51e17aa5ecdbd2db6f38b0928"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "outputCurrentStage",
      "token_sha256": "615029e398158cdb18709a9e48abfc7c7a927050d3618c3c85eaf0e43c82871d"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "rollStageEnabled",
      "token_sha256": "a648d075255789929fd267720387fa89b20db764a74762a3fe836567ea689b8f"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "rollStageSwitchName",
      "token_sha256": "4cbdd42d76fa44dc4b025d4d1f48df950bd5eec152a125d247117743b27d9e90"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "enterRollStage",
      "token_sha256": "01072276249436a6c5ab7db654983317ab8858b6367374412fd6101e27f2fddb"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "stageFinished",
      "token_sha256": "ac46879c44eab0cca09972dba9082d837eed2d7d99bba7e08c14d46439ba3f6a"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "beginAction",
      "token_sha256": "26bc230bfab0170b55929aa1a32263fdea7a8cba59ba736c8653c5c7ef4dcba2"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "runAction",
      "token_sha256": "be65a17f31a66f8431093931d9ef755a621e8ce22dc40972103f0d12f045b733"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "1d746bfbd7bc8db8497c6a6ed5585b443e54eabe3ff25125cae91ecd861bb0da"
    },
    {
      "file": "src/actions/BackRollAction.h",
      "function": "printActionParameters",
      "token_sha256": "fbdfa648db486664eb31e0171ebecb0629a591b36ffcb5bb95d6b3e9e2670a89"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "clampf",
      "token_sha256": "a6737c3193c9234234a4812e2a60219f3928a634a25d0915f4a7c21b9acd3efd"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "rebuildTiming",
      "token_sha256": "d1a490ddd54421795d6a4d0f806941633bd875d41dfc57440e8f5c115a88d7c3"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "smooth",
      "token_sha256": "79fb8c94ef94c375b7944ae361715376d80d51625ea5e18169e3bd6696217c68"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "startPoseTarget",
      "token_sha256": "dad5fbe811508be796dc117b3640da5d45e43fe2d3f45ff2324250249b94d32c"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "turnOffset",
      "token_sha256": "3b77d297304e2ca7849c16983d040fc687f62a4476ca7b0342c178e292df8e42"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "setState",
      "token_sha256": "7934770cd7ac207c248a266690ea36f41209fe3b0b45159dd254c72d27cfcaff"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "stateName",
      "token_sha256": "153b11c70bbba03c265fd3986513299a095433a2f67861cd4e1c6c796ede2db9"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "beginTurn",
      "token_sha256": "7a27b576bd4719886b374df5509704573819c027f20bdb8390ebde17c60bac57"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "gaitHoldPWM",
      "token_sha256": "e274ac9393a98fcae0ceec2c5750d5b679cb97c247e135cbdb97fd97e506ced3"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "stopGaitLeg",
      "token_sha256": "9990275494dbefd199e451c1181bdad508e1a3600e44556e69f3459ac18e8ca7"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "slewPwmMagnitude",
      "token_sha256": "41bddbfd60add4f61661ecd6eeb7b7a57193962c763a4440ab204f520a86b693"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "commandGaitTarget",
      "token_sha256": "15a050877206ce95e1dbce06f97eab2cd566938605c48fa7c94782c78519b404"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "holdCenter",
      "token_sha256": "a25467f59c31f4f3ac66e532fb7659d9ef70bd52065145be9c8f22943a608e1e"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "swayRightPose",
      "token_sha256": "f0d6364e553918ed541d7627a4c1e8b1f7c07edce9f4280f60283f3f9a24644a"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "trackMoving",
      "token_sha256": "9da8491cd1201484d4d3eb5f5002e5bdc6b4896d4be81abc1e63a6b54378c5bf"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "runTurn",
      "token_sha256": "d7ace43af6903a568468524c3f33cfc4d39ead6f95eaf258f5849c3c794bc573"
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "function": "actionConfigurationValid",
      "token_sha256": "b7bf1494b49655fefc8e1b42b13bbc6c94c3bbc1eea3bcc8436c7f8af401bca5"
    }
  ],
  "declarations": [
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LOCK_DEADBAND",
        "=",
        "6",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LOCK_KP",
      "tokens": [
        "const",
        "float",
        "LOCK_KP",
        "=",
        "2",
        ".",
        "5f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MIN_PWM",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MAX_PWM",
        "=",
        "210",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LEG_LF",
      "tokens": [
        "const",
        "int",
        "LEG_LF",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LEG_RF",
      "tokens": [
        "const",
        "int",
        "LEG_RF",
        "=",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LEG_LB",
      "tokens": [
        "const",
        "int",
        "LEG_LB",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "LEG_RB",
      "tokens": [
        "const",
        "int",
        "LEG_RB",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "BODY_HEAD",
      "tokens": [
        "const",
        "int",
        "BODY_HEAD",
        "=",
        "+",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "BODY_TAIL",
      "tokens": [
        "const",
        "int",
        "BODY_TAIL",
        "=",
        "-",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_SPAN_LF",
      "tokens": [
        "float",
        "ROLL1_SPAN_LF",
        "=",
        "75",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_SPAN_RF",
      "tokens": [
        "float",
        "ROLL1_SPAN_RF",
        "=",
        "1080",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_SPAN_LB",
      "tokens": [
        "float",
        "ROLL1_SPAN_LB",
        "=",
        "1080",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_SPAN_RB",
      "tokens": [
        "float",
        "ROLL1_SPAN_RB",
        "=",
        "10",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_DIR",
      "tokens": [
        "const",
        "int",
        "ROLL1_DIR",
        "[",
        "4",
        "]",
        "=",
        "{",
        "BODY_HEAD",
        ",",
        "BODY_HEAD",
        ",",
        "BODY_TAIL",
        ",",
        "BODY_TAIL",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_KP",
      "tokens": [
        "const",
        "float",
        "ROLL1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL1_MIN_PWM",
        "=",
        "200",
        ",",
        "ROLL1_MAX_PWM",
        "=",
        "230",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL1_DEADBAND",
        "=",
        "25",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL1_DONE_DEADBAND",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_RF_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_RF_DELAY_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL1_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_REAR_SPAN_LF",
      "tokens": [
        "float",
        "ROLL2_REAR_SPAN_LF",
        "=",
        "1000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_REAR_SPAN_RB",
      "tokens": [
        "float",
        "ROLL2_REAR_SPAN_RB",
        "=",
        "800",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_KP",
      "tokens": [
        "const",
        "float",
        "ROLL2_KP",
        "=",
        "1",
        ".",
        "2f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL2_MIN_PWM",
        "=",
        "200",
        ",",
        "ROLL2_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL2_DEADBAND",
        "=",
        "35",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL2_DONE_DEADBAND",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL2_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_HOLD_MS",
      "tokens": [
        "uint32_t",
        "ROLL2_HOLD_MS",
        "=",
        "400",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL2_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL2_MAX_MS",
        "=",
        "600",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_PUSH_DELTA_RF",
      "tokens": [
        "long",
        "ROLL3_PUSH_DELTA_RF",
        "=",
        "+",
        "1105",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_PUSH_DELTA_LB",
      "tokens": [
        "long",
        "ROLL3_PUSH_DELTA_LB",
        "=",
        "+",
        "520",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RETURN_DELTA_RF",
      "tokens": [
        "long",
        "ROLL3_RETURN_DELTA_RF",
        "=",
        "-",
        "1350",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RETURN_DELTA_LB",
      "tokens": [
        "long",
        "ROLL3_RETURN_DELTA_LB",
        "=",
        "-",
        "1350",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_PUSH_DIR_RF",
      "tokens": [
        "const",
        "int",
        "ROLL3_PUSH_DIR_RF",
        "=",
        "BODY_HEAD",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_PUSH_DIR_LB",
      "tokens": [
        "const",
        "int",
        "ROLL3_PUSH_DIR_LB",
        "=",
        "BODY_TAIL",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RETURN_DIR_RF",
      "tokens": [
        "const",
        "int",
        "ROLL3_RETURN_DIR_RF",
        "=",
        "BODY_TAIL",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RETURN_DIR_LB",
      "tokens": [
        "const",
        "int",
        "ROLL3_RETURN_DIR_LB",
        "=",
        "BODY_HEAD",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_KP",
      "tokens": [
        "const",
        "float",
        "ROLL3_KP",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL3_MIN_PWM",
        "=",
        "255",
        ",",
        "ROLL3_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL3_DEADBAND",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL3_DONE_DEADBAND",
        "=",
        "120",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_LB_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_LB_DELAY_MS",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_LF_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_LF_DELAY_MS",
        "=",
        "70",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RB_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_RB_DELAY_MS",
        "=",
        "70",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_HOLD_MS",
      "tokens": [
        "uint32_t",
        "ROLL3_HOLD_MS",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_PUSH_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_PUSH_MAX_MS",
        "=",
        "2000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_HOLD_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_HOLD_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL3_RETURN_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_RETURN_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "4000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL_TOTAL_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL_TOTAL_MAX_MS",
        "=",
        "10000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "CONTINUE_ON_STAGE_TIMEOUT",
      "tokens": [
        "const",
        "bool",
        "CONTINUE_ON_STAGE_TIMEOUT",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "ROLL_STALL_ABORT",
      "tokens": [
        "const",
        "bool",
        "ROLL_STALL_ABORT",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STAGE1_ON",
      "tokens": [
        "bool",
        "STAGE1_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STAGE2_ON",
      "tokens": [
        "bool",
        "STAGE2_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "STAGE3_ON",
      "tokens": [
        "bool",
        "STAGE3_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rStage",
      "tokens": [
        "RollStage",
        "rStage",
        "=",
        "R_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "pushState",
      "tokens": [
        "RollPushState",
        "pushState",
        "=",
        "P3_FINISHED",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "testHold",
      "tokens": [
        "bool",
        "testHold",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStageMs",
      "tokens": [
        "float",
        "rollStageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStableTiming",
      "tokens": [
        "bool",
        "rollStableTiming",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStableStartMs",
      "tokens": [
        "float",
        "rollStableStartMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "roll2HoldStart",
      "tokens": [
        "uint32_t",
        "roll2HoldStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "roll2HoldStarted",
      "tokens": [
        "bool",
        "roll2HoldStarted",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "pushStateStart",
      "tokens": [
        "uint32_t",
        "pushStateStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollTotalWarned",
      "tokens": [
        "bool",
        "rollTotalWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollADC",
      "tokens": [
        "long",
        "rollADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollPrevAdc",
      "tokens": [
        "int",
        "rollPrevAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollUnwrapReady",
      "tokens": [
        "bool",
        "rollUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "moveGoal",
      "tokens": [
        "long",
        "moveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "holdGoal",
      "tokens": [
        "long",
        "holdGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "legArrived",
      "tokens": [
        "bool",
        "legArrived",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollMoveLocked",
      "tokens": [
        "bool",
        "rollMoveLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "pushStart",
      "tokens": [
        "long",
        "pushStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "pushGoal",
      "tokens": [
        "long",
        "pushGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "returnGoal",
      "tokens": [
        "long",
        "returnGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStallT0",
      "tokens": [
        "uint32_t",
        "rollStallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStallAdc",
      "tokens": [
        "long",
        "rollStallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollLeftAction.h",
      "name": "rollStallFlag",
      "tokens": [
        "bool",
        "rollStallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "0",
        ".",
        "9f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "10",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LOCK_DEADBAND",
        "=",
        "6",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "LOCK_KP",
      "tokens": [
        "const",
        "float",
        "LOCK_KP",
        "=",
        "2",
        ".",
        "5f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MIN_PWM",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MAX_PWM",
        "=",
        "210",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sitSpan",
      "tokens": [
        "int",
        "sitSpan",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_SPAN_MAX",
      "tokens": [
        "const",
        "int",
        "SIT_SPAN_MAX",
        "=",
        "700",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_SPEED",
      "tokens": [
        "const",
        "float",
        "SIT_SPEED",
        "=",
        "3200",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_KP",
      "tokens": [
        "const",
        "float",
        "SIT_KP",
        "=",
        "1",
        ".",
        "3f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "SIT_MIN_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "SIT_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_RAMP_MS",
      "tokens": [
        "const",
        "uint32_t",
        "SIT_RAMP_MS",
        "=",
        "120",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "SIT_DONE_DEADBAND",
        "=",
        "30",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "SIT_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SIT_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "SIT_PAUSE_MS",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseForward",
      "tokens": [
        "int",
        "riseForward",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_FORWARD_MAX",
      "tokens": [
        "const",
        "int",
        "RISE_FORWARD_MAX",
        "=",
        "700",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SPEED",
      "tokens": [
        "const",
        "float",
        "RISE_SPEED",
        "=",
        "900",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_KP",
      "tokens": [
        "const",
        "float",
        "RISE_KP",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "RISE_MIN_PWM",
        "=",
        "230",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "RISE_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "RISE_DONE_DEADBAND",
        "=",
        "99",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "RISE_MAX_MS",
        "=",
        "3000",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "RISE_PAUSE_MS",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveCycleMs",
      "tokens": [
        "uint32_t",
        "waveCycleMs",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "WAVE_CYCLES",
      "tokens": [
        "const",
        "int",
        "WAVE_CYCLES",
        "=",
        "5",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveExtra",
      "tokens": [
        "int",
        "waveExtra",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveFrontExtra",
      "tokens": [
        "int",
        "waveFrontExtra",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveBackForward",
      "tokens": [
        "int",
        "waveBackForward",
        "=",
        "50",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "WAVE_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "WAVE_MAX_MS",
        "=",
        "40000",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "WAVE_TRANSITION_MS",
      "tokens": [
        "const",
        "uint32_t",
        "WAVE_TRANSITION_MS",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "WAVE_TRANSITION_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "WAVE_TRANSITION_MAX_MS",
        "=",
        "900",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "WAVE_TRANSITION_DEADBAND",
      "tokens": [
        "const",
        "int",
        "WAVE_TRANSITION_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SWEEP_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "SWEEP_MAX_MS",
        "=",
        "2000",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SWEEP_KP",
      "tokens": [
        "const",
        "float",
        "SWEEP_KP",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SWEEP_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "SWEEP_MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SWEEP_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "SWEEP_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SWEEP_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "SWEEP_DONE_DEADBAND",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "FRONT_RESET_FORWARD_SPAN",
      "tokens": [
        "const",
        "int",
        "FRONT_RESET_FORWARD_SPAN",
        "=",
        "350",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HOLD_LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_LOCK_DEADBAND",
        "=",
        "10",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HOLD_LOCK_KP",
      "tokens": [
        "const",
        "float",
        "HOLD_LOCK_KP",
        "=",
        "1",
        ".",
        "8f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HOLD_LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HOLD_LOCK_MIN_PWM",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "HOLD_LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "HOLD_LOCK_MAX_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "REAR_HOLD_KP",
      "tokens": [
        "const",
        "float",
        "REAR_HOLD_KP",
        "=",
        "3",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "REAR_HOLD_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "REAR_HOLD_MIN_PWM",
        "=",
        "90",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "REAR_HOLD_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "REAR_HOLD_MAX_PWM",
        "=",
        "210",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "REAR_HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "REAR_HOLD_DEADBAND",
        "=",
        "5",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SOFT_ADC_MIN",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MIN",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SOFT_ADC_MAX",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MAX",
        "=",
        "4035",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "SYNC_PWM_GAP",
      "tokens": [
        "const",
        "int",
        "SYNC_PWM_GAP",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "PI_F",
      "tokens": [
        "const",
        "float",
        "PI_F",
        "=",
        "3",
        ".",
        "14159265f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "gStage",
      "tokens": [
        "GStage",
        "gStage",
        "=",
        "G_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "stageMs",
      "tokens": [
        "float",
        "stageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sitDur",
      "tokens": [
        "float",
        "sitDur",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseDur",
      "tokens": [
        "float",
        "riseDur",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveDur",
      "tokens": [
        "float",
        "waveDur",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveSpan",
      "tokens": [
        "float",
        "waveSpan",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sitStart",
      "tokens": [
        "int",
        "sitStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseStart",
      "tokens": [
        "int",
        "riseStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "stallT0",
      "tokens": [
        "uint32_t",
        "stallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "stallAdc",
      "tokens": [
        "int",
        "stallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "stallFlag",
      "tokens": [
        "bool",
        "stallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "pauseNext",
      "tokens": [
        "GStage",
        "pauseNext",
        "=",
        "G_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "pauseDuration",
      "tokens": [
        "uint32_t",
        "pauseDuration",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "pauseHoldLB",
      "tokens": [
        "float",
        "pauseHoldLB",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "pauseHoldRB",
      "tokens": [
        "float",
        "pauseHoldRB",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "waveTransitionStart",
      "tokens": [
        "float",
        "waveTransitionStart",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepADC",
      "tokens": [
        "long",
        "sweepADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepPrevADC",
      "tokens": [
        "int",
        "sweepPrevADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepStart",
      "tokens": [
        "long",
        "sweepStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepGoal",
      "tokens": [
        "long",
        "sweepGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepTravel",
      "tokens": [
        "long",
        "sweepTravel",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepLocked",
      "tokens": [
        "bool",
        "sweepLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "sweepUnwrapReady",
      "tokens": [
        "bool",
        "sweepUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseStallWarned",
      "tokens": [
        "bool",
        "riseStallWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseSettleActive",
      "tokens": [
        "bool",
        "riseSettleActive",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "rearHoldActive",
      "tokens": [
        "bool",
        "rearHoldActive",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "RISE_SETTLE_MS",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_DB",
      "tokens": [
        "const",
        "int",
        "RISE_SETTLE_DB",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_DB_OFF",
      "tokens": [
        "const",
        "int",
        "RISE_SETTLE_DB_OFF",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_KP",
      "tokens": [
        "const",
        "float",
        "RISE_SETTLE_KP",
        "=",
        "2",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "RISE_SETTLE_MIN_PWM",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "RISE_SETTLE_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "RISE_SETTLE_MAX_PWM",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/GreetAction.h",
      "name": "riseTrim",
      "tokens": [
        "int",
        "riseTrim",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ",",
        "0",
        ",",
        "0",
        ",",
        "0",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "PHASE_OFF",
      "tokens": [
        "const",
        "float",
        "PHASE_OFF",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "FRONT_ADD",
      "tokens": [
        "const",
        "int",
        "FRONT_ADD",
        "=",
        "350",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "REAR_ADD",
      "tokens": [
        "const",
        "int",
        "REAR_ADD",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "END_MARGIN",
      "tokens": [
        "const",
        "int",
        "END_MARGIN",
        "=",
        "8",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "SWING",
      "tokens": [
        "const",
        "float",
        "SWING",
        "=",
        "0",
        ".",
        "8f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "FRONT_SPAN",
      "tokens": [
        "const",
        "float",
        "FRONT_SPAN",
        "=",
        "(",
        "FRONT_ADD",
        "-",
        "END_MARGIN",
        ")",
        "*",
        "SWING",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "REAR_SPAN",
      "tokens": [
        "const",
        "float",
        "REAR_SPAN",
        "=",
        "(",
        "REAR_ADD",
        "-",
        "END_MARGIN",
        ")",
        "*",
        "SWING",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "FAST_SPEED",
      "tokens": [
        "const",
        "float",
        "FAST_SPEED",
        "=",
        "1500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "PUSH_SPEED",
      "tokens": [
        "const",
        "float",
        "PUSH_SPEED",
        "=",
        "800",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "PAUSE_MS",
      "tokens": [
        "uint32_t",
        "PAUSE_MS",
        "=",
        "150",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "9f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "LEG_SWING_GAIN",
      "tokens": [
        "const",
        "float",
        "LEG_SWING_GAIN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "GAIT_BACKWARD_BIAS",
      "tokens": [
        "const",
        "float",
        "GAIT_BACKWARD_BIAS",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "stage",
      "tokens": [
        "Stage",
        "stage",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "gaitClockMs",
      "tokens": [
        "float",
        "gaitClockMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "tReturn",
      "tokens": [
        "float",
        "tReturn",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "tRear",
      "tokens": [
        "float",
        "tRear",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "tPushForward",
      "tokens": [
        "float",
        "tPushForward",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "cycleMs",
      "tokens": [
        "float",
        "cycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackwardAction.h",
      "name": "backwardAfterResetRequested",
      "tokens": [
        "bool",
        "backwardAfterResetRequested",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LOCK_DEADBAND",
        "=",
        "6",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LOCK_KP",
      "tokens": [
        "const",
        "float",
        "LOCK_KP",
        "=",
        "2",
        ".",
        "5f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MIN_PWM",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MAX_PWM",
        "=",
        "210",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LEG_LF",
      "tokens": [
        "const",
        "int",
        "LEG_LF",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LEG_RF",
      "tokens": [
        "const",
        "int",
        "LEG_RF",
        "=",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LEG_LB",
      "tokens": [
        "const",
        "int",
        "LEG_LB",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "LEG_RB",
      "tokens": [
        "const",
        "int",
        "LEG_RB",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "BODY_HEAD",
      "tokens": [
        "const",
        "int",
        "BODY_HEAD",
        "=",
        "+",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "BODY_TAIL",
      "tokens": [
        "const",
        "int",
        "BODY_TAIL",
        "=",
        "-",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_SPAN_LF",
      "tokens": [
        "float",
        "ROLL1_SPAN_LF",
        "=",
        "1080",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_SPAN_RF",
      "tokens": [
        "float",
        "ROLL1_SPAN_RF",
        "=",
        "75",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_SPAN_LB",
      "tokens": [
        "float",
        "ROLL1_SPAN_LB",
        "=",
        "10",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_SPAN_RB",
      "tokens": [
        "float",
        "ROLL1_SPAN_RB",
        "=",
        "1080",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_DIR",
      "tokens": [
        "const",
        "int",
        "ROLL1_DIR",
        "[",
        "4",
        "]",
        "=",
        "{",
        "BODY_HEAD",
        ",",
        "BODY_HEAD",
        ",",
        "BODY_TAIL",
        ",",
        "BODY_TAIL",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_KP",
      "tokens": [
        "const",
        "float",
        "ROLL1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL1_MIN_PWM",
        "=",
        "200",
        ",",
        "ROLL1_MAX_PWM",
        "=",
        "230",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL1_DEADBAND",
        "=",
        "25",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL1_DONE_DEADBAND",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_LF_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_LF_DELAY_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL1_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL1_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_REAR_SPAN_RF",
      "tokens": [
        "float",
        "ROLL2_REAR_SPAN_RF",
        "=",
        "1000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_REAR_SPAN_LB",
      "tokens": [
        "float",
        "ROLL2_REAR_SPAN_LB",
        "=",
        "800",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_KP",
      "tokens": [
        "const",
        "float",
        "ROLL2_KP",
        "=",
        "1",
        ".",
        "2f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL2_MIN_PWM",
        "=",
        "200",
        ",",
        "ROLL2_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL2_DEADBAND",
        "=",
        "35",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL2_DONE_DEADBAND",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL2_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_HOLD_MS",
      "tokens": [
        "uint32_t",
        "ROLL2_HOLD_MS",
        "=",
        "400",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL2_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL2_MAX_MS",
        "=",
        "600",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_PUSH_DELTA_LF",
      "tokens": [
        "long",
        "ROLL3_PUSH_DELTA_LF",
        "=",
        "+",
        "1105",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_PUSH_DELTA_RB",
      "tokens": [
        "long",
        "ROLL3_PUSH_DELTA_RB",
        "=",
        "+",
        "520",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RETURN_DELTA_LF",
      "tokens": [
        "long",
        "ROLL3_RETURN_DELTA_LF",
        "=",
        "-",
        "1350",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RETURN_DELTA_RB",
      "tokens": [
        "long",
        "ROLL3_RETURN_DELTA_RB",
        "=",
        "-",
        "1350",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_PUSH_DIR_LF",
      "tokens": [
        "const",
        "int",
        "ROLL3_PUSH_DIR_LF",
        "=",
        "BODY_HEAD",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_PUSH_DIR_RB",
      "tokens": [
        "const",
        "int",
        "ROLL3_PUSH_DIR_RB",
        "=",
        "BODY_TAIL",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RETURN_DIR_LF",
      "tokens": [
        "const",
        "int",
        "ROLL3_RETURN_DIR_LF",
        "=",
        "BODY_TAIL",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RETURN_DIR_RB",
      "tokens": [
        "const",
        "int",
        "ROLL3_RETURN_DIR_RB",
        "=",
        "BODY_HEAD",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_KP",
      "tokens": [
        "const",
        "float",
        "ROLL3_KP",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "ROLL3_MIN_PWM",
        "=",
        "255",
        ",",
        "ROLL3_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL3_DEADBAND",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_DONE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "ROLL3_DONE_DEADBAND",
        "=",
        "120",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_STABLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_STABLE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RB_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_RB_DELAY_MS",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RF_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_RF_DELAY_MS",
        "=",
        "70",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_LB_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_LB_DELAY_MS",
        "=",
        "70",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_HOLD_MS",
      "tokens": [
        "uint32_t",
        "ROLL3_HOLD_MS",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_PUSH_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_PUSH_MAX_MS",
        "=",
        "2000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_HOLD_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_HOLD_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL3_RETURN_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL3_RETURN_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "4000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL_TOTAL_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ROLL_TOTAL_MAX_MS",
        "=",
        "10000",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "CONTINUE_ON_STAGE_TIMEOUT",
      "tokens": [
        "const",
        "bool",
        "CONTINUE_ON_STAGE_TIMEOUT",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "ROLL_STALL_ABORT",
      "tokens": [
        "const",
        "bool",
        "ROLL_STALL_ABORT",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STAGE1_ON",
      "tokens": [
        "bool",
        "STAGE1_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STAGE2_ON",
      "tokens": [
        "bool",
        "STAGE2_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "STAGE3_ON",
      "tokens": [
        "bool",
        "STAGE3_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rStage",
      "tokens": [
        "RollStage",
        "rStage",
        "=",
        "R_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "pushState",
      "tokens": [
        "RollPushState",
        "pushState",
        "=",
        "P3_FINISHED",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "testHold",
      "tokens": [
        "bool",
        "testHold",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStageMs",
      "tokens": [
        "float",
        "rollStageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStableTiming",
      "tokens": [
        "bool",
        "rollStableTiming",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStableStartMs",
      "tokens": [
        "float",
        "rollStableStartMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "roll2HoldStart",
      "tokens": [
        "uint32_t",
        "roll2HoldStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "roll2HoldStarted",
      "tokens": [
        "bool",
        "roll2HoldStarted",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "pushStateStart",
      "tokens": [
        "uint32_t",
        "pushStateStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollTotalWarned",
      "tokens": [
        "bool",
        "rollTotalWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollADC",
      "tokens": [
        "long",
        "rollADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollPrevAdc",
      "tokens": [
        "int",
        "rollPrevAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollUnwrapReady",
      "tokens": [
        "bool",
        "rollUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "moveGoal",
      "tokens": [
        "long",
        "moveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "holdGoal",
      "tokens": [
        "long",
        "holdGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "legArrived",
      "tokens": [
        "bool",
        "legArrived",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollMoveLocked",
      "tokens": [
        "bool",
        "rollMoveLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "pushStart",
      "tokens": [
        "long",
        "pushStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "pushGoal",
      "tokens": [
        "long",
        "pushGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "returnGoal",
      "tokens": [
        "long",
        "returnGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStallT0",
      "tokens": [
        "uint32_t",
        "rollStallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStallAdc",
      "tokens": [
        "long",
        "rollStallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/RollRightAction.h",
      "name": "rollStallFlag",
      "tokens": [
        "bool",
        "rollStallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_FIXED_ADC_RESPONSE_SIGN",
      "tokens": [
        "const",
        "int8_t",
        "FR_FIXED_ADC_RESPONSE_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "actionAdcResponseSign",
      "tokens": [
        "int8_t",
        "actionAdcResponseSign",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "trailingCenterCaptured",
      "tokens": [
        "bool",
        "trailingCenterCaptured",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "LEG_LF",
      "tokens": [
        "const",
        "int",
        "LEG_LF",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "LEG_RF",
      "tokens": [
        "const",
        "int",
        "LEG_RF",
        "=",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "LEG_LB",
      "tokens": [
        "const",
        "int",
        "LEG_LB",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "LEG_RB",
      "tokens": [
        "const",
        "int",
        "LEG_RB",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "GROUP_A_FIRST",
      "tokens": [
        "const",
        "int",
        "GROUP_A_FIRST",
        "=",
        "LEG_LF",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "GROUP_A_LAST",
      "tokens": [
        "const",
        "int",
        "GROUP_A_LAST",
        "=",
        "LEG_RF",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "GROUP_B_FIRST",
      "tokens": [
        "const",
        "int",
        "GROUP_B_FIRST",
        "=",
        "LEG_LB",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "GROUP_B_LAST",
      "tokens": [
        "const",
        "int",
        "GROUP_B_LAST",
        "=",
        "LEG_RB",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "BODY_HEAD",
      "tokens": [
        "const",
        "int",
        "BODY_HEAD",
        "=",
        "+",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "BODY_TAIL",
      "tokens": [
        "const",
        "int",
        "BODY_TAIL",
        "=",
        "-",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_TRAJECTORY_TRACK_DEADBAND_ADC",
      "tokens": [
        "const",
        "int",
        "FR_TRAJECTORY_TRACK_DEADBAND_ADC",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_TRAJECTORY_LOOKAHEAD_ADC",
      "tokens": [
        "const",
        "int",
        "FR_TRAJECTORY_LOOKAHEAD_ADC",
        "=",
        "140",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_A_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S1_A_SPAN_ADC",
        "=",
        "650",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_B_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S1_B_SPAN_ADC",
        "=",
        "400",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_SPEED_A",
      "tokens": [
        "const",
        "float",
        "FR_S1_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_SPEED_B",
      "tokens": [
        "const",
        "float",
        "FR_S1_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_TIME_SCALE_A",
      "tokens": [
        "float",
        "FR_S1_TIME_SCALE_A",
        "=",
        "0",
        ".",
        "6f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_TIME_SCALE_B",
      "tokens": [
        "float",
        "FR_S1_TIME_SCALE_B",
        "=",
        "0",
        ".",
        "6f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_KP",
      "tokens": [
        "const",
        "float",
        "FR_S1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FR_S1_MIN_PWM",
        "=",
        "230",
        ",",
        "FR_S1_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S1_DEADBAND",
      "tokens": [
        "const",
        "int",
        "FR_S1_DEADBAND",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_WINDUP_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_AFTER_WINDUP_PAUSE_MS",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_A_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S2_A_SPAN_ADC",
        "=",
        "2280",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_B_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S2_B_SPAN_ADC",
        "=",
        "1935",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_PWM_A",
      "tokens": [
        "const",
        "int",
        "FR_S2_PWM_A",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_PWM_B",
      "tokens": [
        "const",
        "int",
        "FR_S2_PWM_B",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_SPEED_A",
      "tokens": [
        "const",
        "float",
        "FR_S2_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_SPEED_B",
      "tokens": [
        "const",
        "float",
        "FR_S2_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_APPROACH_PWM",
      "tokens": [
        "const",
        "int",
        "FR_S2_APPROACH_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_DECEL_ZONE_ADC",
      "tokens": [
        "const",
        "int",
        "FR_S2_DECEL_ZONE_ADC",
        "=",
        "280",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_DEADBAND_ADC",
      "tokens": [
        "int",
        "FR_S2_DEADBAND_ADC",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_B_MS",
      "tokens": [
        "uint32_t",
        "FR_S2_B_MS",
        "=",
        "1600",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S2_A_MS",
      "tokens": [
        "uint32_t",
        "FR_S2_A_MS",
        "=",
        "1800",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_A_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S4_A_SPAN_ADC",
        "=",
        "1365",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_B_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S4_B_SPAN_ADC",
        "=",
        "2500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_PWM_A",
      "tokens": [
        "const",
        "int",
        "FR_S4_PWM_A",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_PWM_B",
      "tokens": [
        "const",
        "int",
        "FR_S4_PWM_B",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_SPEED_A",
      "tokens": [
        "const",
        "float",
        "FR_S4_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_SPEED_B",
      "tokens": [
        "const",
        "float",
        "FR_S4_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_APPROACH_PWM",
      "tokens": [
        "const",
        "int",
        "FR_S4_APPROACH_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_DECEL_ZONE_ADC",
      "tokens": [
        "const",
        "int",
        "FR_S4_DECEL_ZONE_ADC",
        "=",
        "260",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_DEADBAND_ADC",
      "tokens": [
        "int",
        "FR_S4_DEADBAND_ADC",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_A_MS",
      "tokens": [
        "uint32_t",
        "FR_S4_A_MS",
        "=",
        "1400",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_B_MS",
      "tokens": [
        "uint32_t",
        "FR_S4_B_MS",
        "=",
        "1900",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_REAR_CATCHUP_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_S4_REAR_CATCHUP_MS",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC",
      "tokens": [
        "float",
        "FR_AFTER_ROLL2_REAR_HEAD_SPAN_ADC",
        "=",
        "600",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FR_AFTER_ROLL2_REAR_HEAD_MIN_PWM",
        "=",
        "190",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "FR_AFTER_ROLL2_REAR_HEAD_MAX_PWM",
        "=",
        "235",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC",
      "tokens": [
        "const",
        "int",
        "FR_AFTER_ROLL2_REAR_HEAD_DECEL_ADC",
        "=",
        "240",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_DB_ADC",
      "tokens": [
        "const",
        "int",
        "FR_AFTER_ROLL2_REAR_HEAD_DB_ADC",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_AFTER_ROLL2_REAR_HEAD_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_AFTER_ROLL2_REAR_HEAD_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_PRE_KICK_CATCHUP_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_S4_PRE_KICK_CATCHUP_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S4_PRE_KICK_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_S4_PRE_KICK_PAUSE_MS",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_EXTRA_SPAN_ADC",
      "tokens": [
        "float",
        "FR_S34_REAR_EXTRA_SPAN_ADC",
        "=",
        "200",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_START_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_S34_REAR_START_DELAY_MS",
        "=",
        "30",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_EXTRA_SPEED_ADC_S",
      "tokens": [
        "const",
        "float",
        "FR_S34_REAR_EXTRA_SPEED_ADC_S",
        "=",
        "3500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_EXTRA_KP",
      "tokens": [
        "const",
        "float",
        "FR_S34_REAR_EXTRA_KP",
        "=",
        "1",
        ".",
        "2f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_EXTRA_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FR_S34_REAR_EXTRA_MIN_PWM",
        "=",
        "190",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_REAR_EXTRA_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "FR_S34_REAR_EXTRA_MAX_PWM",
        "=",
        "235",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "FR_S34_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FR_S34_PAUSE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "SOFT_ADC_MIN",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MIN",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "SOFT_ADC_MAX",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MAX",
        "=",
        "4095",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "4000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "MAX_SPEED_ADC_S",
      "tokens": [
        "const",
        "float",
        "MAX_SPEED_ADC_S",
        "=",
        "100000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rStage",
      "tokens": [
        "FRStage",
        "rStage",
        "=",
        "FR_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stageMs",
      "tokens": [
        "float",
        "stageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "moveStartADC",
      "tokens": [
        "long",
        "moveStartADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "moveGoal",
      "tokens": [
        "long",
        "moveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "moveDurMs",
      "tokens": [
        "float",
        "moveDurMs",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollMoveStart",
      "tokens": [
        "long",
        "rollMoveStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollMoveGoal",
      "tokens": [
        "long",
        "rollMoveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollMoveDir",
      "tokens": [
        "int",
        "rollMoveDir",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "actionTargetLocked",
      "tokens": [
        "bool",
        "actionTargetLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stageTrajectoryDurationMs",
      "tokens": [
        "float",
        "stageTrajectoryDurationMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "pause34RearStarted",
      "tokens": [
        "bool",
        "pause34RearStarted",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "pause34RearStageStartMs",
      "tokens": [
        "float",
        "pause34RearStageStartMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "roll2ReadyRearLocked",
      "tokens": [
        "bool",
        "roll2ReadyRearLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "roll2ReadyBraking",
      "tokens": [
        "bool",
        "roll2ReadyBraking",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "roll2ReadyBrakeStart",
      "tokens": [
        "uint32_t",
        "roll2ReadyBrakeStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rearPreHomeGoal",
      "tokens": [
        "long",
        "rearPreHomeGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rearPreHomeCenterGoal",
      "tokens": [
        "long",
        "rearPreHomeCenterGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rearPreHomeLocked",
      "tokens": [
        "bool",
        "rearPreHomeLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "frTimeKeyTarget",
      "tokens": [
        "int",
        "frTimeKeyTarget",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollADC",
      "tokens": [
        "long",
        "rollADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollPrevAdc",
      "tokens": [
        "int",
        "rollPrevAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "rollUnwrapReady",
      "tokens": [
        "bool",
        "rollUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stallT0",
      "tokens": [
        "uint32_t",
        "stallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stallAdc",
      "tokens": [
        "long",
        "stallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrontRollAction.h",
      "name": "stallFlag",
      "tokens": [
        "bool",
        "stallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "PHASE_OFF",
      "tokens": [
        "const",
        "float",
        "PHASE_OFF",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "5f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_SIDE",
      "tokens": [
        "const",
        "bool",
        "LEFT_SIDE",
        "[",
        "4",
        "]",
        "=",
        "{",
        "true",
        ",",
        "false",
        ",",
        "true",
        ",",
        "false",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_REAR_OFFSET_ADC",
      "tokens": [
        "const",
        "int",
        "LEFT_REAR_OFFSET_ADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "150",
        ",",
        "0",
        ",",
        "150",
        ",",
        "0",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_SWAY_AMPLITUDE_ADC",
      "tokens": [
        "const",
        "float",
        "LEFT_SWAY_AMPLITUDE_ADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "150",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "100",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "TURN_FRONT_SPAN",
      "tokens": [
        "const",
        "float",
        "TURN_FRONT_SPAN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "300",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "300",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "TURN_REAR_SPAN",
      "tokens": [
        "const",
        "float",
        "TURN_REAR_SPAN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "100",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "100",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "TO_CENTER_MS",
      "tokens": [
        "const",
        "float",
        "TO_CENTER_MS",
        "=",
        "200",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "PAUSE_MS",
      "tokens": [
        "uint32_t",
        "PAUSE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "PUSH_MS",
      "tokens": [
        "const",
        "float",
        "PUSH_MS",
        "=",
        "150",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "2",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_START_BLEND_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_START_BLEND_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "160",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "8",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "MOVE_RESTART_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_RESTART_DEADBAND",
        "=",
        "16",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "HOLD_RESTART_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_RESTART_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_MOVE_KP",
      "tokens": [
        "const",
        "float",
        "LEFT_MOVE_KP",
        "=",
        "2",
        ".",
        "3f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_MOVE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LEFT_MOVE_MIN_PWM",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "LEFT_MOVE_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LEFT_MOVE_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_PWM_SLEW_STEP",
      "tokens": [
        "const",
        "int",
        "GAIT_PWM_SLEW_STEP",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "GAIT_REVERSE_BRAKE_TICKS",
      "tokens": [
        "const",
        "uint8_t",
        "GAIT_REVERSE_BRAKE_TICKS",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "stage",
      "tokens": [
        "Stage",
        "stage",
        "[",
        "4",
        "]",
        "=",
        "{",
        "RIGHT_RETURN",
        ",",
        "RIGHT_RETURN",
        ",",
        "LEFT_HOLD",
        ",",
        "RIGHT_RETURN",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "gaitClockMs",
      "tokens": [
        "float",
        "gaitClockMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "halfCycleMs",
      "tokens": [
        "float",
        "halfCycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "cycleMs",
      "tokens": [
        "float",
        "cycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "turnStart",
      "tokens": [
        "uint32_t",
        "turnStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "gaitAppliedCommand",
      "tokens": [
        "int",
        "gaitAppliedCommand",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "gaitTracking",
      "tokens": [
        "bool",
        "gaitTracking",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnLeftAction.h",
      "name": "gaitReverseBrakeTicks",
      "tokens": [
        "uint8_t",
        "gaitReverseBrakeTicks",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LOCK_DEADBAND",
        "=",
        "6",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LOCK_KP",
      "tokens": [
        "const",
        "float",
        "LOCK_KP",
        "=",
        "2",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MIN_PWM",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SUPPORT_CAPTURE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "SUPPORT_CAPTURE_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SUPPORT_CAPTURE_KP",
      "tokens": [
        "const",
        "float",
        "SUPPORT_CAPTURE_KP",
        "=",
        "1",
        ".",
        "5f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SUPPORT_CAPTURE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "SUPPORT_CAPTURE_MIN_PWM",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SUPPORT_CAPTURE_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "SUPPORT_CAPTURE_MAX_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SOFT_ADC_MIN",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MIN",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SOFT_ADC_MAX",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MAX",
        "=",
        "4035",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_LUNGE_LF_AMP_ADC",
      "tokens": [
        "const",
        "int",
        "PEE_LUNGE_LF_AMP_ADC",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_LUNGE_RF_AMP_ADC",
      "tokens": [
        "const",
        "int",
        "PEE_LUNGE_RF_AMP_ADC",
        "=",
        "130",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_LUNGE_LB_AMP_ADC",
      "tokens": [
        "const",
        "int",
        "PEE_LUNGE_LB_AMP_ADC",
        "=",
        "5",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_LUNGE_RB_AMP_ADC",
      "tokens": [
        "const",
        "int",
        "PEE_LUNGE_RB_AMP_ADC",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_LUNGE_AMP_ADC",
      "tokens": [
        "const",
        "int",
        "PEE_LUNGE_AMP_ADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "PEE_LUNGE_LF_AMP_ADC",
        ",",
        "PEE_LUNGE_RF_AMP_ADC",
        ",",
        "PEE_LUNGE_LB_AMP_ADC",
        ",",
        "PEE_LUNGE_RB_AMP_ADC",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LUNGE_KP",
      "tokens": [
        "const",
        "float",
        "LUNGE_KP",
        "=",
        "2",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LUNGE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LUNGE_MIN_PWM",
        "=",
        "190",
        ",",
        "LUNGE_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LUNGE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LUNGE_DEADBAND",
        "=",
        "18",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LUNGE_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LUNGE_MAX_MS",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "liftFront",
      "tokens": [
        "int",
        "liftFront",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "liftRear",
      "tokens": [
        "int",
        "liftRear",
        "=",
        "1160",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LIFT_REAR_HARD_MAX",
      "tokens": [
        "const",
        "int",
        "LIFT_REAR_HARD_MAX",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LIFT_PREP_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LIFT_PREP_MS",
        "=",
        "400",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LIFT_PREP_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LIFT_PREP_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LIFT_ENTRY_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LIFT_ENTRY_DEADBAND",
        "=",
        "15",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "PEE_SWING_CYCLES",
      "tokens": [
        "const",
        "int",
        "PEE_SWING_CYCLES",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "swingCycleMs",
      "tokens": [
        "uint32_t",
        "swingCycleMs",
        "=",
        "700",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SWING_HALF_TIMEOUT_MARGIN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "SWING_HALF_TIMEOUT_MARGIN_MS",
        "=",
        "600",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SWING_KP",
      "tokens": [
        "const",
        "float",
        "SWING_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SWING_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "SWING_MIN_PWM",
        "=",
        "120",
        ",",
        "SWING_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "SWING_DEADBAND",
      "tokens": [
        "const",
        "int",
        "SWING_DEADBAND",
        "=",
        "5",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "RB_REAR_SEAT_DB",
      "tokens": [
        "const",
        "int",
        "RB_REAR_SEAT_DB",
        "=",
        "10",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "RB_REAR_MOVE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "RB_REAR_MOVE_MS",
        "=",
        "400",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "RB_REAR_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "RB_REAR_MAX_MS",
        "=",
        "1200",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_DURATION_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LB_SHAKE_DURATION_MS",
        "=",
        "3000",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_HALF_PERIOD_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LB_SHAKE_HALF_PERIOD_MS",
        "=",
        "50",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_BRAKE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "LB_SHAKE_BRAKE_MS",
        "=",
        "10",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_PWM",
      "tokens": [
        "const",
        "int",
        "LB_SHAKE_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_HALF_AMPLITUDE_ADC",
      "tokens": [
        "const",
        "int",
        "LB_SHAKE_HALF_AMPLITUDE_ADC",
        "=",
        "25",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "LB_SHAKE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LB_SHAKE_DEADBAND",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "liftMid",
      "tokens": [
        "float",
        "liftMid",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "liftHalfAmp",
      "tokens": [
        "float",
        "liftHalfAmp",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "supportLocked",
      "tokens": [
        "bool",
        "supportLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "lungeLocked",
      "tokens": [
        "bool",
        "lungeLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "lungeApproachSign",
      "tokens": [
        "int8_t",
        "lungeApproachSign",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "swingToRear",
      "tokens": [
        "bool",
        "swingToRear",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "swingCyclesDone",
      "tokens": [
        "int",
        "swingCyclesDone",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "swingSegmentStart",
      "tokens": [
        "float",
        "swingSegmentStart",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "swingSegmentWallStart",
      "tokens": [
        "uint32_t",
        "swingSegmentWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "lbShakeCenterADC",
      "tokens": [
        "float",
        "lbShakeCenterADC",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "rbUnwrappedADC",
      "tokens": [
        "long",
        "rbUnwrappedADC",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "rbPreviousADC",
      "tokens": [
        "int",
        "rbPreviousADC",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "rbUnwrapReady",
      "tokens": [
        "bool",
        "rbUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "rbTransitionStart",
      "tokens": [
        "float",
        "rbTransitionStart",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "peeStage",
      "tokens": [
        "PeeStage",
        "peeStage",
        "=",
        "PEE_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "peeStageWallStart",
      "tokens": [
        "uint32_t",
        "peeStageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/PeeAction.h",
      "name": "peeStageMs",
      "tokens": [
        "float",
        "peeStageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "LOCK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "LOCK_DEADBAND",
        "=",
        "6",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "LOCK_KP",
      "tokens": [
        "const",
        "float",
        "LOCK_KP",
        "=",
        "3",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "LOCK_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MIN_PWM",
        "=",
        "120",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "LOCK_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "LOCK_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "SOFT_ADC_MIN",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MIN",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "SOFT_ADC_MAX",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MAX",
        "=",
        "4095",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "2000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "MAX_SPEED_ADC_S",
      "tokens": [
        "const",
        "float",
        "MAX_SPEED_ADC_S",
        "=",
        "100000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_REAR_SPAN_ADC",
      "tokens": [
        "float",
        "FJ_S1_REAR_SPAN_ADC",
        "=",
        "610",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_SPEED",
      "tokens": [
        "const",
        "float",
        "FJ_S1_SPEED",
        "=",
        "5000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_KP",
      "tokens": [
        "const",
        "float",
        "FJ_S1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FJ_S1_MIN_PWM",
        "=",
        "230",
        ",",
        "FJ_S1_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_DEADBAND",
      "tokens": [
        "const",
        "int",
        "FJ_S1_DEADBAND",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_STALL_MIN_TRAVEL_ADC",
      "tokens": [
        "const",
        "int",
        "FJ_S1_STALL_MIN_TRAVEL_ADC",
        "=",
        "500",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_STALL_MAX_GOAL_ERROR_ADC",
      "tokens": [
        "const",
        "int",
        "FJ_S1_STALL_MAX_GOAL_ERROR_ADC",
        "=",
        "350",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S1_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FJ_S1_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S12_PAUSE_MS",
      "tokens": [
        "uint32_t",
        "FJ_S12_PAUSE_MS",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_TARGET_TRAVEL_ADC",
      "tokens": [
        "int",
        "FJ_S2_REAR_TARGET_TRAVEL_ADC",
        "=",
        "1200",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_TARGET_TRAVEL_ADC",
      "tokens": [
        "int",
        "FJ_S2_FRONT_TARGET_TRAVEL_ADC",
        "=",
        "1300",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_KICK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "FJ_S2_KICK_DEADBAND",
        "=",
        "35",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_WRONG_WAY_LIMIT_ADC",
      "tokens": [
        "const",
        "int",
        "FJ_S2_WRONG_WAY_LIMIT_ADC",
        "=",
        "120",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_KP",
      "tokens": [
        "const",
        "float",
        "FJ_S2_REAR_KP",
        "=",
        "0",
        ".",
        "45f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FJ_S2_REAR_MIN_PWM",
        "=",
        "150",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_PWM",
      "tokens": [
        "const",
        "int",
        "FJ_S2_REAR_PWM",
        "=",
        "240",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_KP",
      "tokens": [
        "const",
        "float",
        "FJ_S2_FRONT_KP",
        "=",
        "0",
        ".",
        "50f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "FJ_S2_FRONT_MIN_PWM",
        "=",
        "140",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_PWM",
      "tokens": [
        "int",
        "FJ_S2_FRONT_PWM",
        "=",
        "230",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_MS",
      "tokens": [
        "uint32_t",
        "FJ_S2_REAR_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_MS",
      "tokens": [
        "uint32_t",
        "FJ_S2_FRONT_MS",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_FRONT_DELAY_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FJ_S2_FRONT_DELAY_MS",
        "=",
        "30",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_S2_REAR_HOLD_MS",
      "tokens": [
        "uint32_t",
        "FJ_S2_REAR_HOLD_MS",
        "=",
        "480",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_TOTAL_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "FJ_TOTAL_MAX_MS",
        "=",
        "4500",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_TIMEOUT_ABORT",
      "tokens": [
        "const",
        "bool",
        "FJ_TIMEOUT_ABORT",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "FJ_STALL_ABORT",
      "tokens": [
        "const",
        "bool",
        "FJ_STALL_ABORT",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "STAGE1_ON",
      "tokens": [
        "bool",
        "STAGE1_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "STAGE2_ON",
      "tokens": [
        "bool",
        "STAGE2_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStage",
      "tokens": [
        "FjStage",
        "fjStage",
        "=",
        "FJ_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "testHold",
      "tokens": [
        "bool",
        "testHold",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStageWallStart",
      "tokens": [
        "uint32_t",
        "fjStageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStageMs",
      "tokens": [
        "float",
        "fjStageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjMoveStartADC",
      "tokens": [
        "int",
        "fjMoveStartADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjMoveDurMs",
      "tokens": [
        "float",
        "fjMoveDurMs",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjMoveGoal",
      "tokens": [
        "float",
        "fjMoveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjArrived",
      "tokens": [
        "bool",
        "fjArrived",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjLockGoal",
      "tokens": [
        "float",
        "fjLockGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjHoldGoal",
      "tokens": [
        "float",
        "fjHoldGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjKickLastRawADC",
      "tokens": [
        "int",
        "fjKickLastRawADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjKickTravelADC",
      "tokens": [
        "int32_t",
        "fjKickTravelADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjKickLegDone",
      "tokens": [
        "bool",
        "fjKickLegDone",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjKickLegStartWall",
      "tokens": [
        "uint32_t",
        "fjKickLegStartWall",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjFrontTravelStarted",
      "tokens": [
        "bool",
        "fjFrontTravelStarted",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjKickAllDoneWall",
      "tokens": [
        "uint32_t",
        "fjKickAllDoneWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStallT0",
      "tokens": [
        "uint32_t",
        "fjStallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStallAdc",
      "tokens": [
        "int",
        "fjStallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStallFlag",
      "tokens": [
        "bool",
        "fjStallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/FrogJumpAction.h",
      "name": "fjStallThisTick",
      "tokens": [
        "bool",
        "fjStallThisTick",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "PHASE_OFF",
      "tokens": [
        "const",
        "float",
        "PHASE_OFF",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "FRONT_ADD",
      "tokens": [
        "const",
        "int",
        "FRONT_ADD",
        "=",
        "350",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "REAR_ADD",
      "tokens": [
        "const",
        "int",
        "REAR_ADD",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "END_MARGIN",
      "tokens": [
        "const",
        "int",
        "END_MARGIN",
        "=",
        "8",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "SWING",
      "tokens": [
        "const",
        "float",
        "SWING",
        "=",
        "0",
        ".",
        "8f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "FRONT_SPAN",
      "tokens": [
        "const",
        "float",
        "FRONT_SPAN",
        "=",
        "(",
        "FRONT_ADD",
        "-",
        "END_MARGIN",
        ")",
        "*",
        "SWING",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "REAR_SPAN",
      "tokens": [
        "const",
        "float",
        "REAR_SPAN",
        "=",
        "(",
        "REAR_ADD",
        "-",
        "END_MARGIN",
        ")",
        "*",
        "SWING",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "FAST_SPEED",
      "tokens": [
        "const",
        "float",
        "FAST_SPEED",
        "=",
        "1500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "PUSH_SPEED",
      "tokens": [
        "const",
        "float",
        "PUSH_SPEED",
        "=",
        "800",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "PAUSE_MS",
      "tokens": [
        "uint32_t",
        "PAUSE_MS",
        "=",
        "150",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "9f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "LEG_SWING_GAIN",
      "tokens": [
        "const",
        "float",
        "LEG_SWING_GAIN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        ",",
        "1",
        ".",
        "00f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "GAIT_FORWARD_BIAS",
      "tokens": [
        "const",
        "float",
        "GAIT_FORWARD_BIAS",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "stage",
      "tokens": [
        "Stage",
        "stage",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "gaitClockMs",
      "tokens": [
        "float",
        "gaitClockMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "tReturn",
      "tokens": [
        "float",
        "tReturn",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "tFront",
      "tokens": [
        "float",
        "tFront",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "tPush",
      "tokens": [
        "float",
        "tPush",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/ForwardAction.h",
      "name": "cycleMs",
      "tokens": [
        "float",
        "cycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "actionStartWall",
      "tokens": [
        "uint32_t",
        "actionStartWall",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "4",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "ACTION_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "ACTION_RUN_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "PI_F",
      "tokens": [
        "const",
        "float",
        "PI_F",
        "=",
        "3",
        ".",
        "14159265f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_TRACK_APPROACH_ZONE_ADC",
      "tokens": [
        "const",
        "int",
        "HS_TRACK_APPROACH_ZONE_ADC",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_TRACK_NEAR_PWM",
      "tokens": [
        "const",
        "int",
        "HS_TRACK_NEAR_PWM",
        "=",
        "80",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "ADC_PER_DEG",
      "tokens": [
        "const",
        "float",
        "ADC_PER_DEG",
        "=",
        "13",
        ".",
        "3f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_FRONT_SPAN_ADC",
      "tokens": [
        "float",
        "HS_S1_FRONT_SPAN_ADC",
        "=",
        "800",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_SPEED",
      "tokens": [
        "const",
        "float",
        "HS_S1_SPEED",
        "=",
        "3000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_KP",
      "tokens": [
        "const",
        "float",
        "HS_S1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S1_MIN_PWM",
        "=",
        "230",
        ",",
        "HS_S1_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S1_DEADBAND",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S1_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_S1_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S12_PAUSE_MS",
      "tokens": [
        "uint32_t",
        "HS_S12_PAUSE_MS",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_FRONT_SPAN_ADC",
      "tokens": [
        "float",
        "HS_S2_FRONT_SPAN_ADC",
        "=",
        "888",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_SPEED",
      "tokens": [
        "const",
        "float",
        "HS_S2_SPEED",
        "=",
        "720",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_KP",
      "tokens": [
        "const",
        "float",
        "HS_S2_KP",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S2_MIN_PWM",
        "=",
        "150",
        ",",
        "HS_S2_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_TRACK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S2_TRACK_DEADBAND",
        "=",
        "10",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S2_DEADBAND",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S2_RUN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_S2_RUN_MS",
        "=",
        "3000",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_REAR_SPAN_ADC",
      "tokens": [
        "float",
        "HS_S3A_REAR_SPAN_ADC",
        "=",
        "100",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_SPEED",
      "tokens": [
        "const",
        "float",
        "HS_S3A_SPEED",
        "=",
        "700",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_KP",
      "tokens": [
        "const",
        "float",
        "HS_S3A_KP",
        "=",
        "1",
        ".",
        "2f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S3A_MIN_PWM",
        "=",
        "80",
        ",",
        "HS_S3A_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S3A_DEADBAND",
        "=",
        "30",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3A_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_S3A_MAX_MS",
        "=",
        "1000",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_AMP_ADC",
      "tokens": [
        "float",
        "HS_S3B_AMP_ADC",
        "=",
        "500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_AMP_MAX_ADC",
      "tokens": [
        "const",
        "float",
        "HS_S3B_AMP_MAX_ADC",
        "=",
        "900",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_CYCLES",
      "tokens": [
        "int",
        "HS_S3B_CYCLES",
        "=",
        "5",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_CYCLE_MS",
      "tokens": [
        "uint32_t",
        "HS_S3B_CYCLE_MS",
        "=",
        "900",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_KP",
      "tokens": [
        "const",
        "float",
        "HS_S3B_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S3B_MIN_PWM",
        "=",
        "80",
        ",",
        "HS_S3B_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3B_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S3B_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_MS",
      "tokens": [
        "uint32_t",
        "HS_S4_FRONT_MS",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_KP",
      "tokens": [
        "const",
        "float",
        "HS_S4_FRONT_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S4_FRONT_MIN_PWM",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S4_FRONT_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_TRACK_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S4_FRONT_TRACK_DEADBAND",
        "=",
        "8",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_SEAT_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S4_FRONT_SEAT_DEADBAND",
        "=",
        "25",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S4_FRONT_WARN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_S4_FRONT_WARN_MS",
        "=",
        "5000",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3C_SPEED",
      "tokens": [
        "float",
        "HS_S3C_SPEED",
        "=",
        "300",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3C_KP",
      "tokens": [
        "const",
        "float",
        "HS_S3C_KP",
        "=",
        "1",
        ".",
        "2f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3C_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "HS_S3C_MIN_PWM",
        "=",
        "80",
        ",",
        "HS_S3C_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_S3C_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_S3C_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_SETTLE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_SETTLE_MS",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_SETTLE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HS_SETTLE_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_SETTLE_WARN_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_SETTLE_WARN_MS",
        "=",
        "3000",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "SOFT_ADC_MIN",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MIN",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "SOFT_ADC_MAX",
      "tokens": [
        "const",
        "int",
        "SOFT_ADC_MAX",
        "=",
        "4095",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "2000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "MAX_SPEED_ADC_S",
      "tokens": [
        "const",
        "float",
        "MAX_SPEED_ADC_S",
        "=",
        "100000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "HS_TOTAL_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "HS_TOTAL_MAX_MS",
        "=",
        "15000",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STALL_CHECK_PWM",
      "tokens": [
        "const",
        "int",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STAGE1_ON",
      "tokens": [
        "bool",
        "STAGE1_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STAGE2_ON",
      "tokens": [
        "bool",
        "STAGE2_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STAGE3_ON",
      "tokens": [
        "bool",
        "STAGE3_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "STAGE4_ON",
      "tokens": [
        "bool",
        "STAGE4_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "gStage",
      "tokens": [
        "HSStage",
        "gStage",
        "=",
        "HS_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "riseStartMs",
      "tokens": [
        "uint32_t",
        "riseStartMs",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "riseFrontLocked",
      "tokens": [
        "bool",
        "riseFrontLocked",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "waveCenterADC",
      "tokens": [
        "float",
        "waveCenterADC",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stageMs",
      "tokens": [
        "float",
        "stageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "moveStartADC",
      "tokens": [
        "float",
        "moveStartADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "moveGoal",
      "tokens": [
        "float",
        "moveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "moveDurMs",
      "tokens": [
        "float",
        "moveDurMs",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "holdGoal",
      "tokens": [
        "float",
        "holdGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "rearSeated",
      "tokens": [
        "bool",
        "rearSeated",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "frontSeated",
      "tokens": [
        "bool",
        "frontSeated",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "frontReturnStart",
      "tokens": [
        "float",
        "frontReturnStart",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "frontReturnGoal",
      "tokens": [
        "float",
        "frontReturnGoal",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "frontUnwrappedADC",
      "tokens": [
        "float",
        "frontUnwrappedADC",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "frontPreviousADC",
      "tokens": [
        "int",
        "frontPreviousADC",
        "[",
        "2",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "testHold",
      "tokens": [
        "bool",
        "testHold",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "hsStart",
      "tokens": [
        "uint32_t",
        "hsStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "settleStableStart",
      "tokens": [
        "uint32_t",
        "settleStableStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stageTimeoutWarned",
      "tokens": [
        "bool",
        "stageTimeoutWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "totalTimeoutWarned",
      "tokens": [
        "bool",
        "totalTimeoutWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "actionRunLimitWarned",
      "tokens": [
        "bool",
        "actionRunLimitWarned",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stageLegCaptured",
      "tokens": [
        "bool",
        "stageLegCaptured",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stallT0",
      "tokens": [
        "uint32_t",
        "stallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stallAdc",
      "tokens": [
        "int",
        "stallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/HandstandAction.h",
      "name": "stallFlag",
      "tokens": [
        "bool",
        "stallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "GAIT_DT_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_DT_MAX_MS",
        "=",
        "40",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_FIXED_ADC_RESPONSE_SIGN",
      "tokens": [
        "const",
        "int8_t",
        "BR_FIXED_ADC_RESPONSE_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "actionAdcResponseSign",
      "tokens": [
        "int8_t",
        "actionAdcResponseSign",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stageTestHold",
      "tokens": [
        "bool",
        "stageTestHold",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stageTestHoldName",
      "tokens": [
        "const",
        "char",
        "*",
        "stageTestHoldName",
        "=",
        "\"\"",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STAGE1_ON",
      "tokens": [
        "bool",
        "STAGE1_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STAGE2_ON",
      "tokens": [
        "bool",
        "STAGE2_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STAGE2_EXTRA_PUSH_ON",
      "tokens": [
        "bool",
        "STAGE2_EXTRA_PUSH_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STAGE3_ON",
      "tokens": [
        "bool",
        "STAGE3_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STAGE4_ON",
      "tokens": [
        "bool",
        "STAGE4_ON",
        "=",
        "true",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "LEG_LF",
      "tokens": [
        "const",
        "int",
        "LEG_LF",
        "=",
        "0",
        ",",
        "LEG_RF",
        "=",
        "1",
        ",",
        "LEG_LB",
        "=",
        "2",
        ",",
        "LEG_RB",
        "=",
        "3",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BODY_HEAD",
      "tokens": [
        "const",
        "int",
        "BODY_HEAD",
        "=",
        "+",
        "1",
        ",",
        "BODY_TAIL",
        "=",
        "-",
        "1",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "MAX_SPAN_ADC",
      "tokens": [
        "const",
        "float",
        "MAX_SPAN_ADC",
        "=",
        "4000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "MAX_SPEED_ADC_S",
      "tokens": [
        "const",
        "float",
        "MAX_SPEED_ADC_S",
        "=",
        "100000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_TRAJECTORY_LOOKAHEAD_ADC",
      "tokens": [
        "const",
        "int",
        "BR_TRAJECTORY_LOOKAHEAD_ADC",
        "=",
        "140",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "1",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_A_SPAN_ADC",
      "tokens": [
        "float",
        "BR_S1_A_SPAN_ADC",
        "=",
        "100",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_B_SPAN_ADC",
      "tokens": [
        "float",
        "BR_S1_B_SPAN_ADC",
        "=",
        "600",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_SPEED_A",
      "tokens": [
        "const",
        "float",
        "BR_S1_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_SPEED_B",
      "tokens": [
        "const",
        "float",
        "BR_S1_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_KP",
      "tokens": [
        "const",
        "float",
        "BR_S1_KP",
        "=",
        "1",
        ".",
        "4f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "BR_S1_MIN_PWM",
        "=",
        "230",
        ",",
        "BR_S1_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_DEADBAND_A",
      "tokens": [
        "const",
        "int",
        "BR_S1_DEADBAND_A",
        "=",
        "20",
        ",",
        "BR_S1_DEADBAND_B",
        "=",
        "60",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S1_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_S1_MAX_MS",
        "=",
        "1500",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_AFTER_WINDUP_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_AFTER_WINDUP_PAUSE_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_SPAN_A",
      "tokens": [
        "float",
        "BR_S2_SPAN_A",
        "=",
        "2000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_SPAN_B",
      "tokens": [
        "float",
        "BR_S2_SPAN_B",
        "=",
        "2200",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_SPEED_A",
      "tokens": [
        "const",
        "float",
        "BR_S2_SPEED_A",
        "=",
        "3500",
        ".",
        "0f",
        ",",
        "BR_S2_SPEED_B",
        "=",
        "3500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "BR_S2_MIN_PWM",
        "=",
        "200",
        ",",
        "BR_S2_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_DEADBAND",
      "tokens": [
        "const",
        "int",
        "BR_S2_DEADBAND",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_DECEL_ZONE_ADC",
      "tokens": [
        "const",
        "int",
        "BR_S2_DECEL_ZONE_ADC",
        "=",
        "280",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_S2_MAX_MS",
        "=",
        "2500",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_A_ADC",
      "tokens": [
        "float",
        "BR_S2_EXTRA_PUSH_A_ADC",
        "=",
        "450",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_B_ADC",
      "tokens": [
        "float",
        "BR_S2_EXTRA_PUSH_B_ADC",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_SPEED_A",
      "tokens": [
        "const",
        "float",
        "BR_S2_EXTRA_PUSH_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_SPEED_B",
      "tokens": [
        "const",
        "float",
        "BR_S2_EXTRA_PUSH_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "BR_S2_EXTRA_PUSH_MIN_PWM",
        "=",
        "220",
        ",",
        "BR_S2_EXTRA_PUSH_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_DB_ADC",
      "tokens": [
        "const",
        "int",
        "BR_S2_EXTRA_PUSH_DB_ADC",
        "=",
        "30",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_DECEL_ADC",
      "tokens": [
        "const",
        "int",
        "BR_S2_EXTRA_PUSH_DECEL_ADC",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S2_EXTRA_PUSH_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_S2_EXTRA_PUSH_MAX_MS",
        "=",
        "1200",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_AFTER_FLIP_PUSH_PAUSE_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_AFTER_FLIP_PUSH_PAUSE_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_SPAN_A",
      "tokens": [
        "float",
        "BR_S3_SPAN_A",
        "=",
        "3000",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_SPAN_B",
      "tokens": [
        "float",
        "BR_S3_SPAN_B",
        "=",
        "400",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_SPEED_A",
      "tokens": [
        "const",
        "float",
        "BR_S3_SPEED_A",
        "=",
        "4500",
        ".",
        "0f",
        ",",
        "BR_S3_SPEED_B",
        "=",
        "4500",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "BR_S3_MIN_PWM",
        "=",
        "200",
        ",",
        "BR_S3_MAX_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_DEADBAND",
      "tokens": [
        "const",
        "int",
        "BR_S3_DEADBAND",
        "=",
        "45",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_DECEL_ZONE_ADC",
      "tokens": [
        "const",
        "int",
        "BR_S3_DECEL_ZONE_ADC",
        "=",
        "280",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "BR_S3_MAX_MS",
      "tokens": [
        "const",
        "uint32_t",
        "BR_S3_MAX_MS",
        "=",
        "2500",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STALL_WINDOW_MS",
      "tokens": [
        "const",
        "uint32_t",
        "STALL_WINDOW_MS",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "STALL_MOVE_MIN",
      "tokens": [
        "const",
        "int",
        "STALL_MOVE_MIN",
        "=",
        "12",
        ",",
        "STALL_CHECK_PWM",
        "=",
        "200",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rStage",
      "tokens": [
        "RollStage",
        "rStage",
        "=",
        "R_DONE",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stageWallStart",
      "tokens": [
        "uint32_t",
        "stageWallStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stageMs",
      "tokens": [
        "float",
        "stageMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stageTrajectoryDurationMs",
      "tokens": [
        "float",
        "stageTrajectoryDurationMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rollADC",
      "tokens": [
        "long",
        "rollADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rollPrevAdc",
      "tokens": [
        "int",
        "rollPrevAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rollUnwrapReady",
      "tokens": [
        "bool",
        "rollUnwrapReady",
        "=",
        "false",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rollMoveStart",
      "tokens": [
        "long",
        "rollMoveStart",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ",",
        "rollMoveGoal",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "rollMoveDir",
      "tokens": [
        "int",
        "rollMoveDir",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "actionTargetLocked",
      "tokens": [
        "bool",
        "actionTargetLocked",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stallT0",
      "tokens": [
        "uint32_t",
        "stallT0",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stallAdc",
      "tokens": [
        "long",
        "stallAdc",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/BackRollAction.h",
      "name": "stallFlag",
      "tokens": [
        "bool",
        "stallFlag",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "HEAD_SIGN",
      "tokens": [
        "const",
        "int",
        "HEAD_SIGN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "+",
        "1",
        ",",
        "-",
        "1",
        ",",
        "+",
        "1",
        ",",
        "-",
        "1",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "PHASE_OFF",
      "tokens": [
        "const",
        "float",
        "PHASE_OFF",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "5f",
        ",",
        "0",
        ".",
        "5f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_SIDE",
      "tokens": [
        "const",
        "bool",
        "RIGHT_SIDE",
        "[",
        "4",
        "]",
        "=",
        "{",
        "false",
        ",",
        "true",
        ",",
        "false",
        ",",
        "true",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_REAR_OFFSET_ADC",
      "tokens": [
        "const",
        "int",
        "RIGHT_REAR_OFFSET_ADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ",",
        "150",
        ",",
        "0",
        ",",
        "150",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_SWAY_AMPLITUDE_ADC",
      "tokens": [
        "const",
        "float",
        "RIGHT_SWAY_AMPLITUDE_ADC",
        "[",
        "4",
        "]",
        "=",
        "{",
        "0",
        ".",
        "0f",
        ",",
        "150",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "100",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "TURN_FRONT_SPAN",
      "tokens": [
        "const",
        "float",
        "TURN_FRONT_SPAN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "300",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "300",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "TURN_REAR_SPAN",
      "tokens": [
        "const",
        "float",
        "TURN_REAR_SPAN",
        "[",
        "4",
        "]",
        "=",
        "{",
        "100",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        ",",
        "100",
        ".",
        "0f",
        ",",
        "0",
        ".",
        "0f",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "TO_CENTER_MS",
      "tokens": [
        "const",
        "float",
        "TO_CENTER_MS",
        "=",
        "200",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "PAUSE_MS",
      "tokens": [
        "uint32_t",
        "PAUSE_MS",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "PUSH_MS",
      "tokens": [
        "const",
        "float",
        "PUSH_MS",
        "=",
        "150",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "speedScale",
      "tokens": [
        "float",
        "speedScale",
        "=",
        "2",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_START_BLEND_MS",
      "tokens": [
        "const",
        "uint32_t",
        "GAIT_START_BLEND_MS",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_HOLD_FAST_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_FAST_PWM",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_HOLD_SLOW_PWM",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_SLOW_PWM",
        "=",
        "250",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_HOLD_ZONE_FAST",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_FAST",
        "=",
        "800",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_HOLD_ZONE_MID",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_MID",
        "=",
        "300",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_HOLD_ZONE_SLOW",
      "tokens": [
        "const",
        "int",
        "GAIT_HOLD_ZONE_SLOW",
        "=",
        "100",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "KP_TRACK",
      "tokens": [
        "const",
        "float",
        "KP_TRACK",
        "=",
        "1",
        ".",
        "35f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "MIN_PWM",
      "tokens": [
        "const",
        "int",
        "MIN_PWM",
        "=",
        "160",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "MOVE_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_DEADBAND",
        "=",
        "8",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "MOVE_RESTART_DEADBAND",
      "tokens": [
        "const",
        "int",
        "MOVE_RESTART_DEADBAND",
        "=",
        "16",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "HOLD_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_DEADBAND",
        "=",
        "12",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "HOLD_RESTART_DEADBAND",
      "tokens": [
        "const",
        "int",
        "HOLD_RESTART_DEADBAND",
        "=",
        "20",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_MOVE_KP",
      "tokens": [
        "const",
        "float",
        "RIGHT_MOVE_KP",
        "=",
        "2",
        ".",
        "3f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_MOVE_MIN_PWM",
      "tokens": [
        "const",
        "int",
        "RIGHT_MOVE_MIN_PWM",
        "=",
        "180",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "RIGHT_MOVE_MAX_PWM",
      "tokens": [
        "const",
        "int",
        "RIGHT_MOVE_MAX_PWM",
        "=",
        "220",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_PWM_SLEW_STEP",
      "tokens": [
        "const",
        "int",
        "GAIT_PWM_SLEW_STEP",
        "=",
        "255",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "GAIT_REVERSE_BRAKE_TICKS",
      "tokens": [
        "const",
        "uint8_t",
        "GAIT_REVERSE_BRAKE_TICKS",
        "=",
        "2",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "target",
      "tokens": [
        "float",
        "target",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "stage",
      "tokens": [
        "Stage",
        "stage",
        "[",
        "4",
        "]",
        "=",
        "{",
        "LEFT_RETURN",
        ",",
        "RIGHT_HOLD",
        ",",
        "LEFT_RETURN",
        ",",
        "RIGHT_HOLD",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "gaitClockMs",
      "tokens": [
        "float",
        "gaitClockMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "halfCycleMs",
      "tokens": [
        "float",
        "halfCycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "cycleMs",
      "tokens": [
        "float",
        "cycleMs",
        "=",
        "0",
        ".",
        "0f",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "turnStart",
      "tokens": [
        "uint32_t",
        "turnStart",
        "=",
        "0",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "gaitAppliedCommand",
      "tokens": [
        "int",
        "gaitAppliedCommand",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "gaitTracking",
      "tokens": [
        "bool",
        "gaitTracking",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    },
    {
      "file": "src/actions/TurnRightAction.h",
      "name": "gaitReverseBrakeTicks",
      "tokens": [
        "uint8_t",
        "gaitReverseBrakeTicks",
        "[",
        "4",
        "]",
        "=",
        "{",
        "}",
        ";"
      ]
    }
  ],
  "reviewed_changes": [
    {
      "class": "RollLeftAction",
      "function": "advanceRollStage",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "RollLeftAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "GreetAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "RollRightAction",
      "function": "advanceRollStage",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "RollRightAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrontRollAction",
      "function": "finishRearHeadPreHome",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrontRollAction",
      "function": "printActionParameters",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrontRollAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "PeeAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrogJumpAction",
      "function": "stopSitForTest",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrogJumpAction",
      "function": "actionConfigurationValid",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrogJumpAction",
      "function": "printActionParameters",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "FrogJumpAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "HandstandAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "BackRollAction",
      "function": "holdForDisabledStage",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    },
    {
      "class": "BackRollAction",
      "function": "finishAction",
      "reason": "生命周期结束改为通知调度器、旧复位参数删除或日志文案更新；见migration.md逐项说明"
    }
  ],
  "removed_fields": [
    {
      "class": "RollLeftAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "RollLeftAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "RollLeftAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "RollLeftAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "RollLeftAction",
      "name": "userSessionActive"
    },
    {
      "class": "RollLeftAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "RollLeftAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "GreetAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "GreetAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "GreetAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "GreetAction",
      "name": "AUTO_RUN_ACTION_AFTER_WINDOW"
    },
    {
      "class": "GreetAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "GreetAction",
      "name": "userSessionActive"
    },
    {
      "class": "GreetAction",
      "name": "homedThisSession"
    },
    {
      "class": "GreetAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "GreetAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "BackwardAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "BackwardAction",
      "name": "otaResumeBackwardAfterReset"
    },
    {
      "class": "RollRightAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "RollRightAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "RollRightAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "RollRightAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "RollRightAction",
      "name": "userSessionActive"
    },
    {
      "class": "RollRightAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "RollRightAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "FrontRollAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "FrontRollAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "FrontRollAction",
      "name": "trailingReturnMode"
    },
    {
      "class": "FrontRollAction",
      "name": "trailingReturnAdcSign"
    },
    {
      "class": "TurnLeftAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "TurnLeftAction",
      "name": "turnAfterResetRequested"
    },
    {
      "class": "TurnLeftAction",
      "name": "otaResumeTurnAfterReset"
    },
    {
      "class": "PeeAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "PeeAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "PeeAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "PeeAction",
      "name": "AUTO_RUN_ACTION_AFTER_WINDOW"
    },
    {
      "class": "PeeAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "PeeAction",
      "name": "userSessionActive"
    },
    {
      "class": "PeeAction",
      "name": "homedThisSession"
    },
    {
      "class": "PeeAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "PeeAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "FrogJumpAction",
      "name": "HOME_FORCE_HEAD_SIDE"
    },
    {
      "class": "FrogJumpAction",
      "name": "HOME_FORCE_MAX_PATH_ADC"
    },
    {
      "class": "FrogJumpAction",
      "name": "HOME_WRONG_WAY_ADC"
    },
    {
      "class": "FrogJumpAction",
      "name": "HOME_WRONG_WAY_MAX_FLIPS"
    },
    {
      "class": "FrogJumpAction",
      "name": "HOME_LEARN_MIN_DRIVE_TICKS"
    },
    {
      "class": "FrogJumpAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "FrogJumpAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "FrogJumpAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "FrogJumpAction",
      "name": "AUTO_RUN_ACTION_AFTER_WINDOW"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeLegStartWall"
    },
    {
      "class": "FrogJumpAction",
      "name": "homePreStartGoal"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeWrongWayAccum"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeWrongWayFlips"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeWrongWayRawPrev"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeDriveRunTicks"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeStaggerRearMs"
    },
    {
      "class": "FrogJumpAction",
      "name": "homeStaggerRearGoal"
    },
    {
      "class": "FrogJumpAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "FrogJumpAction",
      "name": "userSessionActive"
    },
    {
      "class": "FrogJumpAction",
      "name": "homedThisSession"
    },
    {
      "class": "FrogJumpAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "FrogJumpAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "FrogJumpAction",
      "name": "FJ_TAIL_FRONT_AHEAD_MS"
    },
    {
      "class": "ForwardAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "ForwardAction",
      "name": "walkAfterResetRequested"
    },
    {
      "class": "ForwardAction",
      "name": "otaResumeWalkAfterReset"
    },
    {
      "class": "HandstandAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "HandstandAction",
      "name": "POST_ACTION_WINDOW_DELAY_MS"
    },
    {
      "class": "HandstandAction",
      "name": "AUTO_OTA_WINDOW_AFTER_ACTION"
    },
    {
      "class": "HandstandAction",
      "name": "AUTO_RUN_ACTION_AFTER_WINDOW"
    },
    {
      "class": "HandstandAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "HandstandAction",
      "name": "userSessionActive"
    },
    {
      "class": "HandstandAction",
      "name": "homedThisSession"
    },
    {
      "class": "HandstandAction",
      "name": "holdBrakeDuringWindow"
    },
    {
      "class": "HandstandAction",
      "name": "otaResumeActionAfterReset"
    },
    {
      "class": "BackRollAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "BackRollAction",
      "name": "actionAfterResetRequested"
    },
    {
      "class": "BackRollAction",
      "name": "trailingReturnMode"
    },
    {
      "class": "TurnRightAction",
      "name": "POST_HOME_WAIT_MS"
    },
    {
      "class": "TurnRightAction",
      "name": "turnAfterResetRequested"
    },
    {
      "class": "TurnRightAction",
      "name": "otaResumeTurnAfterReset"
    }
  ]
}
````

## tests/native_tests.cpp

````cpp
/** 主机测试：真实调度器+真实滤波/复位服务+原文件参考内核，电机/无线只替换物理接口。 */
#include <cassert>
#include <iostream>
#include <random>
#include "../src/app/ActionManager.h"
#include "../src/services/ResetService.h"
#include "../src/services/InputManager.h"
#include "../src/services/WindowTimer.h"
#include "../src/services/UploadInputGate.h"
#include "reference_kernel.h"
#include "../src/actions/ForwardAction.h"
#include "../src/actions/BackwardAction.h"
#include "../src/actions/TurnLeftAction.h"
#include "../src/actions/TurnRightAction.h"
#include "../src/actions/RollLeftAction.h"
#include "../src/actions/RollRightAction.h"
#include "../src/actions/FrontRollAction.h"
#include "../src/actions/BackRollAction.h"
#include "../src/actions/GreetAction.h"
#include "../src/actions/PeeAction.h"
#include "../src/actions/HandstandAction.h"
#include "../src/actions/FrogJumpAction.h"
struct FakeReset : IResetControl {
  int requests = 0, aborts = 0;
  bool done = false, fault = false;
  ResetOptions last{};
  bool requestReset(ResetOptions o, uint32_t) override {
    ++requests;
    last = o;
    done = false;
    return true;
  }
  void update(uint32_t) override {}
  bool isDone() const override {
    return done;
  }
  bool isFault() const override {
    return fault;
  }
  void abort() override {
    ++aborts;
  }
  const char* phase() override {
    return "FAKE";
  }
};
struct FakeOta : IOtaControl {
  bool off = true, upload = false, expired = false;
  int opens = 0, closes = 0;
  bool isOff() const override {
    return off;
  }
  bool isUploading() const override {
    return upload;
  }
  void close(const char*) override {
    ++closes;
  }
  void open(uint32_t, bool) override {
    ++opens;
    off = false;
  }
  bool takeExpired() override {
    bool e = expired;
    expired = false;
    return e;
  }
};
struct FakeAction : IAction {
  ActionType kind;
  uint8_t v;
  int starts = 0, cancels = 0;
  bool done = false;
  FakeAction(ActionType t, uint8_t version) : kind(t), v(version) {}
  const char* name() const override {
    return "TEST";
  }
  ActionType type() const override {
    return kind;
  }
  uint8_t version() const override {
    return v;
  }
  void begin(uint32_t) override {
    ++starts;
    done = false;
  }
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return done;
  }
  void cancel() override {
    ++cancels;
    done = true;
  }
  void printParameters() override {}
  bool validate() override {
    return true;
  }
};
void send(ActionManager& m, ButtonId b) {
  m.handle({b, PressType::Down, testNow, InputOrigin::Ble});
}
void tick(ActionManager& m) {
  testNow += 10;
  m.update(testNow, 10);
}
void ready(ActionManager& m, FakeReset& r) {
  tick(m);
  r.done = true;
  tick(m);
}
void testUploadInput() {
  UploadInputGate g(30);
  assert(!g.blocks(99, 99));
  g.begin(100);
  assert(g.blocks(101, 200));
  g.end(1000);
  assert(g.blocks(900, 1050));
  assert(g.blocks(1001, 1001));
  assert(!g.blocks(1031, 1031));
  assert(!g.blocks(99, 1050));
  g.begin(0xfffffff0);
  g.end(0x20);
  assert(g.blocks(0x10, 0x80));
  assert(!g.blocks(0x80, 0x80));
}
void testWindow() {
  WindowTimer t(300000);
  t.reset(0);
  t.update(0, false, false);
  t.update(10000, true, false);
  assert(t.remaining() == 300000);
  t.update(12000, false, false);
  assert(t.remaining() == 298000);
  t.update(50000, true, false);
  assert(t.remaining() == 298000);
  t.update(52000, true, true);
  assert(t.remaining() == 296000);
  t.update(200000, true, false);
  assert(t.remaining() == 296000);
  t.update(496000, true, false);
  assert(t.expired());
  t.reset(0xfffffff0);
  t.update(0xfffffff0, true, false);
  t.update(0x20, true, false);
  assert(t.remaining() == 300000 - 48);
}
void testQueue() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  FakeReset r;
  FakeOta o;
  FaultManager f;
  ActionManager m(h, r, o, f);
  FakeAction a(ActionType::Dance, 1), b(ActionType::Dance, 2), c(ActionType::Dance, 3),
      right(ActionType::TurnRight, 1);
  assert(m.registerAction(a) && m.registerAction(b) && m.registerAction(c) &&
         m.registerAction(right));
  assert(!m.registerAction(a));
  m.boot(0, true);
  r.done = true;
  tick(m);
  assert(m.getState() == ManagerState::Idle);
  send(m, ButtonId::DANCE);
  ready(m, r);
  assert(m.activeAction() == &a);
  send(m, ButtonId::DANCE);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 2);
  a.done = true;
  tick(m);
  assert(m.getState() == ManagerState::AfterReset);
  int count = r.requests;
  r.done = true;
  tick(m);
  assert(m.activeAction() == &b && r.requests == count);
  b.done = true;
  tick(m);
  r.done = true;
  tick(m);
  assert(m.activeAction() == &c);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 1);
  send(m, ButtonId::TURN_RIGHT);
  assert(c.cancels == 1 && m.queuedCount() == 0 && m.getState() == ManagerState::WaitRadioOff);
  ready(m, r);
  assert(m.activeAction() == &right);
  send(m, ButtonId::DANCE);
  assert(right.cancels == 1);
  ready(m, r);
  assert(m.activeAction() == &b);  // Dance轮转索引独立，不因异键被重置。
  send(m, ButtonId::RELEASE);
  assert(m.getState() == ManagerState::Released && testPins[19] == LOW);
  int resets = r.requests;
  for (int i = 0; i < 1000; ++i)
    tick(m);
  assert(r.requests == resets && testPins[19] == LOW);
  o.upload = true;
  send(m, ButtonId::FORWARD);
  send(m, ButtonId::RESET);
  assert(m.getState() == ManagerState::Released && r.requests == resets);
  o.upload = false;
  send(m, ButtonId::STOP);
  ready(m, r);
  assert(m.getState() == ManagerState::Idle);
  o.off = false;
  send(m, ButtonId::DANCE);
  tick(m);
  assert(m.getState() == ManagerState::WaitRadioOff && r.requests == resets + 1);
  o.off = true;
  ready(m, r);
  assert(m.activeAction() == &c);
  for (int i = 0; i < 16; ++i) {
    send(m, ButtonId::DANCE);
  }
  assert(m.queuedCount() == 16);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 16);
  send(m, ButtonId::BRAKE);
  assert(m.queuedCount() == 0 && testPins[19] == HIGH);
}
void testRecovery() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  FakeReset r;
  FakeOta o;
  FaultManager f;
  ActionManager m(h, r, o, f);
  m.boot(testNow, true);
  r.done = true;
  tick(m);
  testNow += 3001;
  m.update(testNow, 10);
  assert(m.getState() == ManagerState::OtaMode);
  int prior = r.requests;
  o.expired = true;
  o.off = true;
  tick(m);
  ready(m, r);
  assert(m.getState() == ManagerState::Idle && r.requests == prior + 1);
  testNow += 3001;
  m.update(testNow, 10);
  assert(m.getState() == ManagerState::OtaMode);
  o.off = true;
  send(m, ButtonId::RESET);
  tick(m);
  r.fault = true;
  tick(m);
  assert(m.getState() == ManagerState::Fault && f.hasFault() && testPins[19] == LOW &&
         o.opens >= 2);
  prior = r.requests;
  o.expired = true;
  o.off = true;
  tick(m);
  assert(r.requests == prior && testPins[19] == LOW);
}
void testInputs() {
  BufferedInput ble(InputOrigin::Ble), serial(InputOrigin::Serial);
  InputManager m;
  m.add(ble);
  m.add(serial);
  int events = 0;
  ble.feed('w', 100);
  ble.feed('w', 110);
  ble.feed('w', 130);
  ble.feed('d', 131);
  m.dispatch([&](const InputEvent&) { ++events; });
  assert(events == 3);
  ble.feed('q', 132);
  ble.feed('q', 133);
  m.dispatch([&](const InputEvent& e) {
    assert(e.button == ButtonId::STOP);
    ++events;
  });
  assert(events == 4);
  ButtonId b;
  assert(decodeButton(0x80 + uint8_t(ButtonId::RELEASE), b) && b == ButtonId::RELEASE);
  assert(!decodeButton(0, b));
}
void testInterlock() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  WiFi.mode(WIFI_STA);
  auto before = testReads;
  assert(!h.filter.sampleAll() && testReads == before);
  WiFi.mode(WIFI_OFF);
  h.allowMotion(false);
  assert(!h.filter.sampleAll() && testReads == before);
  h.motor.driveADC(0, 200);
  assert(testPWM[4] == 0 && testPWM[5] == 0);
  h.allowMotion(true);
  assert(h.filter.sampleAll() && testReads == before + 64);
  h.data.otaUploading = true;
  h.motor.brakeAllHardware();
  assert(testPins[19] == LOW);
  assert(!h.filter.sampleAll());
  h.data.otaUploading = false;
  testAttach = false;
  Hardware failed;
  assert(!failed.begin());
  failed.allowMotion(true);
  failed.motor.wake();
  assert(testPins[19] == LOW);
  testAttach = true;
}
void testReferenceFilter() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  std::mt19937 rng(8173);
  Reference::resetAdcFilters();
  h.filter.resetAdcFilters();
  Reference::state = ST_HOMING;
  h.data.state = ST_HOMING;
  for (int i = 0; i < 4; ++i) {
    Reference::homeDirectionConfirmed[i] = h.data.homeDirectionConfirmed[i] = true;
    Reference::learnedAdcResponseSign[i] = h.data.learnedAdcResponseSign[i] = 1;
    Reference::homeDesiredAdcSign[i] = h.data.homeDesiredAdcSign[i] = i % 2 ? 1 : -1;
  }
  for (int n = 0; n < 40000; ++n) {
    int leg = n % 4, candidate = rng() % 4096;
    Reference::filterADCCandidate(leg, candidate);
    h.filter.filterADCCandidate(leg, candidate);
    assert(Reference::adc[leg] == h.data.adc[leg]);
    assert(Reference::adcLastGood[leg] == h.data.adcLastGood[leg]);
    assert(Reference::adcWrapPendingCount[leg] == h.data.adcWrapPendingCount[leg]);
    assert(Reference::adcRecoveryCount[leg] == h.data.adcRecoveryCount[leg]);
    assert(Reference::adcRecoveredCount[leg] == h.data.adcRecoveredCount[leg]);
    assert(Reference::adcRejectedCount[leg] == h.data.adcRejectedCount[leg]);
  }
  int seam[16] = {4095, 0, 1, 4094, 4095, 2, 0, 4093, 4094, 1, 4095, 0, 2, 4094, 4095, 1};
  assert(h.filter.chooseCircularAnchor(seam) == Reference::chooseCircularAnchor(seam));
  h.filter.resetAdcFilters();
  h.filter.filterADCCandidate(0, 4090);
  h.filter.filterADCCandidate(0, 10);
  assert(h.data.adc[0] == 4090);
  h.filter.filterADCCandidate(0, 12);
  assert(h.data.adc[0] == 12);
  h.data.state = ST_ACTION;
  h.filter.resetAdcFilters();
  h.filter.filterADCCandidate(0, 1000);
  h.filter.filterADCCandidate(0, 1400);
  assert(h.data.adc[0] == 1000);
  h.filter.filterADCCandidate(0, 1450);
  assert(h.data.adc[0] == 1450 && h.data.adcRecoveredCount[0] == 1);
}
struct ResetKernelProbe {
  static void step(ResetService& r, int leg) {
    r.controlHomeLeg(leg);
  }
};
void testHomeKernel() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ResetService reset(h);
  std::mt19937 rng(50991);
  Reference::pwmReady = true;
  for (int n = 0; n < 20000; ++n) {
    int i = n % 4;
#define COPY(field, value) Reference::field[i] = h.data.field[i] = (value)
    COPY(adc, int(rng() % 4096));
    COPY(homeLocked, false);
    COPY(homeDesiredAdcSign, int(rng() % 3) - 1);
    COPY(homeDriveSign, int(rng() % 3) - 1);
    COPY(learnedAdcResponseSign, int(rng() % 3) - 1);
    COPY(homeDirectionConfirmed, bool(rng() % 2));
    COPY(directionBrakeTicks, rng() % 2);
    COPY(previousADC, int(rng() % 4096));
    COPY(previousCenterError, int(rng() % 4096) - 2048);
    COPY(previousCenterDistance, int(rng() % 2048));
    COPY(filteredSpeed, float(rng() % 180));
    COPY(adcBatchCandidate, int(rng() % 4096));
    COPY(adcLastGood, int(rng() % 4096));
    COPY(adcCandidateAcceptedThisTick, bool(rng() % 2));
    COPY(adcLargeJumpRejectedThisTick, bool(rng() % 2));
    COPY(adcCommand, 0);
    COPY(electricalPWM, 0);
    COPY(adcRecoveryCount, 0);
    COPY(adcRecoveryDirection, 0);
    COPY(adcRecoveryPending, false);
#undef COPY
    ResetKernelProbe::step(reset, i);
    Reference::controlHomeLeg(i);
#define EQUAL(field) assert(Reference::field[i] == h.data.field[i])
    EQUAL(homeLocked);
    EQUAL(homeDirectionConfirmed);
    EQUAL(homeDriveSign);
    EQUAL(learnedAdcResponseSign);
    EQUAL(directionBrakeTicks);
    EQUAL(dynamicBrakeLead);
    EQUAL(filteredSpeed);
    EQUAL(electricalPWM);
    EQUAL(adcCommand);
    EQUAL(previousADC);
    EQUAL(previousCenterError);
    EQUAL(previousCenterDistance);
    EQUAL(adc);
#undef EQUAL
  }
}
void testReset() {
  WiFi.mode(WIFI_OFF);
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ResetService r(h);
  assert(r.valid());
  testNow = 0;
  assert(r.requestReset({ResetReason::Boot, false, true}, testNow));
  r.update(999);
  assert(!r.isDone() && testPins[19] == LOW);
  testNow = 1000;
  r.update(testNow);
  assert(testPins[19] == HIGH);
  testNow = 1010;
  h.filter.sampleAll();
  r.update(testNow);
  assert(h.data.state == ST_FINAL_BRAKE);
  testNow = 1159;
  r.update(testNow);
  assert(!r.isDone());
  testNow = 1160;
  r.update(testNow);
  assert(r.isDone());
  r.abort();
  assert(h.data.state == ST_MANUAL_BRAKE);
  testNow = 1200;
  assert(r.requestReset({ResetReason::User, true, false}, testNow));
  r.update(testNow);
  testNow += 10;
  h.filter.sampleAll();
  r.update(testNow);
  testNow += 150;
  r.update(testNow);
  assert(r.isDone() && testPins[19] == LOW);
  r.update(testNow + 10);
  assert(testPins[19] == LOW);
  testNow = 2000;
  assert(r.requestReset({ResetReason::BeforeAction, true, true}, testNow));
  r.update(testNow);
  testNow += 10;
  h.filter.sampleAll();
  r.update(testNow);
  assert(h.data.state == ST_FINAL_BRAKE);
  testNow += 150;
  r.update(testNow);
  assert(r.isDone());
  for (int i = 0; i < 4; ++i) {
    testAnalog[i] = BoardConfig::CENTER[i] - 600;
  }
  testNow = 3000;
  assert(r.requestReset({ResetReason::User, true, true}, testNow));
  r.update(testNow);
  testNow += 10;
  r.update(testNow);
  testNow += 5001;
  r.update(testNow);
  assert(r.isFault() && testPins[19] == LOW);
  for (int i = 0; i < 4; ++i)
    testAnalog[i] = BoardConfig::CENTER[i];
}
struct DirectionProbe : ActionSupport {
  DirectionProbe(Hardware& h, bool old) : ActionSupport(h, old) {}
  const char* name() const override {
    return "probe";
  }
  ActionType type() const override {
    return ActionType::Reset;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {}
  void update(uint32_t, uint32_t) override {}
  void printParameters() override {}
  bool validate() override {
    return true;
  }
  void command(int i, int u) {
    driveADC(i, u);
  }
};
void testDirections() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  DirectionProbe old(h, true), latest(h, false);
  for (int i = 0; i < 4; ++i)
    for (int u : {-255, -120, 0, 120, 255}) {
      old.command(i, u);
      assert(h.data.electricalPWM[i] == u * (-1) * (-1));
      latest.command(i, u);
      assert(h.data.electricalPWM[i] == u * BoardConfig::SGN[i] * BoardConfig::motorDir[i]);
    }
}
void testActions() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ForwardAction forward(h);
  assert(forward.validate());
  forward.begin(0);
  forward.update(10, 10);
  forward.cancel();
  assert(forward.isFinished());
  BackwardAction backward(h);
  assert(backward.validate());
  backward.begin(0);
  backward.update(10, 10);
  backward.cancel();
  assert(backward.isFinished());
  TurnLeftAction turnleft(h);
  assert(turnleft.validate());
  turnleft.begin(0);
  turnleft.update(10, 10);
  turnleft.cancel();
  assert(turnleft.isFinished());
  TurnRightAction turnright(h);
  assert(turnright.validate());
  turnright.begin(0);
  turnright.update(10, 10);
  turnright.cancel();
  assert(turnright.isFinished());
  RollLeftAction rollleft(h);
  assert(rollleft.validate());
  rollleft.begin(0);
  rollleft.update(10, 10);
  rollleft.cancel();
  assert(rollleft.isFinished());
  RollRightAction rollright(h);
  assert(rollright.validate());
  rollright.begin(0);
  rollright.update(10, 10);
  rollright.cancel();
  assert(rollright.isFinished());
  FrontRollAction frontroll(h);
  assert(frontroll.validate());
  frontroll.begin(0);
  frontroll.update(10, 10);
  frontroll.cancel();
  assert(frontroll.isFinished());
  BackRollAction backroll(h);
  assert(backroll.validate());
  backroll.begin(0);
  backroll.update(10, 10);
  backroll.cancel();
  assert(backroll.isFinished());
  GreetAction greet(h);
  assert(greet.validate());
  greet.begin(0);
  greet.update(10, 10);
  greet.cancel();
  assert(greet.isFinished());
  PeeAction pee(h);
  assert(pee.validate());
  pee.begin(0);
  pee.update(10, 10);
  pee.cancel();
  assert(pee.isFinished());
  HandstandAction handstand(h);
  assert(handstand.validate());
  handstand.begin(0);
  handstand.update(10, 10);
  handstand.cancel();
  assert(handstand.isFinished());
  FrogJumpAction frogjump(h);
  assert(frogjump.validate());
  frogjump.begin(0);
  frogjump.update(10, 10);
  frogjump.cancel();
  assert(frogjump.isFinished());
}
int main() {
  testUploadInput();
  testRecovery();
  testWindow();
  testQueue();
  testInputs();
  testInterlock();
  testReferenceFilter();
  testHomeKernel();
  testReset();
  testDirections();
  testActions();
  std::cout << "PASS: window, queue/version/interrupt, input/debounce, radio/PWM gate, 40000 "
               "reference filter candidates, 20000 reference homing cases, reset timing/timeout, "
               "electrical direction, 12 action validate/cancel\n";
}
````

## tests/reference_kernel.h

````cpp
/** 原复位源码的独立参考内核，仅用于主机差分回归，不参与固件编译。 */
#pragma once
#include <limits.h>
namespace Reference {
using ::ResetState;
const uint8_t M[4][2] = {{4, 5}, {6, 7}, {15, 16}, {17, 18}};
const uint8_t POT[4] = {14, 13, 12, 11};
const uint8_t SLEEP_PIN = 19;
const int CENTER[4] = {1881, 2763, 2510, 3050};
const int SGN[4] = {-1, -1, -1, -1};
const int motorDir[4] = {+1, -1, +1, -1};
const int ADC_PERIOD = 4096;
const int ADC_SAMPLE_COUNT = 16;
const int ADC_TRIM_COUNT = 2;
const int ADC_SEAM_LOW = 450;
const int ADC_SEAM_HIGH = 3645;
const int ADC_MAX_NORMAL_STEP = 300;
const int ADC_MAX_WRAP_STEP = 1000;
const uint8_t ADC_WRAP_CONFIRM_COUNT = 2;
const int ADC_RECOVERY_MAX_FROM_LAST = 1200;
const int ADC_RECOVERY_MAX_STEP = 700;
const uint8_t ADC_RECOVERY_CONFIRM_COUNT = 2;
const int RAW_CENTER_ARM_DISTANCE = 800;
const int RAW_CENTER_CAPTURE_WINDOW = 120;
const int HALF_TURN_TIE_SIGN[4] = {+1, +1, +1, +1};
const int FAST_PWM[4] = {255, 255, 255, 255};
const int NEAR_PWM[4] = {200, 200, 200, 200};
const int NEAR_ZONE[4] = {300, 300, 300, 300};
const int BASE_BRAKE_LEAD[4] = {40, 40, 40, 40};
const float SPEED_BRAKE_GAIN[4] = {2.50f, 2.50f, 2.50f, 2.50f};
const int MIN_BRAKE_LEAD = 90;
const int MAX_BRAKE_LEAD = 230;
const int START_ACCEPT_DB = 40;
const int DIRECTION_CONFIRM_MIN_DELTA = 10;
const uint8_t DIRECTION_REVERSE_BRAKE_TICKS = 1;
const float SPEED_FILTER_ALPHA = 0.35f;
const int MAX_VALID_PROGRESS_PER_TICK = 180;
const int CENTER_CROSS_MAX_SPAN = 1600;
const int CENTER_APPROACH_TOLERANCE = 8;
const uint32_t POWER_ON_WAIT_MS = 1000;
const uint32_t FINAL_BRAKE_HOLD_MS = 150;
const uint32_t HOME_MAX_MS = 5000;
const uint32_t TICK_MS = 10;
const bool AUTO_HOME_ON_BOOT = true;
const int MAX_PWM = 255;
ResetState state = ST_RELEASED;
bool pwmReady = false;
int adc[4] = {};
int electricalPWM[4] = {};
int adcCommand[4] = {};
int goalADC[4] = {};
bool homeLocked[4] = {};
int homeDesiredAdcSign[4] = {};
int homeDriveSign[4] = {};
int8_t learnedAdcResponseSign[4] = {};
bool homeDirectionConfirmed[4] = {};
uint8_t directionBrakeTicks[4] = {};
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
int normalizeADC(int value) {
  value %= ADC_PERIOD;
  if (value < 0)
    value += ADC_PERIOD;
  return value;
}
int circularSignedDelta(int current, int previous) {
  int delta = current - previous;
  if (delta > ADC_PERIOD / 2)
    delta -= ADC_PERIOD;
  if (delta < -ADC_PERIOD / 2)
    delta += ADC_PERIOD;
  return delta;
}
int circularAbsoluteDistance(int a, int b) {
  return abs(circularSignedDelta(a, b));
}
int chooseCircularAnchor(const int raw[ADC_SAMPLE_COUNT]) {
  int bestAnchor = raw[0];
  int bestScore = INT_MAX;

  for (int candidate = 0; candidate < ADC_SAMPLE_COUNT; candidate++) {
    int score = 0;
    for (int k = 0; k < ADC_SAMPLE_COUNT; k++) {
      score += circularAbsoluteDistance(raw[candidate], raw[k]);
    }
    if (score < bestScore) {
      bestScore = score;
      bestAnchor = raw[candidate];
    }
  }
  return bestAnchor;
}
void resetAdcFilters() {
  for (int i = 0; i < 4; i++) {
    adcFilterReady[i] = false;
    adcLastGood[i] = 0;
    adcWrapPendingSide[i] = 0;
    adcWrapPendingCount[i] = 0;
    adcRejectedCount[i] = 0;
    adcBatchCandidate[i] = 0;
    adcCandidateAcceptedThisTick[i] = false;
    adcLargeJumpRejectedThisTick[i] = false;
    adcRecoveryPending[i] = false;
    adcRecoveryCandidate[i] = 0;
    adcRecoveryDirection[i] = 0;
    adcRecoveryCount[i] = 0;
    adcRecoveredCount[i] = 0;
  }
}
void acceptFilteredADC(int i, int candidate) {
  candidate = normalizeADC(candidate);
  adcLastGood[i] = candidate;
  adc[i] = candidate;
  adcFilterReady[i] = true;
  adcWrapPendingSide[i] = 0;
  adcWrapPendingCount[i] = 0;
  adcCandidateAcceptedThisTick[i] = true;
  adcRecoveryPending[i] = false;
  adcRecoveryDirection[i] = 0;
  adcRecoveryCount[i] = 0;
}
void rejectFilteredADC(int i) {
  adc[i] = adcLastGood[i];
  adcRejectedCount[i]++;
}
void filterADCCandidate(int i, int candidate) {
  candidate = normalizeADC(candidate);

  if (!adcFilterReady[i]) {
    acceptFilteredADC(i, candidate);
    return;
  }

  int previous = adcLastGood[i];
  int delta = circularSignedDelta(candidate, previous);
  int deltaAbs = abs(delta);

  bool highToLow = previous >= ADC_SEAM_HIGH && candidate <= ADC_SEAM_LOW;
  bool lowToHigh = previous <= ADC_SEAM_LOW && candidate >= ADC_SEAM_HIGH;
  bool crossing = highToLow || lowToHigh;

  if (crossing) {
    adcRecoveryPending[i] = false;
    adcRecoveryDirection[i] = 0;
    adcRecoveryCount[i] = 0;

    int8_t side = highToLow ? +1 : -1;

    if (deltaAbs > ADC_MAX_WRAP_STEP) {
      adcWrapPendingSide[i] = 0;
      adcWrapPendingCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (adcWrapPendingSide[i] == side) {
      if (adcWrapPendingCount[i] < 255)
        adcWrapPendingCount[i]++;
    } else {
      adcWrapPendingSide[i] = side;
      adcWrapPendingCount[i] = 1;
    }

    if (adcWrapPendingCount[i] < ADC_WRAP_CONFIRM_COUNT) {
      rejectFilteredADC(i);
      return;
    }

    acceptFilteredADC(i, candidate);
    return;
  }

  adcWrapPendingSide[i] = 0;
  adcWrapPendingCount[i] = 0;

  if (deltaAbs > ADC_MAX_NORMAL_STEP) {
    adcLargeJumpRejectedThisTick[i] = true;

    if (deltaAbs > ADC_RECOVERY_MAX_FROM_LAST) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (state == ST_HOMING && !homeDirectionConfirmed[i]) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    int8_t candidateDirection = delta > 0 ? +1 : -1;

    int expectedAdcDirection = 0;
    if (state == ST_HOMING && !homeLocked[i] && homeDirectionConfirmed[i] &&
        learnedAdcResponseSign[i] != 0) {
      expectedAdcDirection = homeDesiredAdcSign[i];
    }
    if (expectedAdcDirection != 0 && candidateDirection != expectedAdcDirection) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (adcRecoveryPending[i]) {
      int continuation = circularSignedDelta(candidate, adcRecoveryCandidate[i]);
      int continuationAbs = abs(continuation);
      bool sameDirection = continuation == 0 || (continuation > 0 && adcRecoveryDirection[i] > 0) ||
                           (continuation < 0 && adcRecoveryDirection[i] < 0);
      bool plausibleStep = continuationAbs <= ADC_RECOVERY_MAX_STEP;

      if (sameDirection && plausibleStep) {
        adcRecoveryCandidate[i] = candidate;
        if (adcRecoveryCount[i] < 255)
          adcRecoveryCount[i]++;

        if (adcRecoveryCount[i] >= ADC_RECOVERY_CONFIRM_COUNT) {
          adcRecoveredCount[i]++;
          acceptFilteredADC(i, candidate);
          return;
        }

        rejectFilteredADC(i);
        return;
      }
    }

    adcRecoveryPending[i] = true;
    adcRecoveryCandidate[i] = candidate;
    adcRecoveryDirection[i] = candidateDirection;
    adcRecoveryCount[i] = 1;
    rejectFilteredADC(i);
    return;
  }

  acceptFilteredADC(i, candidate);
}
int circularCenterError(int i, int value) {
  return circularSignedDelta(CENTER[i], value);
}
int chooseNearestAdcSign(int i, int centerError) {
  int distance = abs(centerError);
  if (distance <= START_ACCEPT_DB)
    return 0;
  if (distance == ADC_PERIOD / 2)
    return HALF_TURN_TIE_SIGN[i];
  return centerError > 0 ? +1 : -1;
}
void clearHomeControllers() {
  for (int i = 0; i < 4; i++) {
    goalADC[i] = CENTER[i];
    homeLocked[i] = false;
    adcCommand[i] = 0;
    previousADC[i] = adc[i];
    previousCenterError[i] = circularCenterError(i, adc[i]);
    previousCenterDistance[i] = abs(previousCenterError[i]);
    homeDesiredAdcSign[i] = chooseNearestAdcSign(i, previousCenterError[i]);

    if (homeDesiredAdcSign[i] == 0) {
      homeDriveSign[i] = 0;
      homeDirectionConfirmed[i] = true;
    } else if (learnedAdcResponseSign[i] != 0) {
      homeDriveSign[i] = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
      homeDirectionConfirmed[i] = true;
    } else {
      homeDriveSign[i] = homeDesiredAdcSign[i];
      homeDirectionConfirmed[i] = false;
    }

    directionBrakeTicks[i] = 0;
    dynamicBrakeLead[i] = BASE_BRAKE_LEAD[i];
    filteredSpeed[i] = 0.0f;
  }
}
bool configurationValid() {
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
         CENTER_CROSS_MAX_SPAN < ADC_PERIOD;
}
void electric(int i, int u) {
  u = constrain(u, -MAX_PWM, MAX_PWM);

  if (u > 0) {
    ledcWrite(M[i][1], 0);
    ledcWrite(M[i][0], u);
  } else if (u < 0) {
    ledcWrite(M[i][0], 0);
    ledcWrite(M[i][1], -u);
  } else {
    ledcWrite(M[i][0], 0);
    ledcWrite(M[i][1], 0);
  }

  electricalPWM[i] = u;
}
void driveADC(int i, int u) {
  electric(i, u * SGN[i] * motorDir[i]);
}
void brakeLeg(int i) {
  ledcWrite(M[i][0], 255);
  ledcWrite(M[i][1], 255);
  adcCommand[i] = 0;
  electricalPWM[i] = 0;
}
void brakeAllHardware() {
  digitalWrite(SLEEP_PIN, HIGH);
  for (int i = 0; i < 4; i++)
    brakeLeg(i);
}
void releaseAllHardware() {
  if (pwmReady) {
    for (int i = 0; i < 4; i++) {
      electric(i, 0);
      adcCommand[i] = 0;
    }
  }
  digitalWrite(SLEEP_PIN, LOW);
}
void lockHomeLeg(int i, int centerError, const char* reason) {
  homeLocked[i] = true;
  brakeLeg(i);
  Serial.printf(
      "HOME lock leg=%d reason=%s adc=%d center=%d centerErr=%d distance=%d adcSign=%d "
      "driveSign=%d response=%d speed=%.1f lead=%d\n",
      i, reason, adc[i], CENTER[i], centerError, abs(centerError), homeDesiredAdcSign[i],
      homeDriveSign[i], learnedAdcResponseSign[i], filteredSpeed[i], dynamicBrakeLead[i]);
}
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

  bool approachingCenter = centerDistance <= previousCenterDistance[i] + CENTER_APPROACH_TOLERANCE;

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
    acceptFilteredADC(i, adcBatchCandidate[i]);
    centerError = circularCenterError(i, adc[i]);
    centerDistance = abs(centerError);
    lockHomeLeg(i, centerError, "raw-center-capture");
  } else if (directionBrakeTicks[i] > 0) {
    brakeLeg(i);
    directionBrakeTicks[i]--;
  } else if (!homeDirectionConfirmed[i] && abs(delta) >= DIRECTION_CONFIRM_MIN_DELTA) {
    int observedAdcSign = delta > 0 ? +1 : -1;
    learnedAdcResponseSign[i] = observedAdcSign * homeDriveSign[i];
    int correctedDriveSign = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
    homeDirectionConfirmed[i] = true;

    if (correctedDriveSign != homeDriveSign[i]) {
      int oldDriveSign = homeDriveSign[i];
      homeDriveSign[i] = correctedDriveSign;
      directionBrakeTicks[i] = DIRECTION_REVERSE_BRAKE_TICKS;
      brakeLeg(i);
      Serial.printf(
          "HOME direction corrected leg=%d adcDelta=%d desiredAdcSign=%d oldDrive=%d newDrive=%d "
          "response=%d\n",
          i, delta, homeDesiredAdcSign[i], oldDriveSign, homeDriveSign[i],
          learnedAdcResponseSign[i]);
    } else {
      Serial.printf(
          "HOME direction confirmed leg=%d adcDelta=%d desiredAdcSign=%d driveSign=%d "
          "response=%d\n",
          i, delta, homeDesiredAdcSign[i], homeDriveSign[i], learnedAdcResponseSign[i]);
    }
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
bool allHomeLocked() {
  for (int i = 0; i < 4; i++) {
    if (!homeLocked[i])
      return false;
  }
  return true;
}
}  // namespace Reference
````

## tests/run_native.sh

````bash
#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
TEST_BUILD=$(mktemp -d)
trap 'rm -rf "$TEST_BUILD"' EXIT
c++ -std=c++17 -O2 -Wall -Wextra -Werror -fno-rtti -fno-exceptions -I"$PROJECT_ROOT/tests/stubs" "$PROJECT_ROOT/tests/native_tests.cpp" -o "$TEST_BUILD/native_tests"
"$TEST_BUILD/native_tests"
````

## tests/static_audit.py

````python
#!/usr/bin/env python3
"""原文件token指纹验证。只做明确允许的接口/打印/旧会话字段转换，不放宽运动表达式。"""
from pathlib import Path
import re,json,hashlib
ROOT=Path(__file__).resolve().parent.parent
DATA=json.loads((ROOT/'tests/motion_fingerprints.json').read_text())
def masked(s):
 return re.sub(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',lambda m:''.join('\n' if c=='\n' else ' ' for c in m[0]),s,flags=re.S)
def tokens(code):
 code=code.replace("ActionPolicy::HOLD_MID_PWM","120").replace("ActionPolicy::HOLD_LOW_PWM","60")
 code=re.sub(r'//[^\n]*|/\*.*?\*/','',code,flags=re.S).replace('Serial.','Console.')
 code=re.sub(r'\b(?:actionAfterResetRequested|walkAfterResetRequested|turnAfterResetRequested|userSessionActive|holdBrakeDuringWindow)\s*=\s*(?:false|true);','',code)
 code=re.sub(r'digitalWrite\(SLEEP_PIN,\s*HIGH\);\s*delay\(2\);','hw.motor.wake();',code)
 code=re.sub(r'digitalWrite\(SLEEP_PIN,\s*HIGH\);','hw.motor.wake();',code)
 raw=re.findall(r'"(?:\\.|[^"\\])*"|\w+|[^\s]',code)
 out=[]
 for token in raw:
  if token.startswith('"') and out and out[-1].startswith('"'):out[-1]=out[-1][:-1]+token[1:]
  else:out.append(token)
 return out
def function(code,name):
 mask=masked(code)
 match=re.search(r'^[ \t]*(?:(?:static|inline)[ \t]+)?[\w][\w:*&<> \t]*?[ \t*]'+re.escape(name)+r'[ \t]*\([^;{}]*\)[ \t\r\n]*\{',mask,re.M)
 assert match, name+' missing'
 i=mask.index('{',match.start());depth=1;i+=1
 while depth:
  if mask[i]=='{':depth+=1
  elif mask[i]=='}':depth-=1
  i+=1
 return code[match.start():i]
policy=(ROOT/"src/app/ActionPolicy.h").read_text()
assert re.search(r"HOLD_MID_PWM\s*=\s*120",policy) and re.search(r"HOLD_LOW_PWM\s*=\s*60",policy)
for item in DATA['functions']:
 code=(ROOT/item['file']).read_text();digest=hashlib.sha256(json.dumps(tokens(function(code,item['function'])),ensure_ascii=False).encode()).hexdigest()
 assert digest==item['token_sha256'],item['file']+':'+item['function']+' differs from original'
for item in DATA['declarations']:
 code=(ROOT/item['file']).read_text();pattern=r'(?:const )?[\w:*<>]+\s+'+re.escape(item['name'])+r'\s*(?:\[[^=;]*\])?\s*=\s*(?:\{[^;]*\}|[^;]*);'
 assert any(tokens(m.group())==item['tokens'] for m in re.finditer(pattern,code)),item['file']+':'+item['name']+' default changed'
for path in (ROOT/'src/actions').glob('*.h'):
 code=masked(path.read_text())
 for forbidden in ('beginReset','startHoming','startCenterHold','analogRead','digitalWrite','ledcWrite','delay'):
  assert not re.search(r'\b'+forbidden+r'\s*\(',code),str(path)+': '+forbidden
assert 'if (!s.motionAllowed' in (ROOT/'src/hardware/AdcRingFilter.h').read_text()
print(f"PASS: {len(DATA['functions'])} original action functions, {len(DATA['declarations'])} retained field defaults, no duplicate homing/GPIO/ADC/delay in actions")
````

## tests/stubs/Arduino.h

````cpp
#pragma once
#include <cstdint>
#include <cstddef>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <algorithm>
#include <string>
#include <vector>
#define HIGH 1
#define LOW 0
#define OUTPUT 1
#define ADC_11db 3
#define constrain(x, l, h) ((x) < (l) ? (l) : ((x) > (h) ? (h) : (x)))
using byte = uint8_t;
inline uint32_t testNow = 0;
inline int testAnalog[4] = {1881, 2763, 2510, 3050};
inline uint32_t testReads = 0;
inline int testPins[64]{};
inline int testPWM[64]{};
inline bool testAttach = true;
inline uint32_t millis() {
  return testNow;
}
inline void pinMode(int, int) {}
inline void digitalWrite(int pin, int value) {
  testPins[pin] = value;
}
inline bool ledcAttachChannel(int, int, int, int) {
  return testAttach;
}
inline void ledcWrite(int pin, int value) {
  testPWM[pin] = value;
}
inline void analogReadResolution(int) {}
inline void analogSetAttenuation(int) {}
inline void analogSetPinAttenuation(int, int) {}
inline int analogRead(int pin) {
  ++testReads;
  return testAnalog[14 - pin];
}
inline void delay(uint32_t ms) {
  testNow += ms;
}
inline void yield() {}
using portMUX_TYPE = int;
#define portMUX_INITIALIZER_UNLOCKED 0
#define portENTER_CRITICAL(x) ((void)0)
#define portEXIT_CRITICAL(x) ((void)0)
class Print {
 public:
  virtual ~Print() = default;
  virtual size_t write(uint8_t) = 0;
  virtual int availableForWrite() {
    return 128;
  }
  size_t write(const uint8_t* p, size_t n) {
    for (size_t i = 0; i < n; ++i)
      write(p[i]);
    return n;
  }
  size_t print(const char* s) {
    return write((const uint8_t*)s, strlen(s));
  }
  size_t print(char* s) {
    return print((const char*)s);
  }
  size_t print(const std::string& s) {
    return print(s.c_str());
  }
  template <class T>
  size_t print(T x) {
    return print(std::to_string(x));
  }
  size_t println() {
    return print("\n");
  }
  template <class T>
  size_t println(T x) {
    auto n = print(x);
    return n + println();
  }
};
class TestSerial : public Print {
 public:
  size_t write(uint8_t) override {
    return 1;
  }
  using Print::write;
  template <class... T>
  void printf(const char*, T...) {}
  void begin(int) {}
  int availableForWrite() {
    return 128;
  }
  int available() {
    return 0;
  }
  int read() {
    return -1;
  }
};
inline TestSerial Serial;
````

## tests/stubs/WiFi.h

````cpp
#pragma once
#include "Arduino.h"
constexpr int WIFI_OFF = 0, WIFI_STA = 1;
class WiFiStub {
  int modeValue = 0;

 public:
  int getMode() const {
    return modeValue;
  }
  void mode(int x) {
    modeValue = x;
  }
};
inline WiFiStub WiFi;
````

## tools/build_arduino.sh

````bash
#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
ARDUINO_CLI=${ARDUINO_CLI:-arduino-cli}
"$ARDUINO_CLI" compile \
  --fqbn 'esp32:esp32:esp32s3:USBMode=hwcdc,CDCOnBoot=default,FlashSize=4M,PartitionScheme=no_fs' \
  --output-dir "$PROJECT_ROOT/build" "$PROJECT_ROOT"
````

