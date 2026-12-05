///| MoonHarbor HAL —— 端口、引脚与外设配置类型。

///|

///| 这一层只描述「逻辑」上的外设能力，不含任何芯片寄存器信息，因此同一份

///| 应用代码可以在不同芯片的 backend 之间直接移植。

///|
/// GPIO 端口标识。
#derive(Eq, Debug)
pub(all) enum GpioPort {
  A
  B
  C
  D
  E
}

///| 引脚工作模式。

///|

///| Alternate* 用于把引脚交给外设复用；具体的复用功能由各外设 backend

///|
/// 通过 AFIO remap 选定。
#derive(Eq, Debug)
pub(all) enum PinMode {
  Input
  InputPullUp
  InputPullDown
  Output
  OutputOpenDrain
  AlternatePushPull
  AlternateOpenDrain
}

///|
/// 引脚逻辑电平。
#derive(Eq, Debug)
pub(all) enum PinLevel {
  Low
  High
}

///|
/// 串口校验方式。
#derive(Eq, Debug)
pub(all) enum Parity {
  None
  Even
  Odd
}

///|
/// 定时器工作方式。
#derive(Eq, Debug)
pub(all) enum TimerMode {
  OneShot
  Periodic
}

///| HAL 统一错误类型。

///|

///| 参数校验集中在构造期完成，运行期的 IO 操作不返回错误：MCU 上的外设

///|
/// 操作要么是阻塞式的，要么由中断搬运，错误在这种模型里没有位置。
#derive(Eq, Debug)
pub(all) suberror HalError {
  InvalidPin
  InvalidConfig
  Timeout
  NotSupported
}
