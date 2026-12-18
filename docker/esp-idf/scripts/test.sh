#!/usr/bin/env bash
set -euo pipefail
image=${1:-esp-idf:v6.1.1}
target=${2:-esp32c3}
run=(docker run --rm --network none)
"${run[@]}" "$image" bash -ec '
    test "$(id -u)" != 0
    test "$PWD" = /workspace
    test -w "$PWD"
    test ! -w "$IDF_PATH"
    test ! -w "$IDF_TOOLS_PATH"
    idf.py --version
    python --version
    cmake --version
    ninja --version
    ccache --version
'
"${run[@]}" --entrypoint "" "$image" idf.py --version
"${run[@]}" -e CCACHE_DIR=/opt/esp/readonly "$image" bash -ec 'test "$CCACHE_DISABLE" = 1'

project=$(mktemp -d)
cleanup() {
    if [[ -n ${cid:-} ]]; then docker rm -f "$cid" >/dev/null; fi
    if [[ -n ${cache:-} ]]; then docker volume rm "$cache" >/dev/null; fi
    rm -rf "$project"
}
trap cleanup EXIT
cid=$(docker run -d --network none --entrypoint tail "$image" -f /dev/null)
docker exec "$cid" idf.py --version
docker cp "$cid:/opt/esp/idf/examples/get-started/hello_world/." "$project"
chmod a+rx "$project"
"${run[@]}" -v "$project:/src:ro" "$image" bash -ec '
    idf.py -C /src -B /workspace/build -DSDKCONFIG=/workspace/sdkconfig -DIDF_TARGET="$1" build
    test -s /workspace/build/hello_world.bin
' bash "$target"

cache=$(docker volume create)
for pass in 1 2; do
    "${run[@]}" -v "$cache:/home/idf/.cache/ccache" "$image" bash -ec '
        ccache -z
        /opt/esp/smoke.sh "$1"
        ccache -s
        if [[ $2 == 2 ]]; then
            ccache --print-stats | awk "/^(direct_cache_hit|preprocessed_cache_hit)[[:space:]]/ {hits += \$2} END {exit !(hits > 0)}"
        fi
    ' bash "$target" "$pass"
done
echo "Passed offline builds for $image ($target)"
