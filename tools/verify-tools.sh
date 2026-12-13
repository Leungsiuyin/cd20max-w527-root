#!/bin/bash
# 校验 tools 内置工具与 locked/ 中用户自备资源的 SHA256；哈希不符或缺失时明确报错。
set -u
cd "$(dirname "$0")" || exit 1

echo "=== 校验内置工具 ==="
ok=1
while read -r sum path; do
  case "$sum" in ''|'#'*) continue ;; esac
  case "$path" in locked/*) continue ;; esac
  if [ ! -f "$path" ]; then
    echo "缺失: $path"; ok=0; continue
  fi
  if echo "$sum  $path" | sha256sum -c - >/dev/null 2>&1; then
    echo "OK: $path"
  else
    echo "哈希不符: $path（上游可能已更新，禁止直接刷写，请核对来源）"; ok=0
  fi
done < SHA256SUMS

echo "=== 校验锁定资源 (locked/) ==="
if [ ! -d locked ]; then
  echo "locked/ 不存在：FDL 与密钥不随仓库分发，请按 README.md 获取后放入 locked/"
  missing=1
else
  missing=0
  while read -r sum path; do
    case "$sum" in ''|'#'*) continue ;; esac
    case "$path" in locked/*) ;; *) continue ;; esac
    if [ ! -f "$path" ]; then
      echo "缺失: $path"; missing=1; continue
    fi
    if echo "$sum  $path" | sha256sum -c - >/dev/null 2>&1; then
      echo "OK: $path"
    else
      echo "哈希不符: $path（不是本规划锁定的版本，勿用于本流程）"; missing=1
    fi
  done < SHA256SUMS
  if [ "$missing" = "0" ]; then
    echo "locked/ 全部就绪；在 w527-env.local.sh 中把 FDL1/FDL2 指向 locked/ 内文件即可"
  fi
fi

[ "$ok" = "1" ] || { echo "内置工具校验未通过"; exit 1; }
exit 0
