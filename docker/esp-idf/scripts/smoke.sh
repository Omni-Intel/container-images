#!/usr/bin/env bash
set -euo pipefail
[[ "$(idf.py --version)" == "ESP-IDF $IDF_RELEASE" ]]
tmp=/tmp/idf-smoke
mkdir "$tmp"
export CCACHE_BASEDIR="$tmp"
trap 'rm -rf "$tmp"' EXIT
cp -r "$IDF_PATH/examples/get-started/hello_world" "$tmp/project"
cd "$tmp/project"
idf.py -DIDF_TARGET="$1" build
for output in hello_world.elf hello_world.bin bootloader/bootloader.bin partition_table/partition-table.bin; do
    test -s "build/$output"
done
