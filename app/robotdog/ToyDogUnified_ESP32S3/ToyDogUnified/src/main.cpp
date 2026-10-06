/** Arduino入口；GPIO19作为DRV8833 nSLEEP，禁用原生USB CDC。 */
#include "app/RobotDog.h"
#if defined(ARDUINO_USB_CDC_ON_BOOT) && ARDUINO_USB_CDC_ON_BOOT
#error "GPIO19 is nSLEEP: disable USB CDC On Boot and use UART0 (GPIO43/44)"
#endif
static RobotDog robot;
void setup() {
  robot.setup();
}
void loop() {
  robot.loop();
}
