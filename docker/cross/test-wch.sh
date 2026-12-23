#!/usr/bin/env bash
set -euo pipefail

test "$WCH_LIBRARY_DIR" = /wch-libraries
exam="$WCH_SDK_ROOT/EVT/EXAM"
test -s "$exam/BLE/HAL/MCU.c"
test -s "$exam/SRC/Ld/Link.ld"
test -s "$exam/SRC/Startup/startup_CH585.S"
test -s "$exam/BLE/LIB/ble_task_scheduler.S"
cd "$WCH_LIBRARY_DIR"
sha256sum -c <<'SUMS'
8ede32a24e09344e86ecd74731069e19d6befa287bd6de2dd7c757c6f1d06a9e  libISP585.a
ad9798cb7ea3fb919936f6e186ba7f8b283eaee4925189ada0fc979c278a878d  libCH58xBLE.a
SUMS

# Link relocatably so no board-specific startup code or hardware is needed.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
"$WCH_TOOLCHAIN_BIN/riscv-wch-elf-gcc" -march=rv32imac -mabi=ilp32 -nostdlib -r \
    -I"$exam/BLE/LIB" -I"$exam/SRC/StdPeriphDriver/inc" -I"$exam/SRC/RVMSIS" \
    -x c - -x none -L"$WCH_LIBRARY_DIR" -lCH58xBLE -lISP585 -o check.o <<'C'
#include <CH58xBLE_LIB.h>
#include <CH58x_common.h>
__typeof__(&BLE_LibInit) const ble_entry = BLE_LibInit;
__typeof__(&FLASH_EEPROM_CMD) const isp_entry = FLASH_EEPROM_CMD;
C
"$WCH_TOOLCHAIN_BIN/riscv-wch-elf-nm" check.o > symbols
grep ' T BLE_LibInit$' symbols
grep ' T FLASH_EEPROM_CMD$' symbols
