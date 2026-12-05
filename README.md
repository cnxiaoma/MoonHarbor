# MoonHarbor

A unified hardware abstraction layer for the GigaDevice **GD32VF103** RISC-V MCU,
written in [MoonBit](https://www.moonbitlang.com).

The goal is *change the chip, not the application*: application code talks to
`GpioPin` / `Uart` / `Timer` / `Spi` traits, and a per-chip port implements
them. The architecture is deliberately open to more MCUs - CH32 and other
GD32V families are expected to follow.

> **Status: M1 (bare-metal foundation) in progress.**
> The toolchain, linker script, startup code and a freestanding runtime are
> working and the firmware cross-compiles cleanly. GPIO / UART / Timer / SPI
> traits land in M2-M4.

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
make size           # flash/RAM budget
make flash          # upload over USB DFU (see tools/flash.sh)
```

The first time you flash a board, hold **BOOT0** while plugging in USB so the
chip enumerates as *"GD32 DFU"*, then release it and run `make flash`.

Expected serial output at 115200 8-N-1:

```text
Hello from MoonBit on GD32VF103
```

## How the bare-metal build works

MoonBit's native backend is built for the host: it links the prebuilt
`libruntime.a` (x86-64 objects) and the host libc. Neither works on a
32 KB SRAM microcontroller, so this repository replaces them:

1. **`cmd/firmware/moon.pkg`** points the native backend at
   `tools/riscv-cc.sh` and passes the RISC-V target flags.
2. **`tools/riscv-cc.sh`** is a compiler wrapper. On the *link* step it
   drops `libruntime.a`, `libmoonbitrun.o`, `libbacktrace.a` and `-lm`,
   then links with our linker script, `-nostdlib -nostartfiles` and the
   bare-metal platform objects.
3. **`platform/src/runtime.c`** is a freestanding replacement for the
   MoonBit runtime: a bump allocator over a static SRAM arena, the console
   (`moonbit_println` -> USART0), and a panic handler.
4. **`platform/src/startup.S`** holds the Nuclei vector table and `_start`:
   it sets up `mtvec`/`mtvt`/`mtvt2`, `gp`, the stack, copies `.data`
   from flash and zeroes `.bss`.
5. **`platform/linker/gd32vf103.ld`** maps the image into the GD32VF103
   flash and SRAM.

### Constraints this implies

* **No garbage collector.** 32 KB of SRAM cannot host a tracing GC, so
  reference counting is a no-op and the heap is a bump allocator. MoonBit
  code in this project must avoid constructs that require collection.
* **No libc.** Only the handful of freestanding routines the generated C
  needs are provided (`memcpy`, `memset`, `malloc`, ...).
* **`println` works.** MoonBit strings are UTF-16 arrays; the runtime shim
  reads the array header for the length and encodes UTF-8 onto the console.

## Repository layout

```text
cmd/firmware/        the bare-metal firmware entry point (MoonBit)
hal/                 the chip-independent traits (M2+)
ports/gd32vf103/     the GD32VF103 implementation of those traits (M2+)
platform/
  include/           register definitions and the freestanding headers
  linker/            the GD32VF103 linker script
  src/               startup code, runtime shim, clock/UART/LED drivers
tools/               the compiler wrapper, the archiver, the flash script
```

## References

* GD32VF103 User Manual (RM0351)
* [GigaDevice GD32VF103 standard peripheral library](https://github.com/GigaDevice/GD32VF103_standard_peripheral)
* [Sipeed Longan Nano documentation](https://wiki.sipeed.com/hardware/en/board/longan_nano.html)
* [morning-start/agent-plugins](https://github.com/morning-start/agent-plugins) - the flowstate
  development workflow this repository is managed with.
