/* MoonHarbor - platform bring-up, called before MoonBit's main(). */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

void mh_platform_init(void) {
  mh_system_init();
  mh_uart_init(MH_CONSOLE_BAUD);
  mh_led_init();
}
