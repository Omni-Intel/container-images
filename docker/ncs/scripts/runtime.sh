# Sourced by env.sh from Bash and the POSIX tool wrappers.
export HAL_STM32_PATH="${HAL_STM32_PATH:-/extra/hal_stm32}"

# A numeric docker --user may have no passwd entry (HOME=/).
if [ -z "${HOME:-}" ] || [ "$HOME" = / ] || [ ! -w "$HOME" ]; then
    HOME=$(mktemp -d /tmp/ncs-home.XXXXXXXX) || return 1
    export HOME
fi

# Zephyr only selects an existing writable cache, otherwise it tries the SDK.
XDG_CACHE_HOME=${XDG_CACHE_HOME:-"$HOME/.cache"}
if ! mkdir -p "$XDG_CACHE_HOME/zephyr" 2>/dev/null || [ ! -w "$XDG_CACHE_HOME/zephyr" ]; then
    XDG_CACHE_HOME=$(mktemp -d /tmp/ncs-cache.XXXXXXXX) || return 1
fi
export XDG_CACHE_HOME

# Respect an explicit disable and keep builds working with read-only volumes.
if [ "${CCACHE_DISABLE:-0}" != 1 ]; then
    if ! mkdir -p "$CCACHE_DIR" 2>/dev/null || [ ! -w "$CCACHE_DIR" ]; then
        export CCACHE_DISABLE=1
    fi
fi
