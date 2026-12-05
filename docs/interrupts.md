# Interrupts on the GD32VF103

The GD32VF103 does not use the RISC-V standard interrupt architecture. Its
Nuclei BumbleBee N200 core has an **ECLIC** (Enhanced Core-Local Interrupt
Controller) instead of the CLINT + PLIC pair, and the interrupt entry works
differently enough that it is worth writing down.

This document describes exactly what MoonHarbor does, so that the part which
cannot be simulated can still be reviewed line by line.

## Why the standard path does not work

On a plain RISC-V core an interrupt goes to `mtvec`, and the software figures
out the cause from `mcause` and dispatches by itself. On the N200 in CLIC
mode:

- `mtvec` receives **exceptions** only, and its mode field selects the
  interrupt mode. MoonHarbor sets `mtvec[1:0] = 0b11`.
- `mtvt` is the base of the **interrupt vector table**. Each entry holds the
  address of one interrupt service routine.
- `mtvt2` is the entry point of the **non-vector** interrupt handling: every
  interrupt jumps here first. Bit 0 of `mtvt2` has to be set for the core to
  use it at all.

So the flow is: interrupt -> `mtvt2` -> `irq_entry` -> claim the pending
source -> jump to the matching vector table slot -> back to `irq_entry` ->
restore and `mret`.

## The vector table

`platform/src/startup.S` builds a table with the same layout as the GD32VF103
user manual:

| Slot | Content |
|---|---|
| 0 | reset (`j _start`) |
| 1..18 | machine level exceptions (mtip at 7, bwei at 17, pmovi at 18) |
| 19.. | external interrupts IRQ0 .. IRQ67 |

Every external interrupt handler is a **weak** alias of
`mh_default_irq_handler`, so an application can override exactly the one it
needs without touching the startup file.

The ECLIC source id of an external interrupt is its slot in this table:
IRQ25 (`TIMER0_UP`) sits at slot 44, which is why `MH_TIMER0_UP_IRQ` is 44.
This matches `TIMER0_UP_IRQn = 44` in the vendor's `IRQn_Type` enum.

## The interrupt entry

`irq_entry` in `platform/src/startup.S` follows the Nuclei reference
implementation (`entry.S` in the GD32VF103 demo) instruction for instruction:

```
    addi  sp, sp, -80          # 20 words: 17 registers + 3 pushed CSRs
    sw    ra,  0(sp)           # x1
    sw    t0,  4(sp)           # x4
    ...                        # x5..x7, x10..x17, x28..x31
    sw    s5, 64(sp)           # x31

    csrrwi zero, 0x7EE, 17     # PUSHMCAUSE -> sp + 17*4
    csrrwi zero, 0x7EF, 18     # PUSHMEPC   -> sp + 18*4
    csrrwi zero, 0x7EB, 19     # PUSHMSUBM  -> sp + 19*4

service_loop:
    csrrw  ra, 0x7ED, ra       # JALMNXTI: claim and jump
    csrc   0x300, 8            # mstatus.MIE = 0
    lw     t1, 76(sp); csrw 0x7C4, t1   # msubm
    lw     t1, 72(sp); csrw 0x341, t1   # mepc
    lw     t1, 68(sp); csrw 0x342, t1   # mcause
    ...                        # restore the 17 registers
    addi  sp, sp, 80
    mret
```

Two details are worth calling out:

**`jalmnxti` behaves like a jump-and-link.** The `csrrw ra, 0x7ED, ra`
instruction claims the highest priority pending source and jumps to
`mtvt + 4 * id`. The hardware stores the address of the instruction *itself*
into the link register, so the handler returns right back to `service_loop`,
the claim is retried, and a second pending interrupt is served without
another trip through `mtvt2`. That is the tail chaining the CLIC mode is
built for. If nothing is pending the instruction does nothing and execution
falls through to the restore sequence.

