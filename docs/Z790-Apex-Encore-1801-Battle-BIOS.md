# ROG MAXIMUS Z790 APEX ENCORE — 1801 Battle-Tuned BIOS Mod & Deterministic Patcher

A reproducible, byte-verified modification recipe and PowerShell builder that turns an official stock ASUS **`ROG-MAXIMUS-Z790-APEX-ENCORE-ASUS-1801.CAP`** into a clean, de-bloated, low-latency **Battle-Tuned 1801 BIOS** (`A5470.CAP` for USB BIOS FlashBack + optional raw 32 MiB `.bin` for full SPI/FDO flashing).

> **All you need:** your own official stock ASUS `1801.CAP`, **[my upgraded UEFITool NE fork](https://github.com/usrname1git/UEFITool)** (`UEFIPatch.exe` — full NE image editing, reconstruction, FIT/microcode sync, NVRAM rebuild), and a FAT32 USB stick plugged into the rear **BIOS FlashBack** port.
>
> **Zero copyrighted binaries & zero private DMI data are redistributed here.** Every patch is applied deterministically to your own stock image after SHA-256 verification.

---

## Why BIOS `1801` (Not `2107`)

Verified by FIT microcode extraction, IFR parsing, and live hardware captures across `1503`, `1703`, `1801`, and `2107`:

| Version | CPU Microcode (FIT) | Shipped CSME | Notable Delta |
|---|---|---|---|
| `1703` | `0x12B` | `16.1.32.2473` | Introduced `0x12B`, removed C1E-disable toggle |
| **`1801`** | **`0x12B` (`2024-08-29`)** | **`16.1.32.2473`** | **Restored C1E-disable (`CpuSetup+0x16`) + performance/stability fixes — golden Raptor Lake base** |
| `2107` | `0x12F` (`2025-03-17`) | `16.1.38.2676` | Newer `0x12F` microcode + tightened rollback/security walls |

- IUPs (`PMC 160.2.0.1043`, `NPHY`, `SPHY`, `PCHC`) and EC firmware (`MBEC-RPL-0142`) are identical across `1503` / `1801` / `2107`.
- Flashing `1801`'s BIOS region restores microcode **`0x12B`** directly (confirmed live in Windows registry: `Update Revision == Previous Update Revision == 0x12B`).

---

## Exact Verified Modifications

Every patch below was derived directly from 1801-native IFR (`Setup.efi` `899407D7-99FE-43D8-9A21-79EC328CAC21`), MSVC `dumpbin` PE32 disassembly, and DSDT/USB tree captures — and is applied automatically by [`scripts/powershell/Build-Z790ApexEncore1801BattleBios.ps1`](../scripts/powershell/Build-Z790ApexEncore1801BattleBios.ps1):

| # | Mod | Target / SPI Offset(s) | Stock -> Patched | What It Actually Fixes |
|---|---|---|---|---|
| **1** | **Hardcoded HPET Enumeration Kill (`PchInitDxeTgl`)** | FFS `4BD0EB2F-3A2D-442E-822D-753516F75424` (`PE32` +`0x1B39`) | `44 88 B8 1E 01 00 00` -> `C6 80 1E 01 00 00 00` | Even when `PchSetup.Hpet = 0` drops the ACPI HPET table, ASUS's `PchInitDxeTgl` hardcodes `PNVA.HPTE (+0x11E) = 1` (`mov byte ptr [rax+11Eh], r15b`), causing `ACPI\PNP0103\0` (`\_SB.PC00.LPCB.HPET`) to still enumerate in Windows. Patching to `mov byte ptr [rax+11Eh], 0` removes HPET completely. Rebuilt cleanly via `UEFIPatch.exe`. |
| **2** | **ACPI HPET Default Off (`PchSetup.Hpet`)** | `0x01001856`, `0x01FA816A` (both `StdDefaults`) | `01` -> `00` | Disables the hidden-enabled `PchSetup+0x20` HPET default on CMOS clear / Load Optimized Defaults. |
| **3** | **BIOS Lock Off (`PchSetup.PchBiosLock`)** | `0x01001853`, `0x01FA8167` (both `StdDefaults`) | `01` -> `00` | Sets `PchSetup+0x1D = 0` in both `StdDefaults` stores so BIOS Lock stays off by default. |
| **4** | **AURA EC USB Kill (`PchSetup+0x32` / `USB10`)** | `0x01001868`, `0x01FA817C` (both `StdDefaults`) | `01` -> `00` | Disables internal XHCI HS port 10 (`RHUB.HS10`), completely eliminating AURA LED controller (`VID_0B05&PID_19AF`) enumeration in Windows — not just turning off lights. |
| **5** | **Stealth Mode Default On (`SetupLedData+0x04`)** | `0x010025C0`, `0x01FA8ED4` (both `StdDefaults`) | `00` -> `01` | Kills all onboard and header LEDs from the very first boot after CMOS clear. |
| **6** | **Full Host SPI R/W Unlock (`FLMSTR1`)** | `0x00000081..0x00000083` (IFD) | `0F A0 00` -> `FF FF FF` | Sets `FLMSTR1 = 0xFFFFFF00` (Read + Write granted across all 12 standard regions). Takes effect on full 32 MiB SPI/FDO flash; skipped by FlashBack. |
| **7** | **Intel HAP / AltMeDisable Strap** | `0x000001DE` (PCH Soft Strap) | `00` -> `01` | Sets strap bit (`0xC20000B0 -> 0xC20100B0`) to park CSME after early boot. Takes effect on full 32 MiB SPI/FDO flash; skipped by FlashBack. |

> **Checksum note:** Both `StdDefaults` FFS containers (`CEF5B9A3` & `AF516361`) have `attrs=0x00` (`FFS_ATTRIB_CHECKSUM=False`) and both `PchSetup` NVAR entries have `attrs=0x83` (`NVRAM_FLAG_CHECKSUM=False`), so the `StdDefaults` byte edits break zero checksums. The LZMA DXE FV containing `PchInitDxeTgl` is decompressed, patched, recompressed, and padded cleanly by `UEFIPatch.exe`.

---

## Quick Build & Flash (USB BIOS FlashBack)

### 1. Prerequisites
1. Download the official stock **`ROG-MAXIMUS-Z790-APEX-ENCORE-ASUS-1801.CAP`** from ASUS Support.
   - Expected SHA-256: `48B993D4F54C0EDA42C28A00FC56595CDDAECC3B90A3E6EE550B8D07D8679FBB`
2. Grab **`UEFIPatch.exe`** from **[usrname1git/UEFITool](https://github.com/usrname1git/UEFITool)** (Actions / Releases — supports full NE image reconstruction and `UEFIPatch`).
3. Keep **BIOS Bank 2** untouched as your hardware fallback switch before flashing Bank 1.
4. Save your existing BIOS OC profile to USB (`Extreme Tweaker -> ASUS User Profile`).

### 2. Build `A5470.CAP` (and optional raw 32 MiB `.bin`)

```powershell
.\scripts\powershell\Build-Z790ApexEncore1801BattleBios.ps1 `
    -InputPath .\ROG-MAXIMUS-Z790-APEX-ENCORE-ASUS-1801.CAP `
    -UefiPatchPath .\UEFIPatch.exe `
    -OutputDir .\out `
    -AlsoEmitBin
```

Optional switches: `-SkipHpetDxePatch`, `-SkipDescriptorUnlock`, `-SkipHap`, `-SkipAuraKill`, `-SkipStealth`.

### 3. Flash via Rear BIOS FlashBack Port
1. Copy `out\A5470.CAP` to the root of a **FAT32** USB stick (`A5470.CAP` is the verified `$USBFLASH$` filename for this board).
2. Power off the PC (PSU on, standby power present), plug the USB stick into the dedicated **BIOS** FlashBack port on the rear I/O, and hold the FlashBack button for ~3 seconds until the LED flashes.
3. Wait until the LED stops flashing completely, boot into BIOS, load defaults once so the new `StdDefaults` apply cleanly, then restore your OC/RAM profile.

> **Important:** USB BIOS FlashBack updates BIOS regions only — it automatically preserves your board's existing DMI block (`FD44820B`: serial/UUID/MAC) and skips the Intel Flash Descriptor and CSME region.

---

## Full 32 MiB SPI / FDO Flash (Optional — Descriptor Unlock + CSME 16.1.32.2473 + HAP)

If you want to flash the complete 32 MiB SPI image (including `FLMSTR1 = 0xFFFFFF00`, stock 1801 CSME `16.1.32.2473`, and the `HAP` strap), **always transplant your own board's `FD44820B` DMI block (`0x01290FE0..0x01291FFF`)** from your own `FPTW64 -d stock_dump.bin` backup:

```powershell
.\scripts\powershell\Build-Z790ApexEncore1801BattleBios.ps1 `
    -InputPath .\ROG-MAXIMUS-Z790-APEX-ENCORE-ASUS-1801.CAP `
    -UefiPatchPath .\UEFIPatch.exe `
    -DmiSource .\my_own_fpt_dump.bin `
    -OutputDir .\out `
    -AlsoEmitBin
```

For exact **FDO pin-strap (`SR98` / `SR29` / `SR104` + 1 kΩ resistor)** and **2.0 mm `SPI` header pinout** verified against the Rev 1.03X boardview, see:
- [Z790 Apex Encore FDO Strap, SPI Header & FlashBack Guide](Z790-Apex-Encore-FDO-SPI-FlashBack-Guide.md)

---

## Post-Flash Verification Checklist

- **Microcode `0x12B` live:** `HKLM\HARDWARE\DESCRIPTION\System\CENTRALPROCESSOR\0` -> `Update Revision` == `Previous Update Revision` == `0x12B` (HWiNFO64 `uCode Version: 0.0.1.43`).
- **HPET completely gone:** No `High precision event timer` (`ACPI\PNP0103\0`) in Device Manager and no `HPET` ACPI table.
- **AURA EC completely gone:** Zero `VID_0B05&PID_19AF` entries in Device Manager / USBTreeView.
- **Optional 1801-native UEFI Shell tweaks (`setup_var.efi`):**
  - `CpuSetup:0x16=0x0` — Enhanced C-states (C1E) off
  - `CpuSetup:0x2B=0x1`, `CpuSetup:0x2C=<mW>`, `CpuSetup:0x30=0x0` — PL4 override & unlock
  - `PchSetup:0x32=0x1` — Re-enable AURA USB10 if ever needed
