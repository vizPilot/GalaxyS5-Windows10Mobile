# OnePlus X (`onyx`) — Windows 10 Mobile `15254.603` Installation & Android Revert Guide

This step-by-step guide walks you through safely backing up your OnePlus X, installing the pre-built **Windows 10 Mobile (`10.0.15254.603`)** Flashable ROM, and reverting back to **Android** at any time with a single script.

---

## 1. Supported Devices & What Works

- **Supported Models:** OnePlus X (`onyx` — `E1001`, `E1003`, `E1005`, 16 GB eMMC, Snapdragon 801 `MSM8974PRO-AA`, 3 GB RAM)
- **OS Build:** Windows 10 Mobile `10.0.15254.603` (Clean Pre-OOBE, ready for first-time setup)
- **UEFI Daily Image:** `uefi_p2_pep_daily.img` (v2 — `PEP0` CPU/L2 DVFS, AMOLED Sleep-In, HW TE 60.00 Hz, SIM/4G LTE, Audio, ALS, microSD, Wi-Fi, Bluetooth)

### Working Out of the Box
- **Display & GPU:** Samsung `S6E3FA3` 1080×1920 AMOLED @ 60.00 Hz tear-free HW TE, true AMOLED Sleep-In (`DCS 0x28/0x10`), instant brightness slider, Adreno 330 GPU acceleration
- **Power Management (`PEP0`):** Dynamic CPU/L2 frequency scaling (`1574 → 576 MHz`), `VDD_APC` voltage scaling (`1000 → 775 mV`), TSENS thermal monitoring, net-positive USB charging
- **Touchscreen:** Synaptics `S3508` RMI4 — smooth wake/unlock and Action Center / Quick Settings swipe
- **Wi-Fi & Bluetooth:** WCN3680B with Power Save and automatic per-device MAC/NV extraction from your phone's own `persist` partition
- **Cellular:** SIM1 4G LTE data & SMS (`IMEI` / EFS partitions strictly untouched)
- **Audio, Storage & Sensors:** Speaker + headphones, 16 GB eMMC + external microSDXC, ambient light sensor (`ALS`), power & volume buttons, MTP/WinUSB + Wi-Fi Windows Device Portal
- **Extras Pre-Included:** English & Vietnamese (`vi-VN`) language support, 9Zen Store, Developer Mode & Device Portal support

### Still in Progress
- Rear Camera (`S5K3M2`), Front Camera (`OV8858`), PM8941 vibration motor, VoLTE (IMS), and 3-position Alert Slider — see [`ROADMAP.md`](ROADMAP.md).

---

## 2. Prerequisites

1. **OnePlus X (`onyx`)** with an **unlocked bootloader** and **TWRP Recovery** installed.
2. **Windows 10 or Windows 11 PC** — zero Python, Android SDK, or extra tools required (everything is bundled inside the Flashable ROM folder).
3. **ADB & Fastboot USB drivers** installed on Windows (Google USB Driver / Qualcomm USB Driver).
4. **Reliable USB data cable** and **at least 40% battery** on the phone.
5. **Back up your personal Android photos/files** to a PC or microSD card — installing Windows 10 Mobile wipes Android `system` and `userdata` (`p27+`).

---

## 3. Built-in Hardware Safety Guarantees

All installer and revert scripts enforce strict hardware safety protections (see [`HARDWARE_SAFETY.md`](HARDWARE_SAFETY.md)):

- **Protected Partitions (`p1..p26`) Are NEVER Modified:** Bootloaders (`sbl1`, `tz`, `rpm`, `aboot`), **TWRP Recovery**, `persist`, and all **6 EFS/IMEI partitions** (`modemst1`, `modemst2`, `oppodycnvbk`, `oppostanvbk`, `fsg`, `fsc`) remain 100% untouched.
- **Dynamic Partition Swapping (`p27+` Only):** Only the storage area after `p26` is swapped atomically using 64-bit `rawio` and verified with `sgdisk -v`:
  - **Android layout:** `p27` (`system`), `p28` (`userdata`), `p29` (`grow`)
  - **Windows 10 Mobile layout:** `p27` (`EFIESP`), `p28` (`PLAT`), `p29` (`DPP`), `p30` (`MainOS`, 2448 MiB), `p31` (`Data`)
