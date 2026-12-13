# 构建 NetMon2 与打包 watch_netfix

本文给出不依赖 Android Studio/Gradle 的最小构建流程。仓库只包含 Java 源码、manifest、权限白名单、已签名 APK 和固定版本的 `tools/ecj/ecj.jar`；**不包含原签名 keystore、`platform.pk8`、FDL、Android SDK**（`android.jar` 需通过 Android SDK Platform 自行安装）。

## 1. 工具与版本

已验证的本机构建环境：

| 工具 | 本机版本/位置示例 | 用途 |
|---|---|---|
| JDK | 建议完整 JDK 17（需设置 `JAVA_HOME`） | 运行 ECJ、d8、apksigner；备用 jar 打包和 keytool |
| Android Build Tools | `36.0.0` | aapt/aapt2、d8、zipalign、apksigner；本例实际使用同版 aapt |
| Android Platform | `android.jar`，API 28 或更新均可 | 编译时框架类 |
| ECJ | Eclipse Compiler for Java 3.33，仓库已内置：`tools/ecj/ecj.jar` | 编译 Java 源码 |
| ADB | Android platform-tools | 安装、推送和查看日志 |

`android.jar` 只用于编译。App 的 `minSdkVersion` 和 `targetSdkVersion` 都是 27，不要在构建时把 targetSdk 提高到 28+，否则隐藏 API 限制行为可能改变。

## 2. 准备独立构建目录

路径尽量使用纯英文、无空格。当前 `aapt.exe` 对包含中文的路径也可能出现编码问题；本文用 `D:\w527-build\` 作为示例。

在 PowerShell 中：

```powershell
$REPO = "G:\path\to\cd20max-w527-root"
$BT   = "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.0.0"
$ANDROID_JAR = "$env:LOCALAPPDATA\Android\Sdk\platforms\android-28\android.jar"
$ECJ  = "$REPO\tools\ecj\ecj.jar"
$JAVA_HOME = "D:\w527-build\tools\jdk-17"
$env:PATH = "$JAVA_HOME\bin;$BT;$env:PATH"

$BUILD = "D:\w527-build\netmon"
New-Item -ItemType Directory -Force "$BUILD\src\com\watch\netmon2", "$BUILD\classes", "$BUILD\dex" | Out-Null

Copy-Item "$REPO\netmon\AndroidManifest.xml" "$BUILD\AndroidManifest.xml" -Force
Copy-Item "$REPO\netmon\src\com\watch\netmon2\MainActivity.java" "$BUILD\src\com\watch\netmon2\" -Force
Set-Location $BUILD
```

### aapt 文件名怪癖

Build Tools 36.0.0 的 `aapt.exe -M` 只认字面文件名 `AndroidManifest.xml`。不要直接传 `AndroidManifest_v11.xml` 或带路径版本名的清单。上面的复制步骤就是为了避开这个问题。

## 3. 生成 R.java 并编译 Java

该 App 没有资源文件，也不引用 `R` 类，但仍可执行 `aapt package -m` 生成必要的基础文件：

```powershell
& "$BT\aapt.exe" package -f -m `
  -M "$BUILD\AndroidManifest.xml" `
  -I "$ANDROID_JAR" `
  -J "$BUILD\gen"
```

如果提示 `gen` 目录不存在，先创建：

```powershell
New-Item -ItemType Directory -Force "$BUILD\gen" | Out-Null
```

使用 ECJ 编译。**必须指定 UTF-8**，否则中文按钮和日志可能乱码：

```powershell
& java.exe -jar $ECJ `
  -encoding UTF-8 `
  -source 1.8 -target 1.8 `
  -bootclasspath $ANDROID_JAR `
  -classpath $ANDROID_JAR `
  -d "$BUILD\classes" `
  "$BUILD\src\com\watch\netmon2\MainActivity.java"
```

如果 ECJ 对 `-source 1.8` 的警告不影响输出，可继续。不要引入 AndroidX、Kotlin 或其他依赖；当前程序只使用 Android 框架 API。

## 4. 转换 DEX、打包并签名

### 4.1 生成 classes.dex

```powershell
$classFiles = Get-ChildItem "$BUILD\classes" -Recurse -Filter *.class | ForEach-Object { $_.FullName }
& "$BT\d8.bat" --min-api 27 --output "$BUILD\dex" $classFiles
```

如果命令行长度或 PowerShell 参数传递有问题，可将 `classes` 目录打成 jar 后交给 d8：

```powershell
& jar.exe cf "$BUILD\classes.jar" -C "$BUILD\classes" .
& "$BT\d8.bat" --min-api 27 --output "$BUILD\dex" "$BUILD\classes.jar"
```

### 4.2 打包未签名 APK

