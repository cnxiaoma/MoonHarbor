/* MoonHarbor — clock bring-up and timing helpers for GD32VF103.
 *
 * Longan Nano carries an 8 MHz HXTAL crystal. We run it through the PLL:
 *   CK_PREDIV0 = HXTAL / 2  = 4 MHz
 *   CK_PLL     = 4 MHz * 27  = 108 MHz
 *   AHB = SYSCLK = 108 MHz, APB1 = AHB / 2 = 54 MHz, APB2 = AHB = 108 MHz
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

static uint32_t system_core_clock_hz = MH_HXTAL_HZ;

void mh_system_init(void) {
  /* Enable the high-speed crystal and wait until it stabilises. */
  MH_RCU_CTL |= MH_RCU_CTL_HXTALEN;
  while ((MH_RCU_CTL & MH_RCU_CTL_HXTALSTB) == 0u) {
  }

  /* Bus prescalers and PLL source/multiplier live in RCU_CFG0. */
  uint32_t cfg0 = MH_RCU_CFG0;
  cfg0 &= ~(MH_RCU_CFG0_SCS | MH_RCU_CFG0_SCSS | MH_RCU_CFG0_AHBPSC |
            MH_RCU_CFG0_APB1PSC | MH_RCU_CFG0_APB2PSC | MH_RCU_CFG0_PLLSEL |
            MH_RCU_CFG0_PLLMF | MH_RCU_CFG0_PLLMF_4);
  cfg0 |= MH_AHB_DIV1 | MH_APB1_DIV2 | MH_APB2_DIV1;
  cfg0 |= MH_PLL_SRC_HXTAL | MH_PLL_MUL27;
  MH_RCU_CFG0 = cfg0;

  /* PREDIV0 = HXTAL / 2, and the auxiliary PLL1/PLL2 stages. */
  uint32_t cfg1 = MH_RCU_CFG1;
  cfg1 &= ~(MH_RCU_CFG1_PREDV0 | MH_RCU_CFG1_PREDV1 | MH_RCU_CFG1_PLL1MF |
            MH_RCU_CFG1_PLL2MF | MH_RCU_CFG1_PREDV0SEL);
  cfg1 |= MH_PREDV0_SRC_HXTAL | MH_PREDV0_DIV2 | MH_PREDV1_DIV2;
  cfg1 |= MH_PLL1_MUL20 | MH_PLL2_MUL20;
  MH_RCU_CFG1 = cfg1;

  MH_RCU_CTL |= MH_RCU_CTL_PLL1EN;
  while ((MH_RCU_CTL & MH_RCU_CTL_PLL1STB) == 0u) {
  }
  MH_RCU_CTL |= MH_RCU_CTL_PLL2EN;
  while ((MH_RCU_CTL & MH_RCU_CTL_PLL2STB) == 0u) {
  }

  MH_RCU_CTL |= MH_RCU_CTL_PLLEN;
  while ((MH_RCU_CTL & MH_RCU_CTL_PLLSTB) == 0u) {
  }

  /* Switch the system clock over to the PLL. */
  cfg0 = MH_RCU_CFG0;
  cfg0 &= ~MH_RCU_CFG0_SCS;
  cfg0 |= MH_SCS_PLL;
  MH_RCU_CFG0 = cfg0;
  while ((MH_RCU_CFG0 & MH_RCU_CFG0_SCSS) != MH_SCSS_PLL) {
  }

  system_core_clock_hz = MH_SYSCLK_HZ;
}

uint32_t mh_system_core_clock(void) { return system_core_clock_hz; }

static inline uint64_t mh_read_cycle(void) {
  uint64_t cycle;
  __asm__ volatile("rdcycle %0" : "=r"(cycle));
  return cycle;
}

/* The 32-bit cycle counter wraps every ~39 s at 108 MHz. Accumulate the
 * elapsed milliseconds instead of dividing a 64-bit value, which would pull
 * in libgcc's __udivdi3. */
#define MH_CYCLES_PER_MS (MH_SYSCLK_HZ / 1000u)

static uint32_t millis_counter;
static uint32_t millis_last_cycle;
static uint32_t millis_pending;

uint32_t mh_millis(void) {
  uint32_t now = (uint32_t)mh_read_cycle();
  uint32_t delta = now - millis_last_cycle;
  millis_last_cycle = now;
  while (delta >= MH_CYCLES_PER_MS) {
    delta -= MH_CYCLES_PER_MS;
    millis_counter++;
  }
  millis_pending = delta;
  (void)millis_pending;
  return millis_counter;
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
