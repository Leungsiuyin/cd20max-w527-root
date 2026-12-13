# 外部资源与致谢 / External Links

本仓库只提供原创脚本、App 源码、模块源码和操作文档。**开源工具的固定版本已内置在 [`tools/`](tools/README.md)**（spd_dump、KernelPatch 0.13.x、avbtool、ECJ），可直接使用；FDL、密钥、镜像与下列社区资料不随仓库分发，请从来源页确认文件适用性，并对照 `tools/README.md` 的 SHA256 指纹校验。

## 刷机与 BROM

- spd_dump / spreadtrum_flash：<https://github.com/TomKing062/spreadtrum_flash>
- sfd_tool：<https://github.com/C-Hidery/sfd_tool>
- CVE-2022-38694 bootloader 解锁研究：<https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader>
- 已公开的 SPRD/OEM AVB 密钥与相关资料：<https://github.com/TheGammaSqueeze/UnisocBypass>

## CD20 Max / W527 社区

- fullandroidwatch.org 讨论帖 74462（CD20Max / CD12Max 订购与讨论）：<https://discourse.fullandroidwatch.org/t/where-to-order-cd20max-cd12max-from/74462>
- AILIFE 的 Google Drive（社区资料，文件需自行核对来源与风险）：<https://drive.google.com/drive/folders/1ksTUv61_wCxh5tCdGmKvCqHpW04z0Ccs>
- TWRP 设备树 `uws6152_1h10_go-cd20max`：<https://github.com/hxzbaka/twrp_device_tree_sprd_uws6152_1h10_go-cd20max>

## Root

- APatch：<https://github.com/bmax121/APatch>
- KernelPatch：<https://github.com/bmax121/KernelPatch>
- FolkPatch：<https://github.com/LyraVoid/FolkPatch>

## Android 构建工具

- Android SDK Build Tools（aapt/aapt2/d8/apksigner/zipalign）：<https://developer.android.com/tools/building>
- Eclipse Compiler for Java（ECJ）：<https://download.eclipse.org/jdt/core/>
- Android `android.jar`：通过 Android SDK Platform 安装，本仓库不附带。

## 版本提醒

本机实测可用的是 **APatch / KernelPatch 0.13.9 一线**。KernelPatch 4.x/5.x（包括使用这些版本的 FolkPatch 4.x+）在该设备上出现 bootloop；不要把“版本更新”当成“更兼容”。第三方资源可能已变化，下载前请阅读其说明与发布页。
