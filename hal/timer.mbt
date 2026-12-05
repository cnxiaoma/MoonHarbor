///|
/// 定时器配置参数。
#derive(Eq, Debug)
pub(all) struct TimerConfig {
  period_ms : Int32
  mode : TimerMode
}

///|
/// 构造定时器配置。
pub fn TimerConfig::TimerConfig(
  period_ms : Int32,
  mode : TimerMode,
) -> TimerConfig {
  TimerConfig::{ period_ms, mode, }
}

///| 定时器到期回调接收者。

///|

///|
/// 实现者通常是一个持有引脚或业务状态的对象；backend 在中断里回调它。
pub(open) trait TimerExpiry {
  fn on_expire(Self) -> Unit
}

///|
/// 通用定时器抽象。
pub(open) trait Timer {
  fn configure(Self, TimerConfig) -> Unit
  fn start(Self) -> Unit
  fn stop(Self) -> Unit
  fn reset(Self) -> Unit
  ///| 距离上次 reset / start 经过的毫秒数。
  fn elapsed_ms(Self) -> Int32
}
