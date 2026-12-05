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
fn spi_demo(spi : @gd32.Gd32Spi) -> Unit {
  spi.select()
  spi.write([b'\xA5', b'\x5A', b'\x00', b'\xFF'])
  spi.deselect()
  println("SPI0 self test: 4 bytes on the wire")
}

///| 显示演示：在 ST7735S 上画背景和几行文字。

///|

///| 屏控驱动只依赖 hal 的三个 trait，换芯片时只要换 backend，这里的代码不用

///|

///|
/// 动。只有「哪根线接到哪个脚」是板级信息，所以接线放在这一层。
fn display_demo(spi : @gd32.Gd32Spi) -> Unit {
  // Longan Nano 的屏控接线：CS = PB2，DC = PB0，RST = PB1。
  let dc = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 0)
  let rst = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 1)
  let cs = @gd32.Gd32Pin::Gd32Pin(@hal.GpioPort::B, 2)
  let lcd = @st7735s.St7735s::St7735s(
    spi,
    dc,
    rst,
    cs,
    @gd32.Gd32Delay::Gd32Delay(),
  )
  lcd.setup()
  println("MoonHarbor M4: ST7735S display demo")
  lcd.fill(0, 159, 0, 79, 0x000000)
  lcd.fill(0, 159, 0, 3, 0x0000FF)
  lcd.draw_text(4, 12, "MoonHarbor", 0x00FFFF, 0x000000)
  lcd.draw_text(4, 32, "GD32VF103 + MoonBit", 0xFFFFFF, 0x000000)
  lcd.draw_text(4, 52, "SPI mode 3 13.5MHz", 0xFF00FF, 0x000000)
  println("ST7735S: 160x80 initialised, 3 text lines drawn")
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

  // M4：SPI0 与 ST7735S 屏。
  let spi = @gd32.Gd32Spi::spi0()
  spi.configure(@hal.SpiConfig::SpiConfig(13500000, 3))
  let psc = @gd32.clock_divider(@gd32.SPI_BUS_HZ, 13500000)
  println("MoonHarbor M4: SPI0 trait demo")
  println("SPI0 psc field: " + psc.to_string())
  println("SPI0 sck hz: " + @gd32.sck_hz(@gd32.SPI_BUS_HZ, psc).to_string())
  // 屏控初始化在前：它决定 SPI 轨迹里的字节流。
  display_demo(spi)
  spi_demo(spi)
  println("MoonHarbor M4 demo finished")
}
