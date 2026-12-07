<#
.SYNOPSIS
    Deterministically builds the ROG MAXIMUS Z790 APEX ENCORE 1801 "Battle" BIOS
    (.CAP for USB BIOS FlashBack and/or raw 32 MiB .bin for SPI/FDO flash) from a
    user-supplied official ASUS 1801 image and usrname1git/UEFITool (UEFIPatch.exe).

.DESCRIPTION
    Zero copyrighted ASUS/AMI/Intel firmware bytes and zero private DMI data are
    included in this script. You supply your own stock ASUS 1801.CAP (or stock
    32 MiB 1801 SPI dump) and UEFIPatch.exe from https://github.com/usrname1git/UEFITool.

    Applied modifications (all verified against stock 1801):
      1. PchInitDxeTgl (4BD0EB2F-3A2D-442E-822D-753516F75424) PE32+0x1B39:
         44 88 B8 1E 01 00 00 -> C6 80 1E 01 00 00 00
         Stops hardcoded PNVA.HPTE = 1 so ACPI\PNP0103\0 (HPET) never enumerates.
      2. PchSetup.Hpet = 0         (SPI 0x01001856, 0x01FA816A - both StdDefaults)
      3. PchSetup.PchBiosLock = 0  (SPI 0x01001853, 0x01FA8167 - both StdDefaults)
      4. PchSetup+0x32 USB10 = 0   (SPI 0x01001868, 0x01FA817C - kills AURA EC USB)
      5. SetupLedData+0x04 = 1     (SPI 0x010025C0, 0x01FA8ED4 - Stealth Mode on)
      6. FLMSTR1 = 0xFFFFFF00      (SPI 0x00000081..0x00000083 - full host SPI R/W)
      7. HAP strap = 1             (SPI 0x000001DE - AltMeDisable soft strap)

    Note: USB BIOS FlashBack flashes BIOS regions only (preserving your board's
    existing DMI block and skipping IFD/CSME). Descriptor unlock (#6) and HAP (#7)
    take effect only when flashing the raw 32 MiB .bin via FDO strap or SPI header.

.EXAMPLE
    .\Build-Z790ApexEncore1801BattleBios.ps1 `
        -InputPath .\ROG-MAXIMUS-Z790-APEX-ENCORE-ASUS-1801.CAP `
        -UefiPatchPath .\UEFIPatch.exe `
        -OutputDir .\out -AlsoEmitBin
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$InputPath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$UefiPatchPath,

    [string]$OutputDir = ".",

    [string]$DmiSource,

    [switch]$AlsoEmitBin,
    [switch]$SkipHpetDxePatch,
    [switch]$SkipDescriptorUnlock,
    [switch]$SkipHap,
    [switch]$SkipAuraKill,
    [switch]$SkipStealth,
    [switch]$AllowUnverifiedBase
)

$ErrorActionPreference = "Stop"

$ExpectedStockCapSha256 = "48B993D4F54C0EDA42C28A00FC56595CDDAECC3B90A3E6EE550B8D07D8679FBB"
$CapSize = 33558528
$BinSize = 33554432
$CapHeaderSize = 4096

$DmiSpiOffset = 0x01290FE0
$DmiLength = 0x1020 # 0x01290FE0..0x01291FFF

$resolvedInput = (Resolve-Path -LiteralPath $InputPath).Path
$resolvedUefiPatch = (Resolve-Path -LiteralPath $UefiPatchPath).Path
if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}
$resolvedOutDir = (Resolve-Path -LiteralPath $OutputDir).Path

$inputInfo = Get-Item -LiteralPath $resolvedInput
$isCap = switch ($inputInfo.Length) {
    $CapSize { $true }
    $BinSize { $false }
    default {
        throw "Unexpected input size $($inputInfo.Length) bytes. Expected stock 1801 .CAP ($CapSize B) or raw 32 MiB .bin ($BinSize B)."
    }
}

$inputSha256 = (Get-FileHash -LiteralPath $resolvedInput -Algorithm SHA256).Hash
Write-Host ("Input : {0} ({1} bytes, {2})" -f $resolvedInput, $inputInfo.Length, $(if ($isCap) { "CAP" } else { "RAW BIN" }))
Write-Host ("SHA256: {0}" -f $inputSha256)

if ($isCap -and $inputSha256 -ne $ExpectedStockCapSha256) {
    if (-not $AllowUnverifiedBase) {
        throw "Input CAP SHA-256 does not match stock ASUS 1801.CAP ($ExpectedStockCapSha256). Pass -AllowUnverifiedBase to override."
    }
    Write-Warning "Proceeding with non-stock input CAP (-AllowUnverifiedBase set)."
}

$tempWork = Join-Path ([IO.Path]::GetTempPath()) ("z790-1801-battle-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tempWork -Force | Out-Null

try {
    $workingImage = Join-Path $tempWork ($(if ($isCap) { "stage.CAP" } else { "stage.bin" }))

    if (-not $SkipHpetDxePatch) {
        $patchTxt = Join-Path $tempWork "pchinit_nohpet.txt"
        @(
            "# PchInitDxeTgl (4BD0EB2F-3A2D-442E-822D-753516F75424) PE32+0x1B39"
            "# mov byte ptr [rax+11Eh], r15b  ->  mov byte ptr [rax+11Eh], 0"
            "4BD0EB2F-3A2D-442E-822D-753516F75424 10 P:4488B81E010000:C6801E01000000"
        ) | Set-Content -LiteralPath $patchTxt -Encoding ASCII

        Write-Host "Running UEFIPatch.exe (PchInitDxeTgl HPET enumeration fix)..."
        & $resolvedUefiPatch $resolvedInput $patchTxt -o $workingImage
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $workingImage)) {
            throw "UEFIPatch.exe failed with exit code $LASTEXITCODE."
        }
    } else {
        Copy-Item -LiteralPath $resolvedInput -Destination $workingImage -Force
    }

    $bytes = [IO.File]::ReadAllBytes($workingImage)
    $expectedLen = if ($isCap) { $CapSize } else { $BinSize }
    if ($bytes.Length -ne $expectedLen) {
        throw "Patched stage size mismatch: got $($bytes.Length), expected $expectedLen."
    }

    $baseOff = if ($isCap) { $CapHeaderSize } else { 0 }

    $rawPatches = [System.Collections.Generic.List[hashtable]]::new()

    if (-not $SkipDescriptorUnlock) {
        $rawPatches.Add(@{ Name = "FLMSTR1 = 0xFFFFFF00 (Host SPI R/W all regions)"; SpiOffset = 0x00000081; Expected = [byte[]]@(0x0F, 0xA0, 0x00); New = [byte[]]@(0xFF, 0xFF, 0xFF) })
    }
    if (-not $SkipHap) {
        $rawPatches.Add(@{ Name = "HAP / AltMeDisable strap = 1"; SpiOffset = 0x000001DE; Expected = [byte[]]@(0x00); New = [byte[]]@(0x01) })
    }

    # Always applied: PchBiosLock=0 and PchSetup.Hpet=0 in both StdDefaults NVAR stores
    $rawPatches.Add(@{ Name = "StdDefaults1 PchBiosLock = 0"; SpiOffset = 0x01001853; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })
    $rawPatches.Add(@{ Name = "StdDefaults2 PchBiosLock = 0"; SpiOffset = 0x01FA8167; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })
    $rawPatches.Add(@{ Name = "StdDefaults1 PchSetup.Hpet = 0"; SpiOffset = 0x01001856; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })
    $rawPatches.Add(@{ Name = "StdDefaults2 PchSetup.Hpet = 0"; SpiOffset = 0x01FA816A; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })

    if (-not $SkipAuraKill) {
        $rawPatches.Add(@{ Name = "StdDefaults1 PchSetup+0x32 USB10 (AURA EC) = 0"; SpiOffset = 0x01001868; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })
        $rawPatches.Add(@{ Name = "StdDefaults2 PchSetup+0x32 USB10 (AURA EC) = 0"; SpiOffset = 0x01FA817C; Expected = [byte[]]@(0x01); New = [byte[]]@(0x00) })
    }
    if (-not $SkipStealth) {
        $rawPatches.Add(@{ Name = "StdDefaults1 SetupLedData+0x04 Stealth Mode = 1"; SpiOffset = 0x010025C0; Expected = [byte[]]@(0x00); New = [byte[]]@(0x01) })
        $rawPatches.Add(@{ Name = "StdDefaults2 SetupLedData+0x04 Stealth Mode = 1"; SpiOffset = 0x01FA8ED4; Expected = [byte[]]@(0x00); New = [byte[]]@(0x01) })
    }

    foreach ($p in $rawPatches) {
        $off = $baseOff + $p.SpiOffset
        $exp = $p.Expected
        $new = $p.New
        for ($i = 0; $i -lt $exp.Length; $i++) {
            $actual = $bytes[$off + $i]
            if ($actual -ne $exp[$i]) {
                throw ("Byte mismatch for '{0}' at SPI 0x{1:X8}: expected 0x{2:X2}, found 0x{3:X2}. Aborting without writing output." -f $p.Name, ($p.SpiOffset + $i), $exp[$i], $actual)
            }
        }
        for ($i = 0; $i -lt $new.Length; $i++) {
            $bytes[$off + $i] = $new[$i]
        }
        Write-Host ("  [ok] SPI 0x{0:X8} : {1}" -f $p.SpiOffset, $p.Name)
    }

    if ($DmiSource) {
        $resolvedDmi = (Resolve-Path -LiteralPath $DmiSource).Path
        $dmiBytes = [IO.File]::ReadAllBytes($resolvedDmi)
        $dmiBase = switch ($dmiBytes.Length) {
            $BinSize { 0 }
            $CapSize { $CapHeaderSize }
            default { throw "DmiSource must be a 32 MiB .bin ($BinSize B) or .CAP ($CapSize B) from your own board." }
        }
        [Array]::Copy($dmiBytes, $dmiBase + $DmiSpiOffset, $bytes, $baseOff + $DmiSpiOffset, $DmiLength)
        Write-Host ("  [ok] SPI 0x{0:X8}..0x{1:X8} : Transplanted your own FD44820B DMI block from {2}" -f $DmiSpiOffset, ($DmiSpiOffset + $DmiLength - 1), $resolvedDmi)
    }

    if ($isCap) {
        $outCap = Join-Path $resolvedOutDir "A5470.CAP"
        [IO.File]::WriteAllBytes($outCap, $bytes)
        $capHash = (Get-FileHash -LiteralPath $outCap -Algorithm SHA256).Hash
        Write-Host ""
        Write-Host ("Built FlashBack CAP : {0} ({1} bytes)" -f $outCap, $bytes.Length)
        Write-Host ("CAP SHA-256         : {0}" -f $capHash)

        if ($AlsoEmitBin) {
            $binBytes = New-Object byte[] $BinSize
            [Array]::Copy($bytes, $CapHeaderSize, $binBytes, 0, $BinSize)
            $outBin = Join-Path $resolvedOutDir "ROG-MAXIMUS-Z790-APEX-ENCORE-1801-BATTLE.bin"
            [IO.File]::WriteAllBytes($outBin, $binBytes)
            $binHash = (Get-FileHash -LiteralPath $outBin -Algorithm SHA256).Hash
            Write-Host ("Built Raw SPI BIN   : {0} ({1} bytes)" -f $outBin, $binBytes.Length)
            Write-Host ("BIN SHA-256         : {0}" -f $binHash)
        }
    } else {
        $outBin = Join-Path $resolvedOutDir "ROG-MAXIMUS-Z790-APEX-ENCORE-1801-BATTLE.bin"
        [IO.File]::WriteAllBytes($outBin, $bytes)
        $binHash = (Get-FileHash -LiteralPath $outBin -Algorithm SHA256).Hash
        Write-Host ""
        Write-Host ("Built Raw SPI BIN   : {0} ({1} bytes)" -f $outBin, $bytes.Length)
        Write-Host ("BIN SHA-256         : {0}" -f $binHash)
    }
} finally {
    Remove-Item -LiteralPath $tempWork -Recurse -Force -ErrorAction SilentlyContinue
}
