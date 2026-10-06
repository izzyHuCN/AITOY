# ToyDogUnified：ESP32-S3机器狗统一工程
先读docs/DELIVERY.md，改场地网络、核对GPIO19/原生USB冲突，再首次UART烧录。Arduino-ESP32 3.3.2、C++17；12份动作迁移完成，Dance/厂内遥控器协议缺失保留TODO。

按任务要求的交付顺序：
1. [阅读总结](docs/reading_summary.md)
2. [架构设计、类图及状态机](docs/architecture.md)
3. [完整文件树](docs/file_tree.md)
4. [每个文本文件的完整代码/内容](docs/COMPLETE_SOURCE.md)（src为实际编译源；不是伪代码）
5. [按钮/串口/BLE映射](docs/button_map.md)
6. [迁移及原/新行为、风险、回退](docs/migration.md)
7. [软件结果与实机测试计划](docs/test_plan.md)、[最终构建报告](docs/build_report.md)
8. [未确定项和假设](docs/assumptions.md)
9. [通俗交付操作文档](docs/DELIVERY.md)

补充：[每个动作阶段](docs/actions.md)、[逐项参数/状态词典](docs/parameters.md)、[网络配置及OTA恢复](docs/network_setup.md)、[手机操作](docs/mobile_test.md)、[官方资料及方案评估](docs/official_sources.md)。

只读日志不能证明电机已经安全；没有实机验证结论。首次保持支撑并逐项执行test_plan.md。所有正常动作前后公共复位，RELEASE是持久人工释放；运动期间WiFi严格关闭，BLE/串口可接收打断；上传期间所有运动/ADC禁止。
