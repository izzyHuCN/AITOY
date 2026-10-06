/** RobotDog：静态组合根。loop先服务无线/输入，10ms tick推进复位或轨迹，没有追赶式while。
 * PWM失败立即开恢复窗口；初始化BLE需要官方栈启动时间，运动仍保持释放。
 */
#pragma once
#include "ActionManager.h"
#include "../services/ResetService.h"
#include "../services/SerialInputSource.h"
#include "../services/RemoteControllerInputSource.h"
#include "../services/InputManager.h"
#include "../services/BleService.h"
#include "../services/OtaService.h"
#include "../actions/ResetOnlyAction.h"
#include "../actions/ForwardAction.h"
#include "../actions/BackwardAction.h"
#include "../actions/TurnLeftAction.h"
#include "../actions/TurnRightAction.h"
#include "../actions/RollLeftAction.h"
#include "../actions/RollRightAction.h"
#include "../actions/FrontRollAction.h"
#include "../actions/BackRollAction.h"
#include "../actions/GreetAction.h"
#include "../actions/PeeAction.h"
#include "../actions/HandstandAction.h"
#include "../actions/FrogJumpAction.h"
class RobotDog {
 public:
  void setup() {
    Serial.begin(kBaud);
    WiFi.mode(WIFI_OFF);
    bool pwm = hardware.begin();
    hardware.allowMotion(WiFi.getMode() == WIFI_OFF);
    inputs.add(serialInput);
    inputs.add(telnetInput);
    inputs.add(bleInput);
    inputs.add(remoteInput);
    inputs.add(httpInput);
    manager.registerAction(resetOnly);
    manager.registerAction(forward);
    manager.registerAction(backward);
    manager.registerAction(turnLeft);
    manager.registerAction(turnRight);
    manager.registerAction(rollLeft);
    manager.registerAction(rollRight);
    manager.registerAction(frontRoll);
    manager.registerAction(backRoll);
    manager.registerAction(greet);
    manager.registerAction(pee);
    manager.registerAction(handstand);
    manager.registerAction(frogJump);
    bool valid = pwm && reset.valid() && manager.validateAll();
    manager.boot(millis(), valid);
    ble.begin();
    manager.help();
    reset.printSettings();
    lastTick = millis();
  }
  void loop() {
    uint32_t now = millis();
    ota.update(now);
    now = millis();  // OTA官方handle可能耗时，输入不能沿用上传前的时间戳。
    inputs.poll(now);
    inputs.dispatch([this](const InputEvent& e) { manager.handle(e); });
    now = millis();
    uint32_t dt = now - lastTick;
    if (dt >= BoardConfig::TICK_MS) {
      lastTick = now;
      manager.update(now, dt);
    }
    char status[21];
    snprintf(status, sizeof(status), "%s", manager.phase());
    ble.update(now, status);
    Console.flushBudget();
    yield();  // 交还FreeRTOS调度，不等待动作/连接/电机。
  }

 private:
  static constexpr uint32_t kBaud = 115200;
  Hardware hardware;
  ResetService reset{hardware};
  FaultManager faults;
  SerialInputSource serialInput;
  TelnetInputSource telnetInput;
  BleInputSource bleInput;
  RemoteControllerInputSource remoteInput;
  BufferedInput httpInput{InputOrigin::Http};
  InputManager inputs;
  RemoteConsole remoteConsole{telnetInput};
  HttpControl http{httpInput};
  OtaService ota{hardware, remoteConsole, http};
  BleService ble{bleInput};
  ActionManager manager{hardware, reset, ota, faults};
  ResetOnlyAction resetOnly;
  ForwardAction forward{hardware};
  BackwardAction backward{hardware};
  TurnLeftAction turnLeft{hardware};
  TurnRightAction turnRight{hardware};
  RollLeftAction rollLeft{hardware};
  RollRightAction rollRight{hardware};
  FrontRollAction frontRoll{hardware};
  BackRollAction backRoll{hardware};
  GreetAction greet{hardware};
  PeeAction pee{hardware};
  HandstandAction handstand{hardware};
  FrogJumpAction frogJump{hardware};
  uint32_t lastTick = 0;
};
