#!/usr/bin/env bash
# MoonHarbor - run the firmware on QEMU's RISC-V `virt` board.
#
# QEMU has no GD32VF103, so this exercises the CPU side of the firmware:
# startup code, stack and .data/.bss setup, the freestanding runtime shim,
# the MoonBit entry path and the HAL dispatch. The peripheral window is
# redirected into a RAM shadow, so the GPIO driver runs unmodified too.
#
# The firmware parks itself in a wfi loop after main() returns, so QEMU is
# stopped by the timeout once the expected output has been produced.
#
# The UART receive path is exercised for real: a line is fed into QEMU's
# stdin and the firmware has to echo it back byte for byte. The input is
# delayed because QEMU's stdio chardev drops the very first byte it reads
# at startup (the guest has not initialised the 16550 yet at that point);
# sending the line once the firmware is in its echo window avoids that.
set -uo pipefail

ELF="${1:-_build/qemu/firmware.elf}"
TIMEOUT="${QEMU_TIMEOUT:-25}"
ECHO_LINE="${QEMU_ECHO_LINE:-MOONHARBOR}"
ECHO_DELAY="${QEMU_ECHO_DELAY:-5}"
OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT

if [ ! -f "$ELF" ]; then
  echo "qemu_test.sh: no such firmware: $ELF" >&2
  exit 1
fi

echo "qemu_test.sh: running $ELF (timeout ${TIMEOUT}s)"
(
  sleep "$ECHO_DELAY"
  printf '%s\n' "$ECHO_LINE"
) | timeout "$TIMEOUT" qemu-system-riscv32 \
  -machine virt \
  -m 16M \
  -nographic \
  -monitor none \
  -bios none \
  -kernel "$ELF" > "$OUT" 2>&1
rc=$?

echo "--- serial output ---"
cat "$OUT"
echo "---------------------"

if [ "$rc" -ne 0 ] && [ "$rc" -ne 124 ]; then
  echo "FAIL: qemu exited with $rc" >&2
  exit 1
fi

fail=0
expect() {
  local line="$1"
  local count="${2:-1}"
  local got
  got="$(grep -c -F -- "$line" "$OUT" || true)"
  if [ "$got" -lt "$count" ]; then
    echo "FAIL: expected '$line' at least $count time(s), found $got" >&2
    fail=1
  else
    echo "ok: '$line' x$got"
  fi
}

expect "Hello from MoonBit on GD32VF103"
expect "MoonHarbor M3: UART trait demo"
expect "LED chase round done" 3
expect "MoonHarbor M3: echo mode, send a line and press Enter"
# The echoed line proves the whole receive path: USART -> interrupt-free
# polling -> Uart trait -> write back out.
expect "$ECHO_LINE"
expect "UART echo finished"
expect "MoonHarbor M4 demo finished"

# The register report proves that the GPIO driver computed the right CTL
# nibbles and put them in the right register: 0x03 is push-pull at 50 MHz,
# PA1 sits in CTL0 nibble 1 (shift 4) and PA2 in nibble 2 (shift 8), PC13
# lives in CTL1 nibble 5 (shift 20).
#
# GPIOA also carries the SPI0 pins by now: PA5 = SCK and PA7 = MOSI are
# alternate function push-pull (nibble 0x0B), PA6 = MISO is a floating
# input (nibble 0x04). 0x00330 (the LEDs) plus 0xB000000 (PA5) plus
# 0x4000000 (PA6) plus 0xB0000000 (PA7) gives 0xB4B00330.
expect "GPIOA_CTL0=B4B00330"
expect "GPIOC_CTL1=00300000"
# The Longan Nano LED is low active: the demo ends with every LED off, which
# means the pins were last driven high - GPIO_BOP bit 13 for PC13 and bit 2
# for PA2. If the polarity mapping were inverted, these would read 0.
expect "GPIOC_BOP=00002000"
expect "GPIOA_BOP=00000004"

# The timer registers prove the period arithmetic: the prescaler divides
# 108 MHz by 10800 (a 10 kHz counter) and the auto reload value is one less
# than the number of ticks in 100 ms (1000 ticks -> 999).
expect "TIMER0_PSC=00002A2F"
expect "TIMER0_CAR=000003E7"
expect "TIMER0_DMAINTEN=00000001"
# QEMU has no ECLIC, so the update interrupt never fires there: the tick
# count stays at zero. The interrupt path itself needs real hardware.
expect "timer ticks:"
expect "timer elapsed ms:"

# The SPI demo proves the clock arithmetic: 13.5 MHz on a 108 MHz bus is
# exactly one of the eight prescaler steps (/8, field 2), and the driver
# reports the frequency it actually got.
expect "MoonHarbor M4: SPI0 trait demo"
expect "SPI0 psc field: 2"
expect "SPI0 sck hz: 13500000"
expect "SPI0 self test: 4 bytes on the wire"

# The SPI registers prove that the controller was programmed the way the
# HAL layer asked for. SPI_CTL0 = MSTMOD | SWNSS | SWNSSEN | SPIEN |
# CKPL | CKPH | PSC(2) = 0x00000357: master, software NSS, mode 3 and
# the /8 prescaler.
expect "SPI0_CTL0=00000357"
# The byte trace is the exact stream that went on the wire. The display
# driver is initialised first, so the trace starts with the ST7735S
# initialisation sequence: Sleep Out, Display Inversion On, Frame Rate
# Control, ... (byte for byte the same as the Sipeed reference driver).
expect "SPI0_TRACE=1121B1053A3AB2053A3AB3053A3A053A"

# The display driver drives three GPIOs on port B: DC = PB0, RST = PB1,
# CS = PB2. All three are configured as push-pull outputs (CTL nibble
# 0x03 for every pin).
expect "GPIOB_CTL0=00000333"
# The peripheral shadow is plain RAM, so the bit-operation registers only
# remember the *last* write instead of accumulating like the real silicon.
# The last pin the driver drives is the chip select, and it leaves it high.
expect "GPIOB_BOP=00000004"

# The display demo itself.
expect "MoonHarbor M4: ST7735S display demo"
expect "ST7735S: 160x80 initialised, 3 text lines drawn"

if [ "$fail" -ne 0 ]; then
  exit 1
fi

echo "PASS: firmware behaved as expected on QEMU"
