///| 一个假的引脚，用来把 GpioPin 的行为契约固定下来。

///|

///| 真机上没法跑断言，但 trait 的语义（set_high 之后 is_high 必须为真、

///|
/// toggle 必须翻转）在任何实现上都应成立 —— 用 mock 就能在宿主上验证。
priv struct MockPin {
  mut level : Bool
  mut mode : @hal.PinMode
}

///|
fn MockPin::MockPin() -> MockPin {
  MockPin::{ level: false, mode: @hal.PinMode::Input, }
}

///|
impl @hal.GpioPin for MockPin with fn configure(self, mode : @hal.PinMode) {
  self.mode = mode
}

///|
impl @hal.GpioPin for MockPin with fn set_high(self) {
  self.level = true
}

///|
impl @hal.GpioPin for MockPin with fn set_low(self) {
  self.level = false
}

///|
impl @hal.GpioPin for MockPin with fn toggle(self) {
  self.level = !self.level
}

///|
impl @hal.GpioPin for MockPin with fn is_high(self) -> Bool {
  self.level
}

///|
test "mock: set_high / set_low 改变逻辑电平" {
  let p = MockPin::MockPin()
  assert_true(!@hal.GpioPin::is_high(p))
  @hal.GpioPin::set_high(p)
  assert_true(@hal.GpioPin::is_high(p))
  @hal.GpioPin::set_low(p)
  assert_true(!@hal.GpioPin::is_high(p))
}

///|
test "mock: toggle 翻转逻辑电平" {
  let p = MockPin::MockPin()
  @hal.GpioPin::toggle(p)
  assert_true(@hal.GpioPin::is_high(p))
  @hal.GpioPin::toggle(p)
  assert_true(!@hal.GpioPin::is_high(p))
}

///|
test "mock: configure 记录下模式" {
  let p = MockPin::MockPin()
  @hal.GpioPin::configure(p, @hal.PinMode::Output)
  assert_true(p.mode == @hal.PinMode::Output)
}

///|
test "配置结构体保留调用方给的参数" {
  let uart = @hal.UartConfig::UartConfig(115200, 8, 1, @hal.Parity::None)
  assert_eq(uart.baud, 115200)
  assert_eq(uart.data_bits, 8)
  assert_eq(uart.stop_bits, 1)
  assert_true(uart.parity == @hal.Parity::None)
  let timer = @hal.TimerConfig::TimerConfig(500, @hal.TimerMode::Periodic)
  assert_eq(timer.period_ms, 500)
  assert_true(timer.mode == @hal.TimerMode::Periodic)
  let spi = @hal.SpiConfig::SpiConfig(1000000, 0)
  assert_eq(spi.clock_hz, 1000000)
  assert_eq(spi.mode, 0)
}

///| 一个假的串口，用来把 Uart 的行为契约固定下来。

///|

///| 重点是「接收缓冲为空时返回 None，不阻塞等待」这条语义：真机上没有数据

///|

///|
/// 时读寄存器必须立刻返回，而不是把 CPU 卡在那里。
priv struct MockUart {
  mut config : @hal.UartConfig
  sent : Array[Byte]
  mut inbox : Array[Byte]
  mut inbox_pos : Int32
  mut flushed : Bool
}

///|
fn MockUart::MockUart() -> MockUart {
  MockUart::{
    config: @hal.UartConfig::UartConfig(115200, 8, 1, @hal.Parity::None),
    sent: Array::make(0, b'\x00'),
    inbox: Array::make(0, b'\x00'),
    inbox_pos: 0,
    flushed: false,
  }
}

///|
impl @hal.Uart for MockUart with fn configure(self, config : @hal.UartConfig) {
  self.config = config
}

///|
impl @hal.Uart for MockUart with fn write_byte(self, byte : Byte) {
  self.sent.push(byte)
}

///|
impl @hal.Uart for MockUart with fn write_bytes(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    self.sent.push(buf.at(i))
    i = i + 1
  }
}

///|
impl @hal.Uart for MockUart with fn read_byte(self) -> Byte? {
  if self.inbox_pos >= self.inbox.length() {
    None
  } else {
    let byte = self.inbox.at(self.inbox_pos)
    self.inbox_pos = self.inbox_pos + 1
    Some(byte)
  }
}

///|
impl @hal.Uart for MockUart with fn flush(self) {
  self.flushed = true
}

