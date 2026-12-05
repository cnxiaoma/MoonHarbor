/* MoonHarbor - on-board RGB LED of the Sipeed Longan Nano.
 *
 * Red on PC13, green on PA1, blue on PA2. The LED is low-active: driving the
 * pin low lights it up.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

void mh_led_init(void) {
  mh_gpio_config(MH_LED_R_PORT, MH_LED_R_PIN, MH_GPIO_MODE_OUT_PP);
  mh_gpio_config(MH_LED_G_PORT, MH_LED_G_PIN, MH_GPIO_MODE_OUT_PP);
  mh_gpio_config(MH_LED_B_PORT, MH_LED_B_PIN, MH_GPIO_MODE_OUT_PP);
  mh_led_set(0, 0, 0);
}

void mh_led_set(int r, int g, int b) {
  /* Low active. */
  mh_gpio_write(MH_LED_R_PORT, MH_LED_R_PIN, r ? 0 : 1);
  mh_gpio_write(MH_LED_G_PORT, MH_LED_G_PIN, g ? 0 : 1);
  mh_gpio_write(MH_LED_B_PORT, MH_LED_B_PIN, b ? 0 : 1);
}
