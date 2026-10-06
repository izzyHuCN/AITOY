/** 输入协议：ASCII字符兼容串口；二进制ID使用0x80+枚举值，避免与ASCII冲突。 */
#pragma once
#include <Arduino.h>
enum class ButtonId : uint8_t {
  RESET,
  FORWARD,
  BACKWARD,
  TURN_LEFT,
  TURN_RIGHT,
  ROLL_LEFT,
  ROLL_RIGHT,
  FRONT_ROLL,
  BACK_ROLL,
  GREET,
  PEE,
  HANDSTAND,
  FROG_JUMP,
  DANCE,
  STOP,
  OTA,
  BRAKE,
  RELEASE,
  POSITION,
  LOG,
  NOISE,
  HELP,
  SPEED_UP,
  SPEED_DOWN,
  SPEED_1,
  SPEED_2,
  SPEED_3,
  Count
};
enum class PressType : uint8_t { Down, Up, Long };
enum class InputOrigin : uint8_t { Serial, Telnet, Ble, Remote, Http, Count };
struct InputEvent {
  ButtonId button = ButtonId::HELP;
  PressType press = PressType::Down;
  uint32_t timestamp = 0;
  InputOrigin origin = InputOrigin::Serial;
};
inline bool isUrgent(ButtonId b) {
  return b == ButtonId::STOP || b == ButtonId::BRAKE || b == ButtonId::RELEASE ||
         b == ButtonId::OTA;
}
inline bool decodeButton(uint8_t c, ButtonId& b) {
  if (c >= 0x80 && c < 0x80 + uint8_t(ButtonId::Count)) {
    b = ButtonId(c - 0x80);
    return true;
  }
  switch (c) {
    case 'r':
      b = ButtonId::RESET;
      break;
    case 'w':
      b = ButtonId::FORWARD;
      break;
    case 'x':
      b = ButtonId::BACKWARD;
      break;
    case 'l':
      b = ButtonId::TURN_LEFT;
      break;
    case 'd':
      b = ButtonId::TURN_RIGHT;
      break;
    case 'L':
      b = ButtonId::ROLL_LEFT;
      break;
    case 'R':
      b = ButtonId::ROLL_RIGHT;
      break;
    case 'f':
      b = ButtonId::FRONT_ROLL;
      break;
    case 'k':
      b = ButtonId::BACK_ROLL;
      break;
    case 'g':
      b = ButtonId::GREET;
      break;
    case 'u':
      b = ButtonId::PEE;
      break;
    case 'h':
      b = ButtonId::HANDSTAND;
      break;
    case 'j':
      b = ButtonId::FROG_JUMP;
      break;
    case 't':
      b = ButtonId::DANCE;
      break;
    case 'q':
      b = ButtonId::STOP;
      break;
    case 'o':
      b = ButtonId::OTA;
      break;
    case 'b':
      b = ButtonId::BRAKE;
      break;
    case 's':
    case ' ':
      b = ButtonId::RELEASE;
      break;
    case 'p':
      b = ButtonId::POSITION;
      break;
    case 'v':
      b = ButtonId::LOG;
      break;
    case 'n':
      b = ButtonId::NOISE;
      break;
    case '?':
      b = ButtonId::HELP;
      break;
    case '+':
      b = ButtonId::SPEED_UP;
      break;
    case '-':
      b = ButtonId::SPEED_DOWN;
      break;
    case '1':
      b = ButtonId::SPEED_1;
      break;
    case '2':
      b = ButtonId::SPEED_2;
      break;
    case '3':
      b = ButtonId::SPEED_3;
      break;
    default:
      return false;
  }
  return true;
}
