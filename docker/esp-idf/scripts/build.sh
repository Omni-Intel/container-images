#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:-v6.1.1}
if [[ $version == -h || $version == --help ]]; then
    echo "Usage: bash scripts/build.sh [v6.1.1] [--registry-tag] [docker build options...]"
    exit 0
fi
if [[ ! $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected a release tag such as v6.1.1" >&2
    exit 2
fi
if (($#)); then shift; fi
tags=(-t "${IMAGE_NAME:-esp-idf}:$version")
if [[ ${1:-} == --registry-tag ]]; then
    tags+=(-t "${REGISTRY_REPO:-172.16.4.2:5000/toolchain/esp-idf}:$version")
    shift
fi
args=()
for key in BASE_IMAGE APT_MIRROR IDF_GITHUB_ASSETS IDF_SHA256 IDF_TARGETS IDF_UID IDF_GID RUN_SMOKE_TEST SMOKE_TARGET; do
    if [[ -v $key ]]; then args+=(--build-arg "$key"); fi
done
exec docker build --platform linux/amd64 "${tags[@]}" "${args[@]}" "$@" --build-arg "IDF_VERSION=$version" .
