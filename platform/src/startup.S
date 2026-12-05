/* MoonHarbor — startup code and interrupt vector table for GD32VF103.
 *
 * The GD32VF103 integrates a Nuclei BumbleBee N200 core (RV32IMAC) with the
 * ECLIC interrupt controller. The vector table layout below follows the
 * GD32VF103 User Manual: entries 0..18 are the machine-level exceptions and
 * entries 19..86 are external interrupts IRQ0..IRQ67.
 *
 * Every peripheral handler is a weak alias of mh_default_irq_handler, so an
 * application can override exactly the IRQ it needs (e.g. mh_irq_timer0_up)
 * without touching this file.
 */

    .section .init
    .align  2
    .globl  vector_base

/* Declare a weak IRQ handler and emit its vector slot. */
    .macro  MH_IRQ_ENTRY name
    .weak   mh_irq_\name
    .set    mh_irq_\name, mh_default_irq_handler
    .word   mh_irq_\name
    .endm

vector_base:
    j       _start
    .word   0                        /* 1  */
    .word   0                        /* 2  */
    .weak   mh_eclic_msip_handler
    .set    mh_eclic_msip_handler, mh_default_irq_handler
    .word   mh_eclic_msip_handler    /* 3  machine software interrupt */
    .word   0                        /* 4  */
    .word   0                        /* 5  */
    .word   0                        /* 6  */
    .weak   mh_eclic_mtip_handler
    .set    mh_eclic_mtip_handler, mh_default_irq_handler
    .word   mh_eclic_mtip_handler    /* 7  machine timer interrupt */
    .word   0                        /* 8  */
    .word   0                        /* 9  */
    .word   0                        /* 10 */
    .word   0                        /* 11 */
    .word   0                        /* 12 */
    .word   0                        /* 13 */
    .word   0                        /* 14 */
    .word   0                        /* 15 */
    .word   0                        /* 16 */
    .weak   mh_eclic_bwei_handler
    .set    mh_eclic_bwei_handler, mh_default_irq_handler
    .word   mh_eclic_bwei_handler    /* 17 breakpoint */
    .weak   mh_eclic_pmovi_handler
    .set    mh_eclic_pmovi_handler, mh_default_irq_handler
    .word   mh_eclic_pmovi_handler   /* 18 */

    /* ---- external interrupts IRQ0 .. IRQ67 ---- */
    MH_IRQ_ENTRY wwdgt            /* IRQ0  */
    MH_IRQ_ENTRY lvd              /* IRQ1  */
    MH_IRQ_ENTRY tamper           /* IRQ2  */
    MH_IRQ_ENTRY rtc              /* IRQ3  */
    MH_IRQ_ENTRY fmc              /* IRQ4  */
    MH_IRQ_ENTRY rcu              /* IRQ5  */
    MH_IRQ_ENTRY exti0            /* IRQ6  */
    MH_IRQ_ENTRY exti1            /* IRQ7  */
    MH_IRQ_ENTRY exti2            /* IRQ8  */
    MH_IRQ_ENTRY exti3            /* IRQ9  */
    MH_IRQ_ENTRY exti4            /* IRQ10 */
    MH_IRQ_ENTRY dma0_ch0         /* IRQ11 */
    MH_IRQ_ENTRY dma0_ch1         /* IRQ12 */
    MH_IRQ_ENTRY dma0_ch2         /* IRQ13 */
    MH_IRQ_ENTRY dma0_ch3         /* IRQ14 */
    MH_IRQ_ENTRY dma0_ch4         /* IRQ15 */
    MH_IRQ_ENTRY dma0_ch5         /* IRQ16 */
    MH_IRQ_ENTRY dma0_ch6         /* IRQ17 */
    MH_IRQ_ENTRY adc0_1           /* IRQ18 */
    MH_IRQ_ENTRY can0_tx          /* IRQ19 */
    MH_IRQ_ENTRY can0_rx0         /* IRQ20 */
    MH_IRQ_ENTRY can0_rx1         /* IRQ21 */
    MH_IRQ_ENTRY can0_ewmc        /* IRQ22 */
    MH_IRQ_ENTRY exti5_9          /* IRQ23 */
    MH_IRQ_ENTRY timer0_brk       /* IRQ24 */
    MH_IRQ_ENTRY timer0_up        /* IRQ25 */
    MH_IRQ_ENTRY timer0_trg_cmt   /* IRQ26 */
    MH_IRQ_ENTRY timer0_channel   /* IRQ27 */
    MH_IRQ_ENTRY timer1           /* IRQ28 */
    MH_IRQ_ENTRY timer2           /* IRQ29 */
    MH_IRQ_ENTRY timer3           /* IRQ30 */
    MH_IRQ_ENTRY i2c0_ev          /* IRQ31 */
    MH_IRQ_ENTRY i2c0_er          /* IRQ32 */
    MH_IRQ_ENTRY i2c1_ev          /* IRQ33 */
    MH_IRQ_ENTRY i2c1_er          /* IRQ34 */
    MH_IRQ_ENTRY spi0             /* IRQ35 */
    MH_IRQ_ENTRY spi1             /* IRQ36 */
    MH_IRQ_ENTRY usart0           /* IRQ37 */
    MH_IRQ_ENTRY usart1           /* IRQ38 */
    MH_IRQ_ENTRY usart2           /* IRQ39 */
    MH_IRQ_ENTRY exti10_15        /* IRQ40 */
    MH_IRQ_ENTRY rtc_alarm        /* IRQ41 */
    MH_IRQ_ENTRY usbfs_wkup       /* IRQ42 */
    .word   0                        /* IRQ43 reserved */
    .word   0                        /* IRQ44 reserved */
    .word   0                        /* IRQ45 reserved */
    .word   0                        /* IRQ46 reserved */
    .word   0                        /* IRQ47 reserved */
    .word   0                        /* IRQ48 reserved */
    .word   0                        /* IRQ49 reserved */
    MH_IRQ_ENTRY timer4           /* IRQ50 */
    MH_IRQ_ENTRY spi2             /* IRQ51 */
    MH_IRQ_ENTRY uart3            /* IRQ52 */
    MH_IRQ_ENTRY uart4            /* IRQ53 */
    MH_IRQ_ENTRY timer5           /* IRQ54 */
    MH_IRQ_ENTRY timer6           /* IRQ55 */
    MH_IRQ_ENTRY dma1_ch0         /* IRQ56 */
    MH_IRQ_ENTRY dma1_ch1         /* IRQ57 */
    MH_IRQ_ENTRY dma1_ch2         /* IRQ58 */
    MH_IRQ_ENTRY dma1_ch3         /* IRQ59 */
    MH_IRQ_ENTRY dma1_ch4         /* IRQ60 */
    .word   0                        /* IRQ61 reserved */
    .word   0                        /* IRQ62 reserved */
    MH_IRQ_ENTRY can1_tx          /* IRQ63 */
    MH_IRQ_ENTRY can1_rx0         /* IRQ64 */
    MH_IRQ_ENTRY can1_rx1         /* IRQ65 */
    MH_IRQ_ENTRY can1_ewmc        /* IRQ66 */
    MH_IRQ_ENTRY usbfs            /* IRQ67 */

    .section .text.startup, "ax", @progbits
    .align  2
    .globl  _start
    .type   _start, @function
