# OnePlus X (onyx) / MSM8974 Windows 10 Mobile - Shared PowerShell 5.1 Engine
# Self-contained: requires only built-in Windows PowerShell 5.1 + adb/fastboot (use fastboot 37.0.0 for OnePlus X LK!).
$ErrorActionPreference = 'Stop'

$Script:RootDir   = Split-Path -Parent $PSScriptRoot
$Script:ToolsDir  = Join-Path $Script:RootDir "tools"
$Script:ImagesDir = Join-Path $Script:RootDir "images"
$Script:BackupsDir= Join-Path $Script:RootDir "backups"
$Script:AdbExe    = Join-Path $Script:ToolsDir "adb.exe"
$Script:Fastboot  = Join-Path $Script:ToolsDir "fastboot.exe"
$Script:TwrpBins  = Join-Path $Script:ToolsDir "twrp_bins"

if (-not (Test-Path $Script:AdbExe))   { $Script:AdbExe   = "adb" }
if (-not (Test-Path $Script:Fastboot)) { $Script:Fastboot = "fastboot" }

$ProfileFile = Join-Path (Join-Path $PSScriptRoot "device_profiles") "oneplus_onyx.json"
$Script:Profile = Get-Content -Raw $ProfileFile | ConvertFrom-Json

$Script:WP10_DISK_GUID    = [Guid]$Script:Profile.Wp10DiskGuid
$Script:ANDROID_DISK_GUID = [Guid]$Script:Profile.AndroidDiskGuid
$Script:GUID_MS_DATA      = [Guid]"ebd0a0a2-b9e5-4433-87c0-68b6b72699c7"
$Script:GUID_PLAT_TYPE    = [Guid]"543c031a-4cb6-4897-bffe-4b485768a8ad"
$Script:GUID_USERDATA     = [Guid]"ebd0a0a2-b9e5-4433-87c0-68b6b72699c8"

Add-Type -TypeDefinition @"
using System;
public static class GptCrc32 {
    private static readonly uint[] Table = MakeTable();
    private static uint[] MakeTable() {
        uint[] t = new uint[256];
        for (uint i = 0; i < 256; i++) {
            uint c = i;
            for (int k = 0; k < 8; k++)
                c = ((c & 1) != 0) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
            t[i] = c;
        }
        return t;
    }
    public static uint Compute(byte[] data, int offset, int length) {
        uint c = 0xFFFFFFFFu;
        for (int i = 0; i < length; i++)
            c = Table[(c ^ data[offset + i]) & 0xFF] ^ (c >> 8);
        return c ^ 0xFFFFFFFFu;
    }
}
"@

function Write-Banner($Title) {
    Write-Host ""
    Write-Host "=================================================================" -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "=================================================================" -ForegroundColor Cyan
}
function Write-Step($Msg) { Write-Host "`n>>> $Msg" -ForegroundColor Yellow }
function Write-Ok($Msg)   { Write-Host "  [OK] $Msg" -ForegroundColor Green }
function Write-Warn($Msg) { Write-Host "  [WARN] $Msg" -ForegroundColor DarkYellow }
function Write-Fail($Msg) { Write-Host "  [ERROR] $Msg" -ForegroundColor Red; throw $Msg }

function Invoke-Adb {
    param([string]$Serial, [string[]]$ArgsList, [switch]$IgnoreError)
    $all = @()
    if ($Serial) { $all += @("-s", $Serial) }
    $all += $ArgsList
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Script:AdbExe @all 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }
    $text = ($out | ForEach-Object { "$_" }) -join "`n"
    if (-not $IgnoreError -and $code -ne 0) {
        Write-Fail "ADB failed (exit $code): adb $($all -join ' ')`n$text"
    }
    return $text
}

function Invoke-Fastboot {
    param([string]$Serial, [string[]]$ArgsList, [switch]$IgnoreError)
    $all = @()
    if ($Serial) { $all += @("-s", $Serial) }
    $all += $ArgsList
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Script:Fastboot @all 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }
    $text = ($out | ForEach-Object { "$_" }) -join "`n"
    if (-not $IgnoreError -and $code -ne 0) {
        Write-Fail "Fastboot failed (exit $code): fastboot $($all -join ' ')`n$text"
    }
    return $text
}

