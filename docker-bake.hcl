group "default" {
  targets = ["debian"]
}

group "debian" {
  targets = ["localization", "base", "common", "slurm", "hfd", "nemar-cli",
             "argyllcms", "image-tools", "download-tools"]
}

# Child Dockerfiles use local tags outside Bake. Inside Bake, resolve the
# parent directly from its build target, even on an empty builder.
target "_debian-child" {
  context = "docker/debian"
  args = { BASE_IMAGE = "parent" }
}

target "localization" {
  context = "docker/debian"
  dockerfile = "Dockerfile.localization"
  tags = ["debian:13-slim-localization"]
}

target "base" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:localization" }
  dockerfile = "Dockerfile.base"
  tags = ["debian:13-slim-base"]
}

target "common" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:base" }
  dockerfile = "Dockerfile.common"
  tags = ["debian:13-slim-common"]
}

target "slurm" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:common" }
  dockerfile = "Dockerfile.slurm"
  tags = ["debian:13-slim-slurm"]
}

target "hfd" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:base" }
  dockerfile = "Dockerfile.hfd"
  tags = ["debian:13-slim-hfd"]
}

target "nemar-cli" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:base" }
  dockerfile = "Dockerfile.nemar-cli"
  tags = ["debian:13-slim-nemar-cli"]
}

target "argyllcms" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:localization" }
  dockerfile = "Dockerfile.argyllcms"
  tags = ["debian:13-slim-argyllcms"]
}

target "image-tools" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:argyllcms" }
  dockerfile = "Dockerfile.image-tools"
  tags = ["debian:13-slim-image-tools"]
}

target "download-tools" {
  inherits = ["_debian-child"]
  contexts = { parent = "target:localization" }
  dockerfile = "Dockerfile.download-tools"
  tags = ["debian:13-slim-download-tools"]
}

group "toolchains" {
  targets = ["esp-idf", "ncs", "arm-gnu", "wch-riscv-gcc"]
}

target "_toolchain" {
  platforms = ["linux/amd64"]
  contexts = { "debian:13-slim-localization" = "target:localization" }
}

target "esp-idf" {
  inherits = ["_toolchain"]
  context = "docker/esp-idf"
  args = { IDF_VERSION = "v6.1.1" }
  tags = ["esp-idf:v6.1.1"]
}

target "ncs" {
  inherits = ["_toolchain"]
  context = "docker/ncs"
  args = {
    NCS_VERSION = "v3.4.1"
    HAL_STM32_REPO = "https://github.com/zephyrproject-rtos/hal_stm32.git"
    HAL_STM32_COMMIT = "c9550199186236d610092f4005f8c9bae2a6bfcf"
  }
  tags = ["ncs:v3.4.1"]
}

group "ngc" {
  targets = ["mnetorch", "vanilla-cu126", "vanilla-cu128"]
}

target "mnetorch" {
  context = "docker/ngc"
  dockerfile = "Dockerfile.mnetorch"
  tags = ["mnetorch:cu128-py311"]
}

target "_vanilla" {
  context = "docker/ngc"
  dockerfile = "Dockerfile.vanilla"
}

target "vanilla-cu126" {
  inherits = ["_vanilla"]
  args = {
    CUDA_VERSION        = "12.6.3"
    PYTHON_VERSION      = "3.12"
    TORCH_BACKEND       = "cu126"
    UV_COMPILE_BYTECODE = "0"
    MAX_JOBS            = "1"
  }
  tags = ["vanilla:cu126-py312"]
}

target "vanilla-cu128" {
  inherits = ["_vanilla"]
  args = {
    CUDA_VERSION        = "12.8.1"
    PYTHON_VERSION      = "3.13"
    TORCH_BACKEND       = "cu128"
    UV_COMPILE_BYTECODE = "1"
    MAX_JOBS            = "2"
  }
  tags = ["vanilla:cu128-py313"]
}

target "arm-gnu" {
  inherits = ["_toolchain"]
  context = "docker/cross"
  target = "arm"
  args = {
    URL = "https://developer.arm.com/-/media/Files/downloads/gnu/14.2.rel1/binrel/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz"
    SHA256 = "62a63b981fe391a9cbad7ef51b17e49aeaa3e7b0d029b36ca1e9c3b2a9b78823"
  }
  tags = ["arm-gnu:v14.2.1"]
}

target "wch-riscv-gcc" {
  inherits = ["_toolchain"]
  context = "docker/cross"
  target = "wch"
  args = {
    URL = "https://codeload.github.com/Community-PIO-CH32V/toolchain-riscv-linux/tar.gz/fde267fb356efc11dee4c48ea58a1fd6dc787603"
    SHA256 = "b32fa4606e2c5bea4e3572cf74ff25eb2b444ab518650529551e03dae78dbbcd"
    EVT_URL = "https://codeload.github.com/openwch/ch585/tar.gz/bd4cc37d2089bad2ca132a433755ecb0b0d1438e"
    EVT_SHA256 = "9e3d8d5baaee7ca371e6b1b44b00441af137fae61944be3ccfb6bdb9ebd8ff7d"
  }
  tags = ["wch-riscv-gcc:v12.2.0"]
}
