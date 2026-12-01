# ROG MAXIMUS Z790 APEX ENCORE (`60MB1FX0-MB0A01` Rev 1.03X) — Verified FDO Strap, SPI Header & BIOS 1801 Reference

Date: 2026-11-24  
Thread: `z790-apex-encore-bios1801-csme`  
Status: All binary, IFR, disassembly, and boardview facts below are independently verified from primary files on disk. Runtime flash outcomes (FlashBack ME downgrade, AURA `USB10=0` on silicon, FDO `SR104` bridge on silicon) remain unverified until tested on hardware.

---

## 1. Installed Viewer & Boardview (Ready to Open)

- **OpenBoardView 10.0.0** (official GitHub release, SHA-256 of zip `8FA420C325D05B6A032A8324438FF74950783F32A37C862224047445AD2F9C1F`):
  - `C:\Tools\OpenBoardView\openboardview-10.0.0\openboardview.exe`
  - `C:\Tools\OpenBoardView\openboardview-10.0.0\SumatraPDF.exe`
  - Pre-configured with `fzkey` + `colorScheme = dark` in `%APPDATA%\OpenBoardView\obv.conf` and `C:\Tools\OpenBoardView\openboardview-10.0.0\obv.conf`.
- **Clean Boardview File** (257,189 bytes, `.fz` data only, zero executables):
  - `ASUS ROG_MAXIMUS_Z790_APEX_ENCORE_60MB1FX0_MB0A01_Rev_1_03X.fz`

---

## 2. Option 1 (Zero Hardware): USB BIOS FlashBack (No downgrade, only possible to flash modified BIOS CAP's)

- **Prepare image:**
  - Rename `YourSickMods.CAP` to `A5470.CAP` (confirmed from `$USBFLASH$` freeform `BB3BF734-D640-4CF5-AFEA-CA8CFA6020D1`).
- **Verified structurally clean (62 diff bytes vs stock `1801.CAP`):**
  - `FLMSTR1 = 0xFFFFFF00` (`SPI 0x00000081..0x00000083`): unlocks Read+Write on all 12 standard regions — which covers **100% of this 32 MiB chip**, since only 4 regions are allocated in `FLREG0..15` (`0:Desc`, `2:ME`, `9:DevExp2`, `1:BIOS`; regions 12–15 are unallocated `base > limit`).
  - `Strap @ 0x1DC`: `0xC20000B0 -> 0xC20100B0` (`SPI 0x000001DE`: `00 -> 01`).
  - `StdDefaults` (`Store1` `CEF5B9A3` & `Store2` `AF516361`) + `SMBiosFlashData` (`FD44820B`): all three FFS containers have `attrs=0x00` (`FFS_ATTRIB_CHECKSUM=False`, `data_ck=0xAA`), and both `PchSetup` `NVAR` entries have `attrs=0x83` (`NVRAM_FLAG_CHECKSUM=False`). Zero checksums broken.
  - **AURA kill (`PchSetup+0x32 = 0`):** Verified in IFR (`VarStoreId 0x6`, `OneOf Prompt: "  USB10"`), with `+0x28` (`USB Single Port Control = 1`) and `+0x43` (`USB PDO Programming = 1`) both enabled in `StdDefaults`. Live test without flashing: `setup_var.efi PchSetup:0x32=0x0`.
- **Capsule RSA signature note:**
  - Cannot forge ASUS's RSA-2048 Aptio signature, but `C:\CSME161\A5470.CAP` proved FlashBack does **not** verify it (stock 2107 header over 583,495 modified bytes flashed and booted).
- **What to check right after FlashBack on Bank 1** (keep Bank 2 `1503` untouched as fallback):
  - Dump full SPI (`FPTW64 -d post_flash.bin`) and diff all 4 regions (`FD`, `ME`, `DevExp2`, `BIOS`).
  - Historical `BANK2107\spi-1.bin` vs `C:\CSME161\A5470.CAP` showed FlashBack left `FD` (`0x0000..0x0FFF`) untouched (0 bytes diff vs stock 2107). Testing `1503/2107 -> 1801` proves whether FlashBack downgrades `ME` (`16.1.38.2558 -> 16.1.25.9000` / `16.1.32.2473`).

---

## 3. Option 2 (Zero Soldering, 1-Boot FDO Strap): Exact `HDA_SDO` (`A_Z_SDOUT`) Circuit

Verified directly from the decrypted `60MB1FX0-MB0A01 Rev 1.03X` `.fz` boardview (`TOP` side, between PCH `SU1` and Super I/O `OU1` `NCT6798D`, ~16.8 mm above `OU1`):

| RefDes | Side | Coords (mils) | BOM / Type | Pin 1 Net | Pin 2 Net |
|---|---|---|---|---|---|
| **`SU1`** | TOP | `6848.5, 2327.1` | Z790 PCH (`BF7`) | `A_Z_SDOUT` (`HDA_SDO` / FDO) | — |
| **`ST32`** | TOP | `6773.0, 2070.0` | Dedicated test pad | `A_Z_SDOUT` | — |
| **`SR104`** | TOP | `6780, 2007` ↔ `2043` | Unpopulated 0402 FDO pull-up | `N45132259` (→ `SR29` → `+VCCPGPPIR_3P3_1P8`) | `A_Z_SDOUT` |
| **`SR29`** | TOP | `6805, 1964` ↔ `1906` | Populated 0 Ω (0603) | `N45132259` | `+VCCPGPPIR_3P3_1P8` |
| **`SR105`** | TOP | `6745, 2043` ↔ `2007` | Unpopulated 0402 pull-down | `GND` | `A_Z_SDOUT` |
| **`SR98`** | TOP | `6710, 2043` ↔ `2007` | Populated 0 Ω (0402) | `S_ME_UNLOCK` (`SU1` ball `AN5`) | `A_Z_SDOUT` |

