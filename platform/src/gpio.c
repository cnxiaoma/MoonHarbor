/* MoonHarbor - general GPIO driver for the GD32VF103.
 *
 * The mode argument is the GigaDevice mode constant (GPIO_MODE_*): the
 * vendor library encodes mode + output speed inside the four CTL bits of a
 * pin, and selects pull-up vs pull-down through the OCTL bit of the same pin.
 * This driver mirrors the vendor implementation exactly, so the MoonBit
 * side only has to know the constant for the mode it wants.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

static void gpio_enable_clock(uint32_t port) {
  switch (port) {
  case MH_GPIOA:
    MH_RCU_APB2EN |= MH_RCU_APB2EN_PAEN;
    break;
  case MH_GPIOB:
    MH_RCU_APB2EN |= MH_RCU_APB2EN_PBEN;
    break;
  case MH_GPIOC:
    MH_RCU_APB2EN |= MH_RCU_APB2EN_PCEN;
    break;
  case MH_GPIOD:
    MH_RCU_APB2EN |= MH_RCU_APB2EN_PDEN;
    break;
  case MH_GPIOE:
    MH_RCU_APB2EN |= MH_RCU_APB2EN_PEEN;
    break;
  default:
    break;
  }
}

void mh_gpio_config(uint32_t port, uint32_t pin, uint32_t mode) {
  /* The clock enable has to run before the base is redirected, otherwise
   * the port comparison inside would never match. */
  gpio_enable_clock(port);
  port = mh_periph_base(port);
  uint32_t nibble = mode & 0x0Fu;
  uint32_t shift = 4u * (pin & 7u);
  uint32_t ctl;

  if (mode & 0x10u) {
    /* Output modes carry the speed in the low two bits of the nibble. */
    nibble |= MH_GPIO_OSPEED_50MHZ;
  }

  if (pin < 8u) {
    ctl = MH_GPIO_CTL0(port);
    ctl &= ~(0xFu << shift);
    ctl |= (nibble << shift);
    MH_GPIO_CTL0(port) = ctl;
  } else {
    ctl = MH_GPIO_CTL1(port);
    ctl &= ~(0xFu << shift);
    ctl |= (nibble << shift);
    MH_GPIO_CTL1(port) = ctl;
  }

  /* An input pin with a pull keeps its direction in the OCTL bit: 1 pulls
   * up, 0 pulls down. */
  if (mode == MH_GPIO_MODE_IPU) {
    MH_GPIO_BOP(port) = (1u << pin);
  } else if (mode == MH_GPIO_MODE_IPD) {
    MH_GPIO_BC(port) = (1u << pin);
  }
}

void mh_gpio_write(uint32_t port, uint32_t pin, int32_t level) {
  port = mh_periph_base(port);
  if (level) {
    MH_GPIO_BOP(port) = (1u << pin);
  } else {
    MH_GPIO_BC(port) = (1u << pin);
  }
}

int32_t mh_gpio_read(uint32_t port, uint32_t pin) {
  port = mh_periph_base(port);
  return (int32_t)((MH_GPIO_ISTAT(port) >> pin) & 1u);
}

void mh_gpio_toggle(uint32_t port, uint32_t pin) {
  port = mh_periph_base(port);
  /* GD32VF103 has no bit-toggle register, so flip through the output
   * control register instead. */
  if (MH_GPIO_OCTL(port) & (1u << pin)) {
    MH_GPIO_BC(port) = (1u << pin);
  } else {
    MH_GPIO_BOP(port) = (1u << pin);
  }
}