function Invoke-AdbShell {
    param([string]$Serial, [string]$Cmd, [switch]$IgnoreError)
    return Invoke-Adb -Serial $Serial -ArgsList @("shell", $Cmd) -IgnoreError:$IgnoreError
}

function Get-FileSha256Lower([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -Path $Path).Hash.ToLower()
}

function Wait-TwrpDevice {
    Write-Step "Searching for $($Script:Profile.DeviceDisplayName) in TWRP Recovery..."
    $lines = (Invoke-Adb -ArgsList @("devices")) -split "`r?`n" | ForEach-Object { $_.Trim() }
    $rec = @()
    foreach ($l in $lines) {
        if ($l -match '^([A-Za-z0-9._:-]+)\s+recovery$') { $rec += $Matches[1] }
    }
    if ($rec.Count -eq 0) { Write-Fail "No device found in TWRP recovery! Boot into TWRP, connect USB, and retry." }
    if ($rec.Count -gt 1) { Write-Fail "Multiple ADB devices detected ($($rec -join ', ')). Disconnect other devices for safety!" }
    $serial = $rec[0]
    Write-Ok "Connected in TWRP: serial = $serial"

    # Strict hardware check against device_profiles/<device>.json
    $chk = Invoke-AdbShell -Serial $serial -Cmd 'echo "DEV=$(getprop ro.product.device)"; echo "SECTORS=$(cat /sys/class/block/mmcblk0/size)"; for n in modem sbl1 aboot boot tz modemst1 modemst2 oppodycnvbk oppostanvbk persist recovery fsg fsc config; do ls -l /dev/block/platform/msm_sdcc.1/by-name/$n 2>/dev/null || ls -l /dev/block/bootdevice/by-name/$n 2>/dev/null || echo "MISS:$n"; done'
    $totalSectors = [int64]0
    if ($chk -match 'SECTORS=(\d+)') { $totalSectors = [int64]$Matches[1] }
    if ($totalSectors -lt [int64]$Script:Profile.MinEmmcSectors -or $totalSectors -gt [int64]$Script:Profile.MaxEmmcSectors) {
        Write-Fail "Unexpected eMMC size ($totalSectors sectors). Expected $($Script:Profile.DeviceDisplayName)!"
    }
    foreach ($prop in $Script:Profile.ProtectedPartCheck.PSObject.Properties) {
        $pName = $prop.Name
        $pDev  = $prop.Value
        if ($chk -notmatch ("by-name/" + $pName + "\s*->\s*/dev/block/" + $pDev + "\b")) {
            Write-Fail "Partition '$pName' does not map to '$pDev'! Aborting immediately for hardware safety.`n$chk"
        }
    }
    Write-Ok "Hardware verified: $($Script:Profile.DeviceDisplayName) - p1..p$($Script:Profile.ProtectedLastPartIndex) intact, eMMC = $totalSectors sectors ($([math]::Round($totalSectors*512/1GB, 2)) GB)"
    return [PSCustomObject]@{ Serial = $serial; TotalSectors = $totalSectors }
}

function Push-TwrpHelpers([string]$Serial) {
    Write-Step "Pushing 64-bit TWRP helpers (rawio, block_patch) to /tmp..."
    $rawioBin = Join-Path $Script:TwrpBins "rawio"
    $bpBin    = Join-Path $Script:TwrpBins "block_patch"
    if (-not (Test-Path $rawioBin) -or -not (Test-Path $bpBin)) {
        Write-Fail "Missing tools\twrp_bins\rawio or block_patch. Build them with 'make -C installer/twrp_helpers' or download from GitHub Releases."
    }
    Invoke-Adb -Serial $Serial -ArgsList @("push", $rawioBin, "/tmp/rawio") | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $bpBin, "/tmp/block_patch") | Out-Null
    Invoke-AdbShell -Serial $Serial -Cmd "chmod +x /tmp/rawio /tmp/block_patch" | Out-Null
    Write-Ok "/tmp/rawio and /tmp/block_patch ready."
}

