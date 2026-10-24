#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\greet_rise_adc.md"
> 当前版本：后腿抬升LIFT与保持HOLD分别有左右腿的MIN/MAX PWM数组，到位单腿切换，默认均160～210；行程600和5.5周期招手保留。见[当前调参说明](greet_rear_power_split.md)。以下旧版本记录保留供查阅。

> 当前版本：招手5个完整周期＋朝头半周期，共5.5周期。右前腿按时间/PWM执行，收尾刹车；上次右前腿ADC定位已撤销。后腿600/210/160保留。使用见[当前说明](greet_55_cycles.md)。以下旧版本说明为历史记录。

> 历史记录。当前后腿已由用户调为600/210/160；右前腿收尾改为回到第一次朝头招手最前端。见[greet_front_finish.md](greet_front_finish.md)。

# 打招呼后腿RISE：ADC行程、PWM保持与拉回

本次实际编辑“打招呼位置保持版_完整工程/ToyDogUnified”。修改前全工程备份：打招呼RISE_ADC修改前备份/20261011_150000/ToyDogUnified；134个文件SHA256一致。该工程是你解压的最新版，其中旧RISE_MIN_PWM已调为250，源码值保留。

RISE以前只缩短通电时间，再把运动结束时的实际位置记为保持目标；时间到了但没走够，也会把错误位置记下来。现在每条后腿在RISE开始的首次有效采样上记录起点，预先设定目标ADC，朝这个目标走，并在后续保持、招手期间拉回同一个目标。

## 幅度怎么改

GreetAction.h顶部：

```cpp
const int RISE_REAR_TRAVEL_ADC[4] = {0, 0, 64, 64};
const int RISE_REAR_HOLD_MAX_PWM[4] = {0, 0, 200, 200};
const int RISE_REAR_HOLD_MIN_PWM = 65;
const int RISE_REAR_HOLD_INNER_ADC = 4;
const int RISE_REAR_HOLD_OUTER_ADC = 12;
```

顺序：左前、右前、左后、右后。行程数组最后两项分别控制两条后腿RISE实际ADC行程；改小则幅度小，改大则幅度大，允许0～2047。默认64来自旧计划(500-180)/5，不是实测定时脉冲转角，实机幅度可能与之前略有不同。现在取消按时间的RISE_TRAVEL_SCALE缩幅，直接修改ADC行程。

沿用原RISE固定方向，默认左后目标=RISE开始ADC-64，右后目标=开始ADC+64；按4096环形ADC处理。例：起点左后3000、右后2500，则目标2936、2564。这是从本次实际起点规定行程，不是每次都用同一个绝对ADC位置。

最大PWM200只限制反馈纠正力度，不是持续推力；最小力度65、比例/阻尼、PWM缓升共同决定实时输出。旧RISE_MIN_PWM=250/RISE_MAX_PWM=255保留兼容，但不再作为RISE后腿实际输出上下限；新ADC控制使用上述65/200参数，普通动作部分参数不变。

## 保持与切换

后腿RISE和其后RISE-SETTLE/WAVE-PREP/WAVE/WAVE-RETURN/PAUSE2共用同一个目标，没有记录“时间到了的错误位置”。进入目标±4计数范围立即刹车；正在向目标纠正时若ADC越过目标，同拍刹车。偏移超过12计数并持续50ms后才纠正，带误差低通、运动阻尼和缓升，避免追逐噪声和直接反向冲击。参数是起始调试值，实机精度、下塌与抖动需要确认，不能承诺零误差。

两条后腿完全独立，原RISE阶段约555.56运动ms及其余各阶段时间保持；提前到位就保持，阶段仍按原时间切换；受阻没到位时后续保持段继续朝原目标纠正，不让腿互等，不新增设备故障。采样失效时该腿暂时刹车并保留已设定目标；若整个RISE都没有有效采样，该腿后续只刹车，不在招手时突然启动一次新的RISE。

进入SWEEP交还原收尾计划；结束、停止、取消刹车，下一次打招呼重新建立起点/目标。SIT、前腿招手、SWEEP、其他11动作及驱动/滤波/复位文件逐字节保持。本次只修改GreetAction.h和RearPositionHold.h。

## 使用与验证

完整回归通过；64组真实动作输出测试、28952个控制时刻覆盖ADC预设行程、到位当拍刹车、受阻继续、不重记目标、双腿独立拉回、噪声容差、失效采样、收尾/停止/重启、四速度/四tick间隔/millis溢出。所有12动作在不同位置反馈下的阶段时间一致。859项冻结参数中旧RISE_MIN_PWM的参考值按本次备份的用户250更新，其余默认值与原辅助函数保持。

打开当前工程ToyDogUnified.ino重新编译上传，或使用新“打招呼RISE_ADC版固件/ToyDogUnified.ino.bin”。新源码压缩包为“打招呼RISE_ADC版_完整工程.zip”。OTA只用应用bin，不能用merged.bin；沿用原网页/IP/密码。上传后待原开机归中完成，再默认速度测试打招呼。

Arduino配置：ESP32S3 Dev Module、Arduino-ESP32 3.3.11、4MB/no_fs双OTA、USB CDC On Boot Disabled、PSRAM Disabled。本次没有自动烧录或实机验证。

## 本次编译

ESP32-S3编译通过；程序1439616字节，RAM122204字节，OTA应用1439760字节。应用SHA256：ca11375fa65bfd3115fecf1e43a5acdcb27588c7f747ec6a855de623ada8982a。52个编译源副本逐一匹配交付src。固件源仅变更GreetAction.h、RearPositionHold.h；其余动作/驱动/复位保持。未烧录或实机验证。
