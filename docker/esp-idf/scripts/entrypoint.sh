#!/usr/bin/env bash
set -e
source "$IDF_PATH/export.sh" >/dev/null
if ! mkdir -p "$CCACHE_DIR" 2>/dev/null || [[ ! -w "$CCACHE_DIR" ]]; then
    export CCACHE_DISABLE=1 IDF_CCACHE_ENABLE=0
fi
exec "$@"