function Parse-GptPrimary([byte[]]$Bytes) {
    if ($Bytes.Length -lt 17408) { Write-Fail "Primary GPT buffer too small ($($Bytes.Length) B)." }
    $sig = [System.Text.Encoding]::ASCII.GetString($Bytes, 512, 8)
    if ($sig -ne "EFI PART") { Write-Fail "Invalid GPT header signature '$sig'." }
    $hdrSz   = [BitConverter]::ToUInt32($Bytes, 512 + 12)
    $hdrCrc  = [BitConverter]::ToUInt32($Bytes, 512 + 16)
    $hdrCopy = New-Object byte[] $hdrSz
    [Array]::Copy($Bytes, 512, $hdrCopy, 0, $hdrSz)
    [Array]::Clear($hdrCopy, 16, 4)
    $calcHdr = [GptCrc32]::Compute($hdrCopy, 0, $hdrSz)
    if ($calcHdr -ne $hdrCrc) { Write-Fail ("GPT Header CRC32 mismatch (read=0x{0:X8}, calc=0x{1:X8})." -f $hdrCrc, $calcHdr) }

    $myLba    = [BitConverter]::ToInt64($Bytes, 512 + 24)
    $altLba   = [BitConverter]::ToInt64($Bytes, 512 + 32)
    $firstLba = [BitConverter]::ToInt64($Bytes, 512 + 40)
    $lastLba  = [BitConverter]::ToInt64($Bytes, 512 + 48)
    $dgBytes  = New-Object byte[] 16
    [Array]::Copy($Bytes, 512 + 56, $dgBytes, 0, 16)
    $diskGuid = [Guid]::new($dgBytes)
    $numParts = [BitConverter]::ToUInt32($Bytes, 512 + 80)
    $partSz   = [BitConverter]::ToUInt32($Bytes, 512 + 84)
    $partCrc  = [BitConverter]::ToUInt32($Bytes, 512 + 88)
    $calcArr  = [GptCrc32]::Compute($Bytes, 1024, [int]($numParts * $partSz))
    if ($calcArr -ne $partCrc) { Write-Fail ("GPT Entries CRC32 mismatch (read=0x{0:X8}, calc=0x{1:X8})." -f $partCrc, $calcArr) }

    $parts = @()
    for ($i = 0; $i -lt $numParts; $i++) {
        $off = 1024 + $i * $partSz
        $tg = New-Object byte[] 16; [Array]::Copy($Bytes, $off, $tg, 0, 16)
        $ug = New-Object byte[] 16; [Array]::Copy($Bytes, $off + 16, $ug, 0, 16)
        if (([Guid]::new($tg)) -eq [Guid]::Empty) { continue }
        $parts += [PSCustomObject]@{
            Index = $i + 1
            Name  = [System.Text.Encoding]::Unicode.GetString($Bytes, $off + 56, 72).TrimEnd([char]0)
            Start = [BitConverter]::ToInt64($Bytes, $off + 32)
            End   = [BitConverter]::ToInt64($Bytes, $off + 40)
            Attr  = [BitConverter]::ToUInt64($Bytes, $off + 48)
            Type  = [Guid]::new($tg)
            Uniq  = [Guid]::new($ug)
        }
    }
    return [PSCustomObject]@{ MyLba=$myLba; AltLba=$altLba; FirstLba=$firstLba; LastLba=$lastLba; DiskGuid=$diskGuid; NumParts=$numParts; PartSz=$partSz; Parts=$parts }
}

function Read-DeviceGpt {
    param([string]$Serial, [int64]$TotalSectors, [string]$OutPri, [string]$OutBak)
    $bakOff = ($TotalSectors - [int64]33) * [int64]512
    $r1 = Invoke-AdbShell -Serial $Serial -Cmd "/tmp/rawio r /dev/block/mmcblk0 0 17408 /tmp/gpt_pri.bin && /tmp/rawio r /dev/block/mmcblk0 $bakOff 16896 /tmp/gpt_bak.bin"
    if ($r1 -notmatch 'DOC_OK') { Write-Fail "rawio GPT read failed:`n$r1" }
    Invoke-Adb -Serial $Serial -ArgsList @("pull", "/tmp/gpt_pri.bin", $OutPri) | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("pull", "/tmp/gpt_bak.bin", $OutBak) | Out-Null
    Invoke-AdbShell -Serial $Serial -Cmd "rm -f /tmp/gpt_pri.bin /tmp/gpt_bak.bin" | Out-Null
    return Parse-GptPrimary ([System.IO.File]::ReadAllBytes($OutPri))
}