_start:
    /* Interrupts off for the whole bring-up sequence. */
    csrw    0x304, zero                /* mie = 0 */
    csrr    t0, 0x300                  /* mstatus */
    li      t1, -8
    and     t0, t0, t1
    csrw    0x300, t0                  /* mstatus.MIE = 0 */

    /* Trap + interrupt vector bases. */
    la      t0, trap_entry
#ifndef MH_QEMU
    /* CLIC mode: mtvec[1:0] = 0b11 switches the Nuclei core into its
     * interrupt mode, where exceptions land on mtvec and interrupts on
     * mtvt2. The QEMU build emulates a plain RISC-V core and stays in
     * direct mode. */
    ori     t0, t0, 3
#endif
    csrw    0x305, t0                  /* mtvec  */
#ifndef MH_QEMU
    /* mtvt / mtvt2 / mmisc_ctl are Nuclei specific CSRs: a standard RISC-V
     * core (like the one QEMU emulates) traps on them, so they only exist in
     * the real firmware build. */
    la      t0, vector_base
    csrw    0x307, t0                  /* mtvt   */
    /* mtvt2 is the entry point of the non vector interrupt handling. The
     * hardware jumps there for every interrupt; the software then claims
     * the pending source and jumps to its vector table slot. */
    la      t0, irq_entry
    csrw    0x7EC, t0                  /* mtvt2  */
    csrs    0x7EC, 0x1                 /* mtvt2.BIT0 = 1 -> use mtvt2 */

    /* Share the NMI base with mtvec (Nuclei specific). */
    li      t0, 0x200
    csrs    0x7D0, t0                  /* mmisc_ctl */
#endif

    /* Global pointer for the small-data area. */
.option push
.option norelax
    la      gp, __global_pointer$
.option pop

    la      sp, __stack_top

    /* Copy .data from FLASH to RAM. */
    la      t0, __data_load
    la      t1, __data_start
    la      t2, __data_end
1:
    bgeu    t1, t2, 2f
    lw      t3, 0(t0)
    sw      t3, 0(t1)
    addi    t0, t0, 4
    addi    t1, t1, 4
    bltu    t1, t2, 1b
2:

    /* Zero .bss. */
    la      t0, __bss_start
    la      t1, __bss_end
