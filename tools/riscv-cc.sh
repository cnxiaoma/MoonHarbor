#!/usr/bin/env bash
# MoonHarbor - bare-metal C compiler wrapper for MoonBit's native backend.
#
# Why this exists
# ---------------
# MoonBit's native backend links the *host* prebuilt runtime (libruntime.a,
# built for x86-64) and the host libc. On a GD32VF103 neither is usable:
#
#   * libruntime.a contains x86-64 objects (ELF e_machine = EM_X86_64) and the
#     runtime itself is a POSIX/GC runtime that cannot run on a 32 KB SRAM
#     microcontroller;
#   * the host libc's crt0.o does not exist for riscv64-unknown-elf either.
#
# So this wrapper takes over the *link* step:
#
#   compile  -> forward to riscv64-unknown-elf-gcc with the RISC-V target
#               flags and our freestanding headers;
#   link     -> drop libruntime.a and -lm, add our own linker script, our
#               bare-metal platform objects and -nostdlib/-nostartfiles, and
#               produce the final firmware ELF.
#
# The bare-metal runtime itself lives in platform/src/runtime.c.
#
# Environment overrides:
#   MOONHARBOR_CROSS_PREFIX   cross toolchain prefix (default riscv64-unknown-elf-)
#   MOONHARBOR_BUILD_DIR      where the firmware and platform objects land
#   MOONHARBOR_QEMU           1 = build the QEMU virt variant instead of the
#                             real GD32VF103 firmware (different linker
#                             script, console driver and clock source)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

CROSS_PREFIX="${MOONHARBOR_CROSS_PREFIX:-riscv64-unknown-elf-}"
CC="${CROSS_PREFIX}gcc"
BUILD_DIR="${MOONHARBOR_BUILD_DIR:-$ROOT/_build/firmware}"
QEMU_BUILD="${MOONHARBOR_QEMU:-0}"

if [ "$QEMU_BUILD" = "1" ]; then
  LINKER_SCRIPT="$ROOT/platform/linker/gd32vf103-qemu.ld"
  EXTRA_DEFS="-DMH_QEMU=1"
else
  LINKER_SCRIPT="$ROOT/platform/linker/gd32vf103.ld"
  EXTRA_DEFS=""
fi

FREESTANDING_INC="$ROOT/platform/include/freestanding"
PLATFORM_INC="$ROOT/platform/include"

# rv32imac / ilp32 is what the GD32VF103's Nuclei N200 core implements.
TARGET_FLAGS="-march=rv32imac_zicsr_zifencei -mabi=ilp32 -mcmodel=medlow -ffreestanding -fno-builtin"
# -fno-tree-loop-distribute-patterns is not optional here: GCC turns a byte-copy
# loop into a call to memset()/memcpy(), and our own implementations of
# those functions would then call themselves forever.
COMMON_FLAGS="-g -fno-strict-aliasing -ffp-contract=off -fno-tree-loop-distribute-patterns $EXTRA_DEFS"

# The MoonBit toolchain ships the headers the generated C code includes.
if command -v moon >/dev/null 2>&1; then
  MOON_ROOT="$(cd "$(dirname "$(command -v moon)")/.." && pwd)"
else
  MOON_ROOT="${MOON_HOME:-$HOME/.moon}"
fi
MOON_INCLUDE="$MOON_ROOT/include"

INCLUDES=(-I"$FREESTANDING_INC" -I"$PLATFORM_INC" -I"$MOON_INCLUDE")

# libgcc must come from the rv32imac/ilp32 multilib. The archive in the
# toolchain's default directory is built for rv64: it has no __clzsi2 /
# __ctzsi2 at all (only the 64-bit variants), and its 32-bit helpers are
# compiled with 64-bit instructions that would fault on the N200 core.
# Querying with the exact -march we compile with does not help either: the
# zicsr/zifencei extensions we add are not part of the multilib name, so the
# lookup falls back to the rv64 default. Ask for plain rv32imac/ilp32, which
# is the multilib that actually matches our ABI.
LIBGCC="$("$CC" -march=rv32imac -mabi=ilp32 -print-libgcc-file-name)"
if [ ! -f "$LIBGCC" ]; then
  echo "riscv-cc.sh: cannot find rv32imac/ilp32 libgcc (got '$LIBGCC')" >&2
  exit 1
fi

is_compile=0
for arg in "$@"; do
  if [ "$arg" = "-c" ]; then
    is_compile=1
  fi
done

if [ "$is_compile" -eq 1 ]; then
  # Compile only: hand the arguments to the cross compiler unchanged.
  exec "$CC" $TARGET_FLAGS $COMMON_FLAGS "${INCLUDES[@]}" "$@"
fi

# ---------------------------------------------------------------- link ----
mkdir -p "$BUILD_DIR"

# The QEMU variant swaps the console driver and the clock source: the virt
# board has neither a USART0 nor an RCU. Everything else - including the
# GPIO driver - is compiled unchanged.
platform_objects=()
for src in "$ROOT"/platform/src/*.c; do
  base="$(basename "$src")"
  case "$base" in
    *_qemu.c)
      if [ "$QEMU_BUILD" != "1" ]; then
        continue
      fi
      ;;
    uart.c|system.c)
      if [ "$QEMU_BUILD" = "1" ]; then
        continue
      fi
      ;;
  esac
  obj="$BUILD_DIR/${base%.c}.o"
  "$CC" $TARGET_FLAGS $COMMON_FLAGS "${INCLUDES[@]}" -c "$src" -o "$obj"
  platform_objects+=("$obj")
done
"$CC" $TARGET_FLAGS $COMMON_FLAGS "${INCLUDES[@]}" -c "$ROOT/platform/src/startup.S" \
  -o "$BUILD_DIR/startup.o"
platform_objects+=("$BUILD_DIR/startup.o")

# Strip the host runtime archive and libm out of MoonBit's link line.
filtered=()
for arg in "$@"; do
  case "$arg" in
    *libruntime.a) continue ;;
    *libmoonbitrun.o) continue ;;
    *libbacktrace.a) continue ;;
    -lm) continue ;;
    *) filtered+=("$arg") ;;
  esac
done

# Redirect the output to our own firmware path, but keep a copy where
# MoonBit expects its artifact so 'moon build' still reports success.
final_args=()
moon_output=""
expect_output=0
for arg in "${filtered[@]}"; do
  if [ "$expect_output" -eq 1 ]; then
    moon_output="$arg"
    final_args+=("$BUILD_DIR/firmware.elf")
    expect_output=0
  else
    final_args+=("$arg")
    if [ "$arg" = "-o" ]; then
      expect_output=1
    fi
  fi
done

"$CC" "${final_args[@]}" \
  -T "$LINKER_SCRIPT" \
  -nostdlib -nostartfiles \
  "$LIBGCC" \
  -Wl,--gc-sections \
  -Wl,-Map="$BUILD_DIR/firmware.map" \
  "${platform_objects[@]}"

if [ -n "$moon_output" ] && [ "$moon_output" != "$BUILD_DIR/firmware.elf" ]; then
  mkdir -p "$(dirname "$moon_output")"
  cp "$BUILD_DIR/firmware.elf" "$moon_output"
fi
