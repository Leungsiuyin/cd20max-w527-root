# boot 写入、bootloop 救砖与版本回退

本文只处理 **boot/vbmeta 相关的无法开机**。不要在未确认原因时格式化 `userdata`、写入全分区固件或刷其他设备的 `super`/`system`。

## 1. 先确认你有什么

救砖前最好具备：

- 本机原始 `boot`（可能叫 `boot.bin`，大小 36700160 字节）；
- 原始 `vbmeta` / `vbmeta_bak`；
- W527 专用 FDL、可用的 spd_dump 和驱动；
- 一份之前成功写入的 `boot_signed.img` 或 KernelPatch 输出；
- 完整备份与分区表。

如果没有原始 boot，不要随便下载同型号他人的 boot 直接写入。不同批次的内核、dtb、指纹/屏幕/ modem 配置和 AVB 链可能不同。

## 2. 标准修补与签名顺序

### 2.1 从原始 boot 开始

每次重新修补都使用**原始、未修改**的 boot，不要对已经带 KernelPatch/AVB footer 的镜像反复 patch。

```bash
cp boot_orig.img boot_patched_input.img
```

KernelPatch 命令示例：

```bash
kptools -p \
  -i boot_orig.img \
  -k kpimg \
  -s '<你的 superkey>' \
  -o boot_patched.img
```

版本必须是 **0.13.9 / 0.13.x 实测可用线**，直接使用仓库内置的 `tools/kp/kpimg` 与 `tools/kp/kptools-android`，不要替换为新版 kpimg。命令中的 `<superkey>` 是占位符，不代表仓库公开了一个通用密码；请使用自己设置且妥善保管的值。

### 2.2 重签时显式指定算法

本机 boot 为 35 MiB：

```text
partition_size = 36700160
partition_name = boot
```

示例：

```bash
cp boot_patched.img boot_signed.img

python tools/avbtool/avbtool.py add_hash_footer \
  --image boot_signed.img \
  --partition_name boot \
  --partition_size 36700160 \
  --algorithm SHA256_RSA4096 \
  --key /path/to/rsa4096_boot.pem
```

**容易遗漏的一点：** 当前部分 avbtool 的 `add_hash_footer` 默认 `--algorithm NONE`。只写 `--key rsa4096_boot.pem` 不等于 RSA4096 签名。若你的密钥算法不同，应使用与其匹配的 `--algorithm`，不要机械照抄。

可用以下命令检查 footer、算法和描述符：

```bash
python tools/avbtool/avbtool.py info_image --image boot_signed.img
```

如果输出提示镜像太大，先确认：

- 是否对已经附加过 vbmeta 的镜像再次 add_hash_footer；
- `--partition_size` 是否与真实 boot 分区一致；
- KernelPatch 输出是否异常增大；
- 是否错误地把其他分区镜像当成 boot。

不要通过截断镜像来“解决”空间不足。

## 3. 写入 boot

### 3.1 手工流程

先启动工具等待，再让设备进入 BROM。依次执行：

```text
fdl fdl1-sign.bin 0x5500
fdl fdl2-sign.bin 0x9efffe00
exec
w boot boot_signed.img
poweroff
```

成功判据：

```text
load_partition: boot, target: 0x2300000, written: 0x2300000
```

或：

```text
load_partition: boot, written: 36700160
```

之后出现 `usb_send failed` 不一定会破坏已完成的写入。反之，若没有 `written`，不要把 100% 进度条当成成功。

### 3.2 脚本流程

复制并编辑本机配置：

```bash
cp scripts/w527-env.example.sh scripts/w527-env.local.sh
```

设置 `BOOT_IMAGE=/path/to/boot_signed.img`，然后：

```bash
bash scripts/flash-boot.sh
```

脚本每轮会重新检查端口，只有日志匹配 `load_partition: boot, ... written:` 才报告成功。它默认重试 20 轮，可用 `ROUNDS` 和 `WAIT` 环境变量调整。

确认成功后：

