/* MoonHarbor - TIMER0 driver and its update interrupt handler.
 *
 * TIMER0 sits on APB2 and therefore counts at the full 108 MHz. The
 * prescaler divides that by 10800, which leaves a 10 kHz counter: one tick
 * is 100 us, the resolution is 1 ms and the longest period is 6553 ms
 * because the counter and the auto reload register are both 16 bit.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "nuclei_eclic.h"
#include "moonharbor_bare.h"

#define MH_TIMER_TICK_HZ 10000u
#define MH_TIMER_PRESCALER (10800u - 1u)
#define MH_TIMER_TICKS_PER_MS (MH_TIMER_TICK_HZ / 1000u)

static volatile uint32_t timer0_ticks;
static volatile uint32_t timer0_period_ticks;
static void (*volatile timer0_handler)(void);

/* The base of the timer, redirected into the RAM shadow in the QEMU
 * build. */
static uint32_t timer0_base(void) {
  return mh_periph_base(MH_TIMER0);
}

uint32_t mh_timer0_base(void) {
  return timer0_base();
}

uint32_t mh_timer0_irq(void) {
  return MH_TIMER0_UP_IRQ;
}

void mh_timer0_set_handler(void (*handler)(void)) {
  timer0_handler = handler;
}

void mh_timer0_init(uint32_t period_ms, int one_shot) {
  uint32_t base = timer0_base();

  MH_RCU_APB2EN |= MH_RCU_APB2EN_TIMER0EN;

  uint32_t ticks = period_ms * MH_TIMER_TICKS_PER_MS;
  if (ticks == 0u) {
    ticks = 1u;
  }
  if (ticks > (MH_TIMER_MAX_TICKS - 1u)) {
    ticks = MH_TIMER_MAX_TICKS - 1u;
  }
  timer0_period_ticks = ticks;
  timer0_ticks = 0u;

  /* Stop the counter while it is reprogrammed. */
  MH_TIMER_CTL0(base) &= ~MH_TIMER_CTL0_CEN;

  MH_TIMER_PSC(base) = MH_TIMER_PRESCALER;
  MH_TIMER_CAR(base) = ticks - 1u;

  /* Single pulse mode stops the counter after the first period instead of
   * letting it wrap around. */
  if (one_shot) {
    MH_TIMER_CTL0(base) |= MH_TIMER_CTL0_SPM;
  } else {
    MH_TIMER_CTL0(base) &= ~MH_TIMER_CTL0_SPM;
  }

  /* The software update event loads the prescaler and the auto reload
   * value, and it raises the update flag as well - clear that afterwards
   * so the source does not fire before the timer is even started. */
  MH_TIMER_SWEVG(base) |= MH_TIMER_SWEVG_UPG;
  MH_TIMER_INTF(base) = ~MH_TIMER_INTF_UPIF;

  MH_TIMER_DMAINTEN(base) |= MH_TIMER_DMAINTEN_UPIE;

  mh_eclic_irq_enable(MH_TIMER0_UP_IRQ, 1, 0);
}

void mh_timer0_reset(void) {
  uint32_t base = timer0_base();
  timer0_ticks = 0u;
  MH_TIMER_SWEVG(base) |= MH_TIMER_SWEVG_UPG;
  MH_TIMER_INTF(base) = ~MH_TIMER_INTF_UPIF;
}

void mh_timer0_start(void) {
  uint32_t base = timer0_base();
  mh_timer0_reset();
  MH_TIMER_CTL0(base) |= MH_TIMER_CTL0_CEN;
}

void mh_timer0_stop(void) {
  uint32_t base = timer0_base();
  MH_TIMER_CTL0(base) &= ~MH_TIMER_CTL0_CEN;
}

uint32_t mh_timer0_ticks(void) {
  return timer0_ticks;
}

uint32_t mh_timer0_elapsed_ms(void) {
  uint32_t counter = MH_TIMER_CNT(timer0_base()) & 0xFFFFu;
  /* 32 bit arithmetic on purpose: a 64 bit division would pull
   * __udivdi3 into the image for no gain. The counter wraps after about
   * five days, which is fine for a bare metal application. */
  uint32_t total = timer0_ticks * timer0_period_ticks + counter;
  return total / MH_TIMER_TICKS_PER_MS;
}

/* TIMER0 update interrupt handler.
 *
 * The Nuclei vector table points IRQ25 (TIMER0_UP) here. The handler clears
 * the update flag, counts the tick and hands over to the callback the HAL
 * registered - which is a MoonBit function, so an application can run
 * MoonBit code straight from the interrupt.
 */
void mh_irq_timer0_up(void) {
  MH_TIMER_INTF(timer0_base()) = ~MH_TIMER_INTF_UPIF;
  timer0_ticks++;
  void (*handler)(void) = timer0_handler;
  if (handler != 0) {
    handler();
  }
}
