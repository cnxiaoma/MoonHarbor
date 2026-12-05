/* MoonHarbor — on-board RGB LED of the Sipeed Longan Nano.
 *
 * Red on PC13, green on PA1, blue on PA2. The LED is low-active: driving the
 * pin low lights it up.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

static void gpio_config_output(uint32_t port, uint32_t pin) {
  uint32_t ctl = (pin < 8u) ? MH_GPIO_CTL0(port) : MH_GPIO_CTL1(port);
  uint32_t shift = 4u * (pin & 7u);
  ctl &= ~(0xFu << shift);
  ctl |= (MH_GPIO_NIBBLE(MH_GPIO_MODE_OUT_PP, MH_GPIO_OSPEED_50MHZ) << shift);
  if (pin < 8u) {
    MH_GPIO_CTL0(port) = ctl;
  } else {
    MH_GPIO_CTL1(port) = ctl;
  }
}

static void gpio_write(uint32_t port, uint32_t pin, int level) {
  if (level) {
    MH_GPIO_BOP(port) = (1u << pin);
  } else {
    MH_GPIO_OCTL(port) &= ~(1u << pin);
  }
}

void mh_led_init(void) {
  MH_RCU_APB2EN |= MH_RCU_APB2EN_PAEN | MH_RCU_APB2EN_PCEN;
  gpio_config_output(MH_LED_R_PORT, MH_LED_R_PIN);
  gpio_config_output(MH_LED_G_PORT, MH_LED_G_PIN);
  gpio_config_output(MH_LED_B_PORT, MH_LED_B_PIN);
  mh_led_set(0, 0, 0);
}

void mh_led_set(int r, int g, int b) {
  /* Low active. */
  gpio_write(MH_LED_R_PORT, MH_LED_R_PIN, r ? 0 : 1);
  gpio_write(MH_LED_G_PORT, MH_LED_G_PIN, g ? 0 : 1);
  gpio_write(MH_LED_B_PORT, MH_LED_B_PIN, b ? 0 : 1);
}
