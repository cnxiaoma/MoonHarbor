///| 阻塞延时抽象。

///|

///|
/// 有些外设的初始化序列里有必须等待的步骤：ST7735S 的 Sleep Out 之后要再等
/// 120 ms 面板才 ready。把延时做成 trait，屏控驱动就只依赖 trait，不必知道自己

///|

///|
/// 跑在哪颗芯片上。
pub(open) trait Delay {
  fn delay_ms(Self, Int32) -> Unit
}