///|
/// 一个假的定时器，用来把 Timer 的行为契约固定下来。
priv struct MockTimer {
  mut config : @hal.TimerConfig
  mut running : Bool
  mut elapsed : Int32
}

///|
fn MockTimer::MockTimer() -> MockTimer {
  MockTimer::{
    config: @hal.TimerConfig::TimerConfig(0, @hal.TimerMode::Periodic),
    running: false,
    elapsed: 0,
  }
}

///|
impl @hal.Timer for MockTimer with fn configure(self, config : @hal.TimerConfig) {
  self.config = config
}

///|
impl @hal.Timer for MockTimer with fn start(self) {
  self.running = true
  self.elapsed = 0
}

///|
impl @hal.Timer for MockTimer with fn stop(self) {
  self.running = false
}

///|
impl @hal.Timer for MockTimer with fn reset(self) {
  self.elapsed = 0
}

///|
impl @hal.Timer for MockTimer with fn elapsed_ms(self) -> Int32 {
  self.elapsed
}

///|
/// 一个假的到期接收者，用来验证 TimerExpiry 的契约。
priv struct MockExpiry {
  mut count : Int32
}

///|
fn MockExpiry::MockExpiry() -> MockExpiry {
  MockExpiry::{ count: 0, }
}

///|
impl @hal.TimerExpiry for MockExpiry with fn on_expire(self) {
  self.count = self.count + 1
}

///|

///|
/// 把 trait 方法提升成普通方法语法，测试里写起来更顺。
extend MockUart with @hal.Uart::{
  configure,
  write_byte,
  write_bytes,
  read_byte,
  flush,
}

///|
extend MockTimer with @hal.Timer::{configure, start, stop, reset, elapsed_ms}

///|
extend MockExpiry with @hal.TimerExpiry::{on_expire}

///|
test "mock: 串口按顺序送出写入的字节" {
  let u = MockUart::MockUart()
  u.write_byte(b'a')
  u.write_byte(b'b')
  assert_eq(u.sent.length(), 2)
  assert_eq(u.sent.at(0), b'a')
  assert_eq(u.sent.at(1), b'b')
}

///|
test "mock: write_bytes 一次送出整个缓冲区" {
  let u = MockUart::MockUart()
  u.write_bytes([b'h', b'i'])
  assert_eq(u.sent.length(), 2)
  assert_eq(u.sent.at(0), b'h')
  assert_eq(u.sent.at(1), b'i')
}

///|
test "mock: 接收缓冲为空时 read_byte 返回 None 而不是阻塞" {
  let u = MockUart::MockUart()
  assert_true(u.read_byte() is None)
  u.inbox = [b'x']
  match u.read_byte() {
    Some(byte) => assert_eq(byte, b'x')
    None => assert_true(false)
  }
  assert_true(u.read_byte() is None)
}

///|
test "mock: configure 记录下串口配置，flush 被记录" {
  let u = MockUart::MockUart()
  u.configure(@hal.UartConfig::UartConfig(9600, 9, 2, @hal.Parity::Odd))
  assert_eq(u.config.baud, 9600)
  assert_eq(u.config.data_bits, 9)
  assert_eq(u.config.stop_bits, 2)
  assert_true(u.config.parity == @hal.Parity::Odd)
  assert_true(!u.flushed)
  u.flush()
  assert_true(u.flushed)
}

///|
test "mock: 定时器的生命周期与 elapsed_ms" {
  let t = MockTimer::MockTimer()
  t.configure(@hal.TimerConfig::TimerConfig(10, @hal.TimerMode::OneShot))
  assert_eq(t.config.period_ms, 10)
  assert_true(t.config.mode == @hal.TimerMode::OneShot)
  assert_true(!t.running)
  t.start()
  assert_true(t.running)
  t.elapsed = 42
  assert_eq(t.elapsed_ms(), 42)
  t.reset()
  assert_eq(t.elapsed_ms(), 0)
  t.stop()
  assert_true(!t.running)
}

///|
test "mock: 到期回调每次都把计数加一" {
  let e = MockExpiry::MockExpiry()
  e.on_expire()
  e.on_expire()
  assert_eq(e.count, 2)
}

///| 一个假的 SPI 总线，用来把 Spi 的行为契约固定下来。

///|

///| 重点是「接收缓冲为空时返回 None，不阻塞等待」：屏控芯片这类设备收发的

