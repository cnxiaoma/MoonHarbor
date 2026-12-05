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

///|
test "串口位域编码与官方手册一致" {
  // USART_CTL0.WL：0 是 8 位字长，1 是 9 位
  assert_eq(@gd32vf103.data_bits_code(8), 0)
  assert_eq(@gd32vf103.data_bits_code(9), 1)
  // USART_CTL1.STB：00 是 1 个停止位，01 是 2 个
  assert_eq(@gd32vf103.stop_bits_code(1), 0)
  assert_eq(@gd32vf103.stop_bits_code(2), 1)
  // 校验编码与平台的 MH_UART_PARITY_* 对齐
  assert_eq(@gd32vf103.parity_code(@hal.Parity::None), 0)
  assert_eq(@gd32vf103.parity_code(@hal.Parity::Even), 1)
  assert_eq(@gd32vf103.parity_code(@hal.Parity::Odd), 2)
}

///|
test "定时器计数频率与周期换算" {
  // 108 MHz / (PSC + 1) = 10 kHz
  assert_eq(
    108000000 / (@gd32vf103.TIMER_PRESCALER + 1),
    @gd32vf103.TIMER_TICK_HZ,
  )
  assert_eq(@gd32vf103.TIMER_TICK_HZ, 10000)
  assert_eq(@gd32vf103.TIMER_TICKS_PER_MS, 10)
  assert_eq(@gd32vf103.period_ticks(1), 10)
  assert_eq(@gd32vf103.period_ticks(100), 1000)
}

///|
test "自动重装值比计数值少一" {
  assert_eq(@gd32vf103.autoreload_value(1000), 999)
  assert_eq(@gd32vf103.autoreload_value(1), 0)
  assert_eq(@gd32vf103.autoreload_value(0), 0)
}
