#!/usr/bin/env bash
set -euo pipefail

# Exercise the same launchers as the firmware builds in a disposable cache.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
export CCACHE_DIR="$work/cache"
echo 'int answer(void) { return 42; }' > test.c
case "$1" in
    arm)
        cat > CMakeLists.txt <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(cache_probe C CXX)
add_library(probe OBJECT test.c test.cpp)
EOF
        cp test.c test.cpp
        cmake -G Ninja -S . -B build -DCMAKE_SYSTEM_NAME=Generic \
            -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
            -DCMAKE_C_COMPILER=arm-none-eabi-gcc -DCMAKE_CXX_COMPILER=arm-none-eabi-g++
        compile() { cmake --build build --clean-first; }
        obj=build/CMakeFiles/probe.dir/test.c.obj
        expected=2
        ;;
    wch)
        compile() { "$WCH_TOOLCHAIN_BIN/riscv-wch-elf-gcc" -march=rv32imac -mabi=ilp32 -c test.c -o test.o; }
        obj=test.o
        expected=1
        ;;
    *) exit 2 ;;
esac
compile
cp "$obj" cold.o
ccache --zero-stats
compile
cmp cold.o "$obj"
ccache --print-stats | awk -v expected="$expected" '
    /^(direct_cache_hit|preprocessed_cache_hit)[[:space:]]/ { hits += $2 }
    END { print "ccache hits:", hits+0; exit (hits != expected) }'
