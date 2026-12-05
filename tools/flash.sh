#!/usr/bin/env bash
# MoonHarbor - flash the firmware onto a Longan Nano over USB DFU.
#
# First-time flashing procedure for the GD32VF103:
#   1. Hold the BOOT0 button down.
#   2. Plug the board into the USB port (it enumerates as "GD32 DFU").
#   3. Release BOOT0 - the chip now boots from the system bootloader.
#   4. Run this script.
#
# Afterwards the firmware is flashed at the normal address and BOOT0 is not
# needed any more.
#
# Requires dfu-util (Debian/Ubuntu: apt install dfu-util).
set -euo pipefail

IMAGE="${1:-_build/firmware/firmware.bin}"

if [ ! -f "$IMAGE" ]; then
  echo "flash: firmware image not found: $IMAGE" >&2
  echo "flash: run 'make firmware' first." >&2
  exit 1
fi

if ! command -v dfu-util >/dev/null 2>&1; then
  echo "flash: dfu-util is not installed (apt install dfu-util)." >&2
  exit 1
fi

echo "flash: uploading $IMAGE to the GD32 DFU device ..."
dfu-util -a 0 -s 0x08000000:leave -D "$IMAGE"
echo "flash: done. Reset the board (press the RESET button)."
