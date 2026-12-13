#!/bin/sh
# 复制为 w527-env.local.sh 后按本机目录修改；local 文件不会进入 git。
# 路径请使用 MSYS/Git Bash 形式，例如 /c/Users/you/work/w527。
# FDL 和镜像路径尽量不要含空格；传给 spd_dump 前会自动转成 D:/... 形式。

# spd_dump 可执行文件；留空则使用仓库内置 tools/spd_dump/spd_dump.exe（固定版本）。
export SPD_DUMP="${SPD_DUMP:-}"
# W527 专用 FDL；本仓库不提供这些第三方二进制。
export FDL1="${FDL1:-/path/to/fdl1-sign.bin}"
export FDL2="${FDL2:-/path/to/fdl2-sign.bin}"
# 备份、镜像和日志目录；留空则使用仓库内 work/（已 git 忽略）。
export W527_WORK="${W527_WORK:-}"
export BOOT_IMAGE="${BOOT_IMAGE:-$W527_WORK/boot_patched.img}"
export STOCK_BOOT_IMAGE="${STOCK_BOOT_IMAGE:-$W527_WORK/boot_stock.img}"
export VBMETA_IMAGE="${VBMETA_IMAGE:-$W527_WORK/vbmeta_custom.img}"
# ADB 可执行文件；已在 PATH 中时保持 adb 即可。
export ADB="${ADB:-adb}"
