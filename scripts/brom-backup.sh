#!/bin/bash
# 进入 BROM 后执行全分区读取；不会自动覆盖、擦除或写入设备。
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/w527-common.sh"
w527_load_env

LOG="${LOG:-brom-backup.log}"
WAIT="${WAIT:-120}"

echo "请先运行本脚本，再让手表进入 BROM；请勿同时运行第二个 spd_dump。"
echo "备份保存到: $W527_WORK；日志: $LOG"
{
  printf 'fdl %s 0x5500\n' "$FDL1_CMD"
  printf 'fdl %s 0x9efffe00\n' "$FDL2_CMD"
  printf 'exec\n'
  printf 'r all\n'
  printf 'poweroff\n'
} | "$SPD_DUMP" --wait "$WAIT" 2>&1 | tee "$LOG"

echo "命令已结束。逐个核对日志中的 load_partition: <分区>, written: <大小>，并检查备份文件。"
echo "进度条 100% 后出现 usb_send failed 不一定代表失败；没有 written 记录不能视为成功。"
