#!/bin/bash
# 谨慎写入单个 boot 分区；只有日志出现 boot written 才停止重试。
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/w527-common.sh"
w527_load_env

BOOT_IMAGE="${BOOT_IMAGE:-$W527_WORK/boot_patched.img}"
LOG="${LOG:-boot-flash.log}"
ROUNDS="${ROUNDS:-20}"
WAIT="${WAIT:-120}"

if [ ! -f "$BOOT_IMAGE" ]; then echo "找不到待写入镜像: $BOOT_IMAGE" >&2; exit 1; fi
BOOT_IMAGE_CMD=$(w527_to_cmd_path "$BOOT_IMAGE")

for round in $(seq 1 "$ROUNDS"); do
  echo "=== 第 $round/$ROUNDS 轮，等待 BROM 下载口（$(date '+%T')） ==="
  if ! w527_port_ok; then
    echo "下载口尚未就绪，3 秒后重试；请断电、按住侧键并插入 USB。"
    sleep 3
    continue
  fi
  sleep 4
  : > "$LOG"

  {
    printf 'fdl %s 0x5500\n' "$FDL1_CMD"; sleep 8
    printf 'fdl %s 0x9efffe00\n' "$FDL2_CMD"; sleep 8
    printf 'exec\n'; sleep 10
    printf 'w boot %s\n' "$BOOT_IMAGE_CMD"; sleep 180
    printf 'poweroff\n'
  } | "$SPD_DUMP" --wait "$WAIT" >> "$LOG" 2>&1

  if w527_write_ok "$LOG" boot; then
    echo "BOOT-WRITTEN: 日志已有 load_partition: boot, written 记录。"
    echo "先正常开机验证，不要重复刷写。"
    exit 0
  fi

  echo "本轮未确认写入成功；保留日志 $LOG，5 秒后重试。"
  sleep 5
done

echo "已达最大轮次仍未确认成功；请检查 $LOG、驱动、FDL 和下载口。" >&2
exit 1
