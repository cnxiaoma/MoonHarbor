/* MoonHarbor — bare-metal platform API (C side). */
#ifndef MOONHARBOR_BARE_H
#define MOONHARBOR_BARE_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Bring the clocks up (108 MHz PLL from the 8 MHz HXTAL). */
void mh_system_init(void);

/* USART0 console on PA9/PA10 (Longan Nano USB-serial).
 *
 * The console base address is build dependent: the real firmware talks to
 * USART0 at 0x40013800, the QEMU build talks to the virt board's 16550 at
 * 0x10000000. The HAL asks for it instead of hard-coding it.
 *
 * mh_uart_read_byte() never blocks: it returns -1 when the receive buffer is
 * empty, which the HAL maps to None.
 * mh_uart_flush() waits until the last bit has left the shift register.
 */
uint32_t mh_uart_console_base(void);
void mh_uart_init(uint32_t baud);
void mh_uart_configure(uint32_t base, uint32_t baud, uint32_t data_bits,
                       uint32_t stop_bits, uint32_t parity);
void mh_uart_write_byte(uint8_t byte);
void mh_uart_write(const char *data, size_t len);
void mh_uart_puts(const char *s);
int32_t mh_uart_read_byte(void);
void mh_uart_flush(void);

/* General GPIO driver. `port` is a GPIO base address, `pin` is 0..15 and
 * `mode` is one of the MH_GPIO_MODE_* constants. The level arguments are
 * electrical levels: 1 drives the pin high, 0 drives it low. */
void mh_gpio_config(uint32_t port, uint32_t pin, uint32_t mode);
void mh_gpio_write(uint32_t port, uint32_t pin, int32_t level);
int32_t mh_gpio_read(uint32_t port, uint32_t pin);
void mh_gpio_toggle(uint32_t port, uint32_t pin);

/* On-board RGB LED (PC13 red, PA1 green, PA2 blue) - low active. */
void mh_led_init(void);
void mh_led_set(int r, int g, int b);

/* Milliseconds since boot, derived from the Nuclei mtime counter. */
uint32_t mh_millis(void);
void mh_delay_ms(uint32_t ms);

/* Called once the application returned from main(). */
void mh_platform_exit(void);

/* Halt forever (used by the panic handler). */
void mh_halt(void) __attribute__((noreturn));

#ifdef __cplusplus
}
#endif

#endif /* MOONHARBOR_BARE_H */
