/* MoonHarbor - linker script for the QEMU `virt` board (RISC-V 32-bit).
 *
 * QEMU has no GD32VF103, so this build runs the very same firmware source on
 * a generic RISC-V machine. The memory map is the one QEMU virt uses:
 *
 *   main RAM   128 MB @ 0x80000000   (we use the first 1 MB for code)
 *   shadow      256 KB @ 0x80200000   (stands in for the GD32 peripheral
 *                                        window at 0x40000000)
 *
 * The GD32 peripheral window is redirected into that shadow by
 * mh_periph_base() in gd32vf103.h, so the drivers themselves stay
 * unmodified.
 */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  FLASH (rxai!w) : ORIGIN = 0x80000000, LENGTH = 1M
  RAM   (wxa!ri) : ORIGIN = 0x80100000, LENGTH = 256K
}

/* Same budget as the real board: 4 KB of stack, the rest is heap. */
__stack_size = 4K;

SECTIONS
{
  .init :
  {
    KEEP(*(SORT_NONE(.init)))
  } > FLASH AT> FLASH

  .text :
  {
    *(.text.unlikely .text.unlikely.*)
    *(.text.startup .text.startup.*)
    *(.text .text.*)
    *(.gnu.linkonce.t.*)
    *(.rodata .rodata.*)
    *(.srodata .srodata.*)
    . = ALIGN(4);
  } > FLASH AT> FLASH

  . = ALIGN(4);
  __etext = .;

  .data : ALIGN(4)
  {
    __data_start = .;
    PROVIDE(__global_pointer$ = . + 0x800);
    *(.data .data.*)
    *(.gnu.linkonce.d.*)
    *(.sdata .sdata.*)
    *(.gnu.linkonce.s.*)
    . = ALIGN(4);
    __data_end = .;
  } > RAM AT> FLASH
  __data_load = LOADADDR(.data);

  .bss (NOLOAD) : ALIGN(4)
  {
    __bss_start = .;
    *(.sbss .sbss.*)
    *(.bss .bss.*)
    *(.gnu.linkonce.b.*)
    *(COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > RAM

  .heap (NOLOAD) : ALIGN(8)
  {
    __heap_start = .;
    . = ORIGIN(RAM) + LENGTH(RAM) - __stack_size;
    __heap_end = .;
  } > RAM

  .stack ORIGIN(RAM) + LENGTH(RAM) - __stack_size (NOLOAD) :
  {
    __stack_bottom = .;
    . += __stack_size;
    . = ALIGN(8);
    __stack_top = .;
  } > RAM

  __ram_end = ORIGIN(RAM) + LENGTH(RAM);
  ASSERT(__stack_top <= __ram_end, "MoonHarbor: QEMU RAM overflow")
  ASSERT(__heap_end  <= __ram_end, "MoonHarbor: QEMU RAM overflow")
}
