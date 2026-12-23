# 裸机交叉编译镜像

从仓库根目录构建 Linux amd64 镜像。两个目标可单独指定。

```bash
apptainer/scripts/build.py arm-gnu wch-riscv-gcc
apptainer/scripts/test.sh apptainer/output/{arm-gnu_v14.2.1,wch-riscv-gcc_v12.2.0}.sif
```

- Arm 使用 [Arm GNU Toolchain 14.2.Rel1](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads) 的 x86_64 Linux 归档。CMake 配置时指定 `-DCMAKE_C_COMPILER=arm-none-eabi-gcc -DCMAKE_ASM_COMPILER=arm-none-eabi-gcc`。镜像保留宿主 GCC，供原生测试使用。
- WCH 使用 [Community-PIO-CH32V 的 Linux GCC12 包](https://github.com/Community-PIO-CH32V/toolchain-riscv-linux/tree/fde267fb356efc11dee4c48ea58a1fd6dc787603)，提供 `WCH_TOOLCHAIN_BIN=/opt/wch/ccache-bin`。Linux 命令使用 `riscv-wch-elf-` 前缀，无 `.exe` 后缀。镜像内置 [WCH CH585 EVT v1.9](https://github.com/openwch/ch585/tree/bd4cc37d2089bad2ca132a433755ecb0b0d1438e/EVT/EXAM)，不含 PowerShell 和烧录工具。
- 下载地址和 SHA-256 固定在 [docker-bake.hcl](../../docker-bake.hcl)。可将归档以对应的小写 SHA-256 命名放在本目录，构建时优先读取并校验。更新工具链时同步修改版本标签、校验值和 Dockerfile 中的版本检查。

测试在隔离的工作目录编译、链接最小程序，检查符号和二进制输出。Arm 测试还检查 Python 的 Unicorn、pyelftools、cryptography 模块。

## 编译缓存

Arm 镜像为 CMake 的 C 和 C++ 编译设置 ccache launcher。WCH 项目通过 `$WCH_TOOLCHAIN_BIN/riscv-wch-elf-gcc` 调用 ccache，实际 GCC 仍在 `/opt/cross/bin`，其余工具直接链接到原工具链。只调用 PATH 中的裸 GCC 会跳过缓存。

跨任务复用时将可写目录挂到 `/ccache` 并设置 `CCACHE_DIR=/ccache`。按项目和工具链版本分开管理，保持容器内源码和构建路径稳定。设置 `CCACHE_DISABLE=1` 可临时关闭。Docker 构建和 SIF 测试均运行 `test-ccache arm` 或 `test-ccache wch`，用独立临时目录验证重新编译命中缓存且目标文件一致。

## WCH CH585 SDK

Docker 和 SIF 使用相同的只读 SDK。构建时通过 `EVT_URL` 和 `EVT_SHA256` 固定官方归档，保留上游 LICENSE 和以下编译依赖。可按上文方式缓存 SDK 归档。

| 路径 | 用途 |
| --- | --- |
| `$WCH_SDK_ROOT` | `/opt/wch/sdk/CH585EVT/v1.9` |
| `$WCH_SDK_ROOT/EVT/EXAM/SRC` | 外设驱动、RVMSIS、启动代码及链接脚本 |
| `$WCH_SDK_ROOT/EVT/EXAM/BLE/{HAL,LIB}` | BLE HAL、头文件、调度汇编及预编译协议栈 |
| `$WCH_LIBRARY_DIR` | `/wch-libraries`，提供指向 SDK 中 `libISP585.a` 和 `libCH58xBLE.a` 的链接 |

使用 `-L"$WCH_LIBRARY_DIR" -lCH58xBLE -lISP585` 链接。官方 `HAL.h` 会先查找同目录的 `CONFIG.h`。项目有自定义 BLE 参数时，对 HAL 和应用 C 文件使用 `-include /path/to/project/CONFIG.h` 预先加载保留 `__CONFIG_H` 保护宏的项目配置，仅调整 `-I` 顺序可能仍会使用厂商默认值。旧宿主机挂载会遮挡同名目录，切换时须同步更新项目固定的库摘要并取消挂载。

```bash
docker buildx bake --load wch-riscv-gcc
docker run --rm --network none wch-riscv-gcc:v12.2.0 test-wch
```

升级 EVT 时同步更新 Bake 中的归档地址和摘要、Dockerfile 中的 SDK 路径及 [test-wch.sh](test-wch.sh) 中两个库的 SHA-256。自检使用 SDK 头文件编译并执行可重定位链接，确认两个库分别提供 BLE 和 Flash 函数。
