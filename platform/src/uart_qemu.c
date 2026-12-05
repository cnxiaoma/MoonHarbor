/* MoonHarbor - console on the QEMU `virt` board.
 *
 * QEMU has no GD32 peripherals, but its virt board provides a 16550
 * compatible UART at 0x10000000, which -nographic wires to stdout. This file
 * replaces platform/src/uart.c in the QEMU build: everything above the
 * driver (runtime shim, HAL, application) stays byte for byte the same.
 */
#include <stdint.h>
#include <stddef.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

#define MH_QEMU_UART_BASE 0x10000000u
#define MH_QEMU_UART_RBR 0x00u
#define MH_QEMU_UART_THR 0x00u
#define MH_QEMU_UART_DLL 0x00u
#define MH_QEMU_UART_IER 0x01u
#define MH_QEMU_UART_DLM 0x01u
#define MH_QEMU_UART_FCR 0x02u
#define MH_QEMU_UART_ISR 0x02u
#define MH_QEMU_UART_LCR 0x03u
#define MH_QEMU_UART_MCR 0x04u
#define MH_QEMU_UART_LSR 0x05u

#define MH_QEMU_UART_LSR_DR 0x01u   /* data ready */
#define MH_QEMU_UART_LSR_THRE 0x20u /* transmit holding register empty */
#define MH_QEMU_UART_LSR_TEMT 0x40u /* transmitter empty (shift register too) */

#define MH_QEMU_UART_LCR_8N1 0x03u
#define MH_QEMU_UART_LCR_STB 0x04u  /* 2 stop bits */
#define MH_QEMU_UART_LCR_PEN 0x08u  /* parity enable */
#define MH_QEMU_UART_LCR_EPS 0x10u  /* even parity (0 = odd) */
#define MH_QEMU_UART_LCR_DLAB 0x80u /* divisor latch access */

/* The virt board drives the 16550 from a 1.8432 MHz reference clock. */
#define MH_QEMU_UART_CLOCK_HZ 1843200u

uint32_t mh_uart_console_base(void) {
  return MH_QEMU_UART_BASE;
}

void mh_uart_init(uint32_t baud) {
  /* Enable the 16550 FIFOs with a 14 byte receive trigger.
   *
   * The FIFO reset bit (FCR.0) is deliberately left alone: QEMU delivers
   * whatever was piped into stdin long before the guest reaches this code,
   * and resetting the FIFO here would drop those bytes on the floor. */
  *(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_FCR) = 0xC6u;
  *(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_MCR) = 0x03u;
  mh_uart_configure(MH_QEMU_UART_BASE, baud, 8u, 1u, MH_UART_PARITY_NONE);
}

void mh_uart_configure(uint32_t base, uint32_t baud, uint32_t data_bits,
                       uint32_t stop_bits, uint32_t parity) {
  if (baud == 0u) {
    baud = 115200u;
  }

  /* The 16550 word length field only covers 5..8 bits, so a 9 bit request
   * is clamped to 8 bits here - the GD32 build really does support 9. */
  uint32_t lcr = MH_QEMU_UART_LCR_8N1;
  if (stop_bits >= 2u) {
    lcr |= MH_QEMU_UART_LCR_STB;
  }
  if (parity == MH_UART_PARITY_EVEN) {
    lcr |= MH_QEMU_UART_LCR_PEN | MH_QEMU_UART_LCR_EPS;
  } else if (parity == MH_UART_PARITY_ODD) {
    lcr |= MH_QEMU_UART_LCR_PEN;
  }
  (void)data_bits;

  /* The divisor is only reachable while DLAB is set. */
  uint32_t divisor = MH_QEMU_UART_CLOCK_HZ / (baud * 16u);
  if (divisor == 0u) {
    divisor = 1u;
  }
  *(volatile uint8_t *)(base + MH_QEMU_UART_LCR) =
      (uint8_t)(lcr | MH_QEMU_UART_LCR_DLAB);
  *(volatile uint8_t *)(base + MH_QEMU_UART_DLL) = (uint8_t)(divisor & 0xFFu);
  *(volatile uint8_t *)(base + MH_QEMU_UART_DLM) =
      (uint8_t)((divisor >> 8) & 0xFFu);
  *(volatile uint8_t *)(base + MH_QEMU_UART_LCR) = (uint8_t)lcr;
}

void mh_uart_write_byte(uint8_t byte) {
  while ((*(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_LSR) &
          MH_QEMU_UART_LSR_THRE) == 0u) {
  }
  *(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_THR) = byte;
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
  uint8_t lsr = *(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_LSR);
  if ((lsr & MH_QEMU_UART_LSR_DR) == 0u) {
    return -1;
  }
  return (int32_t)*(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_RBR);
}

void mh_uart_flush(void) {
  while ((*(volatile uint8_t *)(MH_QEMU_UART_BASE + MH_QEMU_UART_LSR) &
          MH_QEMU_UART_LSR_TEMT) == 0u) {
  }
}
