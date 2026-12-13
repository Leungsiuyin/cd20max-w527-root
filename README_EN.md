# CD20 Max / W527 Root, Unbrick & Network Fixes

[中文主文档](README.md) · [BROM guide](docs/brom-entry.md) · [Boot repair](docs/boot-repair.md) · [Known issues](docs/known-bugs.md) · [Carrier registration](docs/carrier-registration.md) · [External links](LINKS.md)

English summary. Read the Chinese documents for the full tested details, partition table, command caveats and recovery procedure.

## What this is

Notes and original tools for the CD20 Max kids' watch:

- BiDeZhi `CD_Watch_A`
- UNISOC **W527**, platform `uws6152_1h10_gofu` (ums9230 watch family)
- Android 9, legacy boot with **no ramdisk**, single-A layout, no super/A/B
- 35 MiB `boot` partition on the tested unit: **36700160 bytes**
- Locked bootloader; fastboot is not a usable path on this unit; BROM is used for recovery
- `SPRD U2S Diag`, VID `1782`, PID `4D00`

The repository vendors pinned builds of the open-source tools in `tools/` (spd_dump dev_241116, KernelPatch 0.13.x kpimg/kptools-android, avbtool, ECJ 3.33) so upstream updates cannot break the scripts. Run `bash tools/verify-tools.sh` to check them. FDL binaries and OEM keys are **not** included; their pinned SHA-256 fingerprints and sources are listed in [tools/README.md](tools/README.md) — obtain them yourself, place them under `tools/locked/`, and verify before use. The repository also contains no partition dumps, NV/IMEI data or superkey. Use your own backups and download third-party files from [LINKS.md](LINKS.md).

**Warning:** flashing boot/vbmeta can hard-brick the watch or destroy modem/NV data. Back up all partitions first, especially `boot`, `vbmeta`, `prodnv`, `l_fixnv1/2`, `l_runtimenv1/2`. Never flash another unit's NV or full dump.

## Tested root workflow

1. **Enter BROM.** Start `spd_dump --wait 120` first, then power off the watch, hold the side button(s) (camera + fingerprint key on the tested unit) and insert USB. The download port can become unresponsive after about 10 seconds idle.
2. **Load W527-specific FDL:**

   ```text
   fdl fdl1-sign.bin 0x5500
   fdl fdl2-sign.bin 0x9efffe00
   exec
   ```

3. **Back up everything with `r all`.** Confirm each partition with `load_partition: <part>, written: <size>`. A 100% progress bar or a later `usb_send failed` alone is not proof of success.
4. **Patch your own stock boot with APatch/KernelPatch 0.13.9** (use the vendored `tools/kp/kpimg` and `tools/kp/kptools-android`):

   ```bash
   kptools -p -i boot_orig.img -k kpimg -s '<your-superkey>' -o boot_patched.img
   ```

5. **Sign boot with avbtool** (vendored at `tools/avbtool/avbtool.py`). On the tested unit:

   ```bash
   python tools/avbtool/avbtool.py add_hash_footer \
     --image boot_signed.img \
     --partition_name boot \
     --partition_size 36700160 \
     --algorithm SHA256_RSA4096 \
     --key /path/to/rsa4096_boot.pem
   ```

   The explicit `--algorithm` matters: some avbtool versions default to `NONE`, so `--key` alone does not sign. Flashing vbmeta was not required to boot on the tested unit.
6. **Write boot:** `w boot boot_signed.img`, then `poweroff`. Require `load_partition: boot, written: 36700160` (or `0x2300000`).
7. **Boot normally and activate APatch** with your own superkey. Do not tap APatch's “update kernel patch”; it may install an incompatible newer KernelPatch.

## Critical warnings

| Issue | Result / action |
|---|---|
| Magisk | Bootloops because this legacy boot image has no ramdisk. Use APatch/KP 0.13.x. |
| KernelPatch 4.x/5.x | Bootloops, including FolkPatch 4.x+ builds using those versions. Stay on tested 0.13.9. |
| APatch “update kernel patch” | Replaces KP with an incompatible version; do not use it. |
| PackageManager cache bug | Metadata for packages under `/system/priv-app` may not refresh even after versionCode changes; a new package name was the tested workaround. |
| Random modem non-initialization | Firmware bug on some boots, unrelated to root; reboot normally restores it. |
| aapt quirk | Build-tools 36.0.0 `aapt.exe -M` only accepts the literal filename `AndroidManifest.xml`. |
| BROM port expires after ~10s idle | Start the flasher before entering BROM and retry with a fresh BROM session. |
| Two spd_dump instances | They fight over the port; keep only one instance. |

For bootloops, write back **your own stock boot** first. Restore stock vbmeta too only if you changed it. Do not format userdata or flash another device's images as a first resort. See [boot-repair.md](docs/boot-repair.md).

## NetMon2

`com.watch.netmon2`, minSdk/targetSdk 27, manifest versionCode 10. The published file is named `NetMon-v11.apk`.

- Refreshes network status, operator, radio type, emergency residency, SIM, signal and battery every 3 seconds after startup.
- Buttons: refresh, airplane-mode re-search, restart `vendor.ril-daemon`, and a stronger modem reload (`modem_control`, `modemd`, `ril-daemon`).
- Manual registration for China Telecom `46011`, China Mobile `46000`, China Unicom `46001`, plus automatic mode.
- Uses reflection for hidden `TelephonyManager` APIs and `su` for recovery commands.

`MODIFY_PHONE_STATE` requires installation as a privileged app:

```text
/system/priv-app/NetMon2/NetMon2.apk
/system/etc/permissions/privapp-permissions-netmon.xml
```

The whitelist file is supplied in `netmon/`. `getAvailableNetworks` remains blocked by the ROM's hidden-API policy even with targetSdk 27, priv-app and sysconfig whitelisting, so there is no operator scan list. Build instructions: [netmon/BUILD.md](netmon/BUILD.md).

## watch_netfix

APatch module ID `watch_netfix`, version `v5.1` (`versionCode=511`).

After `sys.boot_completed=1`, it waits 180 seconds and checks at most 60 rounds. It exits early when registered on HOME/roaming and not on a wrong/emergency network. Otherwise:

- ordinary round: toggle airplane mode;
- every 5th round: restart `vendor.ril-daemon`;
- every 10th round: `sync; reboot` instead of that round's RIL restart.

Actual duration varies with the built-in waits (roughly two hours, not a permanent watchdog). Log: `/data/local/tmp/netfix.log`. Toggle it in APatch's module list.

## Scripts

Bash/MSYS helpers live in `scripts/`. Copy `w527-env.example.sh` to the ignored `w527-env.local.sh`, then set `FDL1` and `FDL2`; `SPD_DUMP` defaults to the vendored copy and `W527_WORK` to the ignored repo-local `work/` directory (set `W527_WORK` to store backups elsewhere).

- `brom-backup.sh` — `r all` backup;
- `flash-boot.sh` — writes only boot and checks `written`;
- `rescue-stock.sh` — restores stock boot, optionally stock vbmeta;
- `capture-net-state.sh` — saves selected network/battery diagnostics outside the repo.

Do not run the unrelated ums9230 `super`/A-B scripts from other projects against this watch.

## License

Original code, scripts and docs: [MIT](LICENSE). Third-party tools, FDL, keys and community resources belong to their respective authors; see [LINKS.md](LINKS.md).
