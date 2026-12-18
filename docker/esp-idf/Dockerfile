ARG BASE_IMAGE=debian:13-slim-localization
FROM ${BASE_IMAGE} AS base
WORKDIR /
SHELL ["/bin/bash", "-eo", "pipefail", "-c"]
ENV LANG=C.UTF-8 TZ=Asia/Shanghai IDF_PATH=/opt/esp/idf IDF_TOOLS_PATH=/opt/esp/tools

ARG APT_MIRROR
RUN --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    if [[ -n "$APT_MIRROR" ]]; then \
        if [[ ! -s /etc/ssl/certs/ca-certificates.crt ]]; then \
            apt-get update -qq; apt-get install -y --no-install-recommends ca-certificates; \
        fi; \
        sed -i "0,/^URIs: /s|^URIs: .*|URIs: $APT_MIRROR|" /etc/apt/sources.list.d/debian.sources; \
    fi; \
    apt-get update -qq; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        git wget curl ca-certificates unzip zip xz-utils bzip2 flex bison gperf \
        python3 python3-pip python3-venv cmake ninja-build ccache build-essential \
        libffi-dev libssl-dev dfu-util libusb-1.0-0 file

FROM base AS installer
ARG IDF_VERSION=v6.1.1
ARG IDF_SHA256
ARG IDF_GITHUB_ASSETS=dl.espressif.cn/github_assets
WORKDIR /opt/esp
RUN [[ "$IDF_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; \
    if [[ "$IDF_VERSION" == v6.1.1 ]]; then \
        IDF_SHA256=07572e75dd4ea96aea493af1614f3314ea90c5e205259b485d2c809e8d45986d; \
    fi; \
    [[ "${IDF_SHA256:?Provide the release ZIP digest}" =~ ^[a-fA-F0-9]{64}$ ]]; \
    curl -fsSL --retry 4 --retry-all-errors -o idf.zip \
        "https://${IDF_GITHUB_ASSETS:-github.com}/espressif/esp-idf/releases/download/$IDF_VERSION/esp-idf-$IDF_VERSION.zip"; \
    echo "$IDF_SHA256  idf.zip" | sha256sum -c -; \
    unzip -q idf.zip; mv "esp-idf-$IDF_VERSION" idf; rm idf.zip

ARG IDF_TARGETS=all
RUN --mount=type=cache,target=/opt/esp/tools/dist \
    python3 idf/tools/idf_tools.py install --targets="$IDF_TARGETS"
RUN --mount=type=cache,target=/root/.cache/pip \
    python3 idf/tools/idf_tools.py install-python-env

FROM base
ARG IDF_VERSION=v6.1.1
LABEL org.opencontainers.image.title="ESP-IDF Toolchain" org.opencontainers.image.version="$IDF_VERSION"
COPY --from=installer /opt/esp/idf /opt/esp/idf
COPY --from=installer /opt/esp/tools /opt/esp/tools
ARG IDF_UID=1000
ARG IDF_GID=1000
RUN groupadd -g "$IDF_GID" idf; useradd -m -s /bin/bash -u "$IDF_UID" -g idf idf; \
    install -d -o idf -g idf /workspace /home/idf/.cache/ccache; \
    git config --system --add safe.directory "$IDF_PATH"; \
    git config --system --add safe.directory "$IDF_PATH/*"; \
    printf '%s\n' '#!/bin/bash' 'exec /opt/esp/entrypoint.sh "$IDF_PATH/tools/idf.py" "$@"' > /usr/local/bin/idf.py; \
    chmod 755 /usr/local/bin/idf.py
# ESP-IDF regenerates GCC specs on configure. Compare contents across clean builds.
ENV CCACHE_COMPILERCHECK=content
ENV IDF_RELEASE=$IDF_VERSION CCACHE_DIR=/home/idf/.cache/ccache IDF_CCACHE_ENABLE=1
COPY --chmod=755 scripts/entrypoint.sh scripts/smoke.sh /opt/esp/
USER idf
WORKDIR /workspace
ARG RUN_SMOKE_TEST=1
ARG SMOKE_TARGET=esp32c3
RUN --network=none if [[ "$RUN_SMOKE_TEST" == 1 ]]; then \
        CCACHE_DISABLE=1 /opt/esp/entrypoint.sh /opt/esp/smoke.sh "$SMOKE_TARGET"; \
    fi
ENTRYPOINT ["/opt/esp/entrypoint.sh"]
CMD ["bash"]