```powershell
& "$BT\aapt.exe" package -f `
  -M "$BUILD\AndroidManifest.xml" `
  -I "$ANDROID_JAR" `
  -F "$BUILD\NetMon-unsigned.apk"
if ($LASTEXITCODE -ne 0) { throw "aapt package failed" }

Set-Location "$BUILD\dex"
& "$BT\aapt.exe" add "$BUILD\NetMon-unsigned.apk" classes.dex
Set-Location $BUILD
```

也可以用 zip 工具把 `classes.dex` 添加到 APK 根目录；APK 本质是 zip，但不要压缩 `resources.arsc`（若将来加入资源），并在签名前执行 zipalign。

### 4.3 对齐与签名

生成自己的 keystore（只需一次，密码和文件不要提交）：

```powershell
& keytool.exe -genkeypair -v `
  -keystore "D:\w527-build\my-release.keystore" `
  -alias netmon `
  -keyalg RSA -keysize 4096 -validity 10000
```

对齐并签名：

```powershell
& "$BT\zipalign.exe" -f -p 4 `
  "$BUILD\NetMon-unsigned.apk" `
  "$BUILD\NetMon-aligned.apk"

& "$BT\apksigner.bat" sign `
  --ks "D:\w527-build\my-release.keystore" `
  --ks-key-alias netmon `
  --out "$BUILD\NetMon-selfsigned.apk" `
  "$BUILD\NetMon-aligned.apk"

& "$BT\apksigner.bat" verify --verbose "$BUILD\NetMon-selfsigned.apk"
```

`apksigner` 需要 Java；若提示 `JAVA_HOME is not set`，回到第 2 节设置 JDK/JRE 路径。

### 4.4 与仓库发布 APK 的签名差异

仓库的 `apk/NetMon-v11.apk` 使用原作者的自签名证书，已核验：

```text
package: com.watch.netmon2
versionCode: 10
versionName: 1.0
minSdk/targetSdk: 27
证书 CN: WatchNetFix, OU=Dev, O=Self, C=CN
证书 SHA-256:
2b706ff655295b73e25b3f845da0aeacf33c2e69c730219b673d64811763d000
```

仓库不提供对应私钥。使用自己的 keystore 后：

- 不能直接覆盖安装签名不同的版本，需先卸载旧包；
- 作为 priv-app 更新时，签名/包名变化可能涉及 `/data` 数据和 PM 缓存问题；
- 若修改 `package`，必须同步 Java 包声明、源码目录和 `privapp-permissions-netmon.xml`；
- 不要为了“保持签名一致”去寻找或提交原作者私钥。

## 5. 安装为 priv-app

先取得 root 并确认系统分区可修改。以下命令仅为示例：

```powershell
adb push "$BUILD\NetMon-selfsigned.apk" /data/local/tmp/NetMon.apk
adb push "$REPO\netmon\privapp-permissions-netmon.xml" /data/local/tmp/

adb shell
```

在手表 shell 中：

```sh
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

若同包名替换后行为未更新，阅读 [../docs/known-bugs.md](../docs/known-bugs.md) 的 PM 缓存问题；不要只靠反复提高 versionCode。

## 6. 打包 watch_netfix 模块

模块目录：

```text
watch_netfix/
├── module.prop
├── service.sh
├── customize.sh
└── uninstall.sh
```

zip 根目录必须直接包含这些文件。在 PowerShell 中：

```powershell
$MODULE = "$REPO\watch_netfix"
$OUT = "D:\w527-build\watch_netfix-v5.1.zip"
Compress-Archive -Path "$MODULE\*" -DestinationPath $OUT -Force
```

然后把 zip 推送到手机，在 APatch 管理器中安装：

```powershell
adb push $OUT /sdcard/Download/
```

注意：

- `.sh` 必须使用 LF 换行；仓库的 `.gitattributes` 已对 `*.sh` 设置 `eol=lf`。Windows 上手工编辑后请检查，不要保存为 CRLF。
- `customize.sh` 会将 `service.sh` 设为 `0755`。
- 不要把日志、`netfix-dbg-*`、个人配置或备份打进 zip。
- 本仓库的 `.gitignore` 忽略 `*.zip`，因此构建产物不会误提交；Release 附件可由维护者另行上传。

## 7. 安装后验证

```bash
adb shell su -c 'ls -l /data/adb/modules/watch_netfix/'
adb shell su -c 'cat /data/local/tmp/netfix.log'
adb shell dumpsys package com.watch.netmon2
```

打开 NetMon2，确认状态刷新；手动注册失败时查看 logcat 中是否有 `MODIFY_PHONE_STATE` 权限拒绝。模块只会在开机后开始一轮检查，正常注册后提前退出，不是常驻服务。
