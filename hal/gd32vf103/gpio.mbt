///| GD32VF103 GPIO backend —— 把 MoonHarbor 的通用 GpioPin trait 落到

///| GD32VF103 的 GPIO 寄存器上。

///|

///| 寄存器访问全部委托给 platform/src/gpio.c（C 侧），这一层只负责：

///|
/// 逻辑模式到芯片模式常量的映射、逻辑电平与电气电平的极性换算。
extern "C" fn mh_gpio_config(
  port : UInt32,
  pin : UInt32,
  mode : UInt32,
) -> Unit = "mh_gpio_config"

///|
extern "C" fn mh_gpio_write(port : UInt32, pin : UInt32, level : Int32) -> Unit = "mh_gpio_write"

///|
extern "C" fn mh_gpio_read(port : UInt32, pin : UInt32) -> Int32 = "mh_gpio_read"

///|
extern "C" fn mh_gpio_toggle(port : UInt32, pin : UInt32) -> Unit = "mh_gpio_toggle"

///|
extern "C" fn mh_delay_ms(ms : UInt32) -> Unit = "mh_delay_ms"

///| GPIO 端口基地址。

///|

///|
/// A=0x40010800, B=0x40010C00, C=0x40011000, D=0x40011400, E=0x40011800。
pub fn port_base(port : @hal.GpioPort) -> UInt32 {
  match port {
    @hal.GpioPort::A => 0x40010800
    @hal.GpioPort::B => 0x40010C00
    @hal.GpioPort::C => 0x40011000
    @hal.GpioPort::D => 0x40011400
    @hal.GpioPort::E => 0x40011800
  }
}

///|
/// 端口序号（A=0 … E=4）。
pub fn port_index(port : @hal.GpioPort) -> Int32 {
  match port {
    @hal.GpioPort::A => 0
    @hal.GpioPort::B => 1
    @hal.GpioPort::C => 2
    @hal.GpioPort::D => 3
    @hal.GpioPort::E => 4
  }
}

///| 逻辑模式到 GigaDevice 模式常量的映射。

///|

///| 取值与官方标准外设库的 GPIO_MODE_* 一致：C 侧按同样的规则把它们拆成

///|
/// CTL 里的 4 bit（模式位 + 输出速度），上拉/下拉由 OCTL 位选择。
pub fn gd32_mode(mode : @hal.PinMode) -> UInt32 {
  match mode {
    @hal.PinMode::Input => 0x04
    @hal.PinMode::InputPullUp => 0x48
    @hal.PinMode::InputPullDown => 0x28
    @hal.PinMode::Output => 0x10
    @hal.PinMode::OutputOpenDrain => 0x14
    @hal.PinMode::AlternatePushPull => 0x18
    @hal.PinMode::AlternateOpenDrain => 0x1C
  }
}

///| 模式常量最终落到 CTL 里的 4 bit 值。

///|

///| 与 C 侧 mh_gpio_config 的换算规则一致：先取低 4 位，输出模式再把

///|
/// 50MHz 的速度位（0x03）并进去。
pub fn ctl_nibble(mode : @hal.PinMode) -> UInt32 {
  let raw = gd32_mode(mode)
  let nibble = raw & 0x0F
  if (raw & 0x10) != 0 {
    nibble | 0x03
  } else {
    nibble
  }
}

///|
/// 引脚号是否合法。GD32VF103 的 A~E 每个端口都是 16 脚。
pub fn pin_is_valid(port : @hal.GpioPort, index : Int32) -> Bool {
  index >= 0 && index < 16 && port_index(port) >= 0
}

///| GD32VF103 的一个 GPIO 引脚。

///|

///| `active_low` 为真时，trait 层的逻辑高对应电气低 —— Longan Nano 的

///|
/// RGB LED 就是这种接法，应用侧只想「亮 / 灭」，不该关心极性。
pub struct Gd32Pin {
  port : @hal.GpioPort
  index : Int32
  active_low : Bool
}

///|
/// 构造一个普通引脚（逻辑高 = 电气高）。
pub fn Gd32Pin::Gd32Pin(port : @hal.GpioPort, index : Int32) -> Gd32Pin {
  Gd32Pin::{ port, index, active_low: false, }
}

///|
/// 构造一个低有效引脚，例如 Longan Nano 上的 RGB LED。
pub fn Gd32Pin::led(port : @hal.GpioPort, index : Int32) -> Gd32Pin {
  Gd32Pin::{ port, index, active_low: true, }
}

///|
/// 引脚所属端口。
pub fn Gd32Pin::port(self : Gd32Pin) -> @hal.GpioPort {
  self.port
}

///|
/// 引脚序号（0..15）。
pub fn Gd32Pin::pin(self : Gd32Pin) -> Int32 {
  self.index
}

///|
/// 是否为低有效引脚。
pub fn Gd32Pin::is_active_low(self : Gd32Pin) -> Bool {
  self.active_low
}

///|
pub impl @hal.GpioPin for Gd32Pin with fn configure(self, mode : @hal.PinMode) {
  mh_gpio_config(
    port_base(self.port),
    self.index.reinterpret_as_uint(),
    gd32_mode(mode),
  )
}

///|
pub impl @hal.GpioPin for Gd32Pin with fn set_high(self) {
  mh_gpio_write(
    port_base(self.port),
    self.index.reinterpret_as_uint(),
    if self.active_low {
      0
    } else {
      1
    },
  )
}

///|
pub impl @hal.GpioPin for Gd32Pin with fn set_low(self) {
  mh_gpio_write(
    port_base(self.port),
    self.index.reinterpret_as_uint(),
    if self.active_low {
      1
    } else {
      0
    },
  )
}

///|
pub impl @hal.GpioPin for Gd32Pin with fn toggle(self) {
  mh_gpio_toggle(port_base(self.port), self.index.reinterpret_as_uint())
}

///|
pub impl @hal.GpioPin for Gd32Pin with fn is_high(self) -> Bool {
  let raw = mh_gpio_read(port_base(self.port), self.index.reinterpret_as_uint())
  if self.active_low {
    raw == 0
  } else {
    raw != 0
  }
}

///|
/// 把 trait 方法提升成普通方法语法，应用侧可以直接写 pin.set_high()。
pub extend Gd32Pin with @hal.GpioPin::{
  configure,
  set_high,
  set_low,
  toggle,
  is_high,
}

///|
/// 阻塞延时（毫秒），由平台的 Nuclei mtime 计数器实现。
pub fn delay_ms(ms : Int32) -> Unit {
  mh_delay_ms(ms.reinterpret_as_uint())
}
