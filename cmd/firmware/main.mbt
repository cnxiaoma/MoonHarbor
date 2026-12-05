///| MoonHarbor M2 演示：用 GpioPin trait 驱动 Longan Nano 上的 RGB LED。

///|

///| 应用代码只依赖 trait，不碰任何寄存器：换芯片时只换 backend 包，这段

///|
/// 代码一个字都不用改 —— 这正是 MoonHarbor 存在的意义。
fn main {
  let red = @gd32.Gd32Pin::led(@hal.GpioPort::C, 13)
  let green = @gd32.Gd32Pin::led(@hal.GpioPort::A, 1)
  let blue = @gd32.Gd32Pin::led(@hal.GpioPort::A, 2)

  red.configure(@hal.PinMode::Output)
  green.configure(@hal.PinMode::Output)
  blue.configure(@hal.PinMode::Output)

  println("Hello from MoonBit on GD32VF103")
  println("MoonHarbor M2: GPIO trait demo")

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

  println("MoonHarbor M2 demo finished")
}