### Critical Safety Rule & Easier Spaced Probe Pairs
- **Do NOT blindly inject external +3.3V onto `ST32`!** `SR29` feeds **`+VCCPGPPIR_3P3_1P8`**, which on Z790 can be **1.8V or 3.3V** (`+3VSB` on Rev 1.03X, since `SR459` 0 Ω to `+3VSB` is populated and `SR458` to `+1.8V_A` is unpopulated).
- Measure `SR29` / `SR459` / `SR104` Pin 1 in standby first with a multimeter to confirm ~3.3 V and 0 Ω continuity to `SR104` Pin 1, and confirm `SR98` (or `SR104` Pin 2) reads 0 V (not shorted to GND).
- **Easier spaced probe pairs (verified across all 6,721 parts — much easier than hitting both ends of a 1 mm 0402 `SR104`):**
  - **Side A (`A_Z_SDOUT`):** **`SR98`** (populated 0 Ω 0402 at `6710, 2007..2043`) — both raised solder end-caps are electrically `A_Z_SDOUT`, empty pads sit left (`SC480`, `SR238`), and `SR105` Pin 2 (bottom pad, right) is also `A_Z_SDOUT`. **Mask `SR105` Pin 1 (top pad, GND) with Kapton tape.**
  - **Side B (`+VCCPGPPIR_3P3_1P8` / `+3VSB`):**
    - **Closest large raised target (~2.5–3.5 mm from `SR98`):** **`SR29`** (`6805, 1906..1964`) or **`SR459`** (`6755, 1906..1964`) — both populated 0603 0 Ω jumpers where all 4 pads are the exact same rail.
    - **Widest spacing (~6.5 mm from `SR98` / ~4.7 mm from `SR104`):** **`SR458` Pin 1** (bottom pad, `6965, 1906`, unpopulated 0603 flanked by empty pads). Must hit Pin 1 (bottom), **not** Pin 2 (`+1.8V_A`).
  - **Avoid `SC461`:** 2200 pF / 16 V cap on `+DCPCNVILDO2 / GND` (unrelated to FDO).
- To assert FDO for one boot: **hold a 1 kΩ resistor across `SR98` ↔ `SR29` (or `SR98` ↔ `SR458` Pin 1, or `SR104` Pin 1 ↔ Pin 2)** across cold power-on (`PCH_PWROK`), release after POST, confirm `HSFS.FDOPSS = 0` in `FPTW64 -i`, then run `FPTW64 -f <32MiB_unlocked.bin>` + full G3 AC power-off (30s). Once flashed with `FLMSTR1 = 0xFFFFFF00`, future full 32 MiB OS flashes require no strap.

---

## 4. Option 3 (Last Resort): 2.0 mm `SPI` Header Pinout

Physical SPI chips on this board are **WSON-8 `GigaDevice 25B256EYIG`** (no legs to clip, 2.7V–3.6V max; CH341A must be 3.3V-modded before use).

Verified pinout of **`SPI`** (`HEADER 2X5P 2.0MM S/T K10 BLK`, `TOP` side, right next to `F1U1`/`F1U2` and `OU1`):

| Pin | Net | Pin | Net |
|---|---|---|---|
| 1 | NC | 2 | `F1_SPI_WP#` |
| 3 | `+F1_SPI_PWR` (3.3V) | 4 | `GND` |
| 5 | `F_SPI_CS0#_R` | 6 | `F1_SPI_CLK_L` |
| 7 | `F1_SPI_MISO_L` | 8 | `F1_SPI_MOSI_L` |
| 9 | `F1_SPI_HOLD#` | 10 | Key (missing pin) |

---

## 5. Debunked / Corrected Claims (Do Not Waste Time Retesting)

1. **`AAFP Pin 5 = HDA_SDO` (wrong):** Analog Line-Out Right (`PORT2_R`) on ALC4080.
2. **`ALC4080 codec SDI pin` (wrong):** ALC4080 is a USB 2.0 codec with no Intel HDA bus.
3. **`Nuvoton SIO LDN 0x0B CR 0xE6 |= 0x40` = ME-unlock GPIO (disproven):** Disassembly of `4D6FBCD9` (`AsusMeUpdate`, `0x0C2C..0x0C76` in 1801 / `0x0C2B..0x0C75` in 2107) proves it clears `PM1_EN.PWRBTN_EN` (`0x1802 &= 0xFEFF`), sets `LDN 0x0B CR 0xE6 |= 0x40`, and immediately calls HECI `FWUpdLcl` in the same boot with zero reset. It is a power-button/reset lockout during ME update, not an FDO unlock.
4. **`RSVD_2 = Slow Mode` (conflated):** Z790 Apex Encore has a separate `SLOW_MODE` switch (8× ratio) and separate `RSVD` switches (sub-zero LN2 cold-bug boot). Neither unlocks flash writes.
5. **`RSVD_4` (verified from boardview):** 2×5 2.0 mm OC/debug header (`pin 4 = SLOW_MODE_SW`, `pin 6 = GND`, `pin 7 = +3V_OSD`, `pin 8 = O_TXD1_R` UART TX, `pin 9 = EC_RESET_BOOT`, `pin 10 = EC_SAFE_MODE`).
6. **`ASUS_USBFLASHBACK` 0 hits in UEFITool search:** Not a bug — `"ASUS_USBFLASHBACK"` is a `guids.csv` label for GUID `BB3BF734-D640-4CF5-AFEA-CA8CFA6020D1`; search Text for `$USBFLASH$` or by GUID.
