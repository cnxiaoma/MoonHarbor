///| MoonHarbor M3 演示：UART backend 的收发 + 定时器中断。

///|

///| 应用代码只依赖 trait，不碰任何寄存器：换芯片时只换 backend 包，这段

///|

///| 代码一个字都不用改 —— 这正是 MoonHarbor 存在的意义。

///|
/// 演示用的业务对象：定时器每次到期就翻转一次绿灯。
struct Blinker {
  pin : @gd32.Gd32Pin
  ticks : Ref[Int32]
}

///|

///| 业务对象放在全局里：MoonBit 的中断回调必须是无捕获闭包，闭包只能通过

///|

///|
/// 包级全局状态拿到业务对象。
let g_blinker : Ref[Blinker] = Ref({
  pin: @gd32.Gd32Pin::led(@hal.GpioPort::A, 1),
  ticks: Ref(0),
})

///|
pub impl @hal.TimerExpiry for Blinker with fn on_expire(self) {
  self.ticks.val = self.ticks.val + 1
  self.pin.toggle()
}

///|
extend Blinker with @hal.TimerExpiry::{on_expire}

///|
/// 中断入口：把到期事件转交给业务对象。
fn on_timer_expire() -> Unit {
  let blinker = g_blinker.val
  blinker.on_expire()
}

///| SPI 演示：把 SPI0 配成 mode 3 / 13.5 MHz，再发一个自检图案。

///|

///| 这一段同样只依赖 trait：分频字段是 MoonBit 侧算出来的纯逻辑，C 侧只负责

///|

///|
/// 把算好的值写进寄存器。
fn spi_demo() -> Unit {
  let target = 13500000
  let psc = @gd32.clock_divider(@gd32.SPI_BUS_HZ, target)
  let spi = @gd32.Gd32Spi::spi0()
  spi.configure(@hal.SpiConfig::SpiConfig(target, 3))
  println("MoonHarbor M4: SPI0 trait demo")
  println("SPI0 psc field: " + psc.to_string())
  println("SPI0 sck hz: " + @gd32.sck_hz(@gd32.SPI_BUS_HZ, psc).to_string())
  spi.select()
  spi.write([b'\xA5', b'\x5A', b'\x00', b'\xFF'])
  spi.deselect()
  println("SPI0 self test: 4 bytes on the wire")
}

///|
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

  let timer = @gd32.Gd32Timer::timer0()
  timer.configure(@hal.TimerConfig::TimerConfig(100, @hal.TimerMode::Periodic))
  @gd32.set_timer_handler(() => on_timer_expire())
  timer.start()

  println("MoonHarbor M3: timer running for 2000 ms")
  let timer_deadline = @gd32.millis() + 2000
  while @gd32.millis() < timer_deadline {
    @gd32.delay_ms(20)
  }
  timer.stop()

  println("timer ticks:")
  println(g_blinker.val.ticks.val)
  println("timer elapsed ms:")
  println(timer.elapsed_ms())

  spi_demo()
  println("MoonHarbor M4 demo finished")
}
