# CD20 Max / W527 Root、救砖与网络修复

[English (brief)](README_EN.md) · [已知问题](docs/known-bugs.md) · [BROM 进入方法](docs/brom-entry.md) · [boot 修复与救砖](docs/boot-repair.md) · [运营商注册](docs/carrier-registration.md) · [外部资源](LINKS.md)

这里整理 CD20 Max 儿童手表（BiDeZhi `CD_Watch_A`，紫光展锐 **W527 / uws6152_1h10_gofu**）的 BROM 备份、APatch/KernelPatch root、AVB 重签、boot 救砖，以及两个原创网络修复工具：

- **NetMon2**：查看注网/SIM/信号，支持飞行模式重搜、重启 RIL、重载 modem 和固定运营商码手动注册。
- **watch_netfix**：APatch 模块，开机后自动检查注网，必要时逐级恢复，可在模块列表中停用。

> 本仓库不提供任何设备分区备份、FDL、签名私钥、第三方刷机程序或设备标识。你必须使用**自己设备**的备份和从官方来源取得的工具。

## 免责声明

刷机、解锁、root 和写入 boot/vbmeta 可能导致设备无法启动、失去保修、移动网络异常或数据丢失；操作错误还可能覆盖 NV/校准数据，造成难以恢复的基带问题。

- 先完整备份，并单独妥善保存 `boot`、`vbmeta`、`prodnv`、`l_fixnv1/2`、`l_runtimenv1/2` 等分区。
- 不要把备份、日志、全量 bugreport、NV 文件或序列号/IMEI 发布到公开 Issue。
- 本项目文档仅记录已验证路径和排障经验，不保证适用于所有批次。
- 一切操作由你自行决定并承担风险；作者不对设备损坏或数据损失负责。

## 适合人群

适合已经能安装 ADB 驱动、使用命令行、理解“分区镜像不能混用”的用户。若你只有一块手表且没有原始 boot/vbmeta 备份，请先想清楚救砖路径，不要直接刷入陌生人的 boot 或全分区镜像。

## 设备事实

| 项目 | 值 |
|---|---|
| 设备 | CD20 Max 儿童手表（白牌/山寨，存在不同批次） |
| 品牌/型号 | BiDeZhi `CD_Watch_A` |
| SoC | UNISOC W527，平台代号 `uws6152_1h10_gofu`，ums9230 家族手表 SKU |
| 系统 | Android 9 |
| 分区形态 | 单 A 分区，无 super、无 A/B；legacy boot，`RAMDISK_SZ=0` |
| 存储/分区 | 资料为 64GB eMMC；实测分区表 42 项 |
| BL/fastboot | BL 锁定；fastboot 路径不可用/被拒绝，救砖走 BROM |
| 下载端口 | `SPRD U2S Diag`，VID `1782`，PID `4D00` |
| 社区 | fullandroidwatch.org 帖 74462，链接见 [LINKS.md](LINKS.md) |

不同批次的分区大小、固件和密钥可能不同。以下命令中的 `36700160` 字节只对应本机实测的 35 MiB `boot` 分区；换设备后必须重新核对。

## 端到端流程

```text
关机并进入 BROM
   ↓ 工具先启动并等待，再插 USB
加载 W527 专用 fdl1 / fdl2 → exec
   ↓
r all 全分区备份 → 核对 written 记录并离线保存
   ↓
取出自己的原始 boot → KernelPatch 0.13.9 补丁
   ↓
AVB 重签 boot（可选按实测处理 vbmeta）
   ↓
w boot 写入 → 核对 load_partition: boot, written
   ↓
poweroff → 正常开机 → 安装/激活 APatch
   ↓
按需安装 NetMon2 与 watch_netfix
```

## 快速开始

### 1. 准备工具和文件

仓库已在 `tools/` 内置固定版本的开源工具，避免上游更新导致不兼容：

| 工具 | 位置 |
|---|---|
| `spd_dump`（dev_241116 构建） | `tools/spd_dump/spd_dump.exe` |
| **KernelPatch 0.13.x** `kpimg` / `kptools-android` | `tools/kp/` |
| `avbtool` | `tools/avbtool/avbtool.py` |
| ECJ 编译器（构建 App 用） | `tools/ecj/ecj.jar` |

