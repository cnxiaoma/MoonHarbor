/* MoonHarbor - QEMU only: report what the GPIO driver actually wrote.
 *
 * The GD32 peripheral window is redirected into a RAM shadow in the QEMU
 * build, so the values the driver stored in the GPIO configuration
 * registers are readable after the fact. Printing them lets the QEMU test
 * assert on the register contents instead of only on the console text -
 * that is what pins down the CTL nibble encoding and the pin-to-register
 * mapping.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

#define MH_QEMU_GPIOA_SHADOW (MH_PERIPH_SHADOW_BASE + 0x10800u)
#define MH_QEMU_GPIOB_SHADOW (MH_PERIPH_SHADOW_BASE + 0x10C00u)
#define MH_QEMU_GPIOC_SHADOW (MH_PERIPH_SHADOW_BASE + 0x11000u)
#define MH_QEMU_TIMER0_SHADOW (MH_PERIPH_SHADOW_BASE + 0x12C00u)
#define MH_QEMU_SPI0_SHADOW (MH_PERIPH_SHADOW_BASE + 0x13000u)

static void print_hex32(uint32_t value) {
  static const char digits[] = "0123456789ABCDEF";
  char buf[9];
  for (int i = 7; i >= 0; i--) {
    buf[i] = digits[value & 0xFu];
    value >>= 4;
  }
  buf[8] = 0;
  mh_uart_puts(buf);
}

static void print_hex8(uint8_t value) {
  static const char digits[] = "0123456789ABCDEF";
  char buf[3];
  buf[0] = digits[(value >> 4) & 0xFu];
  buf[1] = digits[value & 0xFu];
  buf[2] = 0;
  mh_uart_puts(buf);
}

static void report_reg(const char *port, const char *reg, uint32_t value) {
  mh_uart_puts(" ");
  mh_uart_puts(port);
  mh_uart_puts("_");
  mh_uart_puts(reg);
  mh_uart_puts("=");
  print_hex32(value);
}

static void report_port(const char *port, uint32_t shadow) {
  mh_uart_puts("[qemu]");
  report_reg(port, "CTL0", *(volatile uint32_t *)(shadow + 0x00u));
  report_reg(port, "CTL1", *(volatile uint32_t *)(shadow + 0x04u));
  report_reg(port, "OCTL", *(volatile uint32_t *)(shadow + 0x0Cu));
  report_reg(port, "BOP", *(volatile uint32_t *)(shadow + 0x10u));
  report_reg(port, "BC", *(volatile uint32_t *)(shadow + 0x14u));
  mh_uart_puts("\n");
}

/* The timer registers are reported as well: they pin down the period
 * arithmetic (the prescaler and the auto reload value) and prove that the
 * update interrupt was enabled. QEMU has no ECLIC, so the interrupt itself
 * never fires here - only real hardware can show that. */
static void report_timer(void) {
  uint32_t shadow = MH_QEMU_TIMER0_SHADOW;
  mh_uart_puts("[qemu]");
  report_reg("TIMER0", "CTL0", *(volatile uint32_t *)(shadow + 0x00u));
  report_reg("TIMER0", "PSC", *(volatile uint32_t *)(shadow + 0x28u));
  report_reg("TIMER0", "CAR", *(volatile uint32_t *)(shadow + 0x2Cu));
  report_reg("TIMER0", "DMAINTEN", *(volatile uint32_t *)(shadow + 0x0Cu));
  mh_uart_puts("\n");
}

/* The SPI registers show that the controller was programmed the way the
 * HAL layer asked for: master, software NSS, the right clock prescaler and
 * the right clock mode. */
static void report_spi(void) {
  uint32_t shadow = MH_QEMU_SPI0_SHADOW;
  mh_uart_puts("[qemu]");
  report_reg("SPI0", "CTL0", *(volatile uint32_t *)(shadow + 0x00u));
  report_reg("SPI0", "CTL1", *(volatile uint32_t *)(shadow + 0x04u));
  report_reg("SPI0", "DATA", *(volatile uint32_t *)(shadow + 0x0Cu));
  mh_uart_puts("\n");
}

/* The byte trace is the exact stream that was put on the wire. For a
 * display controller that is the interesting part: the command sequence has
 * to be right byte for byte. */
static void report_spi_trace(void) {
  const uint8_t *trace = mh_spi_trace();
  uint32_t len = mh_spi_trace_len();
  uint32_t shown = len < 16u ? len : 16u;
  mh_uart_puts("[qemu] SPI0_TRACE=");
  for (uint32_t i = 0; i < shown; i++) {
    print_hex8(trace[i]);
  }
  mh_uart_puts("\n");
}

void mh_platform_exit(void) {
  report_port("GPIOA", MH_QEMU_GPIOA_SHADOW);
  report_port("GPIOB", MH_QEMU_GPIOB_SHADOW);
  report_port("GPIOC", MH_QEMU_GPIOC_SHADOW);
  report_timer();
  report_spi();
  report_spi_trace();
}
