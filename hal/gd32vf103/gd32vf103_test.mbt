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

///|
test "SPI 分频字段对应 2 的幂次除数" {
  assert_eq(@gd32vf103.prescale_divisor(0), 2)
  assert_eq(@gd32vf103.prescale_divisor(1), 4)
  assert_eq(@gd32vf103.prescale_divisor(2), 8)
  assert_eq(@gd32vf103.prescale_divisor(7), 256)
}

///|
test "SPI 分频字段换算出的 SCK 频率" {
  // 108 MHz / 8 = 13.5 MHz
  assert_eq(@gd32vf103.sck_hz(108000000, 2), 13500000)
  assert_eq(@gd32vf103.sck_hz(108000000, 0), 54000000)
  assert_eq(@gd32vf103.sck_hz(108000000, 7), 421875)
}

///|
test "SPI 分频选择命中误差最小的一档" {
  // 13.5 MHz 在 108 MHz 总线上正好是 /8，也就是字段 2
  assert_eq(@gd32vf103.clock_divider(108000000, 13500000), 2)
  // 6.75 MHz -> /16，字段 3
  assert_eq(@gd32vf103.clock_divider(108000000, 6750000), 3)
  // 1 MHz 只能落在 /128（843.75 kHz）或 /64（1.6875 MHz），
  // 前者更近，字段 6
  assert_eq(@gd32vf103.clock_divider(108000000, 1000000), 6)
  // 目标高于总线时钟时取最快的一档
  assert_eq(@gd32vf103.clock_divider(108000000, 200000000), 0)
}

///|
test "SPI mode 转成 CKPH / CKPL 位" {
  // mode 0: CPOL=0 CPHA=0 -> 两个位都是 0
  assert_eq(@gd32vf103.mode_bits(0), 0)
  // mode 1: CPHA=1 -> bit 0
  assert_eq(@gd32vf103.mode_bits(1), 1)
  // mode 2: CPOL=1 -> bit 1
  assert_eq(@gd32vf103.mode_bits(2), 2)
  // mode 3: CPOL=1 CPHA=1 -> 两个位都是 1
  assert_eq(@gd32vf103.mode_bits(3), 3)
  // 越界的 mode 被截断到低两位
  assert_eq(@gd32vf103.mode_bits(7), 3)
  assert_eq(@gd32vf103.mode_bits(4), 0)
}