///|

///|
/// 是命令流，HAL 层不能因为对端没数据就把 CPU 卡住。
priv struct MockSpi {
  mut config : @hal.SpiConfig
  sent : Array[Byte]
  mut inbox : Array[Byte]
  mut inbox_pos : Int32
  mut selected : Bool
}

///|
fn MockSpi::MockSpi() -> MockSpi {
  MockSpi::{
    config: @hal.SpiConfig::SpiConfig(1000000, 0),
    sent: Array::make(0, b'\x00'),
    inbox: Array::make(0, b'\x00'),
    inbox_pos: 0,
    selected: false,
  }
}

///|
impl @hal.Spi for MockSpi with fn configure(self, config : @hal.SpiConfig) {
  self.config = config
}

///|
impl @hal.Spi for MockSpi with fn select(self) {
  self.selected = true
}

///|
impl @hal.Spi for MockSpi with fn deselect(self) {
  self.selected = false
}

///|
impl @hal.Spi for MockSpi with fn write_byte(self, byte : Byte) {
  self.sent.push(byte)
}

///|
impl @hal.Spi for MockSpi with fn write(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    self.sent.push(buf.at(i))
    i = i + 1
  }
}

///|
impl @hal.Spi for MockSpi with fn read_byte(self) -> Byte? {
  if self.inbox_pos >= self.inbox.length() {
    None
  } else {
    let byte = self.inbox.at(self.inbox_pos)
    self.inbox_pos = self.inbox_pos + 1
    Some(byte)
  }
}

///|
impl @hal.Spi for MockSpi with fn read(self, buf : Array[Byte]) {
  let mut i = 0
  let mut done = false
  while i < buf.length() && !done {
    match self.read_byte() {
      Some(byte) => {
        buf.set(i, byte)
        i = i + 1
      }
      None => done = true
    }
  }
}

///|
impl @hal.Spi for MockSpi with fn transfer(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    let sent = buf.at(i)
    match self.read_byte() {
      Some(byte) => buf.set(i, byte)
      None => buf.set(i, sent)
    }
    i = i + 1
  }
}

///|
extend MockSpi with @hal.Spi::{
  configure,
  select,
  deselect,
  write_byte,
  write,
  read_byte,
  read,
  transfer,
}

///|
test "mock: SPI 的 configure 记录下配置" {
  let s = MockSpi::MockSpi()
  s.configure(@hal.SpiConfig::SpiConfig(13500000, 3))
  assert_eq(s.config.clock_hz, 13500000)
  assert_eq(s.config.mode, 3)
}

///|
test "mock: SPI 写出的字节按顺序排列" {
  let s = MockSpi::MockSpi()
  s.write_byte(b'\xA5')
  s.write([b'\x5A', b'\x00'])
  assert_eq(s.sent.length(), 3)
  assert_eq(s.sent.at(0), b'\xA5')
  assert_eq(s.sent.at(1), b'\x5A')
  assert_eq(s.sent.at(2), b'\x00')
}

///|
test "mock: SPI 接收缓冲为空时 read_byte 返回 None 而不是阻塞" {
  let s = MockSpi::MockSpi()
  assert_true(s.read_byte() is None)
  s.inbox = [b'\x11']
  match s.read_byte() {
    Some(byte) => assert_eq(byte, b'\x11')
    None => assert_true(false)
  }
  assert_true(s.read_byte() is None)
}

///|
test "mock: SPI 的 select / deselect 被记录" {
  let s = MockSpi::MockSpi()
  assert_true(!s.selected)
  s.select()
  assert_true(s.selected)
  s.deselect()
  assert_true(!s.selected)
}

///|
test "mock: SPI 的 transfer 就地回填缓冲区" {
  let s = MockSpi::MockSpi()
  s.inbox = [b'\x01', b'\x02']
  let buf = [b'\xAA', b'\xBB']
  s.transfer(buf)
  assert_eq(buf.at(0), b'\x01')
  assert_eq(buf.at(1), b'\x02')
}

///|
test "mock: SPI 的 read 只填进实际收到的字节" {
  let s = MockSpi::MockSpi()
  s.inbox = [b'\x07']
  let buf = [b'\x00', b'\x00']
  s.read(buf)
  assert_eq(buf.at(0), b'\x07')
  assert_eq(buf.at(1), b'\x00')
}