先执行 `bash tools/verify-tools.sh` 校验内置文件完整性。

仍需自行获取（不随仓库分发，指纹已锁定于 [tools/README.md](tools/README.md)）：

1. **W527 专用**的 `fdl1-sign.bin`、`fdl2-sign.bin`（社区资源，来源见 [LINKS.md](LINKS.md)）；
2. 与设备匹配的 AVB 签名密钥（公开 OEM key 见 [LINKS.md](LINKS.md)）；
3. Android platform-tools（ADB）和正确的 SPRD 驱动；
4. Python（运行 avbtool）与 APatch App。

获取后放入 `tools/locked/` 并再次运行 `tools/verify-tools.sh`，哈希不符会明确报错。不要把 FDL、密钥或备份提交进本仓库。

### 2. 进入 BROM 并全量备份

核心顺序：

```text
fdl fdl1-sign.bin 0x5500
fdl fdl2-sign.bin 0x9efffe00
exec
r all
poweroff
```

操作要点：

1. 先启动 `spd_dump --wait 120` 或备份脚本，让电脑处于等待状态。
2. 手表关机，按住侧按钮（本机经验为摄像头 + 指纹键），再插入 USB。
3. 设备管理器出现 `SPRD U2S Diag`（`VID_1782&PID_4D00`）后继续。
4. 只能运行一个 `spd_dump` 实例；两个实例同时等口会互相抢占。
5. 下载口空闲约 10 秒可能僵死：看似仍枚举正常，却无法握手。需要重新进 BROM，并让工具先等。

`r all` 的成功判据是日志中出现：

```text
load_partition: <part>, written: <size>
```

进度条到 100% 后仍可能出现假的 `usb_send failed`，数据有时已经写入；但**没有 `written` 记录就不能据此认定成功**。备份结束后检查文件数量、大小和日志，尤其确认 NV 分区与 boot/vbmeta。

Git Bash 下可使用参数化脚本：

```bash
cp scripts/w527-env.example.sh scripts/w527-env.local.sh
# 编辑 w527-env.local.sh，设置 FDL1/FDL2（可指向 tools/locked/ 内文件）
bash scripts/brom-backup.sh
```

`w527-env.local.sh` 已被 `.gitignore` 忽略。详见 [docs/brom-entry.md](docs/brom-entry.md)。

### 3. 使用 KernelPatch 0.13.9 修补 boot

从自己的备份中取得原始 boot。备份文件名可能是 `boot.bin`，复制为 `boot_orig.img` 即可，不要使用其他设备的镜像。

可在手表的 ADB shell 中运行 `kptools-android`。先把自己的原始 boot 和仓库内置的 `tools/kp/kpimg`、`tools/kp/kptools-android` 推送到 `/data/local/tmp`：

```bash
adb push boot_orig.img /data/local/tmp/
adb push tools/kp/kpimg /data/local/tmp/kpimg
adb push tools/kp/kptools-android /data/local/tmp/kptools
adb shell
su
cd /data/local/tmp
chmod 755 kptools
./kptools -p -i boot_orig.img -k kpimg -s '替换为你自己的 superkey' -o boot_patched.img
exit
exit
adb pull /data/local/tmp/boot_patched.img .
```

superkey 是之后在 APatch App 中激活所需的密码，请自行妥善保管，不要写进公开脚本或 Issue。

**版本红线：**

- 不要使用 Magisk：本机 boot 为 legacy、无 ramdisk，注入 ramdisk 会导致 init 崩溃和 bootloop。
- 不要使用 KernelPatch 4.x/5.x；含这些版本的 FolkPatch 4.x+ 同样出现 bootloop。实测可用的是 **0.13.9 / 0.13.x 一线**。
- 安装 APatch 后不要点击“更新内核补丁”，否则可能替换为不兼容的新版 KP 并导致 bootloop。

### 4. 重签 AVB

本机 `boot` 分区为 35 MiB：

```text
35 × 1024 × 1024 = 36700160 字节（十六进制 0x2300000）
```

