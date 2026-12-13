# 已知问题、兼容性坑与排查方法

以下结论来自 CD20 Max / W527 本机实测与刷机记录。批次、固件版本不同，表现可能不同；涉及系统分区的操作前仍要保留自己的原始备份。

## 1. Magisk 在该机型必 bootloop

### 表现

刷入 Magisk 修补后的 boot 后无法正常开机，可能停在开机动画、反复重启或进入恢复模式。

### 原因

本机是 legacy boot，`RAMDISK_SZ=0`，没有可供 Magisk 常规流程使用的 ramdisk。Magisk 注入 ramdisk 的路径与该启动结构不兼容，可能导致 init 阶段崩溃。

### 处理

1. 进入 BROM；
2. 写回自己的原始 boot；
3. 改用 APatch + KernelPatch 0.13.9 / 0.13.x 方案；
4. 不要为了“救 Magisk”而格式化 userdata 或刷入其他机型 boot。

详见 [boot-repair.md](boot-repair.md)。

## 2. KernelPatch 4.x/5.x 与 FolkPatch 4.x+ bootloop

### 表现

使用新版 KP/kpimg 修补后刷入，设备无法启动；换回 0.13.9 后恢复。

### 结论

- 实测可用：**KernelPatch 0.13.9 / 0.13.x 一线**；
- 实测不可用：KP 4.x/5.x；
- FolkPatch 4.x+ 若使用上述新版 KP，也可能同样 bootloop。

“版本更新”不代表对旧内核和 legacy boot 更兼容。发布教程、下载 APK 或使用第三方整合包时，都要核对其中的 kpimg/kptools 版本，而不仅是 App 版本。

## 3. APatch“更新内核补丁”会破坏可用组合

APatch App 中的“更新内核补丁”可能下载并替换为新版 KernelPatch。当前可用组合被替换后可能直接 bootloop。

安装并激活后：

- 不要点击“更新内核补丁”；
- 不要随意更换不明确版本的 kpimg；
- 保留可用的 `boot_signed.img`、原始 boot 和对应版本工具；
- 升级 App 前先确认它是否会同时更改内核补丁。

## 4. `/system/priv-app` 包元数据缓存不更新

### 表现

替换 `/system/priv-app` 下的 APK 后，即使修改 manifest 的 `versionCode`，系统中的包信息、权限或代码表现仍可能像旧版本；重启、重新安装或常规 `pm` 更新也不一定刷新。

### 绕过

本机验证可行的办法是**更换新的包名**，让 PackageManager 把它当成另一个包。这也意味着：

- 新包名需要同步修改 `AndroidManifest.xml` 的 `package`；
- 源码目录和 Java `package` 声明也要一致；
- privapp 白名单中的 `package="..."` 必须同步；
- 旧包可保留或另行卸载/停用，避免两个版本同时请求权限；
- 不要把“改 versionCode”当成强制刷新 priv-app 的可靠手段。

本仓库保持已验证的 `com.watch.netmon2`，没有擅自重构包名。若你 fork 后发布不同包名，请同时更新白名单和安装路径。

## 5. modem/CP 射频随机不初始化

### 表现

某些启动周期中：

- 不搜网、无运营商或只有紧急驻留；
- `gsm.network.type`、运营商属性或 telephony registry 异常；
- 重启后又恢复正常。

### 结论

这是固件/modem 启动稳定性问题，不是 root 必然造成的。`l_modem`、`wcnmodem` 或相关 NV 被错误写入也可能导致类似现象，因此要先区分：

1. 原厂状态下是否偶发；
2. 是否只在刷 moden/NV 后出现；
3. 重启、飞行模式、重启 RIL 是否能恢复；
4. SIM 卡在其他设备是否正常。

### 恢复手段

按影响从小到大：

1. 开关飞行模式，让 modem 重新搜网；
2. 重启 `vendor.ril-daemon`；
3. 使用 NetMon2 的“重载modem(强效)”：重启 `vendor.modem_control`、`vendor.modemd` 和 RIL；
4. 重启整机；
5. 如果只有刷过 modem/NV 后才异常，停止修改并恢复自己的对应备份。

watch_netfix 模块会自动执行前几级操作，并在第 10 的整数轮重启整机。

