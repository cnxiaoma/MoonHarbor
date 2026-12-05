/* MoonHarbor - console on the QEMU `virt` board.
 *
 * QEMU has no GD32 peripherals, but its virt board provides a 16550
 * compatible UART at 0x10000000, which -nographic wires to stdout. This file
 * replaces platform/src/uart.c in the QEMU build: everything above the
 * driver (runtime shim, HAL, application) stays byte for byte the same.
 */
#include <stdint.h>
#include <stddef.h>

#include "moonharbor_bare.h"

#define MH_QEMU_UART_BASE 0x10000000u
#define MH_QEMU_UART_THR 0x00u
#define MH_QEMU_UART_LSR 0x05u
#define MH_QEMU_UART_LSR_THRE 0x20u

void mh_uart_init(uint32_t baud) {
  (void)baud;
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