**The pushed CSRs use word offsets from `sp`.** The `uimm` of the
`csrrwi` instructions (17, 18, 19) is counted in words, which is why the
frame is 80 bytes: 17 saved registers in slots 0..16 and the three pushed
CSRs in slots 17..19.

## The ECLIC registers

The controller lives at `0xD2000000`, outside the `0x40000000` peripheral
window, so it is *not* covered by the QEMU shadow trick.

| Offset | Register |
|---|---|
| `0x0000` | `cliccfg` - number of level bits (`nlbits`) |
| `0x000B` | `mintthresh` - delivery threshold |
| `0x1000 + 4*i` | `eclicintip[i]` - pending |
| `0x1001 + 4*i` | `eclicintie[i]` - enable |
| `0x1002 + 4*i` | `eclicintattr[i]` - trigger and vector mode |
| `0x1003 + 4*i` | `eclicintctl[i]` - level and priority |

The control byte holds at most four significant bits: the top `nlbits` of
them are the interrupt level, the rest is the priority.

MoonHarbor uses **one level bit** (`nlbits = 1`) and puts the level in the
top bit with a priority of 0. The level is deliberately non zero: with
`nlbits = 0` the level is always 0 and the delivery of the source depends on
whether the core compares the level against `mintthresh` with `>` or with
`>=`. A level of 1 with a threshold of 0 works either way.

`mintthresh` is set to 0, so every enabled source is delivered to the core.

## The timer

TIMER0 counts at the full APB2 clock (108 MHz). MoonHarbor divides that by
10800, which leaves a **10 kHz** counter: one tick is 100 us, the resolution
is 1 ms and the longest period is 6553 ms, because the counter and the auto
reload register are both 16 bit.

| Register | Value | Meaning |
|---|---|---|
| `PSC` | 10799 | 108 MHz / 10800 = 10 kHz |
| `CAR` | period_ms * 10 - 1 | number of ticks per period |
| `DMAINTEN` | `UPIE` | update interrupt enabled |
| `INTF` | write `~UPIF` | clears the update flag (rc semantics) |

The update interrupt source is 44 (`TIMER0_UP`), and the service routine
`mh_irq_timer0_up` clears the flag, counts the tick and calls the callback
the HAL registered.

## Running MoonBit code from an interrupt

MoonBit's FFI callbacks are values of the builtin type `FuncRef[T]`, and a
`FuncRef` closure **must not capture anything** - the compiler rejects it
otherwise. A capture free closure is lowered to a plain C function pointer,
so the C side can call it directly.

The consequence for the HAL: the expiry callback cannot close over the
application object it notifies. It reaches application state through a
package level global instead:

```moonbit
let g_blinker : Ref[Blinker] = Ref({ ... })

fn on_timer_expire() -> Unit {
  let blinker = g_blinker.val
  blinker.on_expire()          // @hal.TimerExpiry
}

@gd32.set_timer_handler(() => { on_timer_expire() })
```

This is a property of the language, not of MoonHarbor, and it is why the
`@hal.TimerExpiry` receiver usually lives in a global.

## What is verified where

| Behaviour | QEMU | Real hardware |
|---|---|---|
| The timer registers get programmed (PSC, CAR, DMAINTEN) | yes | yes |
| The interrupt fires and the tick counter advances | no | yes |
| The expiry callback runs MoonBit code | no | yes |
| The ECLIC entry, the tail chaining, the nesting | no | yes |

QEMU's `virt` board has no ECLIC at all, so the interrupt path can only be
reviewed, not simulated. On real hardware the check is: the tick count has
to grow at the configured rate, and the LED has to blink at that rate.

## References

- GigaDevice GD32VF103 standard peripheral library (Apache-2.0):
  `gd32vf103_eclic.c`, `gd32vf103_timer.c`, `gd32vf103.h`
- Nuclei N200 reference `entry.S` and `start.S`
- Nuclei `n200_func.c` / `n200_eclic.h` for the ECLIC register encoding
