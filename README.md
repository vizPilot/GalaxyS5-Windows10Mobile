# Windows 10 Mobile (`15254.603`) on OnePlus X (`onyx` / `MSM8974PRO`)

[![Build UEFI & TWRP Helpers](https://github.com/balalala2/OnePlusX-Windows10Mobile/actions/workflows/build-ci.yml/badge.svg)](https://github.com/balalala2/OnePlusX-Windows10Mobile/actions/workflows/build-ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/balalala2/OnePlusX-Windows10Mobile?label=Release&color=0078D4)](https://github.com/balalala2/OnePlusX-Windows10Mobile/releases)
![Device](https://img.shields.io/badge/Device-OnePlus%20X%20(onyx)-EB0028)
![SoC](https://img.shields.io/badge/SoC-Snapdragon%20801%20(MSM8974PRO)-3253DC)
![OS](https://img.shields.io/badge/OS-Windows%2010%20Mobile%2015254.603-0078D4)
![License](https://img.shields.io/badge/License-MIT%20%2F%20BSD--2--Clause-green)

Open-source **EDK2 ARM32 UEFI**, **ACPI `PEP0` DSDT**, **Qualcomm binary driver patchers**, and **1-click TWRP/Fastboot Partition & Android Revert toolkit** to run **Windows 10 Mobile (`10.0.15254.603`)** on the **OnePlus X (`onyx` / `E1001` / `E1003` / `E1005`)** — and serve as a clean reference blueprint for porting Windows 10 Mobile to other **Qualcomm Snapdragon 801 (`MSM8974` / `MSM8974PRO`)** smartphones.

[Downloads](#-pre-built-flashable-rom-bundle-oneplus-x) ·
[English Install Guide](docs/INSTALL_GUIDE.md) ·
[Hardware Status](#-hardware-status-oneplus-x--msm8974pro-aa) ·
[Build From Source](#-build-from-source-reproducible-docker-pipeline) ·
[Porting Guide](docs/PORTING_GUIDE_MSM8974.md) ·
[Safety Rules](#-hardware-safety-rules) ·
[Roadmap](docs/ROADMAP.md)

---

## 📦 Pre-Built Flashable ROM Bundle (OnePlus X)

Want to try Windows 10 Mobile on your OnePlus X right away without compiling UEFI or patching drivers yourself?

| Package | Description | Link |
|---|---|---|
| **Complete Flashable ROM Bundle** (`~1.86 GiB`) | Clean Pre-OOBE `15254.603` + **English** (default) & **Vietnamese** 1-click Backup / Install / Revert scripts + bundled `adb.exe`, `fastboot.exe 37.0.0`, and 64-bit TWRP helpers | **[Download on Google Drive](https://drive.google.com/drive/folders/1t1KZPXQ6wlxxuNk6PGn-g_wQD8qELxVk?usp=sharing)** |
| **Standalone UEFI Daily v2 & TWRP Helpers** | Pre-built `uefi_p2_pep_daily.img` (v2), `rawio`, `block_patch`, `rdmem`, and `SHA256SUMS.txt` | **[GitHub Releases (`v1.0.0`)](https://github.com/balalala2/OnePlusX-Windows10Mobile/releases)** |
| **Step-by-Step English Guide** | Prerequisites, safety checks, 2-step flashing, post-install tips, troubleshooting FAQ, and 1-click Revert to Android | **[Read `docs/INSTALL_GUIDE.md`](docs/INSTALL_GUIDE.md)** |

> **Zero Python / Android SDK required on Windows 10 & 11:**
> Extract the downloaded folder, boot your unlocked OnePlus X into **TWRP Recovery**, run **`00_CHECK_AND_BACKUP_ANDROID.bat`** (mandatory GPT + EFS backup), then run **`01_INSTALL_WP10.bat`**. You can return to Android anytime via **`02_REVERT_TO_ANDROID.bat`**.
> *(Vietnamese launchers are also included inside the `Vietnamese/` subfolder of the Google Drive bundle.)*

---

## ✅ Hardware Status (`OnePlus X` / `MSM8974PRO-AA`)

| Subsystem | Hardware | Status | Notes |
|---|---|---|---|
| **SoC / SMP / RAM** | Snapdragon 801 `MSM8974PRO-AA`, 3 GB LPDDR3 | **Working** | All 4 Krait 400 cores + full ~2.85 GB usable RAM |
| **Power Management (`PEP0`)** | `QCpep8974` + `VDD_APC` + TSENS Thermal | **Working** | Dynamic CPU/L2 DVFS (`1574 → 576 MHz`), `VDD_APC` (`1000 → 775 mV`), `-6.2 °C` peak CPU temp, native ARM `WFI` |
| **Display & GPU** | Samsung `S6E3FA3` 1080×1920 AMOLED + Adreno 330 | **Working** | 60.00 Hz HW TE tear-free (`GPIO 12`), `DSPP0=0` pure AMOLED, instant brightness slider, true AMOLED Sleep-In (`DCS 0x28/0x10`) |
| **Touchscreen** | Synaptics `S3508` RMI4 (`I2C2` 400 kHz) | **Working** | Smooth lock/wake, Action Center / Notification swipe fixed (`PEP0` v2 DSDT without `GIO0` claim) |
| **Wi-Fi** | WCN3680B (`CNSS.PR.1.4.1`) | **Working** | Full Internet, 1–3 ms latency, Power Save enabled, ADDBA TX deadlock fixed (`0x4a255e`), per-device MAC from `persist` |
| **Bluetooth** | WCN3680B (`QcBluetooth8974`) | **Working** | Deadlock-proof RX retry cap + 3s timeout, per-device `BT.PROVISION` |
| **Cellular (SIM1)** | MSM8974PRO MPSS + `qcremotefs8974` | **Working** | IMEI, 4G LTE data, SMS (`p10..p13, p17, p18` EFS strictly untouched) |
| **Audio** | WCD9320 + NXP `TFA9890` SmartPA | **Working** | Speaker & headphone audio |
| **Storage & microSD** | 16 GB eMMC 5.0 + microSDXC | **Working** | Full eMMC + external microSD card |
| **Sensors & Buttons** | ALS (`ONYX0A51`), Power, Vol+/Vol− | **Working** | Auto-brightness & hardware buttons |
| **Battery & Charging** | PM8941 BMS / Charger | **Working** | Real battery percentage, net positive charging on 500 mA USB |
| **USB & Device Portal** | `QCOM2484` MTP + WinUSB + Wi-Fi WDP | **Working** | Live telemetry & app sideloading |
| **Rear Camera (`S5K3M2`)** | 13 MP Samsung `S5K3M2` | **In Progress** | Reaches 30 FPS `VFE0_SOF` (`290` frames), `ISPIF` Dual-VFE horizontal crop investigation — see [`docs/ROADMAP.md`](docs/ROADMAP.md) |
| **Vibration / VoLTE** | PM8941 `qpnp-vibrator` / IMS | **In Progress** | Hardware verified; tracked in [`docs/ROADMAP.md`](docs/ROADMAP.md) |

---

## 📂 Repository Layout

```text
OnePlusX-Windows10Mobile/
├── docker/                 # Reproducible Ubuntu 22.04 + EDK2 + CLANGDWARF + ARM GCC container
├── uefi/                   # ARM32 EDK2 UEFI (BootShim, MSM8974Pkg, Platforms/OnePlusX, _DeviceTemplate)
├── acpi/                   # Modular ASL fragments + PEP0 v2 DSDT builder (minasl + iasl verification)
├── driver-patches/         # Pure-Python Qualcomm driver patchers + PIL squasher + local test-cert script
├── installer/              # Self-contained English Windows 1-click Backup / Partition / Flash / Revert suite
├── docs/                   # English Install Guide, MSM8974 Porting Guide, Hardware Safety, Architecture Notes, Roadmap
└── .github/workflows/      # GitHub Actions CI for UEFI, TWRP helpers, and script verification
```

---

## 🛠️ Build From Source (Reproducible Docker Pipeline)

### 1. Build the Docker Image
```bash
docker build -t msm8974-wp10-edk2 -f docker/Dockerfile.edk2 .
```

### 2. Compile ARM32 UEFI (`OnePlusX`)
```bash
# Compiles EDK2 + BootShim -> out/OnePlusX/bootpayload_OnePlusX_daily.bin
docker run --rm -v "$PWD:/workspace" msm8974-wp10-edk2 \
  bash /workspace/uefi/build_uefi.sh OnePlusX daily

# Optional: pack directly into a flashable Android boot.img using your device's stock dt.img
docker run --rm -v "$PWD:/workspace" msm8974-wp10-edk2 \
  bash /workspace/uefi/build_uefi.sh OnePlusX daily --dt-img /workspace/my_stock_dt.img
```

### 3. Rebuild `PEP0` ACPI DSDT (Optional)
```bash
python3 acpi/build_pep_dsdt.py \
  --base uefi/MSM8974Pkg/AcpiTables/OnePlusX_DSDT_PhaseS2_SIM2.aml \
  --out  uefi/MSM8974Pkg/AcpiTables/OnePlusX_DSDT_PhaseP1_PEP.aml
```

### 4. Patch Donor Qualcomm Drivers & Squash Stock Firmware
Extract stock Qualcomm drivers from your own **Xiaomi Mi 4 LTE** Windows 10 Mobile FFU and your own OnePlus X stock `NON-HLOS.bin` (`image/` directory), create a local Test-Signing certificate (`.\driver-patches\create_test_cert.ps1`), and run:
```bash
python3 driver-patches/build_all_drivers.py \
  --donor-drivers /path/to/mi4_MainOS/Windows/System32/drivers \
  --non-hlos-images /path/to/stock_non_hlos/image \
  --out ./out/efiesp_drivers \
  --cert <YOUR_LOCAL_CERT_THUMBPRINT>
```

### 5. Cross-Compile TWRP 64-bit Helpers (`rawio`, `block_patch`, `rdmem`)
```bash
docker run --rm -v "$PWD:/workspace" msm8974-wp10-edk2 \
  make -C /workspace/installer/twrp_helpers
```

---

## 🔧 Porting to Another Snapdragon 801 (`MSM8974`) Device

This repository is structured so you can adapt it to other `MSM8974` / `MSM8974AB` / `MSM8974AC` / `MSM8974PRO` phones with minimal friction:
- Start with [`uefi/Platforms/_DeviceTemplate/README.md`](uefi/Platforms/_DeviceTemplate/README.md)
- Read the complete guide in [`docs/PORTING_GUIDE_MSM8974.md`](docs/PORTING_GUIDE_MSM8974.md)
- Add a device profile JSON under [`installer/scripts/device_profiles/`](installer/scripts/device_profiles/) to reuse the safe 64-bit partitioner and 1-click Android revert engine!

---

## 🛡️ Hardware Safety Rules

Before flashing anything, read [`docs/HARDWARE_SAFETY.md`](docs/HARDWARE_SAFETY.md). In short:
- **NEVER** overwrite `sbl1`, `tz`, `rpm`, or `aboot` with files from another device (Secure Boot will hard-brick to EDL 9008).
- **NEVER** modify partitions `p1..p26` or EFS/NV (`modemst1`, `modemst2`, `oppodycnvbk`, `oppostanvbk`, `fsg`, `fsc`, `persist`).
- Always test custom UEFI builds in RAM first using `fastboot boot uefi.img` (with bundled **`fastboot 37.0.0`** — `37.0.3` hangs on `Fetching super` on OnePlus X LK).

---

## ⚖️ Legal Disclaimer & Credits

- **No proprietary binaries** (Microsoft Windows 10 Mobile FFU/OS images, Qualcomm signed `.sys`/`.mbn` drivers, or OnePlus firmware blobs) are hosted in this Git repository.
- Built on the shoulders of **TianoCore EDK2**, **LumiaWOA**, **HTC-Leo-Revival-Project / HtcOneM8Pkg**, **Renegade Project**, **SurfaceDuoPkg**, and **linux-msm** (`pil-squasher`).
- Licensed under **MIT** (scripts, patchers, installer, docs) and **BSD-2-Clause** (`uefi/` EDK2 & `MSM8974Pkg` sources — see [`LICENSE`](LICENSE)).
