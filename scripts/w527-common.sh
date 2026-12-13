#!/bin/sh
# W527 刷机脚本的公共环境加载与端口检查；由其他脚本 source，不单独执行。

# 加载同目录的本机配置，进入工作目录，并检查必需的外部工具和 FDL。
w527_load_env() {
  SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
  if [ -f "$SCRIPT_DIR/w527-env.local.sh" ]; then
    . "$SCRIPT_DIR/w527-env.local.sh"
  fi

  # 未显式指定时使用仓库默认：spd_dump 用 tools/ 内置版本，工作目录用仓库 work/。
  if [ -z "${SPD_DUMP:-}" ] && [ -f "$SCRIPT_DIR/../tools/spd_dump/spd_dump.exe" ]; then
    SPD_DUMP="$SCRIPT_DIR/../tools/spd_dump/spd_dump.exe"
  fi
  if [ -z "${W527_WORK:-}" ]; then
    W527_WORK="$SCRIPT_DIR/../work"
  fi
  : "${SPD_DUMP:?请在 w527-env.local.sh 或环境变量中设置 SPD_DUMP}"
  : "${FDL1:?请设置 W527 专用 FDL1 路径 FDL1}"
  : "${FDL2:?请设置 W527 专用 FDL2 路径 FDL2}"

  if [ ! -f "$SPD_DUMP" ]; then echo "找不到 SPD_DUMP: $SPD_DUMP" >&2; exit 1; fi
  if [ ! -f "$FDL1" ]; then echo "找不到 FDL1: $FDL1" >&2; exit 1; fi
  if [ ! -f "$FDL2" ]; then echo "找不到 FDL2: $FDL2" >&2; exit 1; fi

  # spd_dump 从 stdin 读取路径，MSYS 不会自动转换这里的 /d/... 路径。
  FDL1_CMD=$(w527_to_cmd_path "$FDL1")
  FDL2_CMD=$(w527_to_cmd_path "$FDL2")
  export FDL1_CMD FDL2_CMD

  mkdir -p "$W527_WORK" || exit 1
  cd "$W527_WORK" || exit 1
}

# 将 MSYS 路径转换为 spd_dump 可从标准输入识别的 Windows 盘符路径。
w527_to_cmd_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1"
  else
    printf '%s\n' "$1"
  fi
}

# 检查 SPRD U2S Diag 端口；非 Windows/Git Bash 环境不做 PnP 检测。
w527_port_ok() {
  if ! command -v powershell.exe >/dev/null 2>&1; then
    return 0
  fi
  powershell.exe -NoProfile -Command 'if (Get-PnpDevice -PresentOnly | Where-Object { $_.FriendlyName -match "U2S Diag|4D00" -and $_.Status -eq "OK" }) { exit 0 } else { exit 1 }' >/dev/null 2>&1
}

# 去掉 spd_dump 日志中的 NUL，再检查指定分区是否出现真实写入成功记录。
w527_write_ok() {
  _log=$1
  _part=$2
  tr -d '\000' < "$_log" 2>/dev/null | grep -qE "load_partition: ${_part},.*written:"
}
