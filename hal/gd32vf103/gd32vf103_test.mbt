///|
test "端口基址与官方手册一致" {
  assert_eq(@gd32vf103.port_base(@hal.GpioPort::A), 0x40010800)
  assert_eq(@gd32vf103.port_base(@hal.GpioPort::B), 0x40010C00)
  assert_eq(@gd32vf103.port_base(@hal.GpioPort::C), 0x40011000)
  assert_eq(@gd32vf103.port_base(@hal.GpioPort::D), 0x40011400)
  assert_eq(@gd32vf103.port_base(@hal.GpioPort::E), 0x40011800)
}

///|
test "端口序号从 A 到 E 连续" {
  assert_eq(@gd32vf103.port_index(@hal.GpioPort::A), 0)
  assert_eq(@gd32vf103.port_index(@hal.GpioPort::B), 1)
  assert_eq(@gd32vf103.port_index(@hal.GpioPort::C), 2)
  assert_eq(@gd32vf103.port_index(@hal.GpioPort::D), 3)
  assert_eq(@gd32vf103.port_index(@hal.GpioPort::E), 4)
}

///|
test "模式常量与官方标准外设库一致" {
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::Input), 0x04)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::InputPullUp), 0x48)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::InputPullDown), 0x28)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::Output), 0x10)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::OutputOpenDrain), 0x14)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::AlternatePushPull), 0x18)
  assert_eq(@gd32vf103.gd32_mode(@hal.PinMode::AlternateOpenDrain), 0x1C)
}

///|
test "CTL nibble 符合官方编码规则" {
  // 输入类模式不带速度位
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::Input), 0x04)
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::InputPullUp), 0x08)
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::InputPullDown), 0x08)
  // 输出类模式把 50MHz 速度位并进低两位
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::Output), 0x03)
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::OutputOpenDrain), 0x07)
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::AlternatePushPull), 0x0B)
  assert_eq(@gd32vf103.ctl_nibble(@hal.PinMode::AlternateOpenDrain), 0x0F)
}

///|
test "引脚号合法性" {
  assert_true(@gd32vf103.pin_is_valid(@hal.GpioPort::C, 13))
  assert_true(@gd32vf103.pin_is_valid(@hal.GpioPort::A, 0))
  assert_true(!@gd32vf103.pin_is_valid(@hal.GpioPort::C, 16))
  assert_true(!@gd32vf103.pin_is_valid(@hal.GpioPort::A, -1))
}

///|
test "Gd32Pin 记录端口、引脚与极性" {
  let pin = @gd32vf103.Gd32Pin::Gd32Pin(@hal.GpioPort::C, 13)
  assert_true(pin.port() == @hal.GpioPort::C)
  assert_eq(pin.pin(), 13)
  assert_true(!pin.is_active_low())
  let led = @gd32vf103.Gd32Pin::led(@hal.GpioPort::A, 1)
  assert_true(led.is_active_low())
  assert_eq(led.pin(), 1)
}
