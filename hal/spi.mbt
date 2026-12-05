///| SPI 配置参数。

///|

///|
/// `mode` 沿用 SPI 惯例：0 表示 CPOL=0/CPHA=0，3 表示 CPOL=1/CPHA=1。
#derive(Eq, Debug)
pub(all) struct SpiConfig {
  clock_hz : Int32
  mode : Int32
}

///|
/// 构造 SPI 配置。
pub fn SpiConfig::SpiConfig(clock_hz : Int32, mode : Int32) -> SpiConfig {
  SpiConfig::{ clock_hz, mode, }
}

///| 通用 SPI 抽象。

///|

///|
/// 缓冲区由调用方提供；`read` / `transfer` 就地回填该缓冲区。

///|

///|
/// 单字节接口（`write_byte` / `read_byte`）是给命令式设备准备的：像
/// ST7735S 这样的屏控芯片，收发的是一串命令和数据字节，调用方多半不想为了
/// 发一个字节就去分配一个数组。
pub(open) trait Spi {
  fn configure(Self, SpiConfig) -> Unit
  fn select(Self) -> Unit
  fn deselect(Self) -> Unit
  ///| 写一个字节；返回时这个字节已经完整移出。
  fn write_byte(Self, Byte) -> Unit
  fn write(Self, Array[Byte]) -> Unit
  ///| 读一个字节；接收缓冲为空时返回 `None`，不阻塞等待。
  fn read_byte(Self) -> Byte?
  fn read(Self, Array[Byte]) -> Unit
  ///| 全双工传输：写缓冲区的内容，同时读回等长的数据。
  fn transfer(Self, Array[Byte]) -> Unit
}
