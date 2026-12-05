///| GD32VF103 串口 backend —— 把通用 Uart trait 落到 USART 控制器上。

///|

///| 寄存器访问全部委托给 platform/src/uart.c（C 侧），这一层只负责把 HAL 的

///|

///| 逻辑配置（波特率 / 数据位 / 停止位 / 校验）翻译成芯片位域，并把「接收

///|

///|
/// 缓冲为空」映射成 None。
extern "C" fn mh_uart_console_base() -> UInt32 = "mh_uart_console_base"

///|
extern "C" fn mh_uart_configure(
  base : UInt32,
  baud : UInt32,
  data_bits : UInt32,
  stop_bits : UInt32,
  parity : UInt32,
) -> Unit = "mh_uart_configure"

///|
extern "C" fn mh_uart_write_byte(byte : Byte) -> Unit = "mh_uart_write_byte"

///|
extern "C" fn mh_uart_read_byte() -> Int32 = "mh_uart_read_byte"

///|
extern "C" fn mh_uart_flush() -> Unit = "mh_uart_flush"

///| 数据位数的芯片编码：8 位 -> 0，9 位 -> 1。

///|

///|
/// GD32VF103 的 USART_CTL0.WL 决定字长：0 是 8 位，1 是 9 位。
pub fn data_bits_code(bits : Int32) -> UInt32 {
  if bits >= 9 {
    1
  } else {
    0
  }
}

///| 停止位数的芯片编码：1 位 -> 0，2 位 -> 1。

///|

///|
/// 对应 USART_CTL1.STB 的低两位：00 是 1 个停止位，01 是 2 个。
pub fn stop_bits_code(bits : Int32) -> UInt32 {
  if bits >= 2 {
    1
  } else {
    0
  }
}

///| 校验方式的芯片编码。

///|

///|
/// 与平台层的 MH_UART_PARITY_NONE / _EVEN / _ODD 一一对应（0 / 1 / 2）。
pub fn parity_code(parity : @hal.Parity) -> UInt32 {
  match parity {
    @hal.Parity::None => 0
    @hal.Parity::Even => 1
    @hal.Parity::Odd => 2
  }
}

///|
/// GD32VF103 的一个 USART 实例。
pub struct Gd32Uart {
  base : UInt32
}

///|
/// Longan Nano 的 USB 串口（USART0，PA9 发送 / PA10 接收）。
pub fn Gd32Uart::console() -> Gd32Uart {
  Gd32Uart::{ base: mh_uart_console_base(), }
}

///|
/// 外设基地址。
pub fn Gd32Uart::base(self : Gd32Uart) -> UInt32 {
  self.base
}

///|
pub impl @hal.Uart for Gd32Uart with fn configure(
  self,
  config : @hal.UartConfig,
) {
  mh_uart_configure(
    self.base,
    config.baud.reinterpret_as_uint(),
    data_bits_code(config.data_bits),
    stop_bits_code(config.stop_bits),
    parity_code(config.parity),
  )
}

///|
pub impl @hal.Uart for Gd32Uart with fn write_byte(_self, byte : Byte) {
  mh_uart_write_byte(byte)
}

///|
pub impl @hal.Uart for Gd32Uart with fn write_bytes(_self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    mh_uart_write_byte(buf.at(i))
    i = i + 1
  }
}

///|
pub impl @hal.Uart for Gd32Uart with fn read_byte(_self) -> Byte? {
  let raw = mh_uart_read_byte()
  if raw < 0 {
    None
  } else {
    Some(raw.to_byte())
  }
}

///|
pub impl @hal.Uart for Gd32Uart with fn flush(_self) {
  mh_uart_flush()
}

///|

///|
/// 把 trait 方法提升成普通方法语法，应用侧可以直接写 uart.write_byte(b)。
pub extend Gd32Uart with @hal.Uart::{
  configure,
  write_byte,
  write_bytes,
  read_byte,
  flush,
}
