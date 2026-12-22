#!/usr/bin/env bash
set -euo pipefail

if (( $# == 0 )); then
    echo "Usage: $0 IMAGE.sif [IMAGE.sif ...]" >&2
    exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for image in "$@"; do
    name=${image##*/}
    echo "Testing $name"
    scratch=$(mktemp -d "$work/XXXXXXXX")
    # Keep isolated /tmp and HOME off the small default session tmpfs.
    mkdir "$scratch/project"
    opts=(--containall --cleanenv --workdir "$scratch"
          --bind "$scratch/project:/workspace" --pwd /workspace "$image")
    case "$name" in
        hfd.sif)
            help=$(apptainer run "${opts[@]}" --help 2>&1) || test "$?" -eq 1
            grep -qi 'usage:' <<<"$help"
            ;;
        nemar-cli.sif)
            apptainer run "${opts[@]}" --version
            apptainer exec "${opts[@]}" git annex version
            ;;
        argyllcms.sif)
            help=$(apptainer exec "${opts[@]}" colprof '-?' 2>&1) || test "$?" -eq 1
            grep -qi 'colprof' <<<"$help"
            ;;
        image-tools.sif)
            apptainer exec "${opts[@]}" sh -ec '
                magick -size 16x16 xc:red check.png
                test "$(vipsheader -f width check.png)" = 16'
            test -s "$scratch/project/check.png"
            ;;
        download-tools.sif)
            apptainer exec "${opts[@]}" sh -ec '
                datalad --version
                git annex version
                openneuro --help
                git-annex-remote-openneuro --help'
            ;;
        arm-gnu_*.sif|wch-riscv-gcc_*.sif)
            apptainer run "${opts[@]}" python3 -B -c 'import hashlib, lzma, tarfile'
            apptainer exec "${opts[@]}" bash -ec '
                case "$1" in
                    arm-gnu_*) prefix=arm-none-eabi; flags=(-mcpu=cortex-m33 -mthumb)
                        python3 -c "import cryptography, elftools, unicorn" ;;
                    wch-*) prefix=riscv-wch-elf; flags=(-march=rv32imac -mabi=ilp32)
                        test -x "$WCH_TOOLCHAIN_BIN/$prefix-gcc" ;;
                esac
                test "$("$prefix-gcc" -dumpfullversion)" = "${1#*_v}"
                echo "void _start(void) { for (;;) {} }" > test.c
                "$prefix-gcc" "${flags[@]}" -nostdlib -Wl,-e,_start test.c -o test.elf
                "$prefix-nm" test.elf | grep " T _start"
                "$prefix-objcopy" -O binary test.elf test.bin
                test -s test.bin
            ' bash "${name%.sif}"
            ;;
        ncs_*.sif)
            apptainer run "${opts[@]}" bash -ec '
                west build -b nrf52840dk/nrf52840 -d /workspace/build "$ZEPHYR_BASE/samples/hello_world"'
            for ext in elf hex bin; do
                test -s "$scratch/project/build/hello_world/zephyr/zephyr.$ext" ||
                    test -s "$scratch/project/build/zephyr/zephyr.$ext"
            done
            ;;
        esp-idf_*.sif)
            apptainer run "${opts[@]}" /opt/esp/smoke.sh esp32c3
            ;;
        *)
            echo "Unknown image: $name" >&2
            exit 2
            ;;
    esac
    echo "PASS $name"
done
