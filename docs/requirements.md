# MoonHarbor HAL 需求与设计

> 本文是 MoonHarbor 硬件抽象层的公开设计说明：既是对需求的记录，也是实现
> 必须遵守的约束。变更轨迹见仓库提交历史。

## 1. 项目定位

MoonHarbor 为国产 RISC-V MCU 提供**统一硬件抽象层**，用 MoonBit trait 描述
外设能力，目标是「换芯片不换应用代码」。

- 目标芯片（首个 backend）：GigaDevice **GD32VF103CBT6**（Sipeed Longan Nano）
- 内核：Nuclei BumbleBee N200，RV32IMAC @ 108 MHz，128 KB Flash + 32 KB SRAM
- 首期外设范围：**GPIO / UART / Timer / SPI**
- 许可证：Apache-2.0（OSI）

## 2. 目标与场景

| 维度 | 结论 |
|------|------|
| 主要目标 | 应用代码只依赖 trait；移植到其它芯片时只新增一个 backend 包 |
| 成功标准 | 同一份应用代码在 GD32VF103 上跑通；换芯片只改 backend，不改应用 |
| 核心场景 | 裸机 MCU 应用：点灯、串口日志、定时器周期任务、SPI 传感器 |
| 实时性 | GPIO 与 Timer 需要确定性时序；**无 GC、无动态分配** |
| 目标客户 | 嵌入式开发者与开源社区（RISC-V / 国产 MCU 方向） |

## 3. 边界

**做**

- GPIO / UART / Timer / SPI 四类外设的 trait 抽象与统一类型
- GD32VF103 backend（寄存器级实现 + FFI 绑定）
- 可运行的示例固件与宿主侧单元测试

**不做**（明确排除，防止范围蔓延）

- 操作系统 / RTOS、任务调度、内存管理
- 其它芯片的 backend（M2 之后按需增加，不在本期）
- 协议栈（I2C 协议、以太网等）、图形、文件系统
- 通用驱动框架与插件机制

## 4. 架构：四层 FFI

```
L3  trait 抽象   hal/                     纯 MoonBit，零 FFI，宿主可测
L2  backend      hal/gd32vf103/           trait 实现 + 芯片位域换算
L1  寄存器封装    platform/src/gpio.c      C 侧寄存器级驱动
L0  FFI 声明     hal/gd32vf103/           extern "C" 声明
```

依赖方向单向、无环：

```
cmd/firmware  ──▶  drivers/st7735s  ──▶  hal
       │                                  ▲
       └──────────▶  hal/gd32vf103  ──────┘
```

| 模块 | 职责 | 不做什么 | 依赖 |
|------|------|---------|------|
| `hal` | trait、核心类型、通用纯逻辑 | 不含寄存器、FFI、分配 | 无 |
| `hal/gd32vf103` | GD32VF103 的 trait 实现与位域换算 | 不含应用逻辑 | `hal` |
| `drivers/st7735s` | 屏控芯片协议（只依赖 trait） | 不含任何芯片信息 | `hal` |
| `cmd/firmware` | 示例应用 | 只用 trait，不直接碰寄存器 | `hal`、`hal/gd32vf103`、`drivers/st7735s` |
| `platform/src` | 裸机平台与寄存器级驱动 | 不知道 MoonBit 存在 | 无 |

`drivers/st7735s` 是这套分层的一个实证：它是**设备驱动**而不是芯片驱动，
只声明自己需要 `Spi` / `GpioPin` / `Delay` 三个 trait，因此换 MCU 时
只需要写新的 backend，屏控协议一个字都不用改。

## 5. 设计规则

