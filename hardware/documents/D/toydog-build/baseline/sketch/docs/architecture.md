#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\architecture.md"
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
