#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\button_map.md"
> 当前t/0x8D按钮为可执行的锻炼组合。详见exercise.md；历史未实现记录已由本版注册替代。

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
