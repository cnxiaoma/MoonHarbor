/* MoonHarbor — GD32VF103 minimal register definitions.
 *
 * Target: GigaDevice GD32VF103CBT6 (Sipeed Longan Nano), Nuclei BumbleBee N200
 * core, RV32IMAC, 128 KB Flash @ 0x08000000, 32 KB SRAM @ 0x20000000.
 *
 * Every address below is cross-checked against the vendor header
 * gd32vf103.h / gd32vf103_{rcu,gpio,usart,timer,spi}.h from the GigaDevice
 * GD32VF103 standard peripheral library (Apache-2.0) and the GD32VF103 User
 * Manual. We deliberately vendor only the registers this project touches
 * instead of pulling in the whole SDK.
 */
#ifndef MOONHARBOR_GD32VF103_H
#define MOONHARBOR_GD32VF103_H

#include <stdint.h>

/* ------------------------------------------------------------------ buses */
#define MH_APB1_BASE 0x40000000u
#define MH_APB2_BASE 0x40010000u
#define MH_AHB1_BASE 0x40018000u

/* ------------------------------------------------------------ peripherals */
#define MH_RCU_BASE   (MH_AHB1_BASE + 0x9000u) /* 0x40021000 */
#define MH_AFIO_BASE  (MH_APB2_BASE + 0x0000u) /* 0x40010000 */
#define MH_GPIO_BASE  (MH_APB2_BASE + 0x0800u) /* 0x40010800 */
#define MH_USART_BASE (MH_APB1_BASE + 0x4400u) /* 0x40004400 */
#define MH_TIMER_BASE (MH_APB1_BASE + 0x0000u) /* 0x40000000 */
#define MH_SPI_BASE   (MH_APB1_BASE + 0x3800u) /* 0x40003800 */

#define MH_GPIOA (MH_GPIO_BASE + 0x0000u) /* 0x40010800 */
#define MH_GPIOB (MH_GPIO_BASE + 0x0400u) /* 0x40010C00 */
#define MH_GPIOC (MH_GPIO_BASE + 0x0800u) /* 0x40011000 */
#define MH_GPIOD (MH_GPIO_BASE + 0x0C00u)
#define MH_GPIOE (MH_GPIO_BASE + 0x1000u)

/* USART0 lives on APB2 (hence RCU_APB2EN_USART0EN), the rest on APB1. */
#define MH_USART0 (MH_USART_BASE + 0xF400u) /* 0x40013800 */
#define MH_USART1 (MH_USART_BASE + 0x0000u) /* 0x40004400 */
#define MH_USART2 (MH_USART_BASE + 0x0400u) /* 0x40004800 */
#define MH_UART3  (MH_USART_BASE + 0x0800u)
#define MH_UART4  (MH_USART_BASE + 0x0C00u)

#define MH_TIMER0 (MH_TIMER_BASE + 0x12C00u) /* 0x40012C00, on APB2 */
#define MH_TIMER1 (MH_TIMER_BASE + 0x0000u)
#define MH_TIMER2 (MH_TIMER_BASE + 0x0400u)
#define MH_TIMER3 (MH_TIMER_BASE + 0x0800u)
#define MH_TIMER4 (MH_TIMER_BASE + 0x0C00u)
#define MH_TIMER5 (MH_TIMER_BASE + 0x1000u)
#define MH_TIMER6 (MH_TIMER_BASE + 0x1400u)

#define MH_SPI0 (MH_SPI_BASE + 0xF800u) /* 0x40013000, on APB2 */
#define MH_SPI1 (MH_SPI_BASE + 0x0000u)
#define MH_SPI2 (MH_SPI_BASE + 0x0400u)
/* --------------------------------------------------------------- QEMU build
 *
 * QEMU's virt board has no GD32 peripherals. The whole 0x40000000
 * peripheral window is redirected into a RAM-backed shadow inside the
 * board's main RAM, so the drivers themselves run unmodified: they still
 * compute the same register offsets and the same bit positions, they just
 * land in RAM.
 *
 * The shadow is only meaningful for registers the driver writes directly
 * (GPIO_CTL0/CTL1, GPIO_BOP, GPIO_BC, the TIMER registers). It is a plain
 * memory region, so the bit-operation registers do not accumulate the way
 * the real silicon does.
 *
 * Rule: a register that takes a base address (GPIO_CTL0(base) and friends)
 * expects the base to be redirected by the driver, a register with a fixed
 * address (the RCU) is redirected by the macro itself.
 */
