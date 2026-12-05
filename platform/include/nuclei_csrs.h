/* MoonHarbor — Nuclei BumbleBee (N200) machine-mode CSR numbers.
 *
 * GD32VF103 integrates a Nuclei N200 core. Its interrupt controller is the
 * ECLIC (not the standard CLINT/CLIC), and it uses several non-standard
 * machine CSRs (mtvt, mtvt2, mmisc_ctl). Numbers taken from the Nuclei
 * riscv_encoding.h shipped with the GD32VF103 standard peripheral library.
 */
#ifndef MOONHARBOR_NUCLEI_CSRS_H
#define MOONHARBOR_NUCLEI_CSRS_H

#define MH_CSR_MSTATUS        0x300
#define MH_CSR_MIE            0x304
#define MH_CSR_MTVEC          0x305
#define MH_CSR_MTVT           0x307
#define MH_CSR_MCOUNTINHIBIT  0x320
#define MH_CSR_MSCRATCH       0x340
#define MH_CSR_MEPC           0x341
#define MH_CSR_MCAUSE         0x342
#define MH_CSR_MIP            0x344
#define MH_CSR_MMISC_CTL      0x7D0
#define MH_CSR_MTVT2          0x7EC
#define MH_CSR_JALMNXTI        0x7ED
#define MH_CSR_PUSHMCAUSE      0x7EE
#define MH_CSR_PUSHMEPC        0x7EF
#define MH_CSR_PUSHMSUBM       0x7EB
#define MH_CSR_MSUBM           0x7C4

#define MH_MSTATUS_MIE  0x00000008u
#define MH_MSTATUS_MPIE 0x00000080u
#define MH_MSTATUS_FS   0x00006000u

/* mmisc_ctl: bit 9 shares the NMI base with mtvec. */
#define MH_MMISC_CTL_NMI_BASE_SHARE (1u << 9)

#endif /* MOONHARBOR_NUCLEI_CSRS_H */
