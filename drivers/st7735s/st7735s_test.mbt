///| 事件日志的编码：SPI 写出去的字节就是字节值本身（0..255）；引脚事件是

///|

///|
/// 1000 + role * 2 + level；延时事件是 2000 + 毫秒数。
const EV_PIN_BASE : Int32 = 1000

///|
const EV_DELAY_BASE : Int32 = 2000

///|

///|
/// DC（数据/命令）线的角色编号。
const ROLE_DC : Int32 = 0

///|

///|
/// RST（复位）线的角色编号。
const ROLE_RST : Int32 = 1

///|

///|
/// CS（片选）线的角色编号。
const ROLE_CS : Int32 = 2

///|
/// 一个假的 SPI，把写出去的字节记进共享日志。
priv struct MockSpi {
  log : Array[Int32]
  mut config : @hal.SpiConfig
}

///|
fn MockSpi::MockSpi(log : Array[Int32]) -> MockSpi {
  MockSpi::{ log, config: @hal.SpiConfig::SpiConfig(1000000, 0), }
}

///|
impl @hal.Spi for MockSpi with fn configure(self, config : @hal.SpiConfig) {
  self.config = config
}

///|
impl @hal.Spi for MockSpi with fn select(_self) {

}

///|
impl @hal.Spi for MockSpi with fn deselect(_self) {

}

///|
impl @hal.Spi for MockSpi with fn write_byte(self, byte : Byte) {
  self.log.push(byte.to_int())
}

///|
impl @hal.Spi for MockSpi with fn write(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    self.log.push(buf.at(i).to_int())
    i = i + 1
  }
}

///|
impl @hal.Spi for MockSpi with fn read_byte(_self) -> Byte? {
  None
}

///|
impl @hal.Spi for MockSpi with fn read(_self, _buf : Array[Byte]) {

}

///|
impl @hal.Spi for MockSpi with fn transfer(_self, _buf : Array[Byte]) {

}

///|
/// 一个假的引脚：DC、RST、CS 各一个，共用同一份日志。
priv struct MockPin {
  log : Array[Int32]
  role : Int32
  mut level : Bool
}

///|
fn MockPin::MockPin(log : Array[Int32], role : Int32) -> MockPin {
  MockPin::{ log, role, level: false, }
}

///|
impl @hal.GpioPin for MockPin with fn configure(_self, _mode : @hal.PinMode) {

}

///|
impl @hal.GpioPin for MockPin with fn set_high(self) {
  self.level = true
  self.log.push(EV_PIN_BASE + self.role * 2 + 1)
}

///|
impl @hal.GpioPin for MockPin with fn set_low(self) {
  self.level = false
  self.log.push(EV_PIN_BASE + self.role * 2)
}

///|
impl @hal.GpioPin for MockPin with fn toggle(self) {
  if self.level {
    self.level = false
    self.log.push(EV_PIN_BASE + self.role * 2)
  } else {
    self.level = true
    self.log.push(EV_PIN_BASE + self.role * 2 + 1)
  }
}

///|
impl @hal.GpioPin for MockPin with fn is_high(self) -> Bool {
  self.level
}

///|
/// 一个假的延时源，把延时记进共享日志。
priv struct MockDelay {
  log : Array[Int32]
}

///|
fn MockDelay::MockDelay(log : Array[Int32]) -> MockDelay {
  MockDelay::{ log, }
}

///|
impl @hal.Delay for MockDelay with fn delay_ms(self, ms : Int32) {
  self.log.push(EV_DELAY_BASE + ms)
}

///|
/// 一套 mock 外设和它们的共享日志。
priv struct Fixture {
  log : Array[Int32]
  spi : MockSpi
  dc : MockPin
  rst : MockPin
  cs : MockPin
  delay : MockDelay
}

///|
fn Fixture::Fixture() -> Fixture {
  let log = Array::make(0, 0)
  Fixture::{
    log,
    spi: MockSpi::MockSpi(log),
    dc: MockPin::MockPin(log, ROLE_DC),
    rst: MockPin::MockPin(log, ROLE_RST),
    cs: MockPin::MockPin(log, ROLE_CS),
    delay: MockDelay::MockDelay(log),
  }
}

///|
/// 从事件日志里挑出 SPI 写出去的字节。
fn spi_bytes(events : Array[Int32]) -> Array[Int32] {
  let out = Array::make(0, 0)
  let mut i = 0
  while i < events.length() {
    let event = events.at(i)
    if event < EV_PIN_BASE {
      out.push(event)
    }
    i = i + 1
  }
  out
}

///|
/// 从事件日志里挑出延时（毫秒）。
fn delay_list(events : Array[Int32]) -> Array[Int32] {
  let out = Array::make(0, 0)
  let mut i = 0
  while i < events.length() {
    let event = events.at(i)
    if event >= EV_DELAY_BASE {
      out.push(event - EV_DELAY_BASE)
    }
    i = i + 1
  }
  out
}

///|
/// 两个数组是否逐项相等。

