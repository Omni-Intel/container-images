# container-images

Omni-Intel 维护的容器镜像构建文件与测试脚本，覆盖 Debian 基础环境、嵌入式固件编译和 GPU 计算。

## 镜像目录

| 目录 | 用途 |
| --- | --- |
| [Debian 13](docker/debian/) | 构建基础镜像、通用工具环境及 Slurm、图像处理等专用镜像 |
| [Arm GNU 和 WCH RISC-V](docker/cross/) | 交叉编译 Cortex-M33 和 CH585 固件，提供 CMake、Ninja 和 Python 测试依赖 |
| [ESP-IDF](docker/esp-idf/README.md) | 编译 ESP 系列固件，验证离线构建和编译缓存 |
| [nRF Connect SDK](docker/ncs/README.md) | 使用 Nordic SDK、Zephyr 和配套工具链编译固件 |
| [NGC / CUDA](docker/ngc/) | 构建基于 NVIDIA CUDA 的 Python 环境，包括 MNE 和 PyTorch 相关镜像 |

## Apptainer

[Apptainer 构建与使用](apptainer/README.md)覆盖 HFD、NEMAR CLI、ArgyllCMS、Image Tools、Download Tools、NCS、ESP-IDF、Arm GNU 和 WCH RISC-V。在 Linux 构建机上运行以下命令，生成的 SIF 可复制到没有 Docker 的计算节点。

```bash
apptainer/scripts/build.py --all
apptainer/scripts/test.sh apptainer/output/*.sif
```

## 快速开始

以下示例使用 Bash 和支持 BuildKit 的 Docker。先克隆仓库，再从仓库根目录选择一组命令执行。

```bash
git clone git@github.com:Omni-Intel/container-images.git
cd container-images
```

### 使用 Docker Buildx Bake

在仓库根目录运行。默认组只构建 Debian 系列。Bake 根据 [docker-bake.hcl](docker-bake.hcl) 中的 `target:` 引用自动构建父镜像，无需提前创建本地标签。

```bash
# 查看 Slurm 的完整依赖链
docker buildx bake --print slurm

# 仅构建 Slurm 及其依赖，将最终镜像加载到本机
docker buildx bake --load slurm

# 构建并加载全部 9 个 Debian 镜像
docker buildx bake --load debian
```

| 构建组 | 单独构建时可用的目标 |
| --- | --- |
| `debian`（默认） | `localization`、`base`、`common`、`slurm`、`hfd`、`nemar-cli`、`argyllcms`、`image-tools`、`download-tools` |
| `toolchains` | `esp-idf`、`ncs` |
| `ngc` | `mnetorch`、`vanilla-cu126`、`vanilla-cu128` |

将组名或目标名传给 `docker buildx bake --load` 即可。`docker buildx bake --load toolchains` 会自动构建共享的 `localization` 父镜像，再构建 ESP-IDF 和 NCS。NGC 镜像需要下载较大的 CUDA 基础镜像。

构建参数传给拥有该步骤的目标。例如，构建图像工具时可通过 `docker buildx bake --load --set argyllcms.args.ARGYLL_VERSION=3.5.0 image-tools` 指定父镜像的 ArgyllCMS 版本。内部镜像源可分别通过 `argyllcms.args.ARGYLL_URL`、`slurm.args.APPTAINER_RELEASES` 和 `nemar-cli.args.GITHUB` 指定。

在 Buildx 0.29.0 上，`bake --check` 对依赖其他目标的构建可能报 `unsupported context source target`。可用 `--print` 检查依赖链，再执行实际构建。若要单独检查 Dockerfile，请先加载其父镜像，再运行 `docker build --check -f docker/debian/Dockerfile.common docker/debian` 等命令。

### Debian 13

下图中每个子镜像继承上一层的文件和配置。Debian 目录内的镜像标签统一为 `debian:13-slim-<名称>`，例如 `debian:13-slim-common`。

