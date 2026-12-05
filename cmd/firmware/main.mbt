///| M1 bring-up check.
///|
///| The message must show up on the Longan Nano's USB serial console at
///| 115200 8-N-1. It travels through MoonBit's `println`, whose runtime
///| entry point `moonbit_println` the bare-metal runtime shim routes to
///| USART0 (PA9).
fn main {
  println("Hello from MoonBit on GD32VF103")
}
