# OnePlus X Windows 10 Mobile 1-Click Installer & Android Revert Toolkit

This toolkit safely partitions, flashes, and reverts OnePlus X (`onyx`) between **Android** and **Windows 10 Mobile `15254.603`** via **TWRP + Fastboot**, without ever touching `p1..p26` (Bootloader, TrustZone, TWRP, `persist`, or EFS/IMEI partitions `p10..p13, p17, p18`).

## Pre-Built Flashable ROM Bundle
If you do not want to compile UEFI and patch donor drivers yourself, download the complete self-contained **bilingual (English default + Vietnamese)** Flashable ROM bundle (`~1.86 GiB`, includes `adb.exe`, legacy `fastboot.exe 37.0.0`, TWRP static helpers, and SHA256-verified pre-OOBE images):

- **Download Link (Google Drive):** [OnePlusX_WP10_15254_Flashable](https://drive.google.com/drive/folders/1t1KZPXQ6wlxxuNk6PGn-g_wQD8qELxVk?usp=sharing)
- **UEFI Daily Image (`uefi_p2_pep_daily.img` v2) & TWRP Static Helpers:** Available in [GitHub Releases (`v1.0.0`)](https://github.com/balalala2/OnePlusX-Windows10Mobile/releases)
- **Full Step-by-Step English Guide & Troubleshooting:** [`docs/INSTALL_GUIDE.md`](../docs/INSTALL_GUIDE.md)

> The root `.bat` launchers (`00_CHECK_AND_BACKUP_ANDROID.bat`, `01_INSTALL_WP10.bat`, `02_REVERT_TO_ANDROID.bat`) run in **English** by default. Optional Vietnamese launchers are included in the `Vietnamese/` subfolder of the Google Drive bundle.

## Building `tools/twrp_bins` From Source (Optional)
```bash
docker run --rm -v "$PWD:/workspace" msm8974-wp10-edk2 make -C /workspace/installer/twrp_helpers
mkdir -p installer/tools/twrp_bins
cp installer/twrp_helpers/rawio installer/twrp_helpers/block_patch installer/tools/twrp_bins/
```

## Critical Note on `fastboot.exe` Version
> **IMPORTANT:** Android `platform-tools 37.0.3` `fastboot.exe` hangs indefinitely on `Fetching super (offset=0, size=100000)` when flashing `boot` on OnePlus X LK! Always place **`fastboot.exe` version `37.0.0`** (or older) inside `installer/tools/`.

## Quick Usage (Windows 10 / 11 — Zero Python/SDK Required)
1. Boot your unlocked OnePlus X into **TWRP Recovery** (`Vol Down + Power`) and connect USB.
2. **Mandatory Backup:** Run `00_CHECK_AND_BACKUP_ANDROID.bat` (backs up stock GPT, `boot`, `recovery`, `persist`, and all 6 EFS/NV partitions to `backups/<serial>_android_stock/`).
3. **Install Windows 10 Mobile:** Run `01_INSTALL_WP10.bat` and type `YES` to confirm (extracts your device's own Wi-Fi/BT MAC from `persist`, switches `p27..p31` atomically via 64-bit `rawio` + `sgdisk -v`, flashes & MD5-verifies all partitions, and flashes UEFI Daily via bundled `fastboot 37.0.0`). First boot takes ~5–8 minutes.
4. **Revert to Android at Any Time:** Boot TWRP, run `02_REVERT_TO_ANDROID.bat`, select `[1]` (clean GPT + `ext4` format for flashing any OxygenOS/LineageOS `.zip`) or `[2]` (restore backed-up `system_android.img`), and type `REVERT` to confirm.