#ifdef MH_QEMU
#define MH_PERIPH_WINDOW_BASE 0x40000000u
#define MH_PERIPH_SHADOW_BASE 0x80200000u

static inline uint32_t mh_periph_base(uint32_t addr) {
  return MH_PERIPH_SHADOW_BASE + (addr - MH_PERIPH_WINDOW_BASE);
}
#else
static inline uint32_t mh_periph_base(uint32_t addr) { return addr; }
#endif

/* --------------------------------------------------------------- RCU regs */
#define MH_RCU_CTL   (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x00u))
#define MH_RCU_CFG0  (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x04u))
#define MH_RCU_INT   (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x08u))
#define MH_RCU_APB2RST (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x0Cu))
#define MH_RCU_APB1RST (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x10u))
#define MH_RCU_APB2EN (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x18u))
#define MH_RCU_APB1EN (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x1Cu))
#define MH_RCU_CFG1  (*(volatile uint32_t *)mh_periph_base(MH_RCU_BASE + 0x2Cu))

#define MH_BIT(n) (1u << (n))

#define MH_RCU_CTL_IRC8MEN  MH_BIT(0)
#define MH_RCU_CTL_IRC8MSTB MH_BIT(1)
#define MH_RCU_CTL_HXTALEN  MH_BIT(16)
#define MH_RCU_CTL_HXTALSTB MH_BIT(17)
#define MH_RCU_CTL_HXTALBPS MH_BIT(18)
#define MH_RCU_CTL_CKMEN    MH_BIT(19)
#define MH_RCU_CTL_PLLEN    MH_BIT(24)
#define MH_RCU_CTL_PLLSTB   MH_BIT(25)
#define MH_RCU_CTL_PLL1EN   MH_BIT(26)
#define MH_RCU_CTL_PLL1STB  MH_BIT(27)
#define MH_RCU_CTL_PLL2EN   MH_BIT(28)
#define MH_RCU_CTL_PLL2STB  MH_BIT(29)

#define MH_RCU_CFG0_SCS     (0x3u << 0)
#define MH_RCU_CFG0_SCSS    (0x3u << 2)
#define MH_RCU_CFG0_AHBPSC  (0xFu << 4)
#define MH_RCU_CFG0_APB1PSC (0x7u << 8)
#define MH_RCU_CFG0_APB2PSC (0x7u << 11)
#define MH_RCU_CFG0_PLLSEL  MH_BIT(16)
#define MH_RCU_CFG0_PLLMF   (0xFu << 18)
#define MH_RCU_CFG0_PLLMF_4 MH_BIT(29)

#define MH_RCU_CFG1_PREDV0    (0xFu << 0)
#define MH_RCU_CFG1_PREDV1    (0xFu << 4)
#define MH_RCU_CFG1_PLL1MF    (0xFu << 8)
#define MH_RCU_CFG1_PLL2MF    (0xFu << 12)
#define MH_RCU_CFG1_PREDV0SEL MH_BIT(16)

/* Clock tree selectors */
#define MH_SCSS_PLL    (0x2u << 2)
#define MH_SCS_PLL     (0x2u << 0)
#define MH_AHB_DIV1    (0x0u << 4)
#define MH_APB1_DIV2   (0x4u << 8)
#define MH_APB2_DIV1   (0x0u << 11)
#define MH_PLL_SRC_HXTAL MH_RCU_CFG0_PLLSEL
#define MH_PLL_MUL27   (MH_RCU_CFG0_PLLMF_4 | (0xAu << 18))
#define MH_PREDV0_SRC_HXTAL 0u
#define MH_PREDV0_DIV2 (0x1u << 0)
#define MH_PREDV1_DIV2 (0x1u << 4)
#define MH_PLL1_MUL20  (0xFu << 8)
#define MH_PLL2_MUL20  (0xFu << 12)

