# nRF Connect SDK (NCS) Docker 工具链镜像

基于 `debian:13-slim-localization`（`linux/amd64`）构建的单版本 nRF Connect SDK（NCS）命令行编译与 CI/CD 工具链镜像，通过 Nordic 官方 `nrfutil` 与 `sdk-manager` 安装完整 SDK、Zephyr RTOS、West Workspace、MCUboot、nrfx/ESB 及对应官方 Toolchain Bundle，支持开箱即用与完全离线固件编译。

## 1. 镜像设计说明

- **基础镜像与本地化**：默认继承 [localization](../debian/Dockerfile.localization) 的清华 TUNA 主源、Debian 安全更新源和证书。`NCS_REGION` 仅控制 Nordic SDK 下载区域。
- **官方安装链**：使用 Nordic 官方 Linux `nrfutil`（下载时强制校验 TLS 与 Artifactory `X-Checksum-Sha256` 响应头）安装 `sdk-manager`，再通过 `nrfutil sdk-manager install <NCS_VERSION> --install-dir /opt/ncs` 安装指定版本的 NCS 与配套官方工具链。不自行覆盖安装 Zephyr、West 或 ARM GCC。
- **目录结构**：
  ```text
  /opt/ncs/
  ├── v<NCS_VERSION>/          # 完整 NCS West Workspace（保留 .west 与各仓库 Git 元数据）
  ├── toolchains/<bundle-id>/  # Nordic 官方配套 Toolchain Bundle
  ├── toolchain -> ...         # 指向实际 Toolchain Bundle 的符号链接
  ├── tools/nrfutil            # Nordic 官方 nrfutil 可执行文件
  ├── nrfutil-home/            # sdk-manager 元数据目录
  ├── bin/                     # 直接执行/绕过 ENTRYPOINT 时的薄包装脚本
  ├── env.sh                   # 由 nrfutil sdk-manager toolchain env 导出的固化环境脚本
  └── entrypoint.sh            # 容器入口脚本（加载环境并执行命令）

  /extra/hal_stm32/            # 固定提交的独立 STM32 HAL 仓库（保留 .git，供跨芯片 STM32 目标离线编译）
  /workspace/                  # 默认工作目录（用于挂载外部固件工程）
  ```
- **全场景环境初始化**：
  - 使用官方命令 `nrfutil sdk-manager toolchain env --as-script sh` 导出工具链环境并固化至 `/opt/ncs/env.sh`（不猜测 Bundle ID 或内部路径）。
  - 同时通过 `ENTRYPOINT`、`BASH_ENV`、`ENV`、`/etc/profile.d/ncs.sh`、`/etc/bash.bashrc` 及 `/opt/ncs/bin/*` 包装脚本完成覆盖，确保默认入口、交互式 Bash、非交互式 Bash、`docker exec` 以及 CI 覆盖 `--entrypoint` 场景均可直接运行 `west`、`cmake`、`ninja`、`arm-zephyr-eabi-gcc` 等工具。
- **权限与只读保护**：
  - 默认以非 root 用户 `ncs`（默认 `UID=1000`、`GID=1000`）运行。
  - `/opt/ncs` 与 `/extra/hal_stm32` 归属 `root:root` 且对非 root 用户只读可执行（不使用 `chmod 777`），防止编译过程中误改 SDK 或 HAL。
  - 已在系统 Git 配置中设置 `safe.directory = *`，避免非 root 用户读取 `/opt/ncs`、`/extra/hal_stm32` 或宿主机挂载目录时触发 Git 所有权告警。
- **不含范围**：不包含 SEGGER J-Link、OpenOCD、USB/SWD 烧录调试组件、GUI、SSH Server 或 Docker-in-Docker。

## 2. 支持的平台

- **容器架构**：`linux/amd64`
- **主要目标硬件**：Nordic nRF52840（如 `nrf52840dk/nrf52840`、`nrf52840dongle/nrf52840` 及自定义 nRF52840 板卡）
- **其他平台**：不限制 NCS 原生支持的其他 Nordic SoC / Board Target。

