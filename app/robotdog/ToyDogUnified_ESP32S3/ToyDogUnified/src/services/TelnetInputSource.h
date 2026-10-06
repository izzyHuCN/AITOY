/** Telnet认证由RemoteConsole完成，本类只缓冲认证后的字符。 */
#pragma once
#include "IInputSource.h"
class TelnetInputSource final : public BufferedInput {
 public:
  TelnetInputSource() : BufferedInput(InputOrigin::Telnet) {}
};
