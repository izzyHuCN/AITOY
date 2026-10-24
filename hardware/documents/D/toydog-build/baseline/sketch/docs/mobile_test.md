#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\mobile_test.md"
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
