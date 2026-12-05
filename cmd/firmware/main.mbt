///| MoonHarbor M3 演示：UART backend 的收发。

///|
///| 应用代码只依赖 trait，不碰任何寄存器：换芯片时只换 backend 包，这段
///|
///| 代码一个字都不用改 —— 这正是 MoonHarbor 存在的意义。
fn main {
  let red = @gd32.Gd32Pin::led(@hal.GpioPort::C, 13)
  let green = @gd32.Gd32Pin::led(@hal.GpioPort::A, 1)
  let blue = @gd32.Gd32Pin::led(@hal.GpioPort::A, 2)

  red.configure(@hal.PinMode::Output)
  green.configure(@hal.PinMode::Output)
  blue.configure(@hal.PinMode::Output)

  println("Hello from MoonBit on GD32VF103")
  println("MoonHarbor M3: UART trait demo")

  for _round in 0..<3 {
    red.set_high()
    @gd32.delay_ms(400)
    red.set_low()
    green.set_high()
    @gd32.delay_ms(400)
    green.set_low()
    blue.set_high()
    @gd32.delay_ms(400)
    blue.set_low()
    println("LED chase round done")
  }

  let uart = @gd32.Gd32Uart::console()
  uart.configure(@hal.UartConfig::UartConfig(115200, 8, 1, @hal.Parity::None))

  println("MoonHarbor M3: echo mode, send a line and press Enter")
  let deadline = @gd32.millis() + 5000
  let mut line_done = false
  while !line_done && @gd32.millis() < deadline {
    match uart.read_byte() {
      Some(byte) => {
        uart.write_byte(byte)
        if byte == b'\n' {
          line_done = true
        }
      }
      None => @gd32.delay_ms(5)
    }
  }
  uart.flush()

  println("UART echo finished")
  println("MoonHarbor M3 demo finished")
}