function New-GptEntryBytes {
    param([Guid]$TypeGuid, [Guid]$UniqGuid, [int64]$StartLba, [int64]$EndLba, [uint64]$Attr, [string]$Name)
    $ent = New-Object byte[] 128
    [Array]::Copy($TypeGuid.ToByteArray(), 0, $ent, 0, 16)
    [Array]::Copy($UniqGuid.ToByteArray(), 0, $ent, 16, 16)
    [Array]::Copy([BitConverter]::GetBytes($StartLba), 0, $ent, 32, 8)
    [Array]::Copy([BitConverter]::GetBytes($EndLba), 0, $ent, 40, 8)
    [Array]::Copy([BitConverter]::GetBytes($Attr), 0, $ent, 48, 8)
    $nb = [System.Text.Encoding]::Unicode.GetBytes($Name)
    if ($nb.Length -gt 72) { Write-Fail "Partition name too long: $Name" }
    [Array]::Copy($nb, 0, $ent, 56, $nb.Length)
    return $ent
}

function Finalize-GptPair {
    param([byte[]]$BasePrimaryBytes, [int64]$TotalSectors, [Guid]$NewDiskGuid, [hashtable]$NewEntriesAfter26)
    $baseInfo = Parse-GptPrimary $BasePrimaryBytes
    if ($baseInfo.NumParts -ne 32 -or $baseInfo.PartSz -ne 128) {
        Write-Fail "Unexpected GPT entry table layout (num=$($baseInfo.NumParts), sz=$($baseInfo.PartSz))."
    }
    $pLast = $baseInfo.Parts | Where-Object { $_.Index -eq [int]$Script:Profile.ProtectedLastPartIndex }
    if (-not $pLast -or $pLast.Name -ne $Script:Profile.ProtectedLastPartName -or $pLast.End -ge [int64]$Script:Profile.Wp10FirstLba) {
        Write-Fail "Protected boundary partition p$($Script:Profile.ProtectedLastPartIndex) ($($Script:Profile.ProtectedLastPartName)) validation failed!"
    }

    $pri = New-Object byte[] 17408
    [Array]::Copy($BasePrimaryBytes, 0, $pri, 0, 17408)
    [Array]::Clear($pri, 1024 + 26 * 128, 6 * 128)
    foreach ($idx in ($NewEntriesAfter26.Keys | Sort-Object)) {
        if ($idx -lt 27 -or $idx -gt 32) { Write-Fail "Internal safety violation: refusing to modify slot p$idx!" }
        [Array]::Copy($NewEntriesAfter26[$idx], 0, $pri, 1024 + ($idx - 1) * 128, 128)
    }

    $altLba     = $TotalSectors - [int64]1
    $lastUsbl   = $TotalSectors - [int64]34
    $bakPartLba = $TotalSectors - [int64]33
    $partCrc    = [GptCrc32]::Compute($pri, 1024, 32 * 128)

    [Array]::Copy([BitConverter]::GetBytes([int64]1), 0, $pri, 512 + 24, 8)
    [Array]::Copy([BitConverter]::GetBytes($altLba), 0, $pri, 512 + 32, 8)
    [Array]::Copy([BitConverter]::GetBytes([int64]34), 0, $pri, 512 + 40, 8)
    [Array]::Copy([BitConverter]::GetBytes($lastUsbl), 0, $pri, 512 + 48, 8)
    [Array]::Copy($NewDiskGuid.ToByteArray(), 0, $pri, 512 + 56, 16)
    [Array]::Copy([BitConverter]::GetBytes([int64]2), 0, $pri, 512 + 72, 8)
    [Array]::Copy([BitConverter]::GetBytes([uint32]$partCrc), 0, $pri, 512 + 88, 4)
    [Array]::Clear($pri, 512 + 16, 4)
    $priHdrCrc = [GptCrc32]::Compute($pri, 512, 92)
    [Array]::Copy([BitConverter]::GetBytes([uint32]$priHdrCrc), 0, $pri, 512 + 16, 4)

    $bak = New-Object byte[] 16896
    [Array]::Copy($pri, 1024, $bak, 0, 16384)
    [Array]::Copy($pri, 512, $bak, 16384, 512)
    [Array]::Copy([BitConverter]::GetBytes($altLba), 0, $bak, 16384 + 24, 8)
    [Array]::Copy([BitConverter]::GetBytes([int64]1), 0, $bak, 16384 + 32, 8)
    [Array]::Copy([BitConverter]::GetBytes($bakPartLba), 0, $bak, 16384 + 72, 8)
    [Array]::Clear($bak, 16384 + 16, 4)
    $bakHdrCrc = [GptCrc32]::Compute($bak, 16384, 92)
    [Array]::Copy([BitConverter]::GetBytes([uint32]$bakHdrCrc), 0, $bak, 16384 + 16, 4)

    for ($b = 1024; $b -lt (1024 + 26 * 128); $b++) {
        if ($pri[$b] -ne $BasePrimaryBytes[$b]) { Write-Fail "SAFETY GUARD: Byte changed inside protected p1..p26 at offset $b!" }
    }
    $null = Parse-GptPrimary $pri
    return [PSCustomObject]@{ Primary = $pri; Backup = $bak }
}

