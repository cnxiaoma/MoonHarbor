///|
/// 串口配置参数。
#derive(Eq, Debug)
pub(all) struct UartConfig {
  baud : Int32
  data_bits : Int32
  stop_bits : Int32
  parity : Parity
}

///|
/// 构造串口配置。
pub fn UartConfig::UartConfig(
  baud : Int32,
  data_bits : Int32,
  stop_bits : Int32,
  parity : Parity,
) -> UartConfig {
  UartConfig::{ baud, data_bits, stop_bits, parity, }
}

///| 通用串口抽象。

///|

///| 缓冲区一律由调用方提供：HAL 层不分配内存，避免在 32 KB SRAM 的目标上

///|
/// 触发 GC。`write_bytes` 只读缓冲区，调用方可以复用同一块缓冲。
pub(open) trait Uart {
  fn configure(Self, UartConfig) -> Unit
  fn write_byte(Self, Byte) -> Unit
  fn write_bytes(Self, Array[Byte]) -> Unit
  ///| 读取一个字节；接收缓冲为空时返回 `None`，不阻塞等待。
  fn read_byte(Self) -> Byte?
  ///| 等待发送移位寄存器把数据全部移出去。
  fn flush(Self) -> Unit
}
