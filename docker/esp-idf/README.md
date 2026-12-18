# ESP-IDF Docker 工具链

在 `docker/esp-idf` 目录使用 Docker BuildKit 构建 Linux amd64 镜像。默认版本为 [ESP-IDF v6.1.1](https://github.com/espressif/esp-idf/releases/tag/v6.1.1)。镜像基于 Debian 13 Slim，包含 SDK、官方工具链和 Python 虚拟环境。

## 构建与验证

在仓库根目录执行 `docker buildx bake --load esp-idf` 会自动构建 `localization` 父镜像。若使用下方脚本或直接运行 `docker build`，请先在 `docker/esp-idf` 目录执行以下命令加载父镜像。

```bash
docker build --platform linux/amd64 -f ../debian/Dockerfile.localization -t debian:13-slim-localization ../debian
```

```bash
bash scripts/build.sh v6.1.1
docker run --rm esp-idf:v6.1.1 idf.py --version
bash scripts/test.sh esp-idf:v6.1.1 esp32c3
```

构建时校验完整发布包 `esp-idf-v6.1.1.zip` 的 SHA-256，再用 SDK 自带的 `idf_tools.py` 安装工具和 Python 依赖。最后以普通用户断网编译 Hello World，检查应用 ELF、BIN、引导程序和分区表。测试脚本还会检查入口覆盖、只读缓存降级，以及两次独立容器编译之间的 ccache 命中。

## 编译工程

在含有顶层 `CMakeLists.txt` 的固件目录执行以下命令。容器默认用户为 `idf`（UID/GID 均为 1000），需有权写入挂载目录。已有工程如使用其他芯片，请同步调整目标与 sdkconfig。

```bash
docker run --rm -v "$PWD:/workspace" \
    -v esp-idf-ccache:/home/idf/.cache/ccache \
    esp-idf:v6.1.1 idf.py -B build -DIDF_TARGET=esp32c3 build
```

产物位于宿主机的 `build/`。工程依赖已在本地备齐时可添加 `--network none`。首次下载 Component Manager 管理的第三方组件通常需要联网。

默认入口加载 `/opt/esp/idf/export.sh`。覆盖入口或使用 `docker exec` 时可直接运行 `idf.py`。如需直接运行交叉编译器，先在 Bash 中执行 `source "$IDF_PATH/export.sh"`。参见 [GitHub Actions 示例](examples/github-actions.yml)，使用前请确保自托管 Runner 可拉取指定镜像，且容器用户有工作目录写权限。

## 自定义构建

```bash
# 匹配 Linux 宿主机用户，仅安装 ESP32-C3 所需工具
IDF_UID=$(id -u) IDF_GID=$(id -g) IDF_TARGETS=esp32c3 IMAGE_NAME=esp-idf-c3 bash scripts/build.sh v6.1.1

# 添加内部仓库标签，不推送
bash scripts/build.sh v6.1.1 --registry-tag
```

| 环境变量 | 默认值 | 用途 |
| --- | --- | --- |
| `BASE_IMAGE` | `debian:13-slim-localization` | 可通过 `BASE_IMAGE=debian:13-slim` 改用官方镜像 |
| `APT_MIRROR` | 空 | 替换 Debian 主源，保留安全更新源 |
| `IDF_GITHUB_ASSETS` | `dl.espressif.cn/github_assets` | 覆盖发布包和工具下载站，设为空字符串可直连 GitHub |
| `IDF_TARGETS` | `all` | 安装目标，多个芯片以逗号分隔 |
| `SMOKE_TARGET` | `esp32c3` | 构建自检芯片，须属于安装目标 |
| `RUN_SMOKE_TEST` | `1` | 设为 `0` 跳过构建自检 |
| `REGISTRY_REPO` | `172.16.4.2:5000/toolchain/esp-idf` | 供 `--registry-tag` 使用 |

构建其他正式版本时，传入带 `v` 的版本号并设置 `IDF_SHA256` 为对应完整发布包的 SHA-256。v6.1.1 的摘要固定在 Dockerfile 中。

## 验证记录

2026-12-18 在 Linux amd64 上验证了 `esp-idf:v6.1.1`。ESP32-C3 和 ESP32-S3 均通过断网 Hello World 编译，RISC-V 和 Xtensa GCC 均为 15.2.0。ESP32-C3 还通过了只读源码挂载、`docker exec`、入口覆盖及不可写缓存降级检查。两次独立容器编译共用一个新卷，第二次命中 457/459 次。镜像设置 `CCACHE_COMPILERCHECK=content`，避免重新生成的 GCC specs 文件仅因时间戳变化导致缓存失效。未进行烧录或硬件测试。
