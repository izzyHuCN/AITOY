#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\greet_rear_support.md"
> 当前版本：后腿抬升LIFT与保持HOLD分别有左右腿的MIN/MAX PWM数组，到位单腿切换，默认均160～210；行程600和5.5周期招手保留。见[当前调参说明](greet_rear_power_split.md)。以下旧版本记录保留供查阅。

> 当前版本：招手5个完整周期＋朝头半周期，共5.5周期。右前腿按时间/PWM执行，收尾刹车；上次右前腿ADC定位已撤销。后腿600/210/160保留。使用见[当前说明](greet_55_cycles.md)。以下旧版本说明为历史记录。

> 历史记录。当前后腿已由用户调为600/210/160；右前腿收尾改为回到第一次朝头招手最前端。见[greet_front_finish.md](greet_front_finish.md)。

> 历史记录。当前后腿RISE已采用ADC预设行程，默认64计数；保持同一目标，不再记录定时脉冲结束位置。见[greet_rise_adc.md](greet_rise_adc.md)。

> 历史记录。当前后腿已改为固定位置保持，RISE倍率1/5，纠正上限200；使用说明见[greet_position_hold.md](greet_position_hold.md)。不再使用恒定推力。

# 打招呼：RISE后腿连续支撑版

2026-10-11，本次编辑工程是“独立定时版_完整工程/ToyDogUnified”。完整修改前备份位于“打招呼后腿支撑调整备份/20261011_110535/ToyDogUnified”，全部126个文件SHA256一致。

## 改动

打招呼原来在RISE后腿运动窗口结束后只刹车；RISE-SETTLE、WAVE-PREP、WAVE、WAVE-RETURN和PAUSE2也没有驱动支撑。现在两条后腿在自己的RISE运动结束后，保持原RISE方向持续输出小力度支撑，默认PWM由60升至90，进入坡度为150运动时钟ms。之后各阶段保持90，阶段边界不重新起坡、不退回刹车、不反向纠偏。

支撑在进入SWEEP时结束并交给原收尾计划；动作结束、取消、停止时使用原刹车。重启新动作不会遗留支撑。前腿、其他动作、原复位、原驱动、方向极性和阶段时间均保持。蛙跳仍是已恢复的原代码，后腿KICK行程1200。

源码中现有RISE_TRAVEL_SCALE已由用户调为1/5，本次原样保留。没有改回1/6，也没有延长RISE的运动脉冲。

TimedLegProgram新增可选支撑尾段，默认支撑为0，所有未设置支撑的动作继续原来的刹车行为。GreetAction仅在RISE及上述后续保持阶段为两条后腿启用。动作执行仍不读ADC，腿之间仍不等待。

## 参数怎么调

GreetAction.h顶部的参数：

```cpp
const int RISE_REAR_SUPPORT_PWM[4] = {0, 0, 90, 90};
const int RISE_REAR_SUPPORT_START_PWM = 60;
const uint32_t RISE_REAR_SUPPORT_RAMP_MS = 150;
```

顺序为左前、右前、左后、右后；只有最后两项用于后腿支撑，可分别修改。一条后腿仍下塌，就把对应90提高5～10再试；若它慢慢继续顶起，就把对应值降低5～10。设为0可关闭对应腿的主动支撑，恢复原刹车。保持力度不跟随动作速度倍率改变，入口起坡按运动时钟推进。

这是固定力矩支撑，不是ADC位置闭环，因此不会因ADC噪声来回反向，但也不能自动适应不同电量或负载，或保证精确停在某个角度。90是初始测试值，支撑是否足够、是否有机械振动和漂移，需要实机确认；先默认倍率验证。

## 验证与使用

64组后腿支撑回归、28952个控制时刻确认：起坡单次且不下降、招手阶段持续固定方向/力度、阶段边界不切刹车、ADC噪声不改变支撑、收尾/取消正确交接、重启无残留。覆盖四速度、四tick间隔和millis溢出；原859项参数默认值、35个原硬件/复位/网络源文件、四个已认可步态保持，以及12动作/镜像/HTTP等全部软件回归通过。测试不能证明实机已不抖或不下塌。

用Arduino IDE打开本目录ToyDogUnified.ino重新编译上传，设置保持ESP32S3 Dev Module、Arduino-ESP32 3.3.11、4MB/no_fs双OTA、USB CDC On Boot Disabled、PSRAM Disabled。新预编译固件已放在顶层“打招呼后腿支撑版固件”，OTA只用其中ToyDogUnified.ino.bin。上传后使用原网页按钮测试打招呼。没有自动烧录。

## 本次编译

ESP32-S3目标编译通过；程序1438316字节，RAM122108字节。OTA应用1438464字节，SHA256：31dcd2a84c19054ff50e0cb80a4f6da6acbbc10ce5eda0ab70adaebdb5dc57ef。编译器副本的51个src源文件与交付工程一致。相对本次备份，固件源文件只修改GreetAction.h和TimedLegProgram.h。没有实机烧录或测试。
