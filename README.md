# MoonHarbor

A unified hardware abstraction layer for the GigaDevice **GD32VF103** RISC-V MCU,
written in [MoonBit](https://www.moonbitlang.com).

The goal is *change the chip, not the application*: application code talks to
`GpioPin` / `Uart` / `Timer` / `Spi` traits, and a per-chip port implements
them. The architecture is deliberately open to more MCUs - CH32 and other
GD32V families are expected to follow.

> **Status: M1 (bare-metal foundation), M2 (HAL traits + GPIO), M3
> (UART + Timer with real interrupts) and M4 (SPI + ST7735S display) done.**
> The toolchain, linker script, startup code and a freestanding runtime are
> working and the firmware cross-compiles cleanly. The portable HAL layer
> (`GpioPin` / `Uart` / `Timer` / `Spi` / `Delay`) is defined, the
> GD32VF103 GPIO backend drives the on-board RGB LED, the UART backend echoes
> what it receives, the timer backend runs on the Nuclei ECLIC interrupt
> path, and the SPI backend drives SPI0 in all four clock modes.
> The ST7735S display driver sits *above* the HAL: it is written against the
> traits only, so it would run on any chip that implements them.
> 37 host-side unit tests cover the trait contract, the chip-specific bit
> math and the display protocol byte for byte.

## Target

| | |
|---|---|
| MCU | GD32VF103CBT6 (Sipeed **Longan Nano**) |
| Core | Nuclei BumbleBee N200, RV32IMAC, up to 108 MHz |
| Flash | 128 KB @ `0x08000000` |
| SRAM | 32 KB @ `0x20000000` |
| Interrupt controller | Nuclei **ECLIC** (not the standard CLINT) |
| Console | USART0, PA9 (TX) / PA10 (RX), 115200 8-N-1 |
| RGB LED | PC13 (red), PA1 (green), PA2 (blue) - **low active** |
| SPI0 | PA5 (SCK), PA6 (MISO), PA7 (MOSI), master, modes 0-3 |
| Display | ST7735S, 160x80, 18 bit colour, SPI0 mode 3 @ 13.5 MHz |
| Clock | 8 MHz HXTAL -> PLL x27 -> 108 MHz (AHB 108, APB1 54, APB2 108) |
| License | Apache-2.0 |

## Building

Requirements:

* MoonBit CLI `moon` (0.1.20261126 or newer)
* `riscv64-unknown-elf-gcc` **>= 10.2** (Debian: `gcc-riscv64-unknown-elf`)
* GNU make, `binutils-riscv64-unknown-elf`

```bash
make firmware       # debug build -> _build/firmware/firmware.{elf,bin}
make firmware-rel   # release build
make check          # MoonBit type check
make test           # host-side unit tests of the HAL packages
make size           # flash/RAM budget
make flash          # upload over USB DFU (see tools/flash.sh)
```

The first time you flash a board, hold **BOOT0** while plugging in USB so the
chip enumerates as *"GD32 DFU"*, then release it and run `make flash`.

Expected serial output at 115200 8-N-1:

```text
Hello from MoonBit on GD32VF103
```


### Running on QEMU

The firmware also builds for QEMU's RISC-V `virt` board, which needs no
hardware at all:

```bash
make firmware-qemu   # build the QEMU variant
make run-qemu        # run it and check the serial output
```

QEMU has no GD32VF103, so the build swaps three things: the linker script
follows the virt board's memory map, the console goes to the board's 16550
UART instead of USART0, and the time base comes from the CLINT instead of the
GD32 clock tree. The whole GD32 peripheral window is redirected into a
RAM-backed shadow, so the GPIO driver itself runs unmodified - and the test
asserts on the register values it wrote.

What QEMU cannot verify: the real USART0 timing, the RCU clock tree and the
electrical behaviour of the pins. Those still need the physical board.

**Full guide: [docs/qemu.md](docs/qemu.md)** — how the build works, how to run
QEMU by hand, how to inspect the peripheral shadow and what the assertions
mean.

### Display

The on-board ST7735S panel is driven by `drivers/st7735s`, a driver written
against the HAL traits only (`Spi`, `GpioPin`, `Delay`) — it never
mentions GD32, so porting it to another MCU means writing a new backend, not
touching the display code.

**Full guide: [docs/display.md](docs/display.md)** — the wiring, the protocol
details, the GRAM offsets and what the tests pin down.

### Verification status

| Check | How | Status |
|---|---|---|
| Cross-compiles for rv32imac/ilp32 | `make firmware` | ✅ reproducible from a clean tree (~5 s) |
| Image layout fits the part | `make size` | ✅ 23.0 KB of 128 KB flash, stack at the top of the 32 KB SRAM |
| Vector table at the reset address | `readelf -S` | ✅ `.init` at `0x08000000`, `j _start` in slot 0 |
| Self-contained binary | `nm -u` | ✅ no undefined symbols |
| HAL contracts hold | `make test` | ✅ 37 host-side unit tests, no hardware needed |
| Firmware runs on an emulated CPU | `make run-qemu` | ✅ console output and GPIO register contents checked |
| Output on the serial console | `make flash` + a board | ⏳ needs the physical board |
