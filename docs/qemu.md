# Running MoonHarbor on QEMU

QEMU gives you a RISC-V CPU to run the firmware on without any hardware.
This document explains how the MoonHarbor QEMU build works, how to use it, and
what it can and cannot prove.

## Why there is a QEMU build at all

QEMU does not model a GD32VF103. It has no flash at `0x08000000`, no SRAM at
`0x20000000` and no peripherals behind `0x40000000`. The Nuclei BumbleBee
core has machine CSRs (`mtvt`, `mtvt2`, `mmisc_ctl`) that a standard RISC-V
core does not implement at all.

Rather than emulating the chip, MoonHarbor keeps **one set of firmware
sources** and adapts the environment around them:

| | real firmware | QEMU build |
|---|---|---|
| Linker script | `platform/linker/gd32vf103.ld` | `platform/linker/gd32vf103-qemu.ld` |
| Code | flash @ `0x08000000` | RAM @ `0x80000000` |
| SRAM | `0x20000000`, 32 KB | `0x80100000`, 256 KB |
| GD32 peripherals | real silicon | RAM-backed shadow @ `0x80200000` |
| Console | USART0 on PA9/PA10 | the virt board's 16550 UART @ `0x10000000` |
| Time base | RCU clock tree + `rdcycle` | CLINT `mtime` @ `0x0200BFF8` |
| Nuclei-only CSRs | used | skipped (they would trap) |
| GPIO driver | `platform/src/gpio.c` | **the same file** |
| Application | `cmd/firmware` | **the same package** |

Only the environment changes. The startup code, the runtime shim, the HAL and
the application are compiled unchanged, which is exactly what makes the QEMU
run meaningful.

## Requirements

* `qemu-system-riscv32` — on Debian/Ubuntu: `apt install qemu-system-misc`
* the usual MoonHarbor toolchain (see the README)

## Quick start

```bash
make firmware-qemu   # build the QEMU variant
make run-qemu        # run it and check the serial output
```

`make run-qemu` prints the serial console, then the GPIO register contents the
firmware wrote, and finally checks both against the expected values:

```
Hello from MoonBit on GD32VF103
MoonHarbor M2: GPIO trait demo
LED chase round done
LED chase round done
LED chase round done
MoonHarbor M2 demo finished
[qemu] GPIOA_CTL0=00000330 GPIOA_CTL1=00000000 GPIOA_OCTL=00000000 GPIOA_BOP=00000004 GPIOA_BC=00000004
[qemu] GPIOC_CTL0=00000000 GPIOC_CTL1=00300000 GPIOC_OCTL=00000000 GPIOC_BOP=00002000 GPIOC_BC=00002000
PASS: firmware behaved as expected on QEMU
```

Those numbers are not decoration:

* `GPIOA_CTL0=00000330` — PA1 (nibble 1) and PA2 (nibble 2) are configured
  push-pull at 50 MHz, which is the `0x03` nibble, in the right nibble
  positions.
* `GPIOC_CTL1=00300000` — PC13 lives in `CTL1` nibble 5, i.e. shifted by 20.
* `GPIOC_BOP=00002000` — the Longan Nano LED is low active, so the demo ends
  with the pin driven **high** (LED off). If the polarity mapping in the
  backend were inverted, this would read `00000000` and the test would fail.

The firmware parks itself in a `wfi` loop once `main()` returns, so QEMU is
stopped by the timeout in `tools/qemu_test.sh`. That is expected, not a
failure.

## How the peripheral shadow works

The GD32 peripheral window starts at `0x40000000`. In the QEMU build every
access to it is redirected into a RAM region inside the board's main RAM:

```c
/* gd32vf103.h */
#define MH_PERIPH_WINDOW_BASE 0x40000000u
#define MH_PERIPH_SHADOW_BASE 0x80200000u

static inline uint32_t mh_periph_base(uint32_t addr) {
  return MH_PERIPH_SHADOW_BASE + (addr - MH_PERIPH_WINDOW_BASE);
}
```

The GPIO driver only ever touches the port base it is handed, so a single
`mh_periph_base()` call at the top of each driver function is enough to make
the real driver run against RAM:

```c
void mh_gpio_config(uint32_t port, uint32_t pin, uint32_t mode) {
  port = mh_periph_base(port);
  ...
}
```

Because the shadow is ordinary RAM, the register values the driver wrote
can be read back after the run — which is what turns "the firmware did not
crash" into "the driver computed exactly the right bits".

The timer works the same way: TIMER0 lives at `0x40012C00`, so its shadow
is at `0x80212C00` and the report at the end of the run prints `PSC`,
`CAR` and `DMAINTEN`. Those three values pin down the period arithmetic —
the prescaler that divides 108 MHz down to 10 kHz and the auto reload value
that encodes the period — so a mistake in the timer setup shows up as a
failed assertion instead of as "nothing happened".

