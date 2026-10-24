#line 1 "C:\\Users\\26922\\Desktop\\锻炼组合版_完整工程\\机械狗最终版_实体遥控与网页操控\\机械狗最终版_实体遥控与网页操控\\ToyDogUnified\\README.md"
# 机械狗最终工程：实体遥控与网页操控

2026-10-15。机械狗工程入口为本目录的 `ToyDogUnified.ino`，真实编译源在 `src/`。完整使用、烧录和后续修改见上一级的 [使用说明](../使用说明.md)。

动作和主板参数完整取自用户指定的 `锻炼组合版_完整工程/ToyDogUnified` 当前源码，所有动作文件、ADC、电机驱动、归中、调度器保持字节一致。右翻保留当前1.2倍速和180ms后腿延时，归中ADC为1881/2793/2510/2250。

BLE、灯光、语音和OTA音频暂停接口取自实体遥控配套工程；功放控制脚改为先设输出、再写低电平。网页保留蓝牙、USB-TTL串口和待机Wi-Fi方式，包含全部现有动作及锻炼。网页说明已对应当前BLE断线刹车行为。

动作调参改 `src/actions/`，归中校准改 `src/hardware/BoardConfig.h`，网络配置沿用 `src/hardware/LocalSecrets.h`。修改后重新编译、烧录本工程。保持现有命令和BLE协议时，遥控器无需修改。

`tests/run_native.ps1` 运行动作/控制回归，`tests/console_browser_tests.cjs` 验证模拟网页连接，`tests/static_audit.py` 核对合并快照。快照用于证明本次保留了已确认动作；将来有意调参时应更新对应预期并验证行为，不要因旧快照不匹配而回退动作。

此前说明保存在 `docs/HISTORY_README.md`，不作为本版入口或参数依据。当前源码和上一级使用说明为准。