## 3. 版本管理规范

- **单镜像单版本**：每个镜像仅包含一个 NCS 版本与该版本对应的唯一官方 Toolchain Bundle。
- **强制显式指定版本**：`NCS_VERSION` 不设默认值，未传入时构建立即失败。
- **标签规则**：镜像 Tag 与官方 `NCS_VERSION` 完全一致（包含 `v` 前缀），不使用 `latest`，不使用独立镜像版本号。
- **工具链锁定**：可通过 `NCS_TOOLCHAIN_BUNDLE_ID` Build ARG 校验并锁定官方 Toolchain Bundle ID，防止同一 NCS 版本对应工具链随时间漂移。

## 4. 构建命令

在仓库根目录执行 `docker buildx bake --load ncs` 会自动构建 `localization` 父镜像。若使用下方脚本或直接运行 `docker build`，请先在 `docker/ncs` 目录执行以下命令加载父镜像。

```bash
docker build --platform linux/amd64 -f ../debian/Dockerfile.localization -t debian:13-slim-localization ../debian
```

### 4.1 使用辅助脚本构建（推荐）

```bash
./scripts/build.sh v3.4.1
```

常用参数：

```bash
# 可选：改用官方 Debian 父镜像及其软件源
./scripts/build.sh v3.4.1 --base-image debian:13-slim

# 指定下载区域（默认 cn；使用 global 或空值回退全球默认源）
./scripts/build.sh v3.4.1 --region cn

# 锁定官方 Toolchain Bundle ID 并同时打上内部 Registry 标签（不会自动推送）
./scripts/build.sh v3.4.1 --bundle-id 8285d8ad56 --registry-tag

# 自定义容器内非 root 用户 UID/GID（匹配宿主机或 CI Runner）
./scripts/build.sh v3.4.1 --uid 1001 --gid 1001
```

### 4.2 直接使用 `docker build`

```bash
DOCKER_BUILDKIT=1 docker build \
    --platform linux/amd64 \
    --build-arg NCS_VERSION=v3.4.1 \
    --build-arg NCS_REGION=cn \
    -t ncs:v3.4.1 \
    .
```

默认从 `HAL_STM32_REPO` 获取固定提交，失败后每隔 10 秒重试一次，最多尝试三次。如果构建机无法连接 GitHub，可在 `docker/ncs` 目录指定可信的本地 Git 仓库。

```bash
docker buildx build --load --platform linux/amd64 \
    --build-arg NCS_VERSION=v3.4.1 \
    --build-context hal-stm32-src=/path/to/hal_stm32 \
    -t ncs:v3.4.1 .
```

本地目录必须包含独立的 `.git/` 和 `HAL_STM32_COMMIT` 指定的提交。构建只从 Git 对象取出该提交，忽略工作区改动。缺少仓库或提交时构建失败。此选项只替代 HAL 下载，首次安装 NCS 本身仍需联网。更换 HAL 提交可以沿用 SDK 安装层缓存。

