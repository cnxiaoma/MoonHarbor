/* MoonHarbor — linker script for GD32VF103CBT6 (Sipeed Longan Nano).
 *
 * Memory map (GD32VF103 User Manual, RM0351):
 *   FLASH  128 KB @ 0x08000000
 *   SRAM    32 KB @ 0x20000000
 *
 * The reset vector must sit at the very beginning of FLASH, so the .init
 * section (which holds the Nuclei vector table) is placed first.
 */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  FLASH (rxai!w) : ORIGIN = 0x08000000, LENGTH = 128K
  RAM   (wxa!ri) : ORIGIN = 0x20000000, LENGTH = 32K
}

/* 4 KB of stack at the top of SRAM, 8 KB of heap for the MoonBit runtime
 * shim's bump allocator. The rest is .data + .bss. */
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

  /* The heap fills everything between .bss and the stack; the stack always
   * sits at the very top of SRAM and grows downwards. */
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
  ASSERT(__stack_top <= __ram_end, "MoonHarbor: SRAM overflow - stack exceeds 32K")
  ASSERT(__heap_end  <= __ram_end, "MoonHarbor: SRAM overflow - heap exceeds 32K")
}
