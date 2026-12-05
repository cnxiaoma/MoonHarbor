///| 通用 GPIO 引脚抽象。

///|

///| 语义约定：

///|

///| - `set_high` / `set_low` / `is_high` 描述的是**逻辑电平**，不是电气电平。

///|   低有效的引脚（例如 Longan Nano 上的 RGB LED）由 backend 负责极性翻转，

///|   应用侧只关心「亮 / 灭」。

///| - `configure` 用于切换引脚用途；固定用途的引脚配置一次即可。

///|
/// - 全部操作均为阻塞式且不分配内存，可在中断上下文之外安全调用。
pub(open) trait GpioPin {
  fn configure(Self, PinMode) -> Unit
  fn set_high(Self) -> Unit
  fn set_low(Self) -> Unit
  fn toggle(Self) -> Unit
  fn is_high(Self) -> Bool
}
