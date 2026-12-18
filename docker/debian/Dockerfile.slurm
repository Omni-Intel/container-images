FROM debian:13-slim

LABEL maintainer="lapluis"

ENV TZ=Asia/Shanghai
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update -qq && \
    apt-get install -qq -y --no-install-recommends apt-transport-https ca-certificates && \
    cp /etc/apt/sources.list.d/debian.sources /etc/apt/sources.list.d/debian.sources.bak && \
    cat <<EOF > /etc/apt/sources.list.d/debian.sources
Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/debian
Suites: trixie trixie-updates trixie-backports
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: https://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

RUN apt-get update -qq && \
    apt-get install -qq -y --no-install-recommends apt-utils && \
    apt-get install -qq -y --no-install-recommends curl wget zstd xz-utils pigz procps htop git ncdu vim nano && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

RUN cat <<'EOF' > /root/.bashrc && cat /root/.bashrc >> /etc/bash.bashrc
export LS_OPTIONS='--color=auto'
eval "$(dircolors -b)"

alias ls='ls $LS_OPTIONS'
alias ll='ls $LS_OPTIONS -lh'
alias l='ls $LS_OPTIONS -lA'

alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
EOF

# Debian 13 requires the trixie+ build of the non-setuid package.
ARG APPTAINER_RELEASES=https://github.com/apptainer/apptainer/releases/download
RUN set -eu; \
    version=1.6.1; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
        amd64) sha256=d860e47bad0fc271415d68fe8529ad9ab47cb01dc2c23c204aa646174f4a69de ;; \
        arm64) sha256=7269d5c3648ba28e3712530bea9b7ce64eee6c026fbe939804d8c579ae5ae26d ;; \
        *) echo "Unsupported Apptainer architecture: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --retry 4 --retry-all-errors -o /tmp/apptainer.deb \
        "${APPTAINER_RELEASES}/v${version}/apptainer_${version}-trixie+_${arch}.deb"; \
    echo "$sha256  /tmp/apptainer.deb" | sha256sum -c -; \
    apt-get update -qq; \
    apt-get install -qq -y --no-install-recommends nvtop tmux screen sudo \
        fish slurm-client munge /tmp/apptainer.deb; \
    apptainer --version; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /tmp/apptainer.deb

RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://mirrors.tuna.tsinghua.edu.cn/docker-ce/linux/debian/gpg -o /etc/apt/keyrings/docker.asc && \
    chmod a+r /etc/apt/keyrings/docker.asc && \
    cat <<EOF > /etc/apt/sources.list.d/docker.sources && \
    apt-get update -qq && \
    apt-get install -qq -y --no-install-recommends \
    docker-ce-cli \
    docker-buildx-plugin && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/docker-ce/linux/debian
Suites: trixie
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

WORKDIR /root
