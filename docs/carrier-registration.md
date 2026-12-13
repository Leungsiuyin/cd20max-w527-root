# 手动选网、紧急驻留与网络恢复

NetMon2 的定位是“查看状态 + 触发 modem/RIL 重新搜网”，不是破解运营商限制，也不保证任何 SIM 卡在所有地区可用。

## 1. 状态如何判断

App 每 3 秒读取一次 `TelephonyManager` / `ServiceState`，显示：

- `STATE_IN_SERVICE`：在网；
- `STATE_EMERGENCY_ONLY`：仅紧急服务；
- `STATE_POWER_OFF`：射频关闭；
- `STATE_OUT_OF_SERVICE`：服务外；
- `isEmergencyOnly()`（反射，失败时回退到状态判断）：是否紧急驻留；
- 运营商名称、PLMN、网络类型、SIM 状态、信号等级和电量。

看门狗还会读取：

```sh
dumpsys telephony.registry
getprop gsm.operator.alpha
getprop gsm.network.type
```

`REG_HOME` / `REG_ROAMING` 被视为已注册；若同时检测到紧急驻留或非归属运营商，仍可能按“错误网络”处理。具体判断是该固件的经验规则，不代表所有运营商和漫游场景都适用。

## 2. 固定运营商码直选

App 提供：

| 按钮 | PLMN |
|---|---|
| 中国电信 | `46011` |
| 中国移动 | `46000` |
| 中国联通 | `46001` |
| 恢复自动注册 | — |

实现通过反射调用：

```java
TelephonyManager.setNetworkSelectionModeManual("46011", true);
TelephonyManager.setNetworkSelectionModeAutomatic();
```

第一个参数是 PLMN（MCC + MNC），第二个 boolean 与 Android 版本上的隐藏 API 签名有关。本项目按该机 Android 9 框架的 `(String, boolean)` 形式调用，不要直接照搬到所有 Android 版本。

实测手动注册可以生效，并可在 `telephony.registry` 中确认 HOME 注册。是否能注册仍取决于：

- SIM 卡是否有效、是否欠费/停机；
- 当地是否有对应运营商的 2G/3G/4G 网络；
- 手表支持的频段和 modem 固件；
- 运营商是否已关闭该制式；
- 是否存在 SIM 锁、VoLTE/来电归属等限制。

手动指定运营商后，跨地区或漫游时可能无法自动切换。排障结束后建议点“恢复自动注册”。

## 3. 为什么没有“扫描运营商列表”

标准思路是调用：

```java
TelephonyManager.getAvailableNetworks()
```

但在该 ROM 上，这个隐藏 API 处于深灰名单。实测以下组合仍无法解锁：

- `targetSdkVersion 27`；
- 安装为 `/system/priv-app`；
- 配置 privapp-permissions / sysconfig 白名单。

因此本项目不依赖运营商扫描，也不声称白名单可以绕过所有隐藏 API 限制。固定 PLMN 按钮是更直接的替代方案。

## 4. 权限与 priv-app 安装

`MODIFY_PHONE_STATE` 属于需要特权的权限。普通 `adb install` 可能可以查看部分状态，但手动选网、修改网络模式等操作会失败。

需要同时满足：

1. APK 位于系统特权应用目录，例如 `/system/priv-app/NetMon2/`；
2. `/system/etc/permissions/` 中存在对应白名单；
3. 白名单包名与 manifest 完全一致：`com.watch.netmon2`；
4. 文件权限、SELinux 上下文正确；
5. 重启后包管理器确实识别了新的 priv-app 和权限。

仓库提供的白名单：

```xml
<permissions>
    <privapp-permissions package="com.watch.netmon2">
        <permission name="android.permission.MODIFY_PHONE_STATE" />
    </privapp-permissions>
</permissions>
```

如果 logcat 出现：

```text
Permission Denial ... MODIFY_PHONE_STATE
```

优先检查白名单是否被系统加载、包名是否一致、APK 是否真的在 priv-app 目录，以及是否命中了本文所述的 PM 缓存问题。不要通过关闭 SELinux 来掩盖权限配置错误。

## 5. 恢复按钮的区别

### 5.1 立即刷新

只重新读取状态，不修改网络。

### 5.2 重新搜网（飞行模式）

通过 `su` 执行：

```sh
settings put global airplane_mode_on 1
am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state true
sleep 20
settings put global airplane_mode_on 0
am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state false
```

目的是让射频重新上电并搜网，不会修改 NV 或运营商配置。

### 5.3 重启 RIL

```sh
setprop ctl.restart vendor.ril-daemon
```

只重启 RIL 守护进程，通常比整机重启轻量。

### 5.4 重载 modem（强效）

```sh
setprop persist.vendor.sys.modemreset 1
setprop ctl.restart vendor.modem_control
sleep 3
setprop ctl.restart vendor.modemd
sleep 3
setprop ctl.restart vendor.ril-daemon
```

该操作涉及 modem 控制进程，可能导致短暂无信号。它是本机验证的恢复路径，不保证其他固件具有相同服务或属性。若 `getprop` 中不存在这些服务，不要反复执行或猜测替换成其他分区工具。

## 6. watch_netfix 的自动策略

模块在开机完成后等待 180 秒，再开始最多 60 轮检查。正常 HOME/漫游且非错误网络时提前退出；否则：

- 普通轮次：飞行模式开关；
- 每 5 轮：重启 `vendor.ril-daemon`；
- 每 10 轮：`sync; reboot`，该轮不再执行 RIL 重启。

这里的“轮”不是严格固定的 3 分钟。飞行模式后等待约 60 秒，RIL 重启后等待 60 秒，整机重启则会中断当前脚本；总时长约为 2 小时量级，而不是永久后台服务。

查看日志：

```bash
adb shell su -c 'cat /data/local/tmp/netfix.log'
```

临时停用：在 APatch 模块列表中关闭 `watch_netfix`，然后重启。彻底卸载可在模块管理器中操作；模块的 `uninstall.sh` 会删除 `/data/local/tmp/netfix.log` 和 `/data/local/tmp/netfix-dbg-*`。

## 7. 排障建议

先确认基础事实：

```bash
adb shell getprop gsm.sim.state
adb shell getprop gsm.operator.alpha
adb shell getprop gsm.network.type
adb shell dumpsys telephony.registry
```

然后依次尝试：

1. 确认 SIM 卡、欠费、PIN 和当地网络；
2. 恢复自动注册并开关一次飞行模式；
3. 重启 RIL；
4. 必要时重载 modem 或重启手表；
5. 如果问题只在刷写 `l_modem`、`prodnv`、NV 等分区后出现，立即停止试验并恢复自己的原始备份。

采集日志可使用：

```bash
bash scripts/capture-net-state.sh
```

输出位置由 `W527_WORK` / `OUT` 控制，默认不写入仓库。分享前必须人工脱敏，尤其不要提供 IMEI、序列号、手机号、完整 NV 或全量 bugreport。