支持的 Build ARG：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `BASE_IMAGE` | `debian:13-slim-localization` | Debian 13 基础镜像 |
| `NCS_VERSION` | *(必填，无默认)* | 官方 NCS 版本号，必须含 `v` 前缀（如 `v3.4.1`） |
| `NCS_REGION` | `cn` | `nrfutil sdk-manager install --region` 参数；设为 `global` 或空值使用默认源 |
| `APT_MIRROR` | `""` | 覆盖父镜像的 Debian 主源，保留安全更新源 |
| `NCS_TOOLCHAIN_BUNDLE_ID` | `""` | 可选，校验实际安装的官方 Toolchain Bundle ID 是否匹配 |
| `NCS_USER` / `NCS_UID` / `NCS_GID` | `ncs` / `1000` / `1000` | 默认运行用户及其 UID/GID |
| `NRFUTIL_SHA256` | `""` | 可选，显式锁定 `nrfutil` SHA256；未设时自动校验官方 `X-Checksum-Sha256` 响应头 |
| `HAL_STM32_REPO` | `https://github.com/zephyrproject-rtos/hal_stm32.git` | 独立 `hal_stm32` 仓库地址 |
| `HAL_STM32_COMMIT` | `c9550199186236d610092f4005f8c9bae2a6bfcf` | 固定的 40 位 `hal_stm32` 提交 SHA，打包至只读目录 `/extra/hal_stm32` |
| `RUN_SMOKE_TEST` | `1` | 构建期执行 Hello World 编译自检（结束后自动清理临时产物与缓存） |
| `SMOKE_TEST_BOARD` | `nrf52840dk/nrf52840` | 构建期自检目标板（旧版 NCS 可改为 `nrf52840dk_nrf52840`） |
| `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY` | *(BuildKit 标准参数)* | 仅在构建阶段生效，不写入最终镜像 |

## 5. 使用方法

### 5.1 工具链快速检查与交互式 Shell

```bash
docker run --rm ncs:v3.4.1 west --version
docker run --rm ncs:v3.4.1 cmake --version
docker run --rm -it ncs:v3.4.1 bash
```

进入交互式 Bash 后无须手动 `source` 任何脚本，可直接使用 `west`、`cmake`、`ninja`、`arm-zephyr-eabi-gcc` 等工具。

### 5.2 固件工程挂载编译

在 Linux 上，用拥有工程目录写权限的普通用户运行以下命令。通过 `--user` 传入宿主机 UID/GID，让构建产物归当前用户所有。无需更改工程目录权限，也无需在项目内重新执行 `west init` 或 `west update`。

如果该 UID 在镜像内没有账户或主目录不可写，镜像会在 `/tmp` 下创建临时主目录。Zephyr 优先使用可写的 `XDG_CACHE_HOME` 或 `$HOME/.cache`，不可写时会改用临时缓存。请确保容器的 `/tmp` 可写。

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/workspace" \
    ncs:v3.4.1 \
    west build \
        -b nrf52840dk/nrf52840 \
        -p always \
        -d /workspace/build \
        /workspace
```

### 5.3 自定义 Board、Overlay、Kconfig、Module 与 Sysbuild

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/workspace" \
    ncs:v3.4.1 \
    west build \
        -b my_custom_nrf52840/nrf52840 \
        -p always \
        -d /workspace/build \
        /workspace \
        -- \
        -DBOARD_ROOT=/workspace \
        -DDTC_OVERLAY_FILE=/workspace/app.overlay \
        -DCONF_FILE=/workspace/prj.conf \
        -DZEPHYR_EXTRA_MODULES=/workspace/modules/my_mod
```

对于启用 Sysbuild / MCUboot 的工程（例如带 `sysbuild.conf` 与 `sysbuild/` 目录的工程），可直接使用 `west build --sysbuild`（NCS v3.x 默认已启用 Sysbuild）并通过 `-DSB_CONFIG_...` 传递 Sysbuild 配置。

### 5.4 CCache 持久化加速

使用宿主机 UID/GID 时，将当前用户拥有的缓存目录挂载到 `/ccache`，避开镜像默认用户的私有主目录。

```bash
mkdir -p "$HOME/.cache/ncs-ccache"
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/workspace" \
    -v "$HOME/.cache/ncs-ccache:/ccache" \
    -e CCACHE_DIR=/ccache \
    ncs:v3.4.1 \
    west build -b nrf52840dk/nrf52840 -d /workspace/build /workspace
```

使用镜像默认用户时，仍可用 `-v ncs-ccache:/home/ncs/.cache/ccache` 复用命名卷。若 `CCACHE_DIR` 不可写，环境初始化脚本会设置 `CCACHE_DISABLE=1`，Zephyr 的配置缓存仍可正常使用。如需在跨容器重新构建时获得最高命中率，请保持构建输出目录路径一致（如始终使用 `-d /workspace/build`）。