function Build-Wp10GptPair([byte[]]$BasePrimaryBytes, [int64]$TotalSectors) {
    $lastUsbl = $TotalSectors - [int64]34
    if ($lastUsbl -lt ([int64]6733824 + [int64]16000000)) { Write-Fail "eMMC capacity too small for Windows 10 Mobile." }
    $attrBit63 = [BitConverter]::ToUInt64([byte[]]@(0,0,0,0,0,0,0,0x80), 0)
    $attrZero  = [uint64]0
    $entries = @{
        27 = New-GptEntryBytes $Script:GUID_MS_DATA   ([Guid]"8183040a-8b44-4592-92f7-c6d9ee0560f7") ([int64]1622016) ([int64]1687551) $attrBit63 "EFIESP"
        28 = New-GptEntryBytes $Script:GUID_PLAT_TYPE ([Guid]"7969082e-2e02-4c09-b564-06959783243a") ([int64]1687552) ([int64]1703935) $attrBit63 "PLAT"
        29 = New-GptEntryBytes $Script:GUID_MS_DATA   ([Guid]"45064de5-e440-4a45-975d-c7293c12a3cc") ([int64]1703936) ([int64]1720319) $attrBit63 "DPP"
        30 = New-GptEntryBytes $Script:GUID_MS_DATA   ([Guid]"a76b8ce2-0187-4c13-8fca-8651c9b0620a") ([int64]1720320) ([int64]6733823) $attrZero  "MainOS"
        31 = New-GptEntryBytes $Script:GUID_MS_DATA   ([Guid]"f8d4bdb6-a5fb-4dab-83b0-e34bcf74b748") ([int64]6733824) $lastUsbl        $attrZero  "Data"
    }
    return Finalize-GptPair -BasePrimaryBytes $BasePrimaryBytes -TotalSectors $TotalSectors -NewDiskGuid $Script:WP10_DISK_GUID -NewEntriesAfter26 $entries
}

function Build-AndroidStockGptPair([byte[]]$BasePrimaryBytes, [int64]$TotalSectors) {
    $lastUsbl  = $TotalSectors - [int64]34
    $growSize  = [int64]319455
    $growStart = ($lastUsbl - $growSize + [int64]1)
    $growStart = $growStart - ($growStart % [int64]2048)
    $userEnd   = $growStart - [int64]8931
    if ($TotalSectors -eq [int64]$Script:Profile.ExactStockSectors) {
        $userEnd   = [int64]30448925
        $growStart = [int64]30457856
    }
    $attrBit60 = [BitConverter]::ToUInt64([byte[]]@(0,0,0,0,0,0,0,0x10), 0)
    $attrZero  = [uint64]0
    $entries = @{
        27 = New-GptEntryBytes $Script:GUID_MS_DATA  ([Guid]"cc0aa7e4-61b7-505c-4018-84ab2bb6aec4") ([int64]1622016) ([int64]5816319) $attrBit60 "system"
        28 = New-GptEntryBytes $Script:GUID_USERDATA ([Guid]"ae261a15-dbee-881c-410c-783d207e799b") ([int64]5816320) $userEnd         $attrBit60 "userdata"
        29 = New-GptEntryBytes $Script:GUID_MS_DATA  ([Guid]"91e198cd-38f1-14d9-d373-753388e1ac8d") $growStart       $lastUsbl        $attrZero  "grow"
    }
    return Finalize-GptPair -BasePrimaryBytes $BasePrimaryBytes -TotalSectors $TotalSectors -NewDiskGuid $Script:ANDROID_DISK_GUID -NewEntriesAfter26 $entries
}