## 6. build-tools 36.0.0 的 aapt 文件名怪癖

本机实测 `aapt.exe -M` 只接受字面文件名：

```text
AndroidManifest.xml
```

如果传入：

```text
AndroidManifest_v11.xml
```

可能报找不到文件或无法打开，即使路径和内容正确。

### 处理

编译前把清单复制到独立构建目录，并命名为 `AndroidManifest.xml`。不要把源码清单改名成带版本号的文件后直接传给 `aapt`。完整命令见 [../netmon/BUILD.md](../netmon/BUILD.md)。

## 7. BROM 下载口约 10 秒失效

### 表现

USB 枚举和设备管理器显示可能正常，但工具始终无法握手；等待十几秒后再发命令尤其容易失败。

### 处理

- 先启动 `spd_dump --wait 120` 或脚本，再让设备进入 BROM；
- 不要在端口出现后临时找 FDL、输入路径或切换窗口；
- 失败后重新进 BROM，而不是反复向僵死会话发命令；
- 保持 FDL 和镜像路径简短、固定，提前准备好命令；
- 避免 USB 扩展坞和休眠的 USB 口。

详见 [brom-entry.md](brom-entry.md)。

## 8. 两个 spd_dump 实例抢口

### 表现

两个命令窗口都在等待或同时操作端口，日志交替出现超时、握手失败或传输异常。

### 处理

- 关闭所有 spd_dump、sfd_tool、刷机脚本和可能占用端口的工具；
- 检查后台仍在循环重试的脚本；
- 只保留一个实例；
- 必要时拔除 USB、结束残留进程，再重新进 BROM。

## 9. 进度条 100% 与 `usb_send failed`

SPRD 工具在传输末尾可能出现误导性的 `usb_send failed (0 / 1)`。本机日志中，boot 写入已出现：

```text
load_partition: boot, target: 0x2300000, written: 0x2300000
```

随后仍有 `usb_send failed`。

因此：

- **成功判据**：目标分区出现 `load_partition: <part>, ... written:`，大小符合预期；
- **辅助判据**：进度条、输出文件大小、再次读取校验；
- 不要只凭 100% 或只凭 `usb_send failed` 做决定；
- 没有 `written` 时不要假设成功，更不要在半写入状态下继续刷其他分区。

## 10. 运营商列表扫描不可用

`TelephonyManager.getAvailableNetworks` 在该 ROM 上受到隐藏 API 限制。实测即使：

- targetSdk 27；
- 安装为 priv-app；
- 配置 sysconfig/privapp 白名单；

仍不能解锁扫描。NetMon2 因此不提供“扫描运营商列表”，改为固定 MCC/MNC：

| 运营商 | PLMN |
|---|---|
| 中国电信 | `46011` |
| 中国移动 | `46000` |
| 中国联通 | `46001` |

手动注册使用隐藏 API 反射，需要 `MODIFY_PHONE_STATE` 和 priv-app 权限；普通 ADB 安装不保证可用。详见 [carrier-registration.md](carrier-registration.md)。

## 11. 不要混用其他 ums9230 项目的脚本

`ums9230_universal`、其他手表或开发板可能使用：

- 不同 FDL1 加载地址；
- `loadexec custom_exec...`；
- 不同的 `fdl1-dl.bin` / `fdl2-dl.bin`；
- super 分区、A/B 槽位、`init_boot`；
- 分块读写命令和不同分区大小。

这些不能直接用于本机。本仓库只保留 W527 已验证的 `0x5500`、`0x9efffe00`、单 boot 流程；其他项目的脚本即使“同属 ums9230 家族”，也不要直接执行。

## 12. 网络状态采集的隐私边界

排查时优先采集：

```text
gsm.network.type
gsm.operator.alpha / numeric
gsm.sim.state
dumpsys telephony.registry 中的 regState / mIsEmergencyOnly
battery level
```

不要公开：

- 全量 `getprop`（可能含序列号、指纹和账号信息）；
- 完整 bugreport；
- `/proc/cmdline` 中的设备标识或解锁参数；
- NV、prodnv、modem 校准文件；
- IMEI、SIM 卡号、手机号、超级密码或签名密钥。

`scripts/capture-net-state.sh` 只筛选部分网络/电量属性，但分享前仍应人工查看输出。