### 5.5 离线构建

运行容器时添加 `--network none` 即可验证与执行完全离线编译：

```bash
docker run --rm \
    --network none \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/workspace" \
    ncs:v3.4.1 \
    west build \
        -b nrf52840dk/nrf52840 \
        -p always \
        -d /workspace/build \
        /workspace
```

## 6. GitHub Actions 使用方式

仓库提供了完整的 Self-hosted Runner Container Job 示例：[examples/github-actions.yml](examples/github-actions.yml)。

工作流通过 `container.image: 172.16.4.2:5000/toolchain/ncs:v3.4.1` 运行，无需 Docker-in-Docker、无需挂载 Docker Socket、无需特权模式，并挂载 `ncs-ccache` Volume 加速重复构建。

## 7. 内部 Registry 上传命令

内部镜像仓库地址：`172.16.4.2:5000`，命名规范为 `172.16.4.2:5000/toolchain/ncs:<NCS_VERSION>`。

> 注意：`scripts/build.sh` 不会自动推送镜像。请在验证通过并确认授权后手动执行：

```bash
docker tag ncs:v3.4.1 172.16.4.2:5000/toolchain/ncs:v3.4.1
docker push 172.16.4.2:5000/toolchain/ncs:v3.4.1
```

## 8. 自动化测试

使用 `scripts/test.sh` 对已构建镜像执行完整验收测试：

```bash
./scripts/test.sh ncs:v3.4.1 nrf52840dk/nrf52840
```

自定义基础镜像时，在运行测试前设置与构建时一致的 `BASE_IMAGE`，用于核对 OCI 标签。

测试内容包括：OCI Labels 与非 root 用户检查、工具链完整性与 Git 元数据检查、离线 Hello World 编译、离线 ESB PTX/PRX 编译、外部独立工程 bind-mount 编译、多入口运行兼容性矩阵（默认 ENTRYPOINT、交互/非交互 Bash、`docker exec`、覆盖 ENTRYPOINT）、持久化 CCache 命中率与只读缓存降级验证。

## 9. 已知限制及兼容性说明

1. **`LD_LIBRARY_PATH` 与 `set -u` 兼容性**：Nordic 官方 `nrfutil sdk-manager toolchain env --as-script sh` 导出的脚本包含 `export LD_LIBRARY_PATH=...:$LD_LIBRARY_PATH`，在 `set -u`（`nounset`）模式下若原变量未定义会报错。本镜像在 `/opt/ncs/env.sh` 中对官方导出段做了可恢复的 `set +u` 保护，避免在严格模式的 CI 脚本中失败。
2. **覆盖 ENTRYPOINT 时的纯 POSIX `sh` 场景**：当 CI 系统覆盖默认 ENTRYPOINT 且直接调用 `sh -c '...'`（而非 `bash`）时，POSIX `sh` 不会自动读取 `BASH_ENV`。此时直接调用 `west`、`cmake`、`ninja`、`python3`、`dtc`、`nrfutil`、`ccache`、`arm-zephyr-eabi-*` 仍会通过 `/opt/ncs/bin/` 包装脚本自动加载完整工具链环境；但若在 `sh -c` 中需直接读取 `ZEPHYR_SDK_INSTALL_DIR` 等工具链内部环境变量，建议改用 `shell: bash` 或先执行 `. /opt/ncs/env.sh`。
3. **不包含硬件调试工具**：镜像不包含 J-Link/OpenOCD 烧录工具；STM32 HAL 已按固定提交打包在 `/extra/hal_stm32`（默认环境变量 `HAL_STM32_PATH=/extra/hal_stm32`），如需覆盖可在运行时挂载或修改 `HAL_STM32_PATH`。
4. **镜像体积显示差异**：在启用 containerd 镜像存储的 Docker Desktop 上，`docker images` 显示的总内容体积包含压缩层与展开元数据，实际文件系统展开体积以 `docker history` / 容器内 `du` 为准。