使用与设备匹配的密钥。下面的 `--algorithm` 不能省略：avbtool 的 `add_hash_footer` 默认算法是 `NONE`，只传 `--key` 并不会执行 RSA4096 签名。avbtool 使用仓库内置副本 `tools/avbtool/avbtool.py`：

```bash
cp boot_patched.img boot_signed.img

python tools/avbtool/avbtool.py add_hash_footer \
  --image boot_signed.img \
  --partition_name boot \
  --partition_size 36700160 \
  --algorithm SHA256_RSA4096 \
  --key /path/to/rsa4096_boot.pem
```

如果 avbtool 报告镜像超过可容纳大小，先检查 KP 输出是否已带旧 footer、文件是否被错误填充，不要直接截断。可进一步用 `python tools/avbtool/avbtool.py info_image --image boot_signed.img` 核对。

关于 vbmeta：

- 实测**不刷 vbmeta 也能启动**。
- 如确需刷入禁用校验的 vbmeta，只使用来源可信、与本机匹配的版本；社区公开的 OEM key 和相关资源见 [LINKS.md](LINKS.md)。
- 不要在未保存原始 `vbmeta` / `vbmeta_bak` 的情况下反复试验。

### 5. 写回 boot

BROM 握手后执行：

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

或十进制的 `written: 36700160`。同样不要只看进度条或 `usb_send failed`。

也可使用：

```bash
bash scripts/flash-boot.sh
```

该脚本只写 `boot`，并以 `load_partition: boot ... written` 作为成功条件。确认成功后正常开机，不要因等待 poweroff 而重复刷写。

### 6. 激活 APatch

开机后打开 APatch App，输入修补时设置的 superkey。若系统正常启动且 `su` 可用，再安装模块。若出现 bootloop，直接按 [docs/boot-repair.md](docs/boot-repair.md) 用自己的原始 boot 救砖，不要先清除 userdata。

## 分区表（本机实测，42 项）

下表来自本机备份目录中的分区 XML，`size` 按 MiB 理解；`userdata` 使用剩余空间。它用于帮助识别备份，不代表所有 CD20 Max 批次完全一致。

| # | 分区 | 大小 | # | 分区 | 大小 |
|---:|---|---:|---:|---|---:|
| 1 | `prodnv` | 10 | 22 | `l_deltanv` | 1 |
| 2 | `miscdata` | 1 | 23 | `l_gdsp` | 10 |
| 3 | `recovery` | 40 | 24 | `l_ldsp` | 20 |
| 4 | `misc` | 1 | 25 | `l_agdsp` | 6 |
| 5 | `trustos` | 6 | 26 | `l_cdsp` | 1 |
| 6 | `trustos_bak` | 6 | 27 | `pm_sys` | 1 |
| 7 | `sml` | 1 | 28 | `teecfg` | 1 |
| 8 | `sml_bak` | 1 | 29 | `teecfg_bak` | 1 |
| 9 | `uboot` | 1 | 30 | `boot` | **35** |
| 10 | `uboot_bak` | 1 | 31 | `dtb` | 8 |
| 11 | `uboot_log` | 4 | 32 | `dtbo` | 8 |
| 12 | `logo` | 3 | 33 | `system` | 4000 |
| 13 | `fbootlogo` | 3 | 34 | `cache` | 150 |
| 14 | `l_fixnv1` | 2 | 35 | `customer` | 5 |
| 15 | `l_fixnv2` | 2 | 36 | `customex` | 10 |
| 16 | `l_runtimenv1` | 2 | 37 | `vendor` | 400 |
| 17 | `l_runtimenv2` | 2 | 38 | `product` | 100 |
| 18 | `gnssmodem` | 1 | 39 | `vbmeta` | 1 |
| 19 | `wcnmodem` | 10 | 40 | `vbmeta_bak` | 1 |
| 20 | `persist` | 2 | 41 | `sysdumpdb` | 10 |
| 21 | `l_modem` | 25 | 42 | `userdata` | 剩余空间 |

`prodnv`、`l_fixnv*`、`l_runtimenv*`、`miscdata`、`persist` 等可能包含设备标识、校准或私有数据：**不要上传，也不要写入其他设备**。

## 已知坑（速查）