function Write-GptAtomicAndReload {
    param([string]$Serial, [int64]$TotalSectors, [string]$OldPriPath, [string]$OldBakPath, [string]$NewPriPath, [string]$NewBakPath, [int[]]$ExpectedPartNums)
    $bakOff = ($TotalSectors - [int64]33) * [int64]512
    $planFile = Join-Path ([System.IO.Path]::GetTempPath()) "opx_gpt.plan"
    [System.IO.File]::WriteAllText($planFile, "0 17408 /tmp/g_op.bin /tmp/g_np.bin`n$bakOff 16896 /tmp/g_ob.bin /tmp/g_nb.bin`n", [System.Text.Encoding]::ASCII)

    Invoke-AdbShell -Serial $Serial -Cmd 'for m in /system /data /cache /sdcard /tmp/p27 /tmp/p28 /tmp/p29 /tmp/p30 /tmp/pers; do umount $m 2>/dev/null; done; true' | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $OldPriPath, "/tmp/g_op.bin") | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $OldBakPath, "/tmp/g_ob.bin") | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $NewPriPath, "/tmp/g_np.bin") | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $NewBakPath, "/tmp/g_nb.bin") | Out-Null
    Invoke-Adb -Serial $Serial -ArgsList @("push", $planFile, "/tmp/gpt.plan") | Out-Null

    $res = Invoke-AdbShell -Serial $Serial -Cmd "/tmp/rawio w /dev/block/mmcblk0 /tmp/gpt.plan; echo RAWIO_RC=`$?"
    Write-Host "  rawio: $($res.Trim())"
    if ($res -notmatch 'GHI_KHOP 2 doan') { Write-Fail "Atomic 64-bit GPT write failed (previous GPT preserved/restored)." }
    Invoke-AdbShell -Serial $Serial -Cmd "rm -f /tmp/g_op.bin /tmp/g_ob.bin /tmp/g_np.bin /tmp/g_nb.bin /tmp/gpt.plan" | Out-Null

    $v = Invoke-AdbShell -Serial $Serial -Cmd "/sbin/sgdisk -v /dev/block/mmcblk0" -IgnoreError
    if ($v -notmatch 'No problems found') { Write-Warn "sgdisk -v warning:`n$v" }
    else { Write-Ok "sgdisk -v verified Primary + Backup GPT cleanly (No problems found)." }

    Invoke-AdbShell -Serial $Serial -Cmd "blockdev --rereadpt /dev/block/mmcblk0 2>/dev/null; sleep 1" -IgnoreError | Out-Null
    $needReboot = $false
    foreach ($pn in $ExpectedPartNums) {
        if ((Invoke-AdbShell -Serial $Serial -Cmd "test -b /dev/block/mmcblk0p$pn && echo YES || echo NO" -IgnoreError) -notmatch 'YES') { $needReboot = $true; break }
    }
    if ($needReboot) {
        Write-Step "Kernel busy holding old partition map -> rebooting into TWRP to load new partitions..."
        Invoke-Adb -Serial $Serial -ArgsList @("reboot", "recovery") -IgnoreError | Out-Null
        Start-Sleep -Seconds 5
        Invoke-Adb -Serial $Serial -ArgsList @("wait-for-recovery") | Out-Null
        Start-Sleep -Seconds 4
        Push-TwrpHelpers $Serial
        foreach ($pn in $ExpectedPartNums) {
            if ((Invoke-AdbShell -Serial $Serial -Cmd "test -b /dev/block/mmcblk0p$pn && echo YES || echo NO") -notmatch 'YES') {
                Write-Fail "Partition /dev/block/mmcblk0p$pn still missing after TWRP reload!"
            }
        }
    }
    Write-Ok "Target partitions ready: p$($ExpectedPartNums -join ', p')."
}

