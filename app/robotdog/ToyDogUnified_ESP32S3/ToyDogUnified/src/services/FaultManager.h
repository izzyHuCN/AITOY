/** FaultManager：记录最后故障；动作自己的告警/阶段推进语义保留，真正FAULT进入释放+OTA恢复。 */
#pragma once
#include "Logger.h"
class FaultManager {
 public:
  void raise(const char* reason) {
    active = true;
    snprintf(last, sizeof(last), "%s", reason);
    Console.printf("ERROR FAULT reason=%s recovery=OTA/UART\n", last);
  }
  void clear() {
    active = false;
    last[0] = '\0';
  }
  bool hasFault() const {
    return active;
  }
  const char* reason() const {
    return last;
  }

 private:
  bool active = false;
  char last[96]{};
};
