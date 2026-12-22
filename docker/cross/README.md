# 裸机交叉编译镜像

从仓库根目录构建 Linux amd64 镜像。两个目标可单独指定。

```bash
apptainer/scripts/build.py arm-gnu wch-riscv-gcc
apptainer/scripts/test.sh apptainer/output/{arm-gnu_v14.2.1,wch-riscv-gcc_v12.2.0}.sif
```

- Arm 使用 [Arm GNU Toolchain 14.2.Rel1](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads) 的 x86_64 Linux 归档。CMake 配置时指定 `-DCMAKE_C_COMPILER=arm-none-eabi-gcc -DCMAKE_ASM_COMPILER=arm-none-eabi-gcc`。镜像保留宿主 GCC，供原生测试使用。
- WCH 使用 [Community-PIO-CH32V 的 Linux GCC12 包](https://github.com/Community-PIO-CH32V/toolchain-riscv-linux/tree/fde267fb356efc11dee4c48ea58a1fd6dc787603)，提供 `WCH_TOOLCHAIN_BIN=/opt/cross/bin`。Linux 命令使用 `riscv-wch-elf-` 前缀，无 `.exe` 后缀。镜像未包含 PowerShell、厂商 BLE/ISP 静态库或烧录工具，项目应自行提供链接输入。
- 下载地址和 SHA-256 固定在 [docker-bake.hcl](../../docker-bake.hcl)。可将归档以对应的小写 SHA-256 命名放在本目录，构建时优先读取并校验。更新工具链时同步修改版本标签、校验值和 Dockerfile 中的版本检查。

测试在隔离的工作目录编译、链接最小程序，检查符号和二进制输出。Arm 测试还检查 Python 的 Unicorn、pyelftools、cryptography 模块。
