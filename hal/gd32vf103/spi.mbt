///| GD32VF103 SPI backend —— 把通用 Spi trait 落到 SPI0 控制器上。

///|

///| 寄存器访问全部委托给 platform/src/spi.c（C 侧），这一层只负责把 HAL 的

///|

///| 逻辑配置（时钟频率 / 模式）翻译成芯片位域。

///|

///| 字节收发在 MoonBit 侧逐字节完成，数组从不跨越 FFI 边界 —— 这样就不必

///|

///|
/// 操心 GC 数组的内存布局和 C 侧的 ABI 约定。
extern "C" fn mh_spi0_base() -> UInt32 = "mh_spi0_base"

///|
extern "C" fn mh_spi0_configure(mode_bits : UInt32, psc_field : UInt32) -> Unit = "mh_spi0_configure"

///|
extern "C" fn mh_spi_select(base : UInt32) -> Unit = "mh_spi_select"

///|
extern "C" fn mh_spi_deselect(base : UInt32) -> Unit = "mh_spi_deselect"

///|
extern "C" fn mh_spi_write_byte(base : UInt32, byte : Byte) -> Unit = "mh_spi_write_byte"

///|
extern "C" fn mh_spi_wait_complete(base : UInt32) -> Unit = "mh_spi_wait_complete"

///|
extern "C" fn mh_spi_read_byte(base : UInt32) -> Int32 = "mh_spi_read_byte"

///|
extern "C" fn mh_spi_transfer_byte(base : UInt32, out : Byte) -> Byte = "mh_spi_transfer_byte"

///|
/// SPI0 挂在 APB2，总线时钟 108 MHz。
pub const SPI_BUS_HZ : Int32 = 108000000

///|
/// 分频字段对应的除数：字段 0 是 /2，字段 7 是 /256。
pub fn prescale_divisor(field : Int32) -> Int32 {
  1 << (field + 1)
}

///|
/// 分频字段对应的实际 SCK 频率（Hz）。
pub fn sck_hz(bus_hz : Int32, field : Int32) -> Int32 {
  bus_hz / prescale_divisor(field)
}

///|
/// 选出最接近目标时钟的分频字段。

///|

///|
/// 芯片只有 8 档分频（/2 ... /256），命中不了任意频率；这里返回误差最小的

///|

///|
/// 那一档。108 MHz 的总线上要拿到 13.5 MHz，答案是字段 2（/8）。
pub fn clock_divider(bus_hz : Int32, clock_hz : Int32) -> Int32 {
  if clock_hz <= 0 || bus_hz <= 0 {
    return 0
  }
  // The target is above the bus clock: the fastest step is the closest one.
  if clock_hz >= bus_hz {
    return 0
  }
  let mut best_field = 0
  // Every step divides the bus clock by at least two, so the deviation from
  // any target below the bus clock stays below bus_hz.
  let mut best_diff = bus_hz
  let mut field = 0
  while field < 8 {
    let sck = sck_hz(bus_hz, field)
    let diff = if sck > clock_hz { sck - clock_hz } else { clock_hz - sck }
    if diff < best_diff {
      best_diff = diff
      best_field = field
    }
    field = field + 1
  }
  best_field
}

///|
/// SPI mode 转成芯片的 CKPH / CKPL 位：bit 0 是 CPHA，bit 1 是 CPOL。
pub fn mode_bits(mode : Int32) -> UInt32 {
  let m = mode & 3
  let mut bits : UInt32 = 0
  if (m & 1) != 0 {
    bits = bits | 1
  }
  if (m & 2) != 0 {
    bits = bits | 2
  }
  bits
}

///|
/// GD32VF103 的一个 SPI 实例。
pub struct Gd32Spi {
  base : UInt32
}

///|
/// SPI0（APB2，PA5 = SCK / PA6 = MISO / PA7 = MOSI）。
pub fn Gd32Spi::spi0() -> Gd32Spi {
  Gd32Spi::{ base: mh_spi0_base(), }
}

///|
/// 外设基地址。
pub fn Gd32Spi::base(self : Gd32Spi) -> UInt32 {
  self.base
}

///|
pub impl @hal.Spi for Gd32Spi with fn configure(_self, config : @hal.SpiConfig) {
  mh_spi0_configure(
    mode_bits(config.mode),
    clock_divider(SPI_BUS_HZ, config.clock_hz).reinterpret_as_uint(),
  )
}

///|
pub impl @hal.Spi for Gd32Spi with fn select(self) {
  mh_spi_select(self.base)
}

///|
pub impl @hal.Spi for Gd32Spi with fn deselect(self) {
  mh_spi_deselect(self.base)
}

///|
pub impl @hal.Spi for Gd32Spi with fn write_byte(self, byte : Byte) {
  mh_spi_write_byte(self.base, byte)
  mh_spi_wait_complete(self.base)
}

///|
pub impl @hal.Spi for Gd32Spi with fn write(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    mh_spi_write_byte(self.base, buf.at(i))
    i = i + 1
  }
  mh_spi_wait_complete(self.base)
}

///|
pub impl @hal.Spi for Gd32Spi with fn read_byte(self) -> Byte? {
  let raw = mh_spi_read_byte(self.base)
  if raw < 0 {
    None
  } else {
    Some(raw.to_byte())
  }
}

///|
pub impl @hal.Spi for Gd32Spi with fn read(self, buf : Array[Byte]) {
  let mut i = 0
  let mut done = false
  while i < buf.length() && !done {
    let raw = mh_spi_read_byte(self.base)
    if raw < 0 {
      done = true
    } else {
      buf.set(i, raw.to_byte())
      i = i + 1
    }
  }
}

///|
pub impl @hal.Spi for Gd32Spi with fn transfer(self, buf : Array[Byte]) {
  let mut i = 0
  while i < buf.length() {
    buf.set(i, mh_spi_transfer_byte(self.base, buf.at(i)))
    i = i + 1
  }
}

///|

///|
/// 把 trait 方法提升成普通方法语法，应用侧可以直接写 spi.write_byte(b)。
pub extend Gd32Spi with @hal.Spi::{
  configure,
  select,
  deselect,
  write_byte,
  write,
  read_byte,
  read,
  transfer,
}
