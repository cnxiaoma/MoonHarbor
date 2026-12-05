///| GD32VF103 定时器 backend —— 把通用 Timer trait 落到 TIMER0 上。

///|

///| TIMER0 跑在 APB2（108 MHz），预分频后计数频率为 10 kHz：一个 tick 是

///|

///|
/// 100 us，分辨率 1 ms，最长周期 6553 ms（计数器与重装值都是 16 位）。
extern "C" fn mh_timer0_base() -> UInt32 = "mh_timer0_base"

///|
extern "C" fn mh_timer0_irq() -> UInt32 = "mh_timer0_irq"

///|
extern "C" fn mh_timer0_init(period_ms : UInt32, one_shot : Int32) -> Unit = "mh_timer0_init"

///|
extern "C" fn mh_timer0_start() -> Unit = "mh_timer0_start"

///|
extern "C" fn mh_timer0_stop() -> Unit = "mh_timer0_stop"

///|
extern "C" fn mh_timer0_reset() -> Unit = "mh_timer0_reset"

///|
extern "C" fn mh_timer0_ticks() -> UInt32 = "mh_timer0_ticks"

///|
extern "C" fn mh_timer0_elapsed_ms() -> UInt32 = "mh_timer0_elapsed_ms"

///|
extern "C" fn mh_timer0_set_handler(handler : FuncRef[() -> Unit]) -> Unit = "mh_timer0_set_handler"

///|
/// 定时器计数频率（Hz）：108 MHz / 10800 = 10 kHz。
pub const TIMER_TICK_HZ : Int32 = 10000

///|
/// 预分频值：计数频率 = 108 MHz / (PSC + 1)。
pub const TIMER_PRESCALER : Int32 = 10799

///|
/// 一个毫秒对应多少个计数。
pub const TIMER_TICKS_PER_MS : Int32 = 10

///|
/// 最长周期（毫秒）：重装值是 16 位。
pub const TIMER_MAX_PERIOD_MS : Int32 = 6553

///|
/// 周期毫秒数换算成计数值。
pub fn period_ticks(period_ms : Int32) -> Int32 {
  period_ms * TIMER_TICKS_PER_MS
}

///|
/// 自动重装值：计数器从 0 数到 CAR 溢出，所以比计数值少一。
pub fn autoreload_value(ticks : Int32) -> Int32 {
  if ticks <= 0 {
    0
  } else {
    ticks - 1
  }
}

///|
/// GD32VF103 的一个定时器。
pub struct Gd32Timer {
  base : UInt32
  irq : UInt32
}

///|
/// TIMER0（APB2，更新中断源 44）。
pub fn Gd32Timer::timer0() -> Gd32Timer {
  Gd32Timer::{ base: mh_timer0_base(), irq: mh_timer0_irq(), }
}

///|
/// 外设基地址。
pub fn Gd32Timer::base(self : Gd32Timer) -> UInt32 {
  self.base
}

///|
/// ECLIC 中断源编号。
pub fn Gd32Timer::irq(self : Gd32Timer) -> UInt32 {
  self.irq
}

///|
pub impl @hal.Timer for Gd32Timer with fn configure(
  _self,
  config : @hal.TimerConfig,
) {
  let one_shot = match config.mode {
    @hal.TimerMode::OneShot => 1
    @hal.TimerMode::Periodic => 0
  }
  mh_timer0_init(config.period_ms.reinterpret_as_uint(), one_shot)
}

///|
pub impl @hal.Timer for Gd32Timer with fn start(_self) {
  mh_timer0_start()
}

///|
pub impl @hal.Timer for Gd32Timer with fn stop(_self) {
  mh_timer0_stop()
}

///|
pub impl @hal.Timer for Gd32Timer with fn reset(_self) {
  mh_timer0_reset()
}

///|
pub impl @hal.Timer for Gd32Timer with fn elapsed_ms(_self) -> Int32 {
  mh_timer0_elapsed_ms().reinterpret_as_int()
}

///|

///|
/// 把 trait 方法提升成普通方法语法，应用侧可以直接写 timer.start()。
pub extend Gd32Timer with @hal.Timer::{
  configure,
  start,
  stop,
  reset,
  elapsed_ms,
}

///| 注册定时器到期回调。

///|

///| 回调在更新中断里执行，所以它必须是**无捕获闭包**：MoonBit 的 FFI 回调

///|

///| （FuncRef）不接受捕获，闭包只能通过包级全局状态与外界通信。这也是

///|

///|
/// @hal.TimerExpiry 的接收者通常要放在全局里的原因。
pub fn set_timer_handler(handler : FuncRef[() -> Unit]) -> Unit {
  mh_timer0_set_handler(handler)
}

///|
/// 已经过去的定时器周期数（中断次数）。
pub fn timer_ticks() -> UInt32 {
  mh_timer0_ticks()
}