```text
debian:13-slim
└── localization       APT 软件源、证书和时区
    ├── base           命令行工具和 Bash 配置
    │   ├── common     nvtop、tmux、screen
    │   │   └── slurm  Slurm、Munge、Apptainer 和 Docker CLI
    │   ├── hfd        Hugging Face 下载工具
    │   └── nemar-cli  Bun、NEMAR CLI 和 git-annex
    ├── argyllcms      色彩管理工具（默认下载 x86_64 版）
    │   └── image-tools
    ├── download-tools 另从 Deno 镜像复制 deno
    ├── cross          Arm GNU 和 WCH RISC-V 工具链（toolchains 组）
    ├── esp-idf        ESP-IDF 工具链（toolchains 组）
    └── ncs            Nordic 工具链（toolchains 组）
```

#### 使用 docker build

从仓库根目录开始，按上图从父到子构建所需的分支。例如，构建 `common` 及其依赖可执行以下命令。

```bash
cd docker/debian
docker build -f Dockerfile.localization -t debian:13-slim-localization .
docker build -f Dockerfile.base -t debian:13-slim-base .
docker build -f Dockerfile.common -t debian:13-slim-common .
docker run --rm debian:13-slim-common cat /etc/os-release
```

所有子镜像都支持通过 `--build-arg BASE_IMAGE=...` 指定兼容的父镜像。更新父镜像后，请重新构建依赖它的子镜像。ArgyllCMS 版本和下载地址由 `Dockerfile.argyllcms` 的 `ARGYLL_VERSION` 和 `ARGYLL_URL` 控制。构建 `image-tools` 前请先构建所需版本的 `argyllcms`。

### ESP-IDF

构建工具链镜像，并用 ESP32-C3 作为目标芯片运行测试。

```bash
docker buildx bake --load localization
cd docker/esp-idf
bash scripts/build.sh v6.1.1
bash scripts/test.sh esp-idf:v6.1.1 esp32c3
```

### nRF Connect SDK

构建指定版本的 SDK 镜像。镜像源、工具链版本和验证步骤见 [NCS 构建指南](docker/ncs/README.md)。

```bash
docker buildx bake --load localization
cd docker/ncs
bash scripts/build.sh v3.4.1
```

### NGC vanilla 镜像

两个 vanilla 目标共用 [Dockerfile.vanilla](docker/ngc/Dockerfile.vanilla)。从仓库根目录执行以下任一命令即可构建对应版本。

```bash
docker buildx bake --load vanilla-cu126
docker buildx bake --load vanilla-cu128
```

| Bake 目标 | 镜像标签 | CUDA_VERSION | PYTHON_VERSION | TORCH_BACKEND | MAX_JOBS | UV_COMPILE_BYTECODE |
| --- | --- | --- | --- | --- | --- | --- |
| `vanilla-cu126` | `vanilla:cu126-py312` | 12.6.3 | 3.12 | cu126 | 1 | 0 |
| `vanilla-cu128` | `vanilla:cu128-py313` | 12.8.1 | 3.13 | cu128 | 2 | 1 |

`CUDA_VERSION` 选择 NVIDIA CUDA cuDNN devel UBI 9 基础镜像，`PYTHON_VERSION` 选择 uv 虚拟环境的解释器，`TORCH_BACKEND` 同时设置 `UV_TORCH_BACKEND` 和 PyTorch 软件包索引。Python 3.13 额外显式安装 `pip` 并固定 `numba==0.61.2`。两个目标均使用上海时区和 `C.UTF-8`。

直接执行 `docker build` 时默认采用 `vanilla-cu128` 配置。下面的命令使用另一组参数构建 `vanilla-cu126`。

```bash
docker build -f docker/ngc/Dockerfile.vanilla \
    --build-arg CUDA_VERSION=12.6.3 \
    --build-arg PYTHON_VERSION=3.12 \
    --build-arg TORCH_BACKEND=cu126 \
    --build-arg MAX_JOBS=1 \
    --build-arg UV_COMPILE_BYTECODE=0 \
    -t vanilla:cu126-py312 docker/ngc
```

可用 `docker buildx bake --print vanilla-cu126 vanilla-cu128` 核对参数和标签。更换 CUDA 版本时，请同时核对 PyTorch 索引和 vLLM、FlashAttention、Mamba 的二进制兼容性。`TORCH_BACKEND` 不会自动选择对应的 vLLM 构建。

## 在 GitHub Actions 中使用

[ESP-IDF 工作流示例](docker/esp-idf/examples/github-actions.yml)和 [NCS 工作流示例](docker/ncs/examples/github-actions.yml)展示了如何在 CI 中使用工具链镜像。
