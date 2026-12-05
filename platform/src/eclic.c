/* MoonHarbor - ECLIC driver for the Nuclei N200 core inside the GD32VF103.
 *
 * The ECLIC replaces the standard PLIC: every interrupt source has its own
 * enable, trigger and level/priority registers. This driver follows the
 * register layout and the encoding rules of the Nuclei n200_func.c
 * reference implementation.
 */
#include <stdint.h>

#include "nuclei_eclic.h"
#include "nuclei_csrs.h"
#include "moonharbor_bare.h"

#ifdef MH_QEMU
/* QEMU's virt board does not model the ECLIC and its registers are not
 * mapped at all, so every access would be a guest error. The QEMU build
 * therefore runs the timer without interrupts; the timer register
 * programming itself is still verified through the peripheral shadow. */
void mh_eclic_init(void) {}

void mh_eclic_irq_enable(uint32_t source, uint8_t level, uint8_t priority) {
  (void)source;
  (void)level;
  (void)priority;
}

void mh_eclic_global_interrupt_enable(void) {}

#else

/* Number of level bits in clicintctl. One level bit leaves three bits for
 * the priority, and the level can be made non zero - which is what makes
 * the source independent of whether the core compares the level against
 * mintthresh with > or with >=. */
#define MH_ECLIC_NLBITS 1u

static uint8_t mh_eclic_nlbits(void) {
  uint8_t cfg = MH_ECLIC_CFG;
  uint8_t nlbits =
      (uint8_t)((cfg & MH_ECLIC_CFG_NLBITS_MASK) >> MH_ECLIC_CFG_NLBITS_LSB);
  if (nlbits > MH_ECLIC_INTCTLBITS) {
    nlbits = MH_ECLIC_INTCTLBITS;
  }
  return nlbits;
}

void mh_eclic_init(void) {
  /* Set the number of level bits and drop the delivery threshold to zero
   * so that every enabled source is delivered to the core. */
  uint8_t cfg = (uint8_t)(MH_ECLIC_CFG & (uint8_t)~MH_ECLIC_CFG_NLBITS_MASK);
  cfg |= (uint8_t)((MH_ECLIC_NLBITS << MH_ECLIC_CFG_NLBITS_LSB) &
                   MH_ECLIC_CFG_NLBITS_MASK);
  MH_ECLIC_CFG = cfg;
  MH_ECLIC_MTH = 0;
}

/* Absolute level encoding: the level lives in the top nlbits of the
 * control byte, so it is shifted up by (8 - nlbits). */
static void mh_eclic_set_irq_lvl_abs(uint32_t source, uint8_t level) {
  uint8_t nlbits = mh_eclic_nlbits();
  uint8_t shifted = (uint8_t)(level << (8u - nlbits));
  uint8_t ctl = MH_ECLIC_INT_CTL(source);
  /* Keep the level bits, replace everything below them. */
  ctl = (uint8_t)((ctl << nlbits) >> nlbits);
  MH_ECLIC_INT_CTL(source) = (uint8_t)(ctl | shifted);
}

/* Priority encoding: the priority lives in the four significant bits of
 * the control byte, below the level bits. */
static void mh_eclic_set_irq_priority(uint32_t source, uint8_t priority) {
  uint8_t nlbits = mh_eclic_nlbits();
  if (nlbits >= MH_ECLIC_INTCTLBITS) {
    /* No room left for a priority. */
    return;
  }
  uint8_t shifted = (uint8_t)(priority << (8u - MH_ECLIC_INTCTLBITS));
  uint8_t ctl = MH_ECLIC_INT_CTL(source);
  /* Keep the level bits, replace everything below them. */
  ctl = (uint8_t)((ctl >> (8u - nlbits)) << (8u - nlbits));
  MH_ECLIC_INT_CTL(source) = (uint8_t)(ctl | shifted);
}

void mh_eclic_irq_enable(uint32_t source, uint8_t level, uint8_t priority) {
  /* Configure the source before enabling it: an enabled source with a
   * pending request would be taken immediately. */
  mh_eclic_set_irq_lvl_abs(source, level);
  mh_eclic_set_irq_priority(source, priority);
  MH_ECLIC_INT_IE(source) = 1;
}

void mh_eclic_global_interrupt_enable(void) {
  /* mstatus.MIE */
  __asm__ volatile("csrs 0x300, %0" : : "r"(8u));
}

#endif /* MH_QEMU */