| 坑 | 细节与处理 |
|---|---|
| Magisk 必 bootloop | legacy 无 ramdisk，注入 ramdisk 后 init 崩溃；改用 APatch/KP 0.13.9。 |
| 新版 KP 必 bootloop | KP 4.x/5.x（含 FolkPatch 4.x+）不兼容；留在 0.13.x 一线。 |
| APatch“更新内核补丁” | 会换成新版 KP；装机后不要点击。 |
| PackageManager 缓存 bug | `/system/priv-app` 下同包包名的元数据可能不更新，改 versionCode 也无效；需要更新时换新包名，并同步 manifest/源码包名。 |
| modem 随机不初始化 | 部分启动周期 CP 射频引擎不 init、不搜网，与 root 无必然关系；重启通常恢复，NetMon/模块用于减少手动干预。 |
| aapt 文件名怪癖 | build-tools 36.0.0 的 `aapt.exe -M` 只认字面文件名 `AndroidManifest.xml`，不要传 `AndroidManifest_v11.xml`。 |
| 下载口约 10 秒失效 | 端口可能仍显示正常但握手失败；重新进 BROM，先运行工具等待。 |
| 双 spd_dump 抢口 | 两个实例会互抢并一直失败；彻底关闭旧进程，只保留一个。 |

完整排障见 [docs/known-bugs.md](docs/known-bugs.md)。

## NetMon2

源码：[`netmon/src/com/watch/netmon2/MainActivity.java`](netmon/src/com/watch/netmon2/MainActivity.java)  
清单：[`netmon/AndroidManifest.xml`](netmon/AndroidManifest.xml)  
发布 APK：[`netmon/apk/NetMon-v11.apk`](netmon/apk/NetMon-v11.apk)（文件名 v11；清单 `versionCode=10`）

功能：

- 进入后先刷新，约 2 秒后再次刷新，之后每 3 秒更新注网状态、运营商、制式、紧急驻留、SIM、信号等级和电量；
- 立即刷新；
- 飞行模式开关，强制重新搜网；
- 重启 `vendor.ril-daemon`；
- 强效重载 modem：设置 `persist.vendor.sys.modemreset=1`，依次重启 `vendor.modem_control`、`vendor.modemd`、`vendor.ril-daemon`；
- 中国电信 `46011`、中国移动 `46000`、中国联通 `46001` 固定码手动注册，以及恢复自动注册。

恢复操作通过 `su` 执行；手动选网通过反射调用隐藏 API `setNetworkSelectionModeManual(String, boolean)` 和 `setNetworkSelectionModeAutomatic()`。

### 为什么需要 priv-app

`MODIFY_PHONE_STATE` 不是普通第三方应用可获得的权限。只做 `adb install` 时，状态查看可能可用，但手动注册等操作会失败。应以 priv-app 形式安装，并加入权限白名单。

下面是示例，**执行前先确认 `/system` 可 remount、路径与当前 ROM 相符，并保留原始文件**：

```bash
adb push netmon/apk/NetMon-v11.apk /data/local/tmp/NetMon.apk
adb push netmon/privapp-permissions-netmon.xml /data/local/tmp/

adb shell
su
mount -o rw,remount /system
mkdir -p /system/priv-app/NetMon2
cp /data/local/tmp/NetMon.apk /system/priv-app/NetMon2/NetMon2.apk
cp /data/local/tmp/privapp-permissions-netmon.xml /system/etc/permissions/
chown root:root /system/priv-app/NetMon2/NetMon2.apk
chmod 644 /system/priv-app/NetMon2/NetMon2.apk
chmod 644 /system/etc/permissions/privapp-permissions-netmon.xml
restorecon /system/priv-app/NetMon2/NetMon2.apk
restorecon /system/etc/permissions/privapp-permissions-netmon.xml
reboot
```

若 `mount -o rw,remount /system` 失败，不要格式化 system；先确认 ROM 的 verity/AVB 状态和可用的系统分区修改方式。

**运营商扫描限制：** `getAvailableNetworks` 在该 ROM 上处于深灰名单，实测 targetSdk 27、priv-app 和 sysconfig 白名单都无法解锁。因此 App 不提供扫描列表，只提供三大运营商固定码直选。详见 [docs/carrier-registration.md](docs/carrier-registration.md)。

