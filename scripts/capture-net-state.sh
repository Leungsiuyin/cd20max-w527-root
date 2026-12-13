#!/bin/bash
# 采集排障所需的网络、SIM、modem 属性和电量；输出位于仓库外的工作目录。
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ -f "$SCRIPT_DIR/w527-env.local.sh" ]; then . "$SCRIPT_DIR/w527-env.local.sh"; fi

ADB="${ADB:-adb}"
W527_WORK="${W527_WORK:?请设置 W527_WORK，避免把设备状态文件写进仓库}"
OUT="${OUT:-$W527_WORK/netstate.txt}"
mkdir -p "$W527_WORK"

adb_shell() {
  MSYS_NO_PATHCONV=1 "$ADB" shell "$1"
}

{
  echo "===== captured $(date) ====="
  echo "--- selected properties:"
  adb_shell 'getprop | grep -E "gsm.network.type|gsm.operator|gsm.sim.state|init.svc.cmd_services|persist.sys.cmdservice|modem"'
  echo "--- registry:"
  adb_shell 'dumpsys telephony.registry | grep -oE "regState=[A-Z_]+" | head -2'
  echo "--- battery:"
  adb_shell 'dumpsys battery | grep -E "level|powered"'
} > "$OUT" 2>&1

echo "已保存到 $OUT"
echo "分享前仍请人工检查内容；不要提供全量 bugreport、prodnv、NV 或备份镜像。"