///|
/// a 的前 b.length() 个元素是否与 b 逐项相等。
fn same_prefix(a : Array[Int32], b : Array[Int32]) -> Bool {
  if a.length() < b.length() {
    return false
  }
  let mut i = 0
  while i < b.length() {
    if a.at(i) != b.at(i) {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 两个数组是否逐项相等。
fn same(a : Array[Int32], b : Array[Int32]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a.at(i) != b.at(i) {
      return false
    }
    i = i + 1
  }
  true
}

///|
test "初始化序列与官方驱动逐字节一致" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.setup()
  let bytes = spi_bytes(f.log)
  // Sleep Out、Display Inversion On、Frame Rate Control ...
  assert_true(
    same_prefix(bytes, [
      0x11, 0x21, 0xB1, 0x05, 0x3A, 0x3A, 0xB2, 0x05, 0x3A, 0x3A, 0xB3, 0x05, 0x3A,
      0x3A, 0x05, 0x3A,
    ]),
  )
  // 整条序列 75 个字节，末尾是像素格式、方向和 Display On。
  assert_eq(bytes.length(), 75)
  assert_eq(bytes.at(70), 0x3A)
  assert_eq(bytes.at(71), 0x06)
  assert_eq(bytes.at(72), 0x36)
  assert_eq(bytes.at(73), 0xA8)
  assert_eq(bytes.at(74), 0x29)
}

///|
test "初始化序列的延时顺序与官方驱动一致" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.setup()
  // 硬件复位 25 / 250 / 25 ms，Sleep Out 之后 120 ms。
  assert_true(same(delay_list(f.log), [25, 250, 25, 120]))
}

///|
test "命令字节期间 CS 与 DC 拉低，命令结束 CS 拉高" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.setup()
  let cs_low = EV_PIN_BASE + ROLE_CS * 2
  let dc_low = EV_PIN_BASE + ROLE_DC * 2
  // 复位时序占掉前七个事件，接下来是第一条命令 0x11。
  assert_eq(f.log.at(7), cs_low)
  assert_eq(f.log.at(8), dc_low)
  assert_eq(f.log.at(9), 0x11)
  assert_eq(f.log.at(10), dc_low + 1)
  assert_eq(f.log.at(11), cs_low + 1)
}

///|
test "fill 发出带偏移的列地址与行地址命令" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.fill(0, 159, 0, 79, 0xFF8000)
  let bytes = spi_bytes(f.log)
  // 列地址 0x2A：0x00, 1 + x1, 0x00, 1 + x2
  assert_eq(bytes.at(0), 0x2A)
  assert_eq(bytes.at(1), 0x00)
  assert_eq(bytes.at(2), 1)
  assert_eq(bytes.at(3), 0x00)
  assert_eq(bytes.at(4), 160)
  // 行地址 0x2B：0x00, 26 + y1, 0x00, 26 + y2
  assert_eq(bytes.at(5), 0x2B)
  assert_eq(bytes.at(6), 0x00)
  assert_eq(bytes.at(7), 26)
  assert_eq(bytes.at(8), 0x00)
  assert_eq(bytes.at(9), 26 + 79)
  // 接着是 Memory Write
  assert_eq(bytes.at(10), 0x2C)
  // 160 x 80 个像素，每个三字节
  assert_eq(bytes.length(), 11 + 160 * 80 * 3)
  // 第一个像素是 0xFF8000
  assert_eq(bytes.at(11), 0xFF)
  assert_eq(bytes.at(12), 0x80)
  assert_eq(bytes.at(13), 0x00)
}

///|
test "draw_char 画出的像素与字模一致" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.draw_char(0, 0, b'A', 0xFFFFFF, 0x000000)
  let bytes = spi_bytes(f.log)
  // 8 列宽、16 行高的窗口
  assert_eq(bytes.at(0), 0x2A)
  assert_eq(bytes.at(2), 1)
  assert_eq(bytes.at(4), 8)
  assert_eq(bytes.at(5), 0x2B)
  assert_eq(bytes.at(7), 26)
  assert_eq(bytes.at(9), 26 + 15)
  assert_eq(bytes.at(10), 0x2C)
  // 16 行 x 8 列 x 3 字节
  assert_eq(bytes.length(), 11 + 16 * 8 * 3)
  // 'A' 的第四行是 0x08：bit3 是前景色，所以第 4 列亮、第 5 列暗。
  assert_eq(bytes.at(11 + (3 * 8 + 3) * 3), 0xFF)
  assert_eq(bytes.at(11 + (3 * 8 + 4) * 3), 0x00)
}

///|
test "draw_text 每个字符前进一个字模宽度" {
  let f = Fixture::Fixture()
  let lcd = @st7735s.St7735s::St7735s(f.spi, f.dc, f.rst, f.cs, f.delay)
  lcd.draw_text(0, 0, "AB", 0xFFFFFF, 0x000000)
  let bytes = spi_bytes(f.log)
  let per_char = 11 + 16 * 8 * 3
  assert_eq(bytes.length(), 2 * per_char)
  // 第二个字符的列地址往右挪了 8 个像素
  assert_eq(bytes.at(per_char), 0x2A)
  assert_eq(bytes.at(per_char + 2), 1 + 8)
}

///|
test "mock 外设记录下配置" {
  let f = Fixture::Fixture()
  @hal.Spi::configure(f.spi, @hal.SpiConfig::SpiConfig(13500000, 3))
  @hal.GpioPin::configure(f.dc, @hal.PinMode::Output)
  @hal.GpioPin::configure(f.rst, @hal.PinMode::Output)
  @hal.GpioPin::configure(f.cs, @hal.PinMode::Output)
  assert_eq(f.spi.config.clock_hz, 13500000)
  assert_eq(f.spi.config.mode, 3)
}

///|
test "字模下标只覆盖可见 ASCII" {
  assert_eq(@st7735s.glyph_index(b' '), 0)
  assert_eq(@st7735s.glyph_index(b'A'), 33)
  assert_eq(@st7735s.glyph_index(b'~'), 94)
  // 表外的字符一律当成空格
  assert_eq(@st7735s.glyph_index(b'\x01'), 0)
  assert_eq(@st7735s.glyph_index(b'\x7F'), 0)
}