/* Peripheral clock enables */
#define MH_RCU_APB2EN_AFEN    MH_BIT(0)
#define MH_RCU_APB2EN_PAEN    MH_BIT(2)
#define MH_RCU_APB2EN_PBEN    MH_BIT(3)
#define MH_RCU_APB2EN_PCEN    MH_BIT(4)
#define MH_RCU_APB2EN_PDEN    MH_BIT(5)
#define MH_RCU_APB2EN_PEEN    MH_BIT(6)
#define MH_RCU_APB2EN_TIMER0EN MH_BIT(11)
#define MH_RCU_APB2EN_SPI0EN  MH_BIT(12)
#define MH_RCU_APB2EN_USART0EN MH_BIT(14)
#define MH_RCU_APB1EN_TIMER1EN MH_BIT(0)
#define MH_RCU_APB1EN_TIMER2EN MH_BIT(1)
#define MH_RCU_APB1EN_TIMER3EN MH_BIT(2)
#define MH_RCU_APB1EN_SPI1EN   MH_BIT(14)
#define MH_RCU_APB1EN_USART1EN MH_BIT(17)

/* Peripheral resets (RCU_APB2RST). */
#define MH_RCU_APB2RST_AFRST   MH_BIT(0)
#define MH_RCU_APB2RST_SPI0RST MH_BIT(12)

/* --------------------------------------------------------------- GPIO regs */
#define MH_GPIO_CTL0(base)  (*(volatile uint32_t *)((base) + 0x00u))
#define MH_GPIO_CTL1(base)  (*(volatile uint32_t *)((base) + 0x04u))
#define MH_GPIO_ISTAT(base) (*(volatile uint32_t *)((base) + 0x08u))
#define MH_GPIO_OCTL(base)  (*(volatile uint32_t *)((base) + 0x0Cu))
#define MH_GPIO_BOP(base)   (*(volatile uint32_t *)((base) + 0x10u))
#define MH_GPIO_BC(base)    (*(volatile uint32_t *)((base) + 0x14u))
#define MH_GPIO_LOCK(base)  (*(volatile uint32_t *)((base) + 0x18u))

/* Per-pin 4-bit nibble in GPIO_CTL0/CTL1. The vendor library encodes
 * mode + alternate-function selection + speed inside those 4 bits; the
 * numeric values below are the ones the GigaDevice SDK writes. */
#define MH_GPIO_MODE_AIN         0x00u
#define MH_GPIO_MODE_IN_FLOATING 0x04u
#define MH_GPIO_MODE_OUT_PP      0x10u
#define MH_GPIO_MODE_OUT_OD      0x14u
#define MH_GPIO_MODE_AF_PP       0x18u
#define MH_GPIO_MODE_AF_OD       0x1Cu
#define MH_GPIO_MODE_IPD         0x28u
#define MH_GPIO_MODE_IPU         0x48u
#define MH_GPIO_OSPEED_10MHZ     0x01u
#define MH_GPIO_OSPEED_2MHZ      0x02u
#define MH_GPIO_OSPEED_50MHZ     0x03u

/* Final per-pin nibble = (mode & 0x0F) | speed. */
#define MH_GPIO_NIBBLE(mode, speed) (((mode) & 0x0Fu) | ((mode) & 0x10u ? (speed) : 0u))

/* -------------------------------------------------------------- USART regs */
#define MH_USART_STAT(base) (*(volatile uint32_t *)((base) + 0x00u))
#define MH_USART_DATA(base) (*(volatile uint32_t *)((base) + 0x04u))
#define MH_USART_BAUD(base) (*(volatile uint32_t *)((base) + 0x08u))
#define MH_USART_CTL0(base) (*(volatile uint32_t *)((base) + 0x0Cu))
#define MH_USART_CTL1(base) (*(volatile uint32_t *)((base) + 0x10u))
#define MH_USART_CTL2(base) (*(volatile uint32_t *)((base) + 0x14u))
#define MH_USART_GP(base)   (*(volatile uint32_t *)((base) + 0x18u))

