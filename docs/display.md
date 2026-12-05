# ST7735S display support

The Sipeed Longan Nano carries an **ST7735S** controller on a 160x80 18-bit
colour panel. This document explains how MoonHarbor drives it, and - more
importantly - how the display code stays independent of the MCU.

## The point of the design

`drivers/st7735s` knows the ST7735S *protocol* and nothing else. It talks
to the outside world through three traits from the `hal` package:

| Trait | Used for |
|---|---|
| `@hal.Spi` | the data line |
| `@hal.GpioPin` | chip select, data/command and reset |
| `@hal.Delay` | the waits in the initialisation sequence |

Nothing in that package mentions GD32, GD32VF103 or the Nuclei core. The
chip-specific half - which pin is wired to what, and how the clock is
configured - lives in `hal/gd32vf103` and in the application:

```moonbit
let dc = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 0)
let rst = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 1)
let cs = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 2)
let lcd = @st7735s.St7735s::St7735s(spi, dc, rst, cs, @gd32.Gd32Delay::Gd32Delay())
lcd.setup()
lcd.fill(0, 159, 0, 79, 0x000000)
lcd.draw_text(4, 12, "MoonHarbor", 0x00FFFF, 0x000000)
```

Porting to another MCU means writing a new backend that implements the same
three traits. The display code does not change.

## Wiring (Longan Nano)

| Signal | Pin | Direction |
|---|---|---|
| SCK | PA5 | SPI0 clock |
| MISO | PA6 | SPI0 MISO (unused by the panel) |
| MOSI | PA7 | SPI0 data |
| CS | PB2 | chip select (active low) |
| DC | PB0 | data / command |
| RST | PB1 | reset (active low) |

SPI0 runs in **mode 3** (CPOL=1, CPHA=1) at **13.5 MHz**, which is what the
Sipeed reference driver uses. On the 108 MHz APB2 bus that is the /8 step of
the SPI prescaler.

Note that the chip select of the panel is a plain GPIO, not the SPI NSS pin.
The SPI controller still runs in software NSS mode, but the physical CS line
is driven by `PB2`.

## Protocol notes

* The panel's GRAM is offset relative to the visible area: **columns start at
  x + 1, rows at y + 26**. `fill` and `draw_char` take visible
  coordinates and add the offset themselves.
* `0x3A` is set to `0x06`, i.e. **18 bit per pixel**, so one pixel is
  three bytes (R, G, B).
* The initialisation sequence is stored as a flat table in
  `drivers/st7735s/st7735s.mbt`: command byte, parameter count,
  parameters... The byte `0x00` is a "wait 120 ms" marker, because Sleep
  Out needs a settle time and `0x00` is not a valid ST7735S command.
* The hardware reset follows the reference timing: 25 ms high, 250 ms low,
  25 ms high.

## Font

The 8x16 bitmap font covers `' '` through `'~'`, 16 bytes per character,
row major, bit 0 being the leftmost pixel of the row. It is taken verbatim
from [sipeed/Longan_GD32VF_examples](https://github.com/sipeed/Longan_GD32VF_examples)
(Apache-2.0).

## What is verified where

The host test suite (`make test`) checks the protocol byte for byte against
the reference driver:

* the 75-byte initialisation sequence,
* the reset and Sleep Out delays (25 / 250 / 25 / 120 ms),
* the chip select and data/command line timing around a command,
* the column and row address commands including the GRAM offsets,
* the pixel stream produced for a glyph.

On QEMU the firmware's SPI byte trace is compared against the same
expectation, and the GPIO shadow shows that the three control lines were
configured as push-pull outputs.

**What QEMU cannot check:** QEMU has no SPI model and no display. The
physical panel, the real bus timing and the electrical behaviour of the
pins need the board - flash the firmware and look at the screen.
