# tools — 内置开源工具与锁定资源

本目录收录**可再分发的开源工具**，避免上游更新导致脚本/文档不兼容；并锁定**不可重传资源**（FDL、OEM 密钥）的确切版本指纹。仓库的目录职责划分：`netmon/`、`watch_netfix/`、`scripts/`、`docs/` 是本项目原创代码与文档；`tools/` 是引入的第三方工具；`work/` 是运行工作目录（备份、镜像、日志，不入库）。

## 内置工具（可直接使用）

| 路径 | 内容 | 来源 | 许可证 |
|---|---|---|---|
| `spd_dump/spd_dump.exe` | SPRD BROM 刷机工具（dev_241116 构建） | https://github.com/TomKing062/spreadtrum_flash | GPL-3.0 |
| `spd_dump/libusb-1.0.dll` | spd_dump 运行依赖 | https://github.com/libusb/libusb | LGPL-2.1 |
| `avbtool/avbtool.py` | AVB 签名工具（AOSP 版本） | https://android.googlesource.com/platform/external/avb | Apache-2.0 |
| `kp/kpimg` | KernelPatch 内核镜像（实测 0.13.9 线） | https://github.com/bmax121/KernelPatch | GPL-3.0 |
| `kp/kptools-android` | kptools（AArch64，推送到手表执行） | https://github.com/bmax121/KernelPatch | GPL-3.0 |
| `ecj/ecj.jar` | Eclipse Compiler for Java 3.33 | https://download.eclipse.org/jdt/core/ | EPL-2.0 |

校验值见 [SHA256SUMS](SHA256SUMS)。GPL/LGPL 项目的完整源码以上游仓库为准；本目录二进制仅作版本固定，修改请遵循相应许可证。

⚠️ KernelPatch 红线不变：**只用 0.13.x 线**。即使上游发布新版，也不要替换 `kpimg`/`kptools-android` 后直接刷写（新版实测 bootloop）。

## 锁定资源（不随仓库分发）

以下文件**有意不入库**（版权/合规原因），但版本指纹在此固定。请自行获取后放入 `tools/locked/`，用 `bash tools/verify-tools.sh` 校验；上游变动导致哈希不符时脚本会明确报错。

| 文件 | SHA256 | 大小 | 获取途径 |
|---|---|---|---|
| `locked/fdl1-sign.bin` | `a3e7d44dba883c5d7fea4a113097f62ce6c9223e0f72baee054ac70e83eee68d` | 47076 | 社区资源：fullandroidwatch.org 帖 74462 / AILIFE Drive（见 [../LINKS.md](../LINKS.md)），须为 **W527 专用**版 |
| `locked/fdl2-sign.bin` | `61f03e4d9aefd3c1ef467df74773da7bc57cbfd21c5207065c4af7d2aa7a81db` | 572180 | 同上 |
| `locked/rsa4096_boot.pem` | `d7352aa740a6d73dd9a454db98ed9b018580bfc2940cc7f38512b2918abae97c` | 3243 | 公开 OEM key：https://github.com/TheGammaSqueeze/UnisocBypass |

获取后不要提交这些文件——`.gitignore` 已忽略 `tools/locked/`。
