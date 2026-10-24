#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\frog_jump_rear_kick_1of6.md"
> 已撤销：用户更正为打招呼RISE；蛙跳源码已完全恢复，此文件只保留历史记录。当前调整见greet_rise_1of6.md。

# 蛙跳后腿蹬起行程调整

2026-10-11：按用户确认，修改KICK后腿蹬起，不修改SIT收腿。

指定工程src/actions/FrogJumpAction.h的FJ_S2_REAR_TARGET_TRAVEL_ADC从1200改为200，即六分之一。
固定计划换算后的后腿通电时间约348.72ms→58.12ms；两条后腿共用该参数，方向/PWM不变。
前腿1300行程、30ms启动延迟、后腿/前腿阶段窗口和480ms保持不变，KICK总阶段仍1480ms。
这是定时计划参数，没有重新引入ADC反馈。实际幅度仍由机械负载和定时精度决定。

重新打开这个指定目录的ToyDogUnified.ino，编译并上传才会生效。之前的ZIP、预编译固件与ToyDogUnified_ESP32S3目录保持原版本，尚不包含这次修改。

回归参考只更新这一个已授权参数的指纹，其余参数、硬件、复位、基本步态仍按原指纹验证。
