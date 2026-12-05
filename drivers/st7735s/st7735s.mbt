///| ST7735S 屏控芯片驱动。

///|

///|
/// 这一层只依赖 hal 的三个 trait：Spi 走数据线，GpioPin 走 CS / DC / RST，

///|

///| Delay 负责初始化序列里的等待。换一颗芯片只要换一个 backend，屏控协议本身

///|

///| 一个字都不用改 —— 这正是 MoonHarbor 想证明的事。

///|

///|
/// 协议细节照着 Sipeed Longan Nano 的官方驱动（Apache-2.0）实现，屏是

///|

///| ST7735S，160x80，18 位色。

///|

///|
/// ST7735S 的 GRAM 相对可见区有一个偏移：列 +1，行 +26。
pub const X_OFFSET : Int32 = 1

///|
pub const Y_OFFSET : Int32 = 26

///|

///|
/// 可见区宽度。
pub const WIDTH : Int32 = 160

///|

///|
/// 可见区高度。
pub const HEIGHT : Int32 = 80

///|

///|
/// 字模宽度：8 像素。
pub const FONT_WIDTH : Int32 = 8

///|

///|
/// 字模高度：16 像素。
pub const FONT_HEIGHT : Int32 = 16

///|
/// ST7735S 初始化序列。

///|

///|
/// 格式是「命令字节、参数个数、参数……」。0x00 是「延时 120 ms」的标记：

///|

///| Sleep Out 之后面板要等 120 ms 才 ready，而 0x00 不是合法的 ST7735S 命令，

///|

///|
/// 拿它当标记不会和真正的命令混淆。
const INIT_SEQUENCE : Bytes = b"\x11\x00\x00\x00\x21\x00\xb1\x03\x05\x3a\x3a\xb2\x03\x05\x3a\x3a\xb3\x06\x05\x3a\x3a\x05\x3a\x3a\xb4\x01\x03\xc0\x03\x62\x02\x04\xc1\x01\xc0\xc2\x02\x0d\x00\xc3\x02\x8d\x6a\xc4\x02\x8d\xee\xc5\x01\x0e\xe0\x10\x10\x0e\x02\x03\x0e\x07\x02\x07\x0a\x12\x27\x37\x00\x0d\x0e\x10\xe1\x10\x10\x0e\x03\x03\x0f\x06\x02\x08\x0a\x13\x26\x36\x00\x0d\x0e\x10\x3a\x01\x06\x36\x01\xa8\x29\x00"

///|

///| ST7735S 的屏控实例。

///|

///|
/// S 是 SPI，GpioPin 用来接 CS / DC / RST 三根线，D 负责延时。三个类型参数

///|

///|
/// 分开，是因为它们在不同的芯片上由不同的 backend 提供。
pub struct St7735s[S, P, D] {
  spi : S
  dc : P
  rst : P
  cs : P
  delay : D
}

///|

///|
/// 把 SPI、控制线和延时源拼成一个屏控实例。
pub fn[S, P, D] St7735s::St7735s(
  spi : S,
  dc : P,
  rst : P,
  cs : P,
  delay : D,
) -> St7735s[S, P, D] {
  St7735s::{ spi, dc, rst, cs, delay, }
}

///|

///|
/// 发一条不带参数的命令。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::command(
  self : St7735s[S, P, D],
  cmd : Byte,
) -> Unit {
  self.cs.set_low()
  self.dc.set_low()
  self.spi.write_byte(cmd)
  self.dc.set_high()
  self.cs.set_high()
}

///|

///|
/// 发一条命令和四个参数（列地址 0x2A、行地址 0x2B 都是这种形状）。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::command4(
  self : St7735s[S, P, D],
  cmd : Byte,
  a : Byte,
  b : Byte,
  c : Byte,
  d : Byte,
) -> Unit {
  self.cs.set_low()
  self.dc.set_low()
  self.spi.write_byte(cmd)
  self.dc.set_high()
  self.spi.write_byte(a)
  self.spi.write_byte(b)
  self.spi.write_byte(c)
  self.spi.write_byte(d)
  self.cs.set_high()
}

///|

///|
/// 写一段纯色像素（18 位色，一个像素三字节）。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::pixels(
  self : St7735s[S, P, D],
  count : Int32,
  rgb : Int32,
) -> Unit {
  self.cs.set_low()
  self.dc.set_high()
  let r = (rgb >> 16) & 0xFF
  let g = (rgb >> 8) & 0xFF
  let b = rgb & 0xFF
  let mut i = 0
  while i < count {
    self.spi.write_byte(r.to_byte())
    self.spi.write_byte(g.to_byte())
    self.spi.write_byte(b.to_byte())
    i = i + 1
  }
  self.cs.set_high()
}

