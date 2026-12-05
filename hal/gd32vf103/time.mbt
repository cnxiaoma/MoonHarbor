///| GD32VF103 的时间基准。

///|

///|
/// 毫秒数来自 Nuclei 的 mtime 计数器（N200 上是 SYSCLK/4），延时是阻塞式的。
extern "C" fn mh_millis() -> UInt32 = "mh_millis"

///|
extern "C" fn mh_delay_ms(ms : UInt32) -> Unit = "mh_delay_ms"

///| 上电以来的毫秒数。

///|

///|
/// 32 位计数在 108 MHz 下约 49 天回绕一次；差值运算对回绕是安全的。
pub fn millis() -> UInt32 {
  mh_millis()
}

///|
/// 阻塞延时（毫秒）。
pub fn delay_ms(ms : Int32) -> Unit {
  if ms <= 0 {
    return
  }
  mh_delay_ms(ms.reinterpret_as_uint())
}

///|
/// GD32VF103 的延时源，包装成 @hal.Delay trait。
pub struct Gd32Delay {}

///|
pub fn Gd32Delay::Gd32Delay() -> Gd32Delay {
  Gd32Delay::{ }
}

///|
pub impl @hal.Delay for Gd32Delay with fn delay_ms(_self, ms : Int32) {
  delay_ms(ms)
}
