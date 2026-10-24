#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\docs\\fixed_direction.md"
# 固定动作方向，按实际位置复位

本页记录取消方向学习时的修改与验证。随后右翻滚过冲、受阻和第三阶段衔接另行修正，当前行为及测试边界见 [right_roll_fix.md](right_roll_fix.md)，最新固件在顶层 `右翻滚修正版固件/`。下面108000步一致的结果是右翻修正前的历史对照。

日期：2026-10-09。用户要求去掉方向学习，并明确复位仍根据实际情况执行。

## 实际行为

**动作执行：** 沿用每个动作原有方向数组、旧/新电气映射、轨迹公式、阶段和参数，不探测、不学习。

**公共复位：** 每条腿读取实际 ADC，根据当前位置与中位之间的环形最短误差选择归中方向。四条腿可以选择不同方向；穿过 0/4095 接缝时走最近路径，半圈平手保持原来的 +1 规则。当前位置已在原容差内则刹车捕获。

复位的「向哪个方向回中」由实际位置确定。`HOME_ADC_RESPONSE_SIGN` 只固定「某个电机指令对应 ADC 增加还是减少」的接线关系；它不会强制固定归中路径。ADC 反馈、速度估算、提前刹车、越中位捕获、原始候选紧急捕获、最终 150ms 刹车及 5 秒超时保护继续使用。

## 检查了哪些动作

| 动作 | 检查结果 / 修改 |
|---|---|
| 前进、后退、左转、右转 | 已使用原固定方向，动作文件未改 |
| 左翻、右翻 | 已使用原固定方向，动作文件未改 |
| 打招呼、撒尿、倒立、蛙跳 | 已使用原固定方向，动作文件未改 |
| 后翻滚 | 已固定 BR_FIXED_ADC_RESPONSE_SIGN，动作文件未改 |
| 前翻滚 | 默认已有固定符号；删除固定符号无效时读取学习结果的回退，校验改为仅允许±1 |
| 复位站立及所有动作前后公共复位 | 删除试转确认、方向学习、自动极性修正；按实际ADC选择最近归中方向 |
| 跳舞 | 无轨迹实现，继续不可用 |

四腿顺序为 **LF 左前 / RF 右前 / LB 左后 / RB 右后**。

```cpp
BoardConfig::HOME_ADC_RESPONSE_SIGN = {-1, +1, -1, +1};
FrontRollAction::FR_FIXED_ADC_RESPONSE_SIGN = {-1, +1, -1, +1};
BackRollAction::BR_FIXED_ADC_RESPONSE_SIGN = {-1, +1, -1, +1};
```

复位符号沿用原前/后翻滚固定符号对应的指令坐标，没有修改 SGN、motorDir、HEAD_SIGN 或 ActionSupport 的映射。若以后实际接线或电位器方向变更，复位极性在 BoardConfig 中人工确认，不再由运行时学习。

## 修改文件

- `src/services/ResetService.h`：从起点使用固定响应符号；移除探测/学习/自动反转分支；日志显示 `DIRECTION_FIXED ... learning=OFF probe=OFF`。
- `src/hardware/BoardConfig.h`：新增固定归中响应数组，±1 编译检查；移除反向学习刹车参数。历史 `DIRECTION_CONFIRM_MIN_DELTA` 仅为四份原动作的参数检查兼容保留，不执行学习。
- `src/hardware/ControlState.h` / `HardwareAccess.h`：移除学习结果、方向确认标记和学习刹车计数。
- `src/hardware/AdcRingFilter.h`：不再等待方向学习；归中大跳恢复仍检查实际目标方向。
- `src/actions/FrontRollAction.h`：只改固定方向选择函数和符号有效性校验，不改轨迹。
- 测试与说明文档同步更新；原始动作指纹与旧参考内核保留，作为历史对照。

## 怎样确认没有改变动作

1. 修改前先生成并冻结 `tests/action_trace_baseline.txt`。12 动作 × 3 组输入 × 3000 tick，共 108,000 步；修改后逐动作比较 PWM、ADC 指令、动作阶段、完成/故障标记和状态，全部一致。
2. 静态核对：371 个原函数指纹未变；前翻滚仅两个方向相关函数采用明确列出的新指纹；845 个原参数初值全部未变。原 `motion_fingerprints.json` 没有覆盖或改写。
3. 复位检查：遍历四条腿各 4096 个实际起始 ADC；确认实际就近方向和固定响应换算。反向反馈不会重写极性。
4. 对照旧复位参考内核已知方向的 20,000 个随机场景，捕获/刹车/输出一致；滤波 40,000 候选对照通过。原调度、取消、队列、时间和无线互锁回归通过。
5. ESP32-S3 目标完整编译 / 链接通过，最终镜像与SHA256见顶层 `固定方向版固件/怎么用.md`。

这些是软件验证，不代表新固件已经在真实机械狗上测试。升级后先支撑好，验证四腿从中位两侧归中，再测试原有动作。

## 使用 / 回退

网页控制台和字符协议不变。把顶层 `固定方向版固件/ToyDogUnified.ino.bin` 按原 OTA 流程上传，才会在主板启用本次修改；无需改网页或遥控器。

顶层 `网页控制台固件/` 和 `OTA固件/` 保留之前镜像，可按原 OTA 流程回退。修改前受影响源码备份在 `固定方向调整记录/修改前源码/`，不含现场 LocalSecrets。

原工程 `.ino` 仍是唯一 Arduino 入口，源文件均已在同一工程目录修改完成。`docs/COMPLETE_SOURCE.md` 与顶层 `ToyDogUnified_COMPLETE_SOURCE.md` 也同步生成当前完整文本副本；实际编译仍读取 src。

重跑动作对照（先编译跟踪器）：

```powershell
c++ -std=c++17 -O2 -Wall -Wextra -Werror -Itests/stubs tests/action_trace_tests.cpp -o "$env:TEMP\action_trace.exe"
python -X utf8 tests/check_action_traces.py "$env:TEMP\action_trace.exe"
python -X utf8 tests/static_audit.py
```
