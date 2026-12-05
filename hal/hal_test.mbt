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