- **Mandatory Backup Gate:** `01_INSTALL_WP10.bat` refuses to run unless a verified backup of your device's stock GPT, `persist`, and all 6 EFS partitions exists in `backups\<serial>_android_stock\`.
- **End-to-End Integrity Verification:** Every ROM image is SHA256-checked before flashing, and every written partition (`EFIESP`, `PLAT`, `DPP`, `MainOS`) is MD5-verified on the phone's eMMC after flashing.
- **Bundled `fastboot.exe` `37.0.0`:** Newer `platform-tools 37.0.3` hangs indefinitely on `Fetching super (offset=0, size=100000)` when flashing `boot` on OnePlus X LK. Always use the bundled `tools\fastboot.exe` (`37.0.0`).
- **Always Recoverable:** Because TWRP (`recovery`) and Fastboot (`aboot`) are never touched, you can boot TWRP (`Vol Down + Power`) and revert to Android at any time.

---

## 4. Download the Pre-Built Flashable ROM Bundle

1. Download the complete **`OnePlusX_WP10_15254_Flashable`** folder (~1.86 GiB) from Google Drive:
   - **Google Drive:** [Download `OnePlusX_WP10_15254_Flashable`](https://drive.google.com/drive/folders/1t1KZPXQ6wlxxuNk6PGn-g_wQD8qELxVk?usp=sharing)
   - **Standalone UEFI Daily Image & TWRP Static Helpers (`rawio`, `block_patch`, `rdmem`):** [GitHub Releases](https://github.com/balalala2/OnePlusX-Windows10Mobile/releases)
2. Extract or save the entire folder to a short path on your Windows PC without special characters, for example:
   ```text
   C:\OnePlusX_WP10_15254_Flashable\
   ```
3. Verify the folder contains:
   - `00_CHECK_AND_BACKUP_ANDROID.bat` *(English — Step 0)*
   - `01_INSTALL_WP10.bat` *(English — Step 1)*
   - `02_REVERT_TO_ANDROID.bat` *(English — Step 2)*
   - `README_EN.txt` & `README_VI.txt`
   - `Vietnamese\` *(Optional Vietnamese 1-click `.bat` launchers)*
   - `scripts\` *(English PowerShell 5.1 engine + `device_profiles\oneplus_onyx.json`)* & `scripts_vi\` *(Vietnamese engine)*
   - `images\` (`manifest.json`, `uefi_p2_pep_daily.img`, `efiesp.img.gz`, `plat.img.gz`, `dpp_base.img.gz`, `mainos_p00.nz.gz` .. `mainos_p07.nz.gz`, `data_clean.nz.gz`, `WCNSS_qcom_wlan_nv.bin`, `gpt_onyx_android_ref.bin`)
   - `tools\` (`adb.exe`, `fastboot.exe` 37.0.0, `twrp_bins\rawio`, `block_patch`, `ntfs-3g`)
   - `backups\` *(Empty until Step 0 creates `backups\<serial>_android_stock\`)*

---

## 5. Step-by-Step Installation

### Step 0 — Mandatory Hardware Check & Backup
1. Power off your OnePlus X completely.
2. Hold **Volume Down + Power** to boot into **TWRP Recovery**, and connect the phone to your PC via USB.
3. Double-click **`00_CHECK_AND_BACKUP_ANDROID.bat`**.
4. Wait while the script verifies your OnePlus X hardware (`p1..p26`) and backs up:
   - `gpt_stock_pri.bin` & `gpt_stock_bak.bin`
   - `boot.img`, `recovery.img`, `persist.img`
   - All 6 EFS/NV partitions (`modemst1`, `modemst2`, `oppodycnvbk`, `oppostanvbk`, `fsg`, `fsc`) + `SHA256SUMS.txt`
   - Saved under: `backups\<device_serial>_android_stock\`
5. *(Optional)* When prompted, press **`Y`** if you also want to back up your current 2 GB Android `system` partition (`system_android.img`) for a 1-click snapshot restore later.
6. **Keep a copy of `backups\<device_serial>_android_stock\` in a safe place!**

### Step 1 — Install Windows 10 Mobile `15254.603`
1. Keep the phone in **TWRP Recovery** connected via USB.
2. Double-click **`01_INSTALL_WP10.bat`**.
3. The script will:
   - Confirm your Step 0 GPT + EFS backup exists.
   - Verify SHA256 checksums of all 15 ROM image files against `images\manifest.json`.
4. When prompted, type **`YES`** (all caps) and press Enter.
5. The script automatically executes all 6 installation stages:
   - Extracts your phone's unique Wi-Fi/BT MAC & NV calibration from `persist (p14)`.
   - Atomically switches GPT `p27..p31` via 64-bit `rawio` and checks integrity with `sgdisk -v`.
   - Flashes and MD5-verifies `EFIESP (p27)`, `PLAT (p28)`, and `DPP (p29)`, then injects your device's unique `WLAN.PROVISION`, `WLAN_CLPC.PROVISION`, and `BT.PROVISION`.
   - Flashes `MainOS (p30, 2448 MiB)` across 8 compressed chunks + verifies the full-partition MD5 (`419861cab31be79375c1cc90d00cddf3`), then flashes clean `Data (p31)`.
   - Reboots to **Fastboot**, flashes `uefi_p2_pep_daily.img` to `boot (p7)` using bundled `fastboot.exe 37.0.0`, and reboots into Windows 10 Mobile!
6. **First Boot (BootPrep + OOBE):** Expect **5 to 8 minutes** on the initial boot/setup screen (the device may reboot once during BootPrep). **Do not interrupt or force power off.**

---

## 6. Post-Install Tips

- **Entering TWRP / Fastboot from Windows 10 Mobile:**
  - **TWRP Recovery:** Power off (or hold **Power** ~10 s to hard power off), then hold **Volume Down + Power**.
  - **Fastboot Mode:** Power off, then hold **Volume Up + Power**.
- **Testing Newer UEFI Releases Safely (RAM-Boot First):**
  Never overwrite `boot` with an experimental UEFI image before testing it in RAM using bundled `fastboot 37.0.0`:
  ```bat
  tools\fastboot.exe boot uefi_new.img
  ```
  Only run `tools\fastboot.exe flash boot uefi_new.img` after confirming it boots and runs reliably.
- **Sideloading Apps:** Open **Settings → Update & security → For developers** to use Developer Mode and **Device Portal** over Wi-Fi, or use the pre-installed **9Zen Store**.

---

## 7. Step 2 — 1-Click Revert to Android (Anytime)

You can return to Android at any time without losing IMEI, baseband, or TWRP:

1. Boot your OnePlus X into **TWRP Recovery** (`Volume Down + Power`) and connect USB to your PC.
2. Double-click **`02_REVERT_TO_ANDROID.bat`**.
3. Select your preferred revert mode:
   - **`[1]` Clean Android Revert (Recommended for flashing any custom/stock ROM):**
     Restores the stock Android GPT (`p27 system 2 GB`, `p28 userdata 12 GB`, `p29 grow`), formats `system`, `userdata`, and `cache` as `ext4`, and restores your backed-up `boot.img`. Afterward, copy and flash any **OxygenOS** or **LineageOS** `.zip` directly inside TWRP.
   - **`[2]` Full Snapshot Restore** *(available if you backed up `system_android.img` in Step 0)*:
     Restores stock Android GPT, flashes back your backed-up 2 GB `system_android.img` and `boot.img`, and formats `userdata`/`cache` (`ext4`).
4. Type **`REVERT`** (all caps) to confirm and wait for completion.

---

## 8. Troubleshooting

| Symptom | Cause & Fix |
|---|---|
| Script hangs at `Waiting for TWRP device...` | Ensure the phone is in **TWRP Recovery** (not normal OS/Fastboot), reconnect USB, and verify Device Manager shows an ADB interface (install Google USB Driver if yellow exclamation mark appears). |
| `Fastboot device not detected within 30s` at Stage 6/6 | Install the Windows Fastboot / Google USB driver in Device Manager while the phone is in Fastboot mode, then manually flash the UEFI image using the **bundled** `fastboot.exe`:<br>`tools\fastboot.exe flash boot images\uefi_p2_pep_daily.img`<br>`tools\fastboot.exe reboot` |
| `fastboot` hangs at `Fetching super (offset=0, size=100000)` | You ran Android `platform-tools 37.0.3` from your system PATH instead of the bundled `tools\fastboot.exe` (`37.0.0`). Always run `tools\fastboot.exe` from the package. |
| `SHA256 mismatch on mainos_pXX.nz.gz` | The Google Drive download was incomplete or corrupted. Re-download only the mismatched file and re-run `01_INSTALL_WP10.bat`. |
| First boot takes longer than expected | Initial Windows 10 Mobile BootPrep + OOBE provisioning takes **5–8 minutes** on eMMC. Wait patiently unless it has been frozen on the exact same screen for > 15 minutes. |
| Need to ask for help or report a bug | Open an Issue at [GitHub Issues](https://github.com/balalala2/OnePlusX-Windows10Mobile/issues) with your OnePlus X variant (`E1001`/`E1003`/`E1005`), TWRP version, and the exact console log from the `.bat` window. |
