#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\official_sources.md"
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
