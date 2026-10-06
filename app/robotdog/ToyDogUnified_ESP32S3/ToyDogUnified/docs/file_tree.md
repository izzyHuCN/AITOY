# 3. 完整文件树
工程目录ToyDogUnified，共77个文件；Arduino只编译根.ino与src，tests/docs不进入固件。所有文件都包含在工程ZIP中。

| 目录 | 文件 |
|---|---|
| `.` | `README.md`<br>`ToyDogUnified.ino`<br>`build_opt.h`<br>`partitions.csv` |
| `docs` | `COMPLETE_SOURCE.md`<br>`DELIVERY.md`<br>`actions.md`<br>`architecture.md`<br>`assumptions.md`<br>`build_report.md`<br>`button_map.md`<br>`file_tree.md`<br>`migration.md`<br>`migration_manifest.json`<br>`mobile_test.md`<br>`network_setup.md`<br>`official_sources.md`<br>`parameters.md`<br>`reading_summary.md`<br>`test_plan.md`<br>`web_bluetooth.html` |
| `src` | `main.cpp` |
| `src/actions` | `ActionSupport.h`<br>`BackRollAction.h`<br>`BackwardAction.h`<br>`DanceActionV1.h`<br>`ForwardAction.h`<br>`FrogJumpAction.h`<br>`FrontRollAction.h`<br>`GreetAction.h`<br>`HandstandAction.h`<br>`IAction.h`<br>`PeeAction.h`<br>`ResetOnlyAction.h`<br>`RollLeftAction.h`<br>`RollRightAction.h`<br>`TurnLeftAction.h`<br>`TurnRightAction.h` |
| `src/app` | `ActionManager.h`<br>`ActionPolicy.h`<br>`RobotDog.h` |
| `src/hardware` | `AdcMath.h`<br>`AdcRingFilter.h`<br>`BoardConfig.h`<br>`ControlState.h`<br>`Hardware.h`<br>`HardwareAccess.h`<br>`Leg.h`<br>`LocalSecrets.example.h`<br>`MotorDriver.h`<br>`NetworkConfig.h` |
| `src/services` | `BleService.h`<br>`FaultManager.h`<br>`HttpControl.h`<br>`IInputSource.h`<br>`IOtaControl.h`<br>`IResetControl.h`<br>`InputEvent.h`<br>`InputManager.h`<br>`Logger.h`<br>`OtaService.h`<br>`RemoteConsole.h`<br>`RemoteControllerInputSource.h`<br>`ResetService.h`<br>`SerialInputSource.h`<br>`TelnetInputSource.h`<br>`UploadInputGate.h`<br>`WindowTimer.h` |
| `tests` | `check_config.py`<br>`motion_fingerprints.json`<br>`native_tests.cpp`<br>`reference_kernel.h`<br>`run_native.sh`<br>`static_audit.py` |
| `tests/stubs` | `Arduino.h`<br>`WiFi.h` |
| `tools` | `build_arduino.sh` |

```text
README.md
ToyDogUnified.ino
build_opt.h
docs/COMPLETE_SOURCE.md
docs/DELIVERY.md
docs/actions.md
docs/architecture.md
docs/assumptions.md
docs/build_report.md
docs/button_map.md
docs/file_tree.md
docs/migration.md
docs/migration_manifest.json
docs/mobile_test.md
docs/network_setup.md
docs/official_sources.md
docs/parameters.md
docs/reading_summary.md
docs/test_plan.md
docs/web_bluetooth.html
partitions.csv
src/actions/ActionSupport.h
src/actions/BackRollAction.h
src/actions/BackwardAction.h
src/actions/DanceActionV1.h
src/actions/ForwardAction.h
src/actions/FrogJumpAction.h
src/actions/FrontRollAction.h
src/actions/GreetAction.h
src/actions/HandstandAction.h
src/actions/IAction.h
src/actions/PeeAction.h
src/actions/ResetOnlyAction.h
src/actions/RollLeftAction.h
src/actions/RollRightAction.h
src/actions/TurnLeftAction.h
src/actions/TurnRightAction.h
src/app/ActionManager.h
src/app/ActionPolicy.h
src/app/RobotDog.h
src/hardware/AdcMath.h
src/hardware/AdcRingFilter.h
src/hardware/BoardConfig.h
src/hardware/ControlState.h
src/hardware/Hardware.h
src/hardware/HardwareAccess.h
src/hardware/Leg.h
src/hardware/LocalSecrets.example.h
src/hardware/MotorDriver.h
src/hardware/NetworkConfig.h
src/main.cpp
src/services/BleService.h
src/services/FaultManager.h
src/services/HttpControl.h
src/services/IInputSource.h
src/services/IOtaControl.h
src/services/IResetControl.h
src/services/InputEvent.h
src/services/InputManager.h
src/services/Logger.h
src/services/OtaService.h
src/services/RemoteConsole.h
src/services/RemoteControllerInputSource.h
src/services/ResetService.h
src/services/SerialInputSource.h
src/services/TelnetInputSource.h
src/services/UploadInputGate.h
src/services/WindowTimer.h
tests/check_config.py
tests/motion_fingerprints.json
tests/native_tests.cpp
tests/reference_kernel.h
tests/run_native.sh
tests/static_audit.py
tests/stubs/Arduino.h
tests/stubs/WiFi.h
tools/build_arduino.sh
```
