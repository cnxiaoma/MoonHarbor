/* MoonHarbor — USART0 console driver for the Sipeed Longan Nano.
 *
 * USART0 lives on APB2 (108 MHz) and is wired to PA9 (TX) / PA10 (RX),
 * which the board exposes through the on-board USB-serial adapter.
 */
#include <stdint.h>
#include <stddef.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

void mh_uart_init(uint32_t baud) {
  /* GPIOA and USART0 live on APB2. */
  MH_RCU_APB2EN |= MH_RCU_APB2EN_PAEN | MH_RCU_APB2EN_USART0EN;

  /* PA9 -> alternate function push-pull, 50 MHz.
   * PA10 -> floating input.
   * Both live in GPIO_CTL1 (pins 8..15), one 4-bit nibble per pin. */
  uint32_t ctl1 = MH_GPIO_CTL1(MH_GPIOA);
  ctl1 &= ~(0xFu << (4u * (MH_USART_CONSOLE_TX - 8u)));
  ctl1 |= (MH_GPIO_NIBBLE(MH_GPIO_MODE_AF_PP, MH_GPIO_OSPEED_50MHZ)
           << (4u * (MH_USART_CONSOLE_TX - 8u)));
  ctl1 &= ~(0xFu << (4u * (MH_USART_CONSOLE_RX - 8u)));
  ctl1 |= (MH_GPIO_NIBBLE(MH_GPIO_MODE_IN_FLOATING, MH_GPIO_OSPEED_50MHZ)
           << (4u * (MH_USART_CONSOLE_RX - 8u)));
  MH_GPIO_CTL1(MH_GPIOA) = ctl1;

  /* Baud rate: the USART_BAUD register holds the divisor as a 4.12 fixed
   * point value, i.e. round(f_pclk / baud). 108 MHz / 115200 = 937.5,
   * so 937 gives +0.05 % error at 16x oversampling. */
  uint32_t divider = (MH_APB2_CLK_HZ + baud / 2u) / baud;
  MH_USART_BAUD(MH_USART_CONSOLE) = divider;

  /* 8 data bits, no parity, 1 stop bit, transmitter + receiver enabled. */
  MH_USART_CTL1(MH_USART_CONSOLE) = MH_USART_CTL1_STB_1;
  MH_USART_CTL0(MH_USART_CONSOLE) = MH_USART_CTL0_UEN | MH_USART_CTL0_TEN |
                                   MH_USART_CTL0_REN;
}

void mh_uart_write_byte(uint8_t byte) {
  while ((MH_USART_STAT(MH_USART_CONSOLE) & MH_USART_STAT_TBE) == 0u) {
  }
  MH_USART_DATA(MH_USART_CONSOLE) = byte;
}

void mh_uart_write(const char *data, size_t len) {
  for (size_t i = 0; i < len; i++) {
    mh_uart_write_byte((uint8_t)data[i]);
  }
}

void mh_uart_puts(const char *s) {
  while (*s) {
    mh_uart_write_byte((uint8_t)*s);
    s++;
  }
}
