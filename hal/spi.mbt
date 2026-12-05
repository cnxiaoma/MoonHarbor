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
pub(open) trait Spi {
  fn configure(Self, SpiConfig) -> Unit
  fn select(Self) -> Unit
  fn deselect(Self) -> Unit
  fn write(Self, Array[Byte]) -> Unit
  fn read(Self, Array[Byte]) -> Unit
  ///| 全双工传输：写缓冲区的内容，同时读回等长的数据。
  fn transfer(Self, Array[Byte]) -> Unit
}
