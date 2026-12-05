/* MoonHarbor - SPI0 driver for the GD32VF103.
 *
 * SPI0 sits on APB2, so it counts at the full 108 MHz. The chip has a
 * single clock prescaler: SPI_CTL0.PSC picks a power of two (field 0 -> /2
 * ... field 7 -> /256), so
 *
 *     f_sck = f_pclk / 2^(PSC + 1)
 *
 * Choosing the field is pure arithmetic, so it lives in the HAL layer
 * (hal/gd32vf103/spi.mbt) where it can be unit tested on the host; this
 * driver only writes the value it is handed.
 *
 * The Longan Nano wires SPI0 to PA5 (SCK), PA6 (MISO) and PA7 (MOSI).
 * NSS runs in software mode (SPI_CTL0.SWNSSEN): the chip select of the
 * on-board LCD is a plain GPIO (PB2), not the SPI NSS pin.
 */
#include <stdint.h>

#include "gd32vf103.h"
#include "moonharbor_bare.h"

#ifdef MH_QEMU
/* The QEMU build redirects the peripheral window into a RAM shadow. A plain
 * RAM cell never raises TBE and never clears TRANS on its own, so polling
 * those flags would hang the firmware. The shadow build therefore skips the
 * polling - the register writes themselves stay exactly the same. */
#define MH_SPI_TRACE_MAX 128

static uint8_t spi_trace_bytes[MH_SPI_TRACE_MAX];
static uint32_t spi_trace_len;

static void spi_trace_reset(void) {
  spi_trace_len = 0u;
}

static void spi_trace(uint8_t byte) {
  if (spi_trace_len < MH_SPI_TRACE_MAX) {
    spi_trace_bytes[spi_trace_len] = byte;
    spi_trace_len++;
  }
}

const uint8_t *mh_spi_trace(void) {
  return spi_trace_bytes;
}

uint32_t mh_spi_trace_len(void) {
  return spi_trace_len;
}
#else
static void spi_trace_reset(void) {}

static void spi_trace(uint8_t byte) { (void)byte; }
#endif

static inline void spi_wait_tbe(uint32_t base) {
#ifdef MH_QEMU
  (void)base;
#else
  while ((MH_SPI_STAT(base) & MH_SPI_STAT_TBE) == 0u) {
  }
#endif
}

static inline void spi_wait_trans(uint32_t base) {
#ifdef MH_QEMU
  (void)base;
#else
  while ((MH_SPI_STAT(base) & MH_SPI_STAT_TRANS) != 0u) {
  }
#endif
}

static inline void spi_wait_rbne(uint32_t base) {
#ifdef MH_QEMU
  (void)base;
#else
  while ((MH_SPI_STAT(base) & MH_SPI_STAT_RBNE) == 0u) {
  }
#endif
}

uint32_t mh_spi0_base(void) {
  return mh_periph_base(MH_SPI0);
}

/* Configure the SCK, MISO and MOSI pins of SPI0. */
static void spi_config_pins(void) {
  mh_gpio_config(MH_SPI0_SCK_PORT, MH_SPI0_SCK_PIN, MH_GPIO_MODE_AF_PP);
  mh_gpio_config(MH_SPI0_MISO_PORT, MH_SPI0_MISO_PIN, MH_GPIO_MODE_IN_FLOATING);
  mh_gpio_config(MH_SPI0_MOSI_PORT, MH_SPI0_MOSI_PIN, MH_GPIO_MODE_AF_PP);
}

/* Configure SPI0 as a master.
 *
 * mode_bits carries CKPH in bit 0 and CKPL in bit 1 (see MH_SPI_MODE_*),
 * psc_field is the raw SPI_CTL0.PSC value (0..7).
 */
void mh_spi0_configure(uint32_t mode_bits, uint32_t psc_field) {
  /* AFIO for the alternate function, GPIOA for the pins and SPI0 itself. */
  MH_RCU_APB2EN |= MH_RCU_APB2EN_AFEN | MH_RCU_APB2EN_PAEN |
                  MH_RCU_APB2EN_SPI0EN;

  /* Reset the controller so the configuration starts from a known state. */
  MH_RCU_APB2RST |= MH_RCU_APB2RST_SPI0RST;
  MH_RCU_APB2RST &= ~MH_RCU_APB2RST_SPI0RST;

  spi_config_pins();

  uint32_t base = mh_spi0_base();
  uint32_t ctl0 = MH_SPI_CTL0(base);
  ctl0 &= ~(MH_SPI_CTL0_CKPH | MH_SPI_CTL0_CKPL | MH_SPI_CTL0_MSTMOD |
            MH_SPI_CTL0_PSC | MH_SPI_CTL0_LF | MH_SPI_CTL0_RO |
            MH_SPI_CTL0_FF16 | MH_SPI_CTL0_SWNSS | MH_SPI_CTL0_SWNSSEN);

  /* Master, software controlled NSS (idle high), MSB first, 8 bit frames,
   * full duplex. */
  ctl0 |= MH_SPI_CTL0_MSTMOD | MH_SPI_CTL0_SWNSS | MH_SPI_CTL0_SWNSSEN;
  ctl0 |= (mode_bits & (MH_SPI_MODE_CKPH | MH_SPI_MODE_CKPL));
  ctl0 |= ((psc_field << 3) & MH_SPI_CTL0_PSC);
  MH_SPI_CTL0(base) = ctl0;

  /* No interrupts and no DMA: the driver polls. */
  MH_SPI_CTL1(base) = 0u;

  MH_SPI_CTL0(base) |= MH_SPI_CTL0_SPIEN;

  spi_trace_reset();
}

/* Assert the (software) NSS line: the slave is selected. */
void mh_spi_select(uint32_t base) {
  MH_SPI_CTL0(base) &= ~MH_SPI_CTL0_SWNSS;
}

/* Release the (software) NSS line. */
void mh_spi_deselect(uint32_t base) {
  MH_SPI_CTL0(base) |= MH_SPI_CTL0_SWNSS;
}

/* Put one byte into the shift register. The caller waits for the
 * transmission to finish with mh_spi_wait_complete(). */
void mh_spi_write_byte(uint32_t base, uint8_t byte) {
  spi_wait_tbe(base);
  MH_SPI_DATA(base) = byte;
  spi_trace(byte);
}

/* Wait until the last byte has left the shift register. */
void mh_spi_wait_complete(uint32_t base) {
  spi_wait_trans(base);
}

/* Read one byte. Returns -1 when the receive buffer is empty, so the HAL
 * can map it onto None instead of blocking. */
int32_t mh_spi_read_byte(uint32_t base) {
#ifdef MH_QEMU
  /* The shadow never raises RBNE, so there is never a byte waiting. */
  (void)base;
  return -1;
#else
  spi_wait_rbne(base);
  return (int32_t)(MH_SPI_DATA(base) & 0xFFu);
#endif
}

/* Full duplex transfer of a single byte. */
uint8_t mh_spi_transfer_byte(uint32_t base, uint8_t out) {
  spi_wait_tbe(base);
  MH_SPI_DATA(base) = out;
  spi_trace(out);
  spi_wait_trans(base);
  return (uint8_t)(MH_SPI_DATA(base) & 0xFFu);
}