Note the limits of the shadow: it is plain memory, not a register model. The
GD32 bit-operation registers (`GPIO_BOP`, `GPIO_BC`) do not accumulate the
way the real silicon does, so the shadow shows the **last** value written
rather than the resulting output state. `GPIO_CTL0` / `GPIO_CTL1` are written
with read-modify-write and therefore hold the true accumulated value.

### Proving that nothing escapes the shadow

QEMU logs accesses to unmapped memory with `-d guest_errors`. Run the firmware
that way and the log stays empty:

```bash
qemu-system-riscv32 -machine virt -m 16M -nographic -monitor none \
  -bios none -d guest_errors -D /tmp/guest_errors.log \
  -kernel _build/qemu/firmware.elf
```

An empty log proves that every GD32 peripheral access landed inside the
shadow instead of hitting an address the board does not have. If you ever see
entries there, a driver is touching a register outside the window that was
redirected.

## Running QEMU by hand

The test script runs exactly this:

```bash
qemu-system-riscv32 \
  -machine virt \        # generic RISC-V board
  -m 16M \               # 16 MB of RAM at 0x80000000
  -nographic \           # serial on stdout, no window
  -monitor none \        # no monitor multiplexed into the serial line
  -bios none \           # no OpenSBI: we enter the firmware directly
  -kernel _build/qemu/firmware.elf
```

`-bios none` matters: without it QEMU loads OpenSBI first, and the firmware
would have to be a Linux-style payload instead of a bare-metal image.

### Inspecting the shadow from the monitor

Drop `-monitor none` and give the monitor its own stdio (the serial port has
to go somewhere else, otherwise QEMU refuses the setup):

```bash
qemu-system-riscv32 -machine virt -m 16M -display none \
  -monitor stdio -serial null -bios none -kernel _build/qemu/firmware.elf
```

Then, at the `(qemu)` prompt:

```
(qemu) xp/4wx 0x80210800
0000000080210800: 0x00000330 0x00000000 0x00000000 0x00000000
```

`0x80210800` is the shadowed `GPIOA_CTL0`; the first word is `0x00000330`,
the same value the firmware printed itself — an independent confirmation from
outside the guest.

### Tracing execution

```bash
qemu-system-riscv32 -machine virt -m 16M -nographic -monitor none \
  -bios none -d in_asm -D /tmp/trace.log -kernel _build/qemu/firmware.elf
```

writes every executed instruction to `/tmp/trace.log`. The trace starts at
`0x1000` — that is QEMU's built-in reset stub, not our code; our reset vector
sits at `0x80000000` and the entry point a bit further in (check it with
`readelf -h _build/qemu/firmware.elf`).

Other useful flags: `-d int` (trap and interrupt trace), `-d guest_errors`
(unmapped accesses), `-d unimp` (unimplemented device accesses).

### Debugging with GDB

```bash
qemu-system-riscv32 -machine virt -m 16M -nographic -monitor none \
  -bios none -S -s -kernel _build/qemu/firmware.elf
```

waits for a debugger on `localhost:1234`. Attach with a RISC-V aware gdb:

```bash
riscv64-unknown-elf-gdb _build/qemu/firmware.elf
(gdb) target remote :1234
(gdb) break _start
(gdb) continue
```

The sandbox image this project is developed in does not ship a gdb, so
install `gdb-multiarch` if you want to use this.

## What QEMU can and cannot tell you

| | verified on QEMU | still needs the board |
|---|---|---|
| Startup code, stack, `.data`/`.bss` setup | yes | |
| Freestanding runtime shim, `println` path | yes | |
| MoonBit entry and the HAL dispatch | yes | |
| GPIO driver bit math and register offsets | yes | |
| USART0 baud rate and timing | | yes |
| RCU clock tree (HXTAL → PLL → 108 MHz) | | yes |
| Electrical behaviour of the pins | | yes |
| TIMER0 register programming (prescaler, auto reload) | yes | |
| ECLIC interrupts: the entry, the claim, the callback | | yes |

In short: QEMU proves the CPU side. The silicon side is still the board's
job.

## Using it in CI

The QEMU run needs no hardware, so it makes a good pull-request gate:

```yaml
- name: Run the firmware on QEMU
  run: make run-qemu
```

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| No serial output at all | wrong build | `make firmware-qemu`, not `make firmware` |
| `qemu: cannot use stdio by multiple character devices` | `-nographic` and `-monitor stdio` both claim stdio | use `-display none -serial null` with the monitor |
| Firmware hangs with no output | a trap before the console is up | check `mh_trap_cause` / `mh_trap_epc`, or run with `-d int` |
| `Illegal instruction` right at the start | a Nuclei-only CSR is still being written | it must be inside `#ifndef MH_QEMU` in `startup.S` |
| Firmware exits immediately | `-bios none` missing, so OpenSBI ran instead | add `-bios none` |
| The tick count stays at zero | QEMU has no ECLIC, so no interrupt can fire | expected; only the board can show the interrupt path |
