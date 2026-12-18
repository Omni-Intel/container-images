#!/usr/bin/env bash
set -euo pipefail

if [ -r /opt/ncs/env.sh ]; then
    # shellcheck disable=SC1091
    . /opt/ncs/env.sh
fi

if [ "$#" -eq 0 ]; then
    exec bash
fi

exec "$@"
