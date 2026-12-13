#!/bin/bash
# bootloop 救砖：写回原始 boot；可选同时恢复原始 vbmeta。
# 不会自动格式化 userdata，也不会写入其他分区。
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/w527-common.sh"
w527_load_env

STOCK_BOOT_IMAGE="${STOCK_BOOT_IMAGE:-$W527_WORK/boot_stock.img}"
STOCK_VBMETA_IMAGE="${STOCK_VBMETA_IMAGE:-$W527_WORK/vbmeta_original.img}"
RESTORE_VBMETA="${RESTORE_VBMETA:-0}"
LOG="${LOG:-rescue-stock.log}"
ROUNDS="${ROUNDS:-20}"
WAIT="${WAIT:-120}"

if [ ! -f "$STOCK_BOOT_IMAGE" ]; then echo "找不到原始 boot: $STOCK_BOOT_IMAGE" >&2; exit 1; fi
if [ "$RESTORE_VBMETA" = "1" ] && [ ! -f "$STOCK_VBMETA_IMAGE" ]; then
  echo "RESTORE_VBMETA=1 但找不到原始 vbmeta: $STOCK_VBMETA_IMAGE" >&2
  exit 1
fi
STOCK_BOOT_CMD=$(w527_to_cmd_path "$STOCK_BOOT_IMAGE")
STOCK_VBMETA_CMD=$(w527_to_cmd_path "$STOCK_VBMETA_IMAGE")

for round in $(seq 1 "$ROUNDS"); do
  echo "=== 救砖第 $round/$ROUNDS 轮；按住侧键插入 USB，让工具先等待 ==="
  if ! w527_port_ok; then sleep 3; continue; fi
  sleep 4
  : > "$LOG"

  {
    printf 'fdl %s 0x5500\n' "$FDL1_CMD"; sleep 8
    printf 'fdl %s 0x9efffe00\n' "$FDL2_CMD"; sleep 8
    printf 'exec\n'; sleep 10
    if [ "$RESTORE_VBMETA" = "1" ]; then
      printf 'w vbmeta %s\n' "$STOCK_VBMETA_CMD"; sleep 30
    fi
    printf 'w boot %s\n' "$STOCK_BOOT_CMD"; sleep 180
    printf 'poweroff\n'
  } | "$SPD_DUMP" --wait "$WAIT" >> "$LOG" 2>&1

  if w527_write_ok "$LOG" boot; then
    echo "RESCUE-BOOT-WRITTEN: 已确认 boot written；请断电后正常开机。"
    exit 0
  fi

  echo "尚未确认 boot 写入成功，5 秒后重试；末尾日志："
  tr -d '\000' < "$LOG" | tail -5
  sleep 5
done

echo "救砖写入未确认成功；不要继续反复格式化或刷其他分区。" >&2
exit 1
