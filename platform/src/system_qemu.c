/* MoonHarbor - timing for the QEMU `virt` board.
 *
 * The virt board has no RCU: its clock tree is fixed, so the GD32 crystal /
 * PLL bring-up is skipped entirely. Time comes from the CLINT mtime counter
 * that every RISC-V machine has.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

#define MH_QEMU_CLINT_BASE 0x02000000u
#define MH_QEMU_CLINT_MTIME (MH_QEMU_CLINT_BASE + 0xBFF8u)

void mh_system_init(void) {
  /* Nothing to bring up: QEMU configures the clock tree for us. */
}

uint32_t mh_millis(void) {
  /* The virt board's CLINT timebase runs at 10 MHz, so one millisecond is
   * 10000 ticks - not 1000. Getting this wrong makes every delay ten times
   * too short. Only the low 32 bits of mtime are used; divided by 10000 the
   * counter stays monotonic for 49 days, and the division is a plain 32-bit
   * one so no 64-bit helper from libgcc is needed. */
  uint32_t ticks = *(volatile uint32_t *)MH_QEMU_CLINT_MTIME;
  return ticks / 10000u;
}

void mh_delay_ms(uint32_t ms) {
  uint32_t start = mh_millis();
  while ((mh_millis() - start) < ms) {
  }
}

void mh_halt(void) {
  for (;;) {
    __asm__ volatile("wfi");
  }
}