function Build-ProvisionFilesFromPersist {
    param([string]$Serial, [string]$WorkDir)
    Write-Step "Extracting device-unique Wi-Fi/BT MAC & WLAN NV from persist (p14, read-only)..."
    $pDir = Join-Path $WorkDir "persist_extract"
    New-Item -ItemType Directory -Force -Path $pDir | Out-Null
    Invoke-AdbShell -Serial $Serial -Cmd 'mkdir -p /tmp/pers; umount /tmp/pers 2>/dev/null; mount -o ro /dev/block/mmcblk0p14 /tmp/pers 2>/dev/null; true' -IgnoreError | Out-Null

    $nvLocal = Join-Path $pDir "WLAN_CLPC.PROVISION"
    $hasNv = (Invoke-AdbShell -Serial $Serial -Cmd 'for p in /tmp/pers/WCNSS_qcom_wlan_nv.bin /tmp/pers/wlan/WCNSS_qcom_wlan_nv.bin; do if [ -f "$p" ]; then echo "$p"; break; fi; done' -IgnoreError).Trim()
    if ($hasNv) { Invoke-Adb -Serial $Serial -ArgsList @("pull", $hasNv, $nvLocal) -IgnoreError | Out-Null }
    if (-not (Test-Path $nvLocal) -or (Get-Item $nvLocal).Length -ne 29816) {
        $fallbackNv = Join-Path $Script:ImagesDir "WCNSS_qcom_wlan_nv.bin"
        if (-not (Test-Path $fallbackNv)) { Write-Fail "Could not extract WCNSS_qcom_wlan_nv.bin from persist and no fallback found in images\." }
        Copy-Item -Force $fallbackNv $nvLocal
        Write-Ok "Using bundled fallback WCNSS_qcom_wlan_nv.bin (29,816 B)."
    } else {
        Write-Ok "Extracted device-own WCNSS_qcom_wlan_nv.bin from persist (29,816 B)."
    }

    $ouiHex = $Script:Profile.VendorOuiHex
    $oui = [byte[]]@([Convert]::ToByte($ouiHex.Substring(0,2),16), [Convert]::ToByte($ouiHex.Substring(2,2),16), [Convert]::ToByte($ouiHex.Substring(4,2),16))
    $btMac = $null; $wlanBaseMac = $null

    $btPath = (Invoke-AdbShell -Serial $Serial -Cmd 'for p in /tmp/pers/.bt_nv.bin /tmp/pers/bt_nv.bin /tmp/pers/bluetooth/.bt_nv.bin; do if [ -f "$p" ]; then echo "$p"; break; fi; done' -IgnoreError).Trim()
    if ($btPath) {
        $btLocal = Join-Path $pDir "bt_nv.bin"
        Invoke-Adb -Serial $Serial -ArgsList @("pull", $btPath, $btLocal) -IgnoreError | Out-Null
        if (Test-Path $btLocal) {
            $b = [System.IO.File]::ReadAllBytes($btLocal)
            if ($b.Length -ge 6 -and $b[0] -eq 1 -and $b[1] -eq 0 -and $b[2] -eq 6) {
                $btMac = [byte[]]@($oui[0], $oui[1], $oui[2], $b[5], $b[4], $b[3])
            }
        }
    }

    $wmacPath = (Invoke-AdbShell -Serial $Serial -Cmd 'for p in /tmp/pers/wlan_mac.bin /tmp/pers/.wlan_mac.bin; do if [ -f "$p" ]; then echo "$p"; break; fi; done' -IgnoreError).Trim()
    if ($wmacPath) {
        $wmLocal = Join-Path $pDir "wlan_mac.bin"
        Invoke-Adb -Serial $Serial -ArgsList @("pull", $wmacPath, $wmLocal) -IgnoreError | Out-Null
        if (Test-Path $wmLocal) {
            $txt = [System.IO.File]::ReadAllText($wmLocal)
            if ($txt -match 'Intf0MacAddress=([0-9A-Fa-f]{12})') {
                $hex = $Matches[1]
                $wlanBaseMac = [byte[]]@(0..5 | ForEach-Object { [Convert]::ToByte($hex.Substring($_*2, 2), 16) })
            }
        }
    }
    Invoke-AdbShell -Serial $Serial -Cmd 'umount /tmp/pers 2>/dev/null; true' -IgnoreError | Out-Null

    if (-not $btMac -and -not $wlanBaseMac) {
        $h = [System.Security.Cryptography.SHA256]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes("MSM8974-WP10-$Serial"))
        $btMac = [byte[]]@(0x02, $oui[1], $oui[2], $h[0], $h[1], ($h[2] -band 0xF8))
        Write-Warn "bt_nv.bin/wlan_mac.bin absent in persist -> generated unique locally-administered MAC from serial."
    }
    if (-not $wlanBaseMac) {
        $val = (([uint64]$btMac[0] -shl 40) -bor ([uint64]$btMac[1] -shl 32) -bor ([uint64]$btMac[2] -shl 24) -bor ([uint64]$btMac[3] -shl 16) -bor ([uint64]$btMac[4] -shl 8) -bor [uint64]$btMac[5]) + [uint64]1
        $wlanBaseMac = [byte[]]@([byte](($val -shr 40) -band 0xFF), [byte](($val -shr 32) -band 0xFF), [byte](($val -shr 24) -band 0xFF), [byte](($val -shr 16) -band 0xFF), [byte](($val -shr 8) -band 0xFF), [byte]($val -band 0xFF))
    }
    if (-not $btMac) {
        $val = (([uint64]$wlanBaseMac[0] -shl 40) -bor ([uint64]$wlanBaseMac[1] -shl 32) -bor ([uint64]$wlanBaseMac[2] -shl 24) -bor ([uint64]$wlanBaseMac[3] -shl 16) -bor ([uint64]$wlanBaseMac[4] -shl 8) -bor [uint64]$wlanBaseMac[5]) - [uint64]1
        $btMac = [byte[]]@([byte](($val -shr 40) -band 0xFF), [byte](($val -shr 32) -band 0xFF), [byte](($val -shr 24) -band 0xFF), [byte](($val -shr 16) -band 0xFF), [byte](($val -shr 8) -band 0xFF), [byte]($val -band 0xFF))
    }

    $wlanProv = New-Object byte[] 27
    $wlanProv[0] = 1; $wlanProv[1] = 0; $wlanProv[2] = 4
    $baseVal = ([uint64]$wlanBaseMac[0] -shl 40) -bor ([uint64]$wlanBaseMac[1] -shl 32) -bor ([uint64]$wlanBaseMac[2] -shl 24) -bor ([uint64]$wlanBaseMac[3] -shl 16) -bor ([uint64]$wlanBaseMac[4] -shl 8) -bor [uint64]$wlanBaseMac[5]
    for ($m = 0; $m -lt 4; $m++) {
        $v = $baseVal + [uint64]$m; $off = 3 + $m * 6
        $wlanProv[$off+0]=[byte](($v -shr 40) -band 0xFF); $wlanProv[$off+1]=[byte](($v -shr 32) -band 0xFF)
        $wlanProv[$off+2]=[byte](($v -shr 24) -band 0xFF); $wlanProv[$off+3]=[byte](($v -shr 16) -band 0xFF)
        $wlanProv[$off+4]=[byte](($v -shr 8) -band 0xFF);  $wlanProv[$off+5]=[byte]($v -band 0xFF)
    }
    $wlanProvPath = Join-Path $pDir "WLAN.PROVISION"
    [System.IO.File]::WriteAllBytes($wlanProvPath, $wlanProv)

    $btProv = [byte[]]@(1, 0, $btMac[0], $btMac[1], $btMac[2], $btMac[3], $btMac[4], $btMac[5])
    $btProvPath = Join-Path $pDir "BT.PROVISION"
    [System.IO.File]::WriteAllBytes($btProvPath, $btProv)

    $wStr = ($wlanBaseMac | ForEach-Object { "{0:X2}" -f $_ }) -join ":"
    $bStr = ($btMac | ForEach-Object { "{0:X2}" -f $_ }) -join ":"
    Write-Ok "Provisioned device-unique MACs: Wi-Fi = $wStr (+3), Bluetooth = $bStr"
    return [PSCustomObject]@{ WlanClpc=$nvLocal; WlanProv=$wlanProvPath; BtProv=$btProvPath; WlanMac=$wStr; BtMac=$bStr }
}
