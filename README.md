# container-images

Omni-Intel 维护的容器镜像构建文件与测试脚本，覆盖 Debian 基础环境、嵌入式固件编译和 GPU 计算。

## 镜像目录

| 目录 | 用途 |
| --- | --- |
| [Debian 13](docker/debian/) | 构建基础镜像、通用工具环境及 Slurm、图像处理等专用镜像 |
| [ESP-IDF](docker/esp-idf/README.md) | 编译 ESP 系列固件，验证离线构建和编译缓存 |
| [nRF Connect SDK](docker/ncs/README.md) | 使用 Nordic SDK、Zephyr 和配套工具链编译固件 |
| [NGC / CUDA](docker/ngc/) | 构建基于 NVIDIA CUDA 的 Python 环境，包括 MNE 和 PyTorch 相关镜像 |

## 快速开始

以下示例使用 Bash 和支持 BuildKit 的 Docker。先克隆仓库，再从仓库根目录选择一组命令执行。

```bash
git clone git@github.com:Omni-Intel/container-images.git
cd container-images
```

### Debian 13

通用工具镜像的 Dockerfile 通过 `FROM debian:13-slim-base` 引用本地基础镜像。请按顺序构建，并保留第一个镜像的标签。

```bash
cd docker/debian
docker build -f Dockerfile.base -t debian:13-slim-base .
docker build -f Dockerfile.common -t debian:13-slim-common .
docker run --rm debian:13-slim-common cat /etc/os-release
```

### ESP-IDF

构建工具链镜像，并用 ESP32-C3 作为目标芯片运行测试。

```bash
cd docker/esp-idf
bash scripts/build.sh v6.1.1
bash scripts/test.sh esp-idf:v6.1.1 esp32c3
```

### nRF Connect SDK

构建指定版本的 SDK 镜像。镜像源、工具链版本和验证步骤见 [NCS 构建指南](docker/ncs/README.md)。

```bash
cd docker/ncs
bash scripts/build.sh v3.4.1
```

## 在 GitHub Actions 中使用

[ESP-IDF 工作流示例](docker/esp-idf/examples/github-actions.yml)和 [NCS 工作流示例](docker/ncs/examples/github-actions.yml)展示了如何在 CI 中使用工具链镜像。