1. **命名**：trait 与类型用 PascalCase，方法用 snake_case；包名全小写，层级用目录表达。
2. **可见性**：跨包可用的类型用 `pub(all) enum`、`pub(open) trait`、`pub fn`、`pub impl`、`pub extend`；包内私有用 `priv`。trait 默认是 sealed 的，只有 `pub(open)` 才允许 backend 包实现它。
3. **零分配**：HAL 层不新建数组或字符串；缓冲区由调用方提供。
4. **错误处理**：统一 `HalError`；参数校验集中在构造期，运行期 IO 操作不返回错误。
5. **纯度分层**：一切可纯逻辑表达的换算（引脚号、位域、模式编码）必须落在**不含 extern 的包**里，才能在宿主上单测。
6. **逻辑电平语义**：trait 层的 `set_high` / `is_high` 说的是逻辑电平；低有效引脚（如 Longan Nano 的 LED）的极性翻转由 backend 负责。
7. **测试约束**：纯逻辑包必须能在宿主上 100% 单测；硬件路径靠真机验证。
8. **公共 API 稳定**：trait 方法集发布后只增不改；backend 实现可自由替换。

## 6. API 表面

### 6.1 `hal` 包（纯，跨包可用）

```moonbit
pub(all) enum GpioPort { A B C D E }
pub(all) enum PinMode {
  Input InputPullUp InputPullDown
  Output OutputOpenDrain
  AlternatePushPull AlternateOpenDrain
}
pub(all) enum PinLevel { Low High }
pub(all) enum Parity { None Even Odd }
pub(all) enum TimerMode { OneShot Periodic }
pub(all) suberror HalError { InvalidPin InvalidConfig Timeout NotSupported }

pub(open) trait GpioPin {
  fn configure(Self, PinMode) -> Unit
  fn set_high(Self) -> Unit
  fn set_low(Self) -> Unit
  fn toggle(Self) -> Unit
  fn is_high(Self) -> Bool
}

pub(open) trait Uart {
  fn configure(Self, UartConfig) -> Unit
  fn write_byte(Self, Byte) -> Unit
  fn write_bytes(Self, Array[Byte]) -> Unit
  fn read_byte(Self) -> Byte?
  fn flush(Self) -> Unit
}

pub(open) trait Timer {
  fn configure(Self, TimerConfig) -> Unit
  fn start(Self) -> Unit
  fn stop(Self) -> Unit
  fn reset(Self) -> Unit
  fn elapsed_ms(Self) -> Int
}

pub(open) trait TimerExpiry { fn on_expire(Self) -> Unit }

pub(open) trait Spi {
  fn configure(Self, SpiConfig) -> Unit
  fn select(Self) -> Unit
  fn deselect(Self) -> Unit
  fn write_byte(Self, Byte) -> Unit
  fn write(Self, Array[Byte]) -> Unit
  fn read_byte(Self) -> Byte?
  fn read(Self, Array[Byte]) -> Unit
  fn transfer(Self, Array[Byte]) -> Unit
}

// 初始化序列里必须等待的外设（ST7735S 的 Sleep Out 之后要等 120 ms）
pub(open) trait Delay {
  fn delay_ms(Self, Int) -> Unit
}
```

单字节接口（`write_byte` / `read_byte`）是给命令式设备准备的：屏控芯片
收发的是一串命令和数据字节，调用方多半不想为了发一个字节就去分配一个
数组。

### 6.2 `hal/gd32vf103` 包