///|

///|
/// 上电初始化：硬件复位、发送初始化序列、打开显示。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D : @hal.Delay] St7735s::setup(
  self : St7735s[S, P, D],
) -> Unit {
  self.dc.configure(@hal.PinMode::Output)
  self.rst.configure(@hal.PinMode::Output)
  self.cs.configure(@hal.PinMode::Output)
  self.cs.set_high()

  // 硬件复位：官方驱动用的是 25 ms / 250 ms / 25 ms 的时序。
  self.rst.set_high()
  self.delay.delay_ms(25)
  self.rst.set_low()
  self.delay.delay_ms(250)
  self.rst.set_high()
  self.delay.delay_ms(25)

  // 初始化序列。
  let mut pos = 0
  while pos < INIT_SEQUENCE.length() {
    let cmd = INIT_SEQUENCE.at(pos)
    let len = INIT_SEQUENCE.at(pos + 1).to_int()
    pos = pos + 2
    if cmd == b'\x00' {
      // Sleep Out 之后的等待。
      self.delay.delay_ms(120)
    } else {
      self.cs.set_low()
      self.dc.set_low()
      self.spi.write_byte(cmd)
      self.dc.set_high()
      let mut i = 0
      while i < len {
        self.spi.write_byte(INIT_SEQUENCE.at(pos + i))
        i = i + 1
      }
      pos = pos + len
      self.cs.set_high()
    }
  }
}

///|

///|
/// 用纯色填满一个矩形区域（可见区坐标，含端点）。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::fill(
  self : St7735s[S, P, D],
  x1 : Int32,
  x2 : Int32,
  y1 : Int32,
  y2 : Int32,
  rgb : Int32,
) -> Unit {
  self.command4(
    b'\x2A',
    b'\x00',
    (x1 + X_OFFSET).to_byte(),
    b'\x00',
    (x2 + X_OFFSET).to_byte(),
  )
  self.command4(
    b'\x2B',
    b'\x00',
    (y1 + Y_OFFSET).to_byte(),
    b'\x00',
    (y2 + Y_OFFSET).to_byte(),
  )
  self.command(b'\x2C')
  self.pixels((x2 - x1 + 1) * (y2 - y1 + 1), rgb)
}

///|

///|
/// 字符在字模表里的下标。字模表覆盖 ' ' 到 '~'，别的字符一律当成空格。
pub fn glyph_index(ch : Byte) -> Int32 {
  let code = ch.to_int()
  if code >= 32 && code <= 126 {
    code - 32
  } else {
    0
  }
}

///|

///|
/// 在 (x, y) 处画一个 8x16 的字符。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::draw_char(
  self : St7735s[S, P, D],
  x : Int32,
  y : Int32,
  ch : Byte,
  fg : Int32,
  bg : Int32,
) -> Unit {
  let index = glyph_index(ch)
  self.command4(
    b'\x2A',
    b'\x00',
    (x + X_OFFSET).to_byte(),
    b'\x00',
    (x + X_OFFSET + FONT_WIDTH - 1).to_byte(),
  )
  self.command4(
    b'\x2B',
    b'\x00',
    (y + Y_OFFSET).to_byte(),
    b'\x00',
    (y + Y_OFFSET + FONT_HEIGHT - 1).to_byte(),
  )
  self.command(b'\x2C')
  self.cs.set_low()
  self.dc.set_high()
  let mut row = 0
  while row < FONT_HEIGHT {
    let bits = FONT.at(index * FONT_HEIGHT + row)
    let mut col = 0
    while col < FONT_WIDTH {
      // 字节的 bit0 是这一行最左边的像素。
      let color = if (bits & (1 << col)) != 0 { fg } else { bg }
      self.spi.write_byte(((color >> 16) & 0xFF).to_byte())
      self.spi.write_byte(((color >> 8) & 0xFF).to_byte())
      self.spi.write_byte((color & 0xFF).to_byte())
      col = col + 1
    }
    row = row + 1
  }
  self.cs.set_high()
}

///|

///|
/// 在 (x, y) 处画一行文本（7 位 ASCII）。
pub fn[S : @hal.Spi, P : @hal.GpioPin, D] St7735s::draw_text(
  self : St7735s[S, P, D],
  x : Int32,
  y : Int32,
  text : String,
  fg : Int32,
  bg : Int32,
) -> Unit {
  let mut i = 0
  let mut cx = x
  while i < text.length() {
    let code = text.at(i).to_int()
    self.draw_char(cx, y, code.to_byte(), fg, bg)
    cx = cx + FONT_WIDTH
    i = i + 1
  }
}
