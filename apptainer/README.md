# Apptainer 镜像

Dockerfile 和根目录的 Bake 配置负责安装依赖、选择版本。[images.toml](images.toml) 选出需要生成 SIF 的 Bake 目标。多工具镜像直接从 Docker 转换，单命令工具和 SDK 通过 [defs/](defs/) 设置运行入口和自检。

## 构建

在 Linux 构建机的仓库根目录运行。需要 Python 3.11+、Docker Buildx Bake 和 Apptainer（已验证 1.3.0）。当前用户需能访问本机 Docker daemon。运行和测试生成的 SIF 只需要 Apptainer 和 Bash。

```bash
# 默认先执行 docker buildx bake --load，再从本地 Docker daemon 转换
apptainer/scripts/build.py hfd nemar-cli download-tools
apptainer/scripts/test.sh apptainer/output/*.sif

# 复用已加载的 Docker 镜像，跳过 Docker 构建
apptainer/scripts/build.py --local ncs esp-idf

# 在独立目录生成并测试全部镜像
apptainer/scripts/build.py --all --output-dir apptainer/output/release
apptainer/scripts/test.sh apptainer/output/release/*.sif
```

默认输出到已被 Git 忽略的 `apptainer/output/`。同名文件会阻止构建，确认需要替换时加 `--force`。每个文件在转换成功后单独写入目标位置。脚本通过 `docker buildx bake --print` 读取各目标的第一个标签，使用 `--local` 前请确认本机标签对应预期版本。

SDK 解包和压缩需要较多临时空间。可将 `APPTAINER_TMPDIR`（构建）和 `TMPDIR`（测试）指向空间充足、允许执行程序的本地目录。测试使用 `--containall` 和独立工作目录，避免写入真实 HOME 或受默认会话临时空间限制。

## 使用

以下示例在 `apptainer/output/` 下运行。工具链文件名中的版本跟随 Docker 标签变化。

| 文件 | 示例 |
| --- | --- |
| `hfd.sif` | `apptainer run hfd.sif --help` |
| `nemar-cli.sif` | `apptainer run nemar-cli.sif --version` |
| `argyllcms.sif` | `apptainer exec argyllcms.sif colprof -?` |
| `image-tools.sif` | `apptainer exec image-tools.sif magick -version` |
| `download-tools.sif` | `apptainer exec download-tools.sif openneuro --help` |
| `arm-gnu_v14.2.1.sif` | `apptainer exec arm-gnu_v14.2.1.sif arm-none-eabi-gcc --version` |
| `wch-riscv-gcc_v12.2.0.sif` | `apptainer exec wch-riscv-gcc_v12.2.0.sif riscv-wch-elf-gcc --version` |
| `ncs_v3.4.1.sif` | `apptainer run ncs_v3.4.1.sif west --version` |
| `esp-idf_v6.1.1.sif` | `apptainer run esp-idf_v6.1.1.sif idf.py --version` |

HFD 的帮助命令可能返回 1。HFD 和 NEMAR 的 `run` 会直接传参给工具，需要执行其他命令时用 `apptainer exec`。SDK 的 `run` 先加载开发环境，无参数时进入 Bash。编译缓存默认写入当前用户的 `$HOME/.cache/ccache`，可用 `--env CCACHE_DIR=/workspace/.ccache` 覆盖。

在宿主机项目目录内挂载可写工作区，编译产物会保留在宿主机。以下两条命令分别用于对应的 SDK 项目。

```bash
apptainer run -B "$PWD:/workspace" --pwd /workspace /path/to/ncs_v3.4.1.sif west build -b nrf52840dk/nrf52840 .
apptainer run -B "$PWD:/workspace" --pwd /workspace /path/to/esp-idf_v6.1.1.sif idf.py build
```

测试脚本按文件名选择检查项。工具镜像检查入口、依赖或图像读写，SDK 会实际编译 nRF52840 DK 和 ESP32-C3 的 Hello World 并检查产物；`ncs_*.sif` 同时验证镜像内置 `/extra/hal_stm32` 的固定提交与干净工作区。WCH 镜像还会检查[内置 CH585 EVT v1.9](../docker/cross/README.md) 的头文件、两个静态库的摘要与链接符号。测试不下载数据集，也不向硬件烧录固件。

新增目标时，在清单中添加同名 Bake 目标的节，并在测试脚本中补充对应检查。需要自定义入口时设置 `definition`，定义文件使用 `From: {{ image }}` 接收 Docker 标签。需要文件名带版本时设置 `versioned = true`。
