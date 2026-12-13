# 进入 BROM、识别端口与全分区备份

本文记录 CD20 Max / W527 的实测进入方式。核心原则：**工具先等端口，人再让设备进 BROM；电脑上只保留一个刷机工具实例。**

## 1. 准备

- 安装与刷机工具匹配的 SPRD 驱动。设备正常时可能显示为 `SPRD U2S Diag`，硬件 ID 为 `VID_1782&PID_4D00`。
- 使用质量可靠、支持数据的 USB 线，优先直接连接电脑 USB 口，避免扩展坞。
- 取得 **W527 专用**的 `fdl1-sign.bin`、`fdl2-sign.bin`；`spd_dump` 已内置在 `tools/spd_dump/`。不要直接套用其他 ums9230 设备的 FDL 地址或文件。
- 预留足够磁盘空间。本机 `system` 分区约 4000 MiB，`userdata` 可能很大；`r all` 的完整备份可能需要数十 GB。
- 新建一个**只保存在本地、不进入 git** 的工作目录，例如 `D:\w527-backup\`。

外部工具和社区 FDL 来源见 [../LINKS.md](../LINKS.md)。`spd_dump` 直接使用仓库内置副本 `tools/spd_dump/`；FDL 与密钥获取后放入 `tools/locked/`，执行 `bash tools/verify-tools.sh` 校验哈希一致再使用。

## 2. 为什么必须先运行工具

该机的 BROM 下载口空闲约 10 秒就可能失效。失效后，Windows 设备管理器里可能仍能看到端口，甚至硬件 ID 正常，但握手会一直失败。

正确顺序：

```text
启动 spd_dump 并设置较长 --wait
        ↓
手表关机、按住侧键
        ↓
插入 USB，保持按键片刻
        ↓
工具发现端口并立即发送 FDL1
```

如果先插 USB 再慢慢输入命令，很可能已经错过窗口。

## 3. 本机按键经验

1. 先在电脑上启动备份命令或脚本。
2. 将手表关机。若死机，可长按电源键直到黑屏/断电；不确定状态时等待足够长时间。
3. 按住侧按钮。本机经验是同时按住**摄像头键 + 指纹键**（不同批次可能不同，可逐个组合尝试）。
4. 插入 USB，继续保持数秒，再松开。
5. 观察设备管理器和工具输出。出现下载端口与 `SEND fdl1` 等握手信息后，不要再拔线或操作按键。

若只进入充电、正常开机或 ADB，而没有被工具接管：

- 拔线，彻底关机后重试；
- 换按键组合，避免只按电源键；
- 确认没有另一个 `spd_dump`、sfd_tool 或刷机工具正在等待；
- 检查驱动与 USB 线；
- 每次重新进入 BROM，不要试图唤醒一个已经僵死的下载会话。

## 4. 手工命令流程

让 `spd_dump` 等待 120 秒，然后进入 BROM。工具接管后依次输入或通过管道发送：

```text
fdl fdl1-sign.bin 0x5500
fdl fdl2-sign.bin 0x9efffe00
exec
r all
poweroff
```

注意：

- `fdl1` 的加载地址为 `0x5500`；
- `fdl2` 的加载地址为 `0x9efffe00`；
- 文件名应替换成你实际使用的 W527 文件；
- 如果工具的新版本要求额外参数，以该工具说明为准，但不要随意套用其他平台的 `loadexec`、地址或分区布局。

## 5. 使用参数化脚本

在 Git Bash/MSYS 中：

```bash
cp scripts/w527-env.example.sh scripts/w527-env.local.sh
```

编辑 `scripts/w527-env.local.sh`，至少设置 FDL（也可把 `FDL1/FDL2` 指向已校验的 `tools/locked/` 内文件）：

```sh
FDL1=/d/w527/fdl1-sign.bin
FDL2=/d/w527/fdl2-sign.bin
# 可选覆盖默认值：
# SPD_DUMP=/d/tools/spd_dump.exe      # 留空默认 tools/spd_dump/spd_dump.exe
# W527_WORK=/d/w527-backup            # 留空默认仓库内 work/（已 git 忽略）
```

然后执行：

```bash
bash scripts/brom-backup.sh
```

脚本生成的命令仍需要 FDL 和 spd_dump。它不会代替你安装驱动，也不会校验备份完整性；日志默认写到 `$W527_WORK/brom-backup.log`。

## 6. 判断备份是否真的成功

### 6.1 看 `written`，不要只看百分比

写入/读取单个分区时，关键日志形式为：

```text
load_partition: boot, target: 0x2300000, written: 0x2300000
```

部分版本输出十进制：

```text
load_partition: <part>, written: <size>
```

`written` 应与目标分区大小相符。对于本机 35 MiB 的 boot：

```text
0x2300000 = 36700160
```

进度条到 100% 后仍可能打印：

```text
usb_send failed (0 / 1)
```

这可能发生在数据实际写完之后，因此不要仅凭这行判定失败；但反过来，**只有进度条或 `usb_send failed`、没有 `written`，也不能认定成功**。

### 6.2 核对文件

备份结束后逐项检查：

- 是否生成 `partition_*.xml` 或等效分区表；
- `boot`、`vbmeta`、`vbmeta_bak`、`recovery` 是否存在且大小合理；
- `prodnv`、`l_fixnv1/2`、`l_runtimenv1/2`、`miscdata`、`persist` 是否存在；
- 大分区如 `system`、`vendor`、`product`、`userdata` 是否完整；
- 日志中是否有对应分区的读取完成/写入记录。

不要打开、修改或重命名 NV 文件后再尝试刷回。建议对关键小分区和 `boot/vbmeta` 做第二份离线副本，并计算 SHA-256：

```powershell
Get-FileHash .\boot.bin -Algorithm SHA256
Get-FileHash .\vbmeta.bin -Algorithm SHA256
```

哈希清单保存在本地即可；公开分享时不要附带可能暴露设备标识的原始文件。

## 7. 常见失败

| 现象 | 优先检查 |
|---|---|
| 工具一直 `wait`，设备只充电 | 按键组合、关机状态、USB 线/口、驱动；重新按“先等后插”操作。 |
| 端口出现后很快消失 | 下载口空闲超时、线缆/供电、工具未及时握手；重新进 BROM。 |
| 握手反复失败 | 是否有两个实例抢口；是否用错 FDL；彻底关闭所有刷机工具后重试。 |
| FDL1 成功、FDL2 失败 | FDL2 是否为 W527 专用、地址是否为 `0x9efffe00`；重新进 BROM。 |
| 某分区读取失败 | 记录分区名和错误，不要直接写回；尝试单独读取该分区并保留日志。 |
| 备份中有 `usb_send failed` | 搜索该分区的 `written` 记录并核对文件大小，不要盲目重复全量写入。 |

## 8. 备份的保存红线

以下文件可能含 IMEI、序列号、射频校准、密钥或用户数据：

```text
prodnv*
l_fixnv*
l_runtimenv*
miscdata*
persist*
userdata*
system*
vendor*
```

它们只应保存在你自己的加密/离线存储中，**不能提交到 GitHub、发到群里或传给陌生人“帮忙看看”**。本仓库的 `.gitignore` 已排除常见镜像、NV 和备份目录，但忽略规则不能替代分享前的人工检查。
