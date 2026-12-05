name = "cnxiaoma/moonharbor"

version = "0.1.0"

readme = "README.md"

repository = "https://github.com/cnxiaoma/MoonHarbor"

license = "Apache-2.0"

// This module targets bare-metal RISC-V. The default target of a fresh module is
// wasm, which cannot even type-check the C bindings of the backend packages --
// so the module default has to be native.

preferred_target = "native"

keywords = [ "gd32vf103", "riscv", "mcu", "hal", "baremetal", "moonbit" ]

description = "Unified hardware abstraction layer for GD32VF103 RISC-V MCUs, written in MoonBit."