#define MH_USART_STAT_TBE  MH_BIT(7)
#define MH_USART_STAT_TC   MH_BIT(6)
#define MH_USART_STAT_RBNE MH_BIT(5)

#define MH_USART_CTL0_SBKCMD MH_BIT(0)
#define MH_USART_CTL0_REN    MH_BIT(2)
#define MH_USART_CTL0_TEN    MH_BIT(3)
#define MH_USART_CTL0_PM     MH_BIT(9)  /* parity mode: 0 = even, 1 = odd */
#define MH_USART_CTL0_PCEN   MH_BIT(10) /* parity check enable */
#define MH_USART_CTL0_WL     MH_BIT(12) /* word length: 1 = 9 bits, 0 = 8 */
#define MH_USART_CTL0_UEN    MH_BIT(13)
#define MH_USART_CTL0_OVSM   MH_BIT(15)

#define MH_USART_CTL1_STB    (0x3u << 12) /* stop bits: 00 = 1 bit */
#define MH_USART_CTL1_STB_1  (0x0u << 12)
#define MH_USART_CTL1_STB_2  (0x1u << 12)

/* Parity encodings shared with the HAL layer (hal/gd32vf103/uart.mbt maps
 * the logical Parity enum onto exactly these values). */
#define MH_UART_PARITY_NONE 0u
#define MH_UART_PARITY_EVEN 1u
#define MH_UART_PARITY_ODD  2u

/* -------------------------------------------------------------- SPI regs */
#define MH_SPI_CTL0(base) (*(volatile uint32_t *)((base) + 0x00u))
#define MH_SPI_CTL1(base) (*(volatile uint32_t *)((base) + 0x04u))
#define MH_SPI_STAT(base) (*(volatile uint32_t *)((base) + 0x08u))
#define MH_SPI_DATA(base) (*(volatile uint32_t *)((base) + 0x0Cu))

#define MH_SPI_CTL0_CKPH    MH_BIT(0)  /* clock phase: 1 = sample on the second edge */
#define MH_SPI_CTL0_CKPL    MH_BIT(1)  /* clock polarity: 1 = idle high */
#define MH_SPI_CTL0_MSTMOD  MH_BIT(2)  /* master mode */
#define MH_SPI_CTL0_PSC     (0x7u << 3) /* clock prescaler field */
#define MH_SPI_CTL0_SPIEN   MH_BIT(6)  /* SPI enable */
#define MH_SPI_CTL0_LF      MH_BIT(7)  /* LSB first */
#define MH_SPI_CTL0_SWNSS   MH_BIT(8)  /* NSS level in software mode */
#define MH_SPI_CTL0_SWNSSEN MH_BIT(9)  /* software NSS mode */
#define MH_SPI_CTL0_RO      MH_BIT(10) /* receive only */
#define MH_SPI_CTL0_FF16    MH_BIT(11) /* 16 bit frames */

#define MH_SPI_CTL1_NSSDRV MH_BIT(2) /* drive the NSS output */
#define MH_SPI_CTL1_NSSP   MH_BIT(3) /* NSS pulse mode */
#define MH_SPI_CTL1_TMOD   MH_BIT(4) /* TI mode */

#define MH_SPI_STAT_RBNE  MH_BIT(0) /* receive buffer not empty */
#define MH_SPI_STAT_TBE   MH_BIT(1) /* transmit buffer empty */
#define MH_SPI_STAT_TRANS MH_BIT(7) /* transmission in progress */
#define MH_SPI_STAT_FERR  MH_BIT(8) /* frame error */

/* The mode bits handed over by the HAL layer: bit 0 is CKPH (CPHA),
 * bit 1 is CKPL (CPOL). */
#define MH_SPI_MODE_CKPH MH_BIT(0)
#define MH_SPI_MODE_CKPL MH_BIT(1)