自行编译和打包见 [netmon/BUILD.md](netmon/BUILD.md)。

## watch_netfix 看门狗

目录：[`watch_netfix/`](watch_netfix/)，模块 ID `watch_netfix`，版本 `v5.1` / `versionCode=511`。

实际行为以 [`service.sh`](watch_netfix/service.sh) 为准：

1. 等待 `sys.boot_completed=1`，再等待 180 秒；
2. 最多 60 轮，每轮读取 `dumpsys telephony.registry` 和运营商属性；
3. `REG_HOME` / `REG_ROAMING` 且不属于错误网络时，记录日志并提前退出；
4. 未注册或紧急驻留/错误运营商时：
   - 每 10 轮：`sync; reboot`（该轮优先整机重启）；
   - 其余每 5 轮：重启 `vendor.ril-daemon` 并等待 60 秒；
   - 其他轮：开关飞行模式，约等待 60 秒；
5. 60 轮后结束，不永久常驻。

因此它不是“无条件固定值守 2 小时”；总耗时会随等待时间变化，约为 2 小时量级。日志：

```text
/data/local/tmp/netfix.log
```

安装时在 APatch 管理器中选择自行打包的模块 zip；zip 根目录应直接包含 `module.prop`、`service.sh`、`customize.sh`、`uninstall.sh`，不要再套一层目录。本仓库不提交第三方/已构建 zip，打包命令见 [netmon/BUILD.md](netmon/BUILD.md#打包-watch_netfix-模块)。卸载脚本会删除该模块的日志和调试目录。

## 仓库结构

```text
.
├── README.md / README_EN.md
├── LINKS.md / LICENSE / .gitignore
├── netmon/
│   ├── AndroidManifest.xml
│   ├── privapp-permissions-netmon.xml
│   ├── src/com/watch/netmon2/MainActivity.java
│   ├── apk/NetMon-v11.apk
│   └── BUILD.md
├── watch_netfix/
│   ├── module.prop / service.sh / customize.sh / uninstall.sh
├── scripts/
│   ├── w527-env.example.sh / w527-common.sh
│   ├── brom-backup.sh / flash-boot.sh / rescue-stock.sh
│   └── capture-net-state.sh
├── tools/
│   ├── spd_dump/ avbtool/ kp/ ecj/     # 引入的第三方工具（固定版本）
│   ├── locked/                          # FDL 与密钥（自行放入，不入库）
│   ├── SHA256SUMS / verify-tools.sh / README.md
├── work/                                # 运行工作目录：备份、镜像、日志（不入库）
└── docs/
    ├── known-bugs.md / brom-entry.md / boot-repair.md
    └── carrier-registration.md
```

目录职责：`netmon/`、`watch_netfix/`、`scripts/`、`docs/` 是本项目原创代码与文档；`tools/` 是引入的第三方工具；`work/` 是脚本默认的运行工作目录（已 git 忽略，可把 `W527_WORK` 指向别处）。

`scripts/` 中的脚本面向 Git Bash/MSYS 环境，路径通过 `w527-env.local.sh` 或环境变量提供。它们不会包含任何个人目录或设备标识。

## 提交 Issue 前

请提供：

- 设备型号/批次、当前固件版本、Android 版本；
- 使用的 spd_dump、FDL、APatch/KP 版本；
- 完整命令和去除个人信息后的日志末尾；
- `load_partition` / `written` 行、当前 boot/vbmeta 来源；
- 若是网络问题，附上运营商、SIM 状态和 `capture-net-state.sh` 的脱敏输出。

不要上传：全分区备份、`prodnv`/NV、IMEI/序列号、WiFi 地址、完整 bugreport、密钥、superkey 或个人账号数据。

## 许可证与致谢

原创代码、脚本和文档采用 [MIT License](LICENSE)。`NetMon-v11.apk` 是本项目原创源码的已签名发布物，随仓库保留；它不包含任何第三方专有二进制。

第三方工具、FDL、密钥、设备树和社区讨论的版权归各自作者。链接与版本提醒见 [LINKS.md](LINKS.md)，感谢 fullandroidwatch.org 及各开源项目的分享者。