## 10. 实际构建与测试结果（NCS `v3.4.1`）

以下记录来自切换到 `localization` 之前的构建。

### 10.1 镜像与版本实测数据

| 项目 | 实测值 |
| --- | --- |
| 基础镜像 | `debian:13-slim`（`linux/amd64`） |
| NCS 版本 | `v3.4.1`（`nrf/VERSION`: `3.4.1-lts`，commit `b20f8619ba9a5530f8c34b0a130d829947cfe55d`） |
| Zephyr 版本 | `4.4.2`（commit `33fa6a7aac6a4401d16a67cb9f27a3483fa02dd6`） |
| West 版本 | `v1.5.0`（53 个 West 项目完整） |
| ARM GCC 版本 | `arm-zephyr-eabi-gcc (Zephyr SDK 1.0.1) 14.3.0` |
| Python 版本 | `3.12.4`（工具链内置） |
| CMake 版本 | `4.2.1` |
| Ninja 版本 | `1.13.2` |
| CCache 版本 | `4.13.4` |
| Toolchain Bundle ID | `8285d8ad56` |
| Docker 镜像名称 | `ncs:v3.4.1` |
| Docker Image ID | `sha256:602c027a87c35e41cd9e25950d4dc1e5a166c59118f22620c0a0aea826295eb1` |
| 镜像实际体积 | 层展开总计约 `9.68 GB`（`debian:13-slim` `87.7 MB` + APT `153 MB` + 5 个均衡 `/opt/ncs` 分层：`l1-meta` `27.9 MB`、`l2-tc-opt` `2.05 GB`、`l3-tc-usr` `2.26 GB`、`l4-sdk-core` `2.27 GB`、`l5-sdk-modules` `2.83 GB`） |
| Docker Build 实际耗时 | `742.2s`（约 12 分 22 秒，含 TUNA 源、`cn` 区域下载、安装、5 层并行导出与构建期自检） |

### 10.2 验收测试记录

- **未指定 `NCS_VERSION` 防护**：构建立即失败（退出码 `1`）。
- **OCI Labels / 非 root 用户 / 工作目录**：通过（`uid=1000(ncs)`、`/workspace`、`/opt/ncs` 只读）。
- **工具链完整性检查**：通过（`west`、`cmake`、`ninja`、`python3`、`ccache`、`arm-zephyr-eabi-gcc` 均来自 `/opt/ncs/toolchains/8285d8ad56`，`west topdir` 为 `/opt/ncs/v3.4.1`）。
- **离线 Hello World 编译（`--network none`，`nrf52840dk/nrf52840`）**：通过（生成 `zephyr.elf`、`zephyr.hex`、`zephyr.bin`）。
- **离线 ESB PTX / PRX 编译（`--network none`，`nrf52840dk/nrf52840`）**：通过（`esb_ptx` 与 `esb_prx` 均生成 `zephyr.elf`、`zephyr.hex`、`zephyr.bin`）。
- **外部独立工程挂载编译（`/workspace`，`--network none`）**：通过（含自定义 `app.overlay` 与 `prj.conf`，无需初始化 West Workspace）。
- **实际项目兼容性验证（OmniBCI `dongle_esb`，只读挂载，`--network none`，`nrf52840dongle/nrf52840`）**：通过（生成 `zephyr.elf` 3.2M、`zephyr.hex` 296K、`zephyr.bin` 105K）。
- **容器运行兼容性**：默认 ENTRYPOINT、直接执行 `west`/`cmake`、交互式 Bash、非交互式 Bash、`docker exec`、覆盖 `--entrypoint ""` 均通过。
- **持久化 CCache 验证**：跨两个独立容器使用同一 Volume 与构建目录，第二次全量重建（`-p always`）达到 `133/133`（100%）新增直接缓存命中（累计 `134/266` 命中）；`CCACHE_DIR` 只读/不可用时自动降级并正常完成编译。