/* The clock prescaler field picks a power of two: field 0 divides by 2,
 * field 7 divides by 256. So f_sck = f_pclk / 2^(field + 1). */
#define MH_SPI_PSC_MAX 7u

/* -------------------------------------------------------------- TIMER regs */
#define MH_TIMER_CTL0(base)    (*(volatile uint32_t *)((base) + 0x00u))
#define MH_TIMER_CTL1(base)    (*(volatile uint32_t *)((base) + 0x04u))
#define MH_TIMER_SMCFG(base)   (*(volatile uint32_t *)((base) + 0x08u))
#define MH_TIMER_DMAINTEN(base) (*(volatile uint32_t *)((base) + 0x0Cu))
#define MH_TIMER_INTF(base)    (*(volatile uint32_t *)((base) + 0x10u))
#define MH_TIMER_SWEVG(base)   (*(volatile uint32_t *)((base) + 0x14u))
#define MH_TIMER_CNT(base)     (*(volatile uint32_t *)((base) + 0x24u))
#define MH_TIMER_PSC(base)     (*(volatile uint32_t *)((base) + 0x28u))
#define MH_TIMER_CAR(base)     (*(volatile uint32_t *)((base) + 0x2Cu))

#define MH_TIMER_CTL0_CEN  MH_BIT(0) /* counter enable */
#define MH_TIMER_CTL0_SPM  MH_BIT(3) /* single pulse mode: stop after one period */
#define MH_TIMER_CTL0_ARSE MH_BIT(7) /* auto reload shadow enable */

#define MH_TIMER_DMAINTEN_UPIE MH_BIT(0) /* update interrupt enable */
#define MH_TIMER_INTF_UPIF    MH_BIT(0) /* update interrupt flag */
#define MH_TIMER_SWEVG_UPG    MH_BIT(0) /* software update event */

/* The counter and the auto reload register are 16 bit. */
#define MH_TIMER_MAX_TICKS 0x10000u

/* ------------------------------------------------------ board (Longan Nano) */
#define MH_LED_R_PORT MH_GPIOC
#define MH_LED_R_PIN  13u
#define MH_LED_G_PORT MH_GPIOA
#define MH_LED_G_PIN  1u
#define MH_LED_B_PORT MH_GPIOA
#define MH_LED_B_PIN  2u
/* The Longan Nano RGB LED is low-active: a low level lights the LED up. */

#define MH_USART_CONSOLE      MH_USART0
#define MH_USART_CONSOLE_TX   9u  /* PA9  */
#define MH_USART_CONSOLE_RX   10u /* PA10 */
#define MH_CONSOLE_BAUD       115200u

/* SPI0 is on APB2, so it runs at the full 108 MHz. */
#define MH_SPI0_BUS_HZ MH_APB2_CLK_HZ

/* Longan Nano: SPI0 is not remapped, it sits on the default pins
 * PA5 = SCK, PA6 = MISO, PA7 = MOSI. */
#define MH_SPI0_SCK_PORT  MH_GPIOA
#define MH_SPI0_SCK_PIN   5u
#define MH_SPI0_MISO_PORT MH_GPIOA
#define MH_SPI0_MISO_PIN  6u
#define MH_SPI0_MOSI_PORT MH_GPIOA
#define MH_SPI0_MOSI_PIN  7u

/* The on-board LCD (ST7735S) is controlled over SPI0. Its chip select,
 * data/command and reset lines are plain GPIOs on port B. */
#define MH_LCD_CS_PORT  MH_GPIOB
#define MH_LCD_CS_PIN   2u
#define MH_LCD_DC_PORT  MH_GPIOB
#define MH_LCD_DC_PIN   0u
#define MH_LCD_RST_PORT MH_GPIOB
#define MH_LCD_RST_PIN  1u

#define MH_SYSCLK_HZ   108000000u
#define MH_HXTAL_HZ    8000000u
#define MH_APB1_CLK_HZ (MH_SYSCLK_HZ / 2u)
#define MH_APB2_CLK_HZ (MH_SYSCLK_HZ / 1u)

#endif /* MOONHARBOR_GD32VF103_H */