```moonbit
pub struct Gd32Pin { port: GpioPort, index: Int, active_low: Bool }
pub fn Gd32Pin::Gd32Pin(GpioPort, Int) -> Gd32Pin
pub fn Gd32Pin::led(GpioPort, Int) -> Gd32Pin          // 低有效 LED
pub impl GpioPin for Gd32Pin with fn configure(self, mode) { ... }
pub extend Gd32Pin with GpioPin::{configure, set_high, set_low, toggle, is_high}

pub struct Gd32Uart { base: UInt }
pub fn Gd32Uart::console() -> Gd32Uart                // USART0 (PA9/PA10)
pub impl Uart for Gd32Uart with fn configure(self, config) { ... }
pub extend Gd32Uart with Uart::{configure, write_byte, write_bytes, read_byte, flush}

pub struct Gd32Timer { base: UInt, irq: UInt }
pub fn Gd32Timer::timer0() -> Gd32Timer              // TIMER0 (APB2, 源 44)
pub impl Timer for Gd32Timer with fn configure(self, config) { ... }
pub extend Gd32Timer with Timer::{configure, start, stop, reset, elapsed_ms}

// 到期回调：MoonBit 的 FFI 回调必须是无捕获闭包，只能靠包级全局状态
pub fn set_timer_handler(handler : FuncRef[() -> Unit]) -> Unit
pub fn timer_ticks() -> UInt

pub struct Gd32Spi { base: UInt }
pub fn Gd32Spi::spi0() -> Gd32Spi                 // SPI0 (APB2, PA5/PA6/PA7)
pub impl Spi for Gd32Spi with fn configure(self, config) { ... }
pub extend Gd32Spi with Spi::{configure, select, deselect, write_byte, write, read_byte, read, transfer}

pub struct Gd32Delay {}
pub impl Delay for Gd32Delay with fn delay_ms(self, ms) { ... }

// 时间基准
pub fn millis() -> UInt
pub fn delay_ms(Int) -> Unit

// 纯函数（宿主可测）
pub fn port_base(GpioPort) -> UInt
pub fn ctl_nibble(PinMode) -> UInt
pub fn pin_is_valid(GpioPort, Int) -> Bool
pub fn data_bits_code(Int) -> UInt
pub fn stop_bits_code(Int) -> UInt
pub fn parity_code(Parity) -> UInt
pub fn period_ticks(Int) -> Int
pub fn autoreload_value(Int) -> Int
pub fn prescale_divisor(Int) -> Int                  // SPI 分频字段 -> 除数
pub fn sck_hz(Int, Int) -> Int                       // 分频字段 -> SCK 频率
pub fn clock_divider(Int, Int) -> Int                // 目标频率 -> 分频字段
pub fn mode_bits(Int) -> UInt                        // SPI mode -> CKPH / CKPL 位
```

### 6.3 `drivers/st7735s` 包（设备驱动，只依赖 trait）

```moonbit
pub struct St7735s[S, P, D] { spi: S, dc: P, rst: P, cs: P, delay: D }
pub fn[S, P, D] St7735s::St7735s(S, P, P, P, D) -> St7735s[S, P, D]

pub fn[S : Spi, P : GpioPin, D : Delay] St7735s::setup(self) -> Unit
pub fn[S : Spi, P : GpioPin, D] St7735s::fill(self, x1, x2, y1, y2, rgb) -> Unit
pub fn[S : Spi, P : GpioPin, D] St7735s::draw_char(self, x, y, ch, fg, bg) -> Unit
pub fn[S : Spi, P : GpioPin, D] St7735s::draw_text(self, x, y, text, fg, bg) -> Unit
pub fn glyph_index(Byte) -> Int
```

字号为 8x16，覆盖 `' '` 到 `'~'`；字模数据来自 Sipeed 的
`Longan_GD32VF_examples`（Apache-2.0）。详见 [display.md](display.md)。

## 7. 验证

- 宿主单测：`make test`
- 模拟器冒烟：`make run-qemu`（详见 [qemu.md](qemu.md)）
- 中断路径的寄存器级说明：详见 [interrupts.md](interrupts.md)（ECLIC 在 QEMU
  里没有模型，只能逐条对照 vendor 参考实现 + 真机确认）
- 屏控协议的寄存器级说明：详见 [display.md](display.md)（QEMU 没有 SPI 模型与
  显示器，协议靠宿主单测逐字节验证，画面只能真机看）

- `moon check`（全模块）与 `moon fmt` 无告警
- `moon test hal --target native`、`moon test hal/gd32vf103 --target native`、
  `moon test drivers/st7735s --target native` 全绿
- `make firmware` 链接成功、固件体积在预算内、`nm -u` 无未定义符号
- 真机：烧录后串口出现预期日志，LED 按预期闪烁，屏幕显示预期内容

## 8. 里程碑

| 阶段 | 内容 | 状态 |
|------|------|------|
| M1 | 裸机地基：工具链、链接脚本、启动代码、UART 控制台 | ✅ 已合入 |
| M2 | HAL trait 层 + GD32VF103 GPIO backend + 点灯示例 | ✅ 已合入 |
| M3 | UART / Timer backend 与中断周期验证 | ✅ 已合入 |
| M4 | SPI backend 与 OLED 示例 | ✅ 已合入 |
| M5 | README、CI、发布到 mooncakes.io | 待开始 |
