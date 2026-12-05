/* MoonHarbor — USART0 console driver for the Sipeed Longan Nano.
 *
 * USART0 lives on APB2 (108 MHz) and is wired to PA9 (TX) / PA10 (RX),
 * which the board exposes through the on-board USB-serial adapter.
 *
 * The baud divider follows the vendor formula: USART_BAUD holds the whole
 * divisor in a 4.12 fixed point layout, so round(f_pclk / baud) is written
 * verbatim (108 MHz / 115200 = 937 = 0x3A9 -> integer part 0x3A, fraction
 * 0x9). The peripheral then divides by 16 * (0x3A + 0x9/16) = 937.
 */
#include <stdint.h>
#include <stddef.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

uint32_t mh_uart_console_base(void) {
  return MH_USART_CONSOLE;
}

/* USART0 is on APB2, the other USARTs are on APB1. */
static uint32_t uart_clock_hz(uint32_t base) {
  return (base == MH_USART_CONSOLE) ? MH_APB2_CLK_HZ : MH_APB1_CLK_HZ;
}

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

  mh_uart_configure(MH_USART_CONSOLE, baud, 8u, 1u, MH_UART_PARITY_NONE);
}

void mh_uart_configure(uint32_t base, uint32_t baud, uint32_t data_bits,
                       uint32_t stop_bits, uint32_t parity) {
  if (baud == 0u) {
    baud = 115200u;
  }

  /* Baud rate: round(f_pclk / baud) in the 4.12 fixed point layout. */
  uint32_t divider = (uart_clock_hz(base) + baud / 2u) / baud;
  MH_USART_BAUD(base) = divider;

  /* Word length, parity and the enable bits. */
  uint32_t ctl0 = MH_USART_CTL0(base);
  ctl0 &= ~(MH_USART_CTL0_WL | MH_USART_CTL0_PM | MH_USART_CTL0_PCEN);
  if (data_bits >= 9u) {
    ctl0 |= MH_USART_CTL0_WL;
  }
  if (parity != MH_UART_PARITY_NONE) {
    ctl0 |= MH_USART_CTL0_PCEN;
    if (parity == MH_UART_PARITY_ODD) {
      ctl0 |= MH_USART_CTL0_PM;
    }
  }
  ctl0 |= MH_USART_CTL0_UEN | MH_USART_CTL0_TEN | MH_USART_CTL0_REN;
  MH_USART_CTL0(base) = ctl0;

  /* Stop bits: 00 = 1 bit, 01 = 2 bits. */
  uint32_t ctl1 = MH_USART_CTL1(base);
  ctl1 &= ~MH_USART_CTL1_STB;
  ctl1 |= (stop_bits >= 2u) ? MH_USART_CTL1_STB_2 : MH_USART_CTL1_STB_1;
  MH_USART_CTL1(base) = ctl1;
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

int32_t mh_uart_read_byte(void) {
  uint32_t stat = MH_USART_STAT(MH_USART_CONSOLE);
  if ((stat & MH_USART_STAT_RBNE) == 0u) {
    return -1;
  }
  return (int32_t)(MH_USART_DATA(MH_USART_CONSOLE) & 0xFFu);
}

void mh_uart_flush(void) {
  /* TC means the last bit has left the shift register, not just that the
   * transmit buffer is empty. */
  while ((MH_USART_STAT(MH_USART_CONSOLE) & MH_USART_STAT_TC) == 0u) {
  }
}