1. 停止重复刷机；
2. 正常开机，首次启动可能比平时慢；
3. 若进入系统，先验证 root、网络和 SIM，再做其他修改；
4. 不要立刻点击 APatch 的“更新内核补丁”。

## 4. bootloop 后的第一步

1. 不要恢复出厂、不要格式化 userdata，除非你明确接受数据丢失且其他方法均失败。
2. 保存当前刷机日志。
3. 确认故障前最后写入的是 boot 还是 vbmeta，以及具体文件来源。
4. 重新进 BROM，用自己的原始 boot 写回。
5. 如果此前动过 vbmeta，再考虑恢复原始 vbmeta；一次只改一个变量，便于判断。
6. 写回成功后 `poweroff`，再正常开机。

## 5. 一键救砖脚本

在 `w527-env.local.sh` 中设置：

```sh
STOCK_BOOT_IMAGE=/path/to/boot_orig.img
STOCK_VBMETA_IMAGE=/path/to/vbmeta_orig.img
```

只恢复 boot：

```bash
bash scripts/rescue-stock.sh
```

同时恢复原始 vbmeta：

```bash
RESTORE_VBMETA=1 bash scripts/rescue-stock.sh
```

脚本只执行 `w boot`，以及在 `RESTORE_VBMETA=1` 时先执行 `w vbmeta`；不会触碰 `userdata`、NV 或其他分区。成功条件同样是日志中出现 boot 的 `written`。

## 6. vbmeta 的处理

本机实测：

- 不刷 vbmeta，修补并重签后的 boot 也能启动；
- 如使用禁用校验的 vbmeta，必须确认其来源、flag 和公钥链与设备/工具匹配；
- 公开的 OEM key 资料见 [../LINKS.md](../LINKS.md)，但“密钥公开”不代表可以把私钥重新打包进本仓库，也不代表适用于所有批次。

若恢复原始 boot 后仍无法启动，且你之前刷过 vbmeta，可恢复原始 vbmeta 再试。`vbmeta_bak` 是否应一起恢复，需根据本机 AVB 链和实际分区内容判断；不要无差别写所有 `_bak` 分区。

## 7. Magisk / 新版 KernelPatch 导致的 bootloop

典型原因不是“root 没刷好”，而是 boot 镜像结构不兼容：

- 本机 boot 为 legacy、无 ramdisk，`RAMDISK_SZ=0`；
- Magisk 的常规注入依赖 ramdisk，可能使 init 崩溃；
- KernelPatch 4.x/5.x（包括 FolkPatch 4.x+）在本机也有 bootloop 报告；
- APatch 内“更新内核补丁”可能把可用的 0.13.x 替换成不兼容版本。

处理方式仍是写回原始 boot，再重新使用 **KP 0.13.9** 修补。不要在 bootloop 状态下反复安装不同版本的 Magisk 模块。

## 8. 仍无法进入 BROM 或写入失败

按顺序排查：

1. 电脑是否识别 `SPRD U2S Diag` / `VID_1782&PID_4D00`；
2. 是否有两个 spd_dump/sfd_tool 实例抢占端口；
3. 是否先启动等待，再按侧键插 USB；
4. 换 USB 线、USB 口，重新安装驱动；
5. FDL1/FDL2 是否确实为 W527 文件、地址是否正确；
6. 日志是否停在 FDL1、FDL2、exec 或具体分区写入阶段；
7. 是否能单独 `r boot`、`r vbmeta` 并核对大小。

如果 BROM 本身仍可连接，通常还有较强的恢复空间；如果设备完全无枚举、无充电反应，应先检查硬件/供电，而不是盲目发送全分区写入命令。

## 9. 求助时提供什么

提供脱敏后的：

- 故障前操作（boot、vbmeta、模块或系统修改）；
- spd_dump 完整关键日志，尤其是 FDL 和 `load_partition` 行；
- boot 大小、来源、`info_image` 输出；
- 当前使用的 KP/APatch 版本；
- 能否进入 BROM、端口是否出现。

不要提供 IMEI、序列号、superkey、私钥、NV 分区或完整备份。
