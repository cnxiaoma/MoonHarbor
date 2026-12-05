/* MoonHarbor - Nuclei ECLIC register map.
 *
 * The ECLIC (Enhanced Core-Local Interrupt Controller) is part of the
 * Nuclei N200 core inside the GD32VF103, not a GD32 peripheral: it lives at
 * 0xD2000000, outside the 0x40000000 peripheral window, so the QEMU shadow
 * trick does not cover it. QEMU does not model the ECLIC at all, which is
 * why the whole driver is compiled out for the QEMU build.
 *
 * Layout (from the Nuclei n200_eclic.h):
 *   0x0000        1B  RW  cliccfg      - number of level bits (nlbits)
 *   0x0004        4B  R   clicinfo
 *   0x000B        1B  RW  mintthresh   - delivery threshold
 *   0x1000 + 4*i  1B  RW  eclicintip[i]   - pending
 *   0x1001 + 4*i  1B  RW  eclicintie[i]   - enable
 *   0x1002 + 4*i  1B  RW  eclicintattr[i] - trigger / vector mode
 *   0x1003 + 4*i  1B  RW  eclicintctl[i]  - level and priority
 */
#ifndef MOONHARBOR_NUCLEI_ECLIC_H
#define MOONHARBOR_NUCLEI_ECLIC_H

#include <stdint.h>

#define MH_ECLIC_BASE 0xD2000000u

#define MH_ECLIC_CFG (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x00u))
#define MH_ECLIC_MTH (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x0Bu))

#define MH_ECLIC_INT_IP(i) (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x1000u + 4u * (i)))
#define MH_ECLIC_INT_IE(i) (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x1001u + 4u * (i)))
#define MH_ECLIC_INT_ATTR(i) (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x1002u + 4u * (i)))
#define MH_ECLIC_INT_CTL(i) (*(volatile uint8_t *)(MH_ECLIC_BASE + 0x1003u + 4u * (i)))

/* cliccfg: the number of level bits is encoded in bits [4:1]. */
#define MH_ECLIC_CFG_NLBITS_MASK 0x1Eu
#define MH_ECLIC_CFG_NLBITS_LSB 1u

/* The control byte holds at most four significant bits: the top nlbits of
 * them are the interrupt level, the rest is the priority. */
#define MH_ECLIC_INTCTLBITS 4u

/* Interrupt attribute bits. */
#define MH_ECLIC_ATTR_SHV 0x01u          /* shared vector handler */
#define MH_ECLIC_ATTR_TRIG_EDGE 0x02u    /* edge triggered */

/* TIMER0 update interrupt. The ECLIC source id is the slot in the Nuclei
 * vector table: the 19 machine level exceptions occupy 0..18, so the
 * external interrupt IRQ25 (TIMER0_UP) is source 19 + 25 = 44. */
#define MH_TIMER0_UP_IRQ 44u

#endif /* MOONHARBOR_NUCLEI_ECLIC_H */
