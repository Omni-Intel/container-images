FROM debian:13-slim-localization AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl xz-utils git make gcc libc6-dev cmake ninja-build \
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
WORKDIR /workspace

FROM toolchain AS arm
RUN test "$(arm-none-eabi-gcc -dumpfullversion)" = 14.2.1

FROM toolchain AS wch
ENV WCH_TOOLCHAIN_BIN=/opt/cross/bin
RUN test "$(riscv-wch-elf-gcc -dumpfullversion)" = 12.2.0
