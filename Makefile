# MoonHarbor - build entry points.
#
#   make firmware     debug firmware for GD32VF103 (firmware.elf + firmware.bin)
#   make firmware-rel release firmware
#   make check        run the MoonBit type checker
#   make test         run the host-side unit tests of the HAL packages
#   make size         report the firmware size against the GD32VF103 budget
#   make flash        flash firmware.bin over USB DFU (BOOT0 held low)
#   make clean        remove build outputs

MOON         ?= moon
CROSS        ?= riscv64-unknown-elf-
BUILD_DIR    ?= _build/firmware
FIRMWARE     := $(BUILD_DIR)/firmware.elf
FIRMWARE_BIN := $(BUILD_DIR)/firmware.bin

# The wrapper writes the final ELF here.
export MOONHARBOR_BUILD_DIR := $(CURDIR)/$(BUILD_DIR)

# MoonBit's own build cache does not know about the platform sources: they
# live outside every MoonBit package and are injected by tools/riscv-cc.sh at
# link time. Dropping the link artifact forces the bare-metal link to run
# again whenever the platform changes.
MOON_DEBUG_LINK   := _build/native/debug/build/cmd/firmware/firmware.exe
MOON_RELEASE_LINK := _build/native/release/build/cmd/firmware/firmware.exe

PLATFORM_SRCS := $(wildcard platform/src/*.c) platform/src/startup.S \
                 platform/include/gd32vf103.h platform/include/nuclei_csrs.h \
                 platform/include/moonharbor_bare.h
BUILD_TOOLS   := tools/riscv-cc.sh tools/ar
MOON_SRCS     := cmd/firmware/main.mbt cmd/firmware/moon.pkg moon.mod

.PHONY: all firmware firmware-rel check test size flash clean

all: firmware

firmware: $(FIRMWARE_BIN)

firmware-rel:
	@rm -f $(MOON_RELEASE_LINK)
	$(MOON) build --target native --release
	@mkdir -p $(BUILD_DIR)
	$(CROSS)objcopy -O binary $(BUILD_DIR)/firmware.elf $(FIRMWARE_BIN)
	@$(CROSS)size $(BUILD_DIR)/firmware.elf

$(FIRMWARE): $(PLATFORM_SRCS) $(BUILD_TOOLS) $(MOON_SRCS)
	@rm -f $(MOON_DEBUG_LINK) $(MOON_RELEASE_LINK)
	$(MOON) build --target native
	@mkdir -p $(BUILD_DIR)

$(FIRMWARE_BIN): $(FIRMWARE)
	$(CROSS)objcopy -O binary $(FIRMWARE) $(FIRMWARE_BIN)
	@$(CROSS)size $(FIRMWARE)

check:
	$(MOON) check --target native

# The HAL packages are pure MoonBit (no FFI in hal, no hardware access in the
# tested paths), so they run on the host. --target native is explicit because
# the default target of the module is not necessarily the host one.
test:
	$(MOON) test hal --target native
	$(MOON) test hal/gd32vf103 --target native

size:
	@$(CROSS)size $(FIRMWARE)

flash: $(FIRMWARE_BIN)
	./tools/flash.sh $(FIRMWARE_BIN)

clean:
	rm -rf _build