3:
    bgeu    t0, t1, 4f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    bltu    t0, t1, 3b
4:

    /* Enable mcycle / minstret counters. */
    csrci   0x320, 0x5

    /* Bring up clocks, console and LEDs before entering MoonBit. */
    call    mh_platform_init

    /* Enter MoonBit: main(argc = 0, argv = 0). */
    li      a0, 0
    li      a1, 0
    call    main

    /* main() returned - let the platform report (QEMU build dumps the
     * peripheral shadow), then park the core. */
    call    mh_platform_exit
5:
    wfi
    j       5b

    .size   _start, . - _start

/* ------------------------------------------------------------ trap handler */
    .align  6
    .globl  trap_entry
    .type   trap_entry, @function
trap_entry:
    csrr    t0, 0x342                  /* mcause */
    la      t1, mh_trap_cause
    sw      t0, 0(t1)
    csrr    t0, 0x341                  /* mepc  */
    la      t1, mh_trap_epc
    sw      t0, 0(t1)
1:
    j       1b
    .size   trap_entry, . - trap_entry

/* ------------------------------------------------- ECLIC interrupt entry */
/*
 * The GD32VF103 runs its interrupts in the Nuclei CLIC mode. Every
 * interrupt jumps to mtvt2, which points here; the software then claims the
 * highest priority pending source with jalmnxti and jumps to the matching
 * slot of the vector table (mtvt).
 *
 * The register layout follows the Nuclei reference entry.S: 17 caller saved
 * registers plus the three pushed CSRs, 20 words in total. The offsets of
 * the pushed CSRs (17, 18, 19) are the uimm of the csrrwi instructions and
 * are counted in words from sp.
 */
#ifndef MH_QEMU
    .align  2
    .globl  irq_entry
    .type   irq_entry, @function
irq_entry:
    /* Save the caller saved registers. */
    addi    sp, sp, -80
    sw      ra,  0(sp)
    sw      t0,  4(sp)
    sw      t1,  8(sp)
    sw      t2,  12(sp)
    sw      t3,  16(sp)
    sw      a0,  20(sp)
    sw      a1,  24(sp)
    sw      a2,  28(sp)
    sw      a3,  32(sp)
    sw      a4,  36(sp)
    sw      a5,  40(sp)
    sw      a6,  44(sp)
    sw      a7,  48(sp)
    sw      s2,  52(sp)
    sw      s3,  56(sp)
    sw      s4,  60(sp)
    sw      s5,  64(sp)

    /* Push mcause / mepc / msubm into the stack frame. */
    csrrwi  zero, 0x7EE, 17            /* PUSHMCAUSE -> sp + 17*4 */
    csrrwi  zero, 0x7EF, 18            /* PUSHMEPC   -> sp + 18*4 */
    csrrwi  zero, 0x7EB, 19            /* PUSHMSUBM  -> sp + 19*4 */

    /* Claim the highest priority pending interrupt and jump to its vector.
     * The hardware stores the address of this very instruction into the
     * link register, so the handler returns right here and the claim is
     * retried - that is the tail chaining the CLIC mode is built for. If
     * nothing is pending the instruction does nothing at all. */
service_loop:
    csrrw   ra, 0x7ED, ra              /* JALMNXTI */

    /* Critical section: interrupts off while the context comes back. */
    csrc    0x300, 8                   /* mstatus.MIE = 0 */

    lw      t1, 76(sp)
    csrw    0x7C4, t1                  /* msubm  */
    lw      t1, 72(sp)
    csrw    0x341, t1                  /* mepc   */
    lw      t1, 68(sp)
    csrw    0x342, t1                  /* mcause */

    /* Restore the caller saved registers. */
    lw      ra,  0(sp)
    lw      t0,  4(sp)
    lw      t1,  8(sp)
    lw      t2,  12(sp)
    lw      t3,  16(sp)
    lw      a0,  20(sp)
    lw      a1,  24(sp)
    lw      a2,  28(sp)
    lw      a3,  32(sp)
    lw      a4,  36(sp)
    lw      a5,  40(sp)
    lw      a6,  44(sp)
    lw      a7,  48(sp)
    lw      s2,  52(sp)
    lw      s3,  56(sp)
    lw      s4,  60(sp)
    lw      s5,  64(sp)
    addi    sp, sp, 80

    /* Return to the interrupted code. */
    mret
    .size   irq_entry, . - irq_entry
#endif

/* ------------------------------------------------- default interrupt sink */
    .weak   mh_default_irq_handler
    .type   mh_default_irq_handler, @function
mh_default_irq_handler:
    j       mh_default_irq_handler
    .size   mh_default_irq_handler, . - mh_default_irq_handler

    .section .data
    .align  4
    .globl  mh_trap_cause
mh_trap_cause:
    .word   0
    .globl  mh_trap_epc
mh_trap_epc:
    .word   0
