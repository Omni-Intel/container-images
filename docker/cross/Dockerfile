FROM debian:13-slim-localization AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl xz-utils git make gcc ccache libc6-dev cmake ninja-build \
    python3 python-is-python3 python3-cryptography python3-pyelftools python3-unicorn \
    && rm -rf /var/lib/apt/lists/*

FROM base AS unpack
ARG URL
ARG SHA256
RUN --mount=type=bind,target=/input set -eu; \
    archive="/input/$SHA256"; \
    if [ ! -f "$archive" ]; then \
        archive=/tmp/archive; curl -fsSL --retry 4 "$URL" -o "$archive"; \
    fi; \
    echo "$SHA256  $archive" | sha256sum -c -; \
    mkdir /opt/cross; tar -xf "$archive" --strip-components=1 -C /opt/cross

FROM base AS toolchain
COPY --from=unpack /opt/cross /opt/cross
ENV PATH="/opt/cross/bin:${PATH}"
COPY --chmod=755 test-ccache.sh /usr/local/bin/test-ccache
WORKDIR /workspace

FROM toolchain AS arm
ENV CMAKE_C_COMPILER_LAUNCHER=ccache \
    CMAKE_CXX_COMPILER_LAUNCHER=ccache
RUN test "$(arm-none-eabi-gcc -dumpfullversion)" = 14.2.1 && test-ccache arm

FROM base AS ch585-evt
ARG EVT_URL
ARG EVT_SHA256
RUN --mount=type=bind,target=/input set -eu; \
    archive="/input/$EVT_SHA256"; \
    if [ ! -f "$archive" ]; then \
        archive=/tmp/evt.tar.gz; curl -fsSL --retry 4 "$EVT_URL" -o "$archive"; \
    fi; \
    echo "$EVT_SHA256  $archive" | sha256sum -c -; \
    mkdir /sdk; \
    tar -xzf "$archive" --strip-components=1 -C /sdk --wildcards --no-wildcards-match-slash \
        '*/LICENSE' '*/EVT/EXAM/SRC' '*/EVT/EXAM/BLE/HAL' '*/EVT/EXAM/BLE/LIB'; \
    chmod -R a+rX,a-w /sdk

FROM toolchain AS wch
ENV WCH_TOOLCHAIN_BIN=/opt/wch/ccache-bin \
    WCH_SDK_ROOT=/opt/wch/sdk/CH585EVT/v1.9 \
    WCH_LIBRARY_DIR=/wch-libraries
COPY --from=ch585-evt /sdk/ ${WCH_SDK_ROOT}/
COPY --chmod=755 test-wch.sh /usr/local/bin/test-wch
RUN set -eu; \
    test "$(riscv-wch-elf-gcc -dumpfullversion)" = 12.2.0; \
    mkdir "$WCH_LIBRARY_DIR" "$WCH_TOOLCHAIN_BIN"; \
    for tool in /opt/cross/bin/*; do \
        if [ "${tool##*/}" = riscv-wch-elf-gcc ]; then \
            ln -s /usr/bin/ccache "$WCH_TOOLCHAIN_BIN/riscv-wch-elf-gcc"; \
        else \
            ln -s "$tool" "$WCH_TOOLCHAIN_BIN/"; \
        fi; \
    done; \
    ln -s "$WCH_SDK_ROOT/EVT/EXAM/SRC/StdPeriphDriver/libISP585.a" "$WCH_LIBRARY_DIR/"; \
    ln -s "$WCH_SDK_ROOT/EVT/EXAM/BLE/LIB/libCH58xBLE.a" "$WCH_LIBRARY_DIR/"; \
    test-wch; \
    test-ccache wch
