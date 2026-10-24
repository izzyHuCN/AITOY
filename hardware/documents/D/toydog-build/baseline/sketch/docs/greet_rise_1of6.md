#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\greet_rise_1of6.md"
> 历史记录。当前后腿RISE已采用ADC预设行程，默认64计数；保持同一目标，不再记录定时脉冲结束位置。见[greet_rise_adc.md](greet_rise_adc.md)。

> 历史记录。当前后腿已改为固定位置保持，RISE倍率1/5，纠正上限200；使用说明见[greet_position_hold.md](greet_position_hold.md)。不再使用恒定推力。

# 打招呼RISE幅度改为六分之一；蛙跳已恢复

> 历史记录。当前源码中的RISE倍率已由用户调为1/5，2026-10-11后腿连续支撑修改保留这个值；运动窗口结束后使用主动支撑。当前说明见[greet_rear_support.md](greet_rear_support.md)。

2026-10-11：用户更正要调整的是打招呼，不是蛙跳。

蛙跳FrogJumpAction.h已从第一次修改前备份逐字节恢复，KICK后腿行程重新为1200；参数回归基线一并恢复。

打招呼GreetAction.h新增RISE_TRAVEL_SCALE = 1.0f / 6.0f。RISE阶段两条后腿的固定通电时长及起止缓变时间按这个倍率缩短。默认通电555.56ms→92.59ms，缓变20ms→3.33ms，方向、PWM上下限保持。RISE整体阶段仍555.56ms，短窗口结束后后腿刹车，后续阶段与原时间表一致。

这个定时版本不能只改riseForward：它目前只用于计划方向、配置校验和收尾规划，不直接改变RISE电机通电时长。使用单独的RISE_TRAVEL_SCALE避免连带修改收尾SWEEP。它只调整RISE，两腿同倍率；要恢复原幅度把它改成1.0f。

SIT、招手、SWEEP、复位、其他动作都保持。ADC没有重新参与动作控制。这里缩为六分之一的是定时动作计划，实际机械角度需上板确认。

重新打开当前目录ToyDogUnified.ino，编译上传后生效；之前的ZIP和预编译固件仍是调整前版本。

验证已通过：原完整软件回归；12组新旧动作比较确认各阶段/结束时刻一致，RISE以外全部PWM逐路一致，RISE两条后腿保持原方向并缩短通电窗口。1ms模拟tick下原556ms→93ms，符合555.56ms→92.59ms的计划及tick分辨率。
