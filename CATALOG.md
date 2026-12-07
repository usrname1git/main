# Project Catalog

This catalog provides a comprehensive index of all projects, scripts, guides, and tools across Autom8edIT.

## 📊 Quick Stats

- **Standalone Repositories**: 3
- **Scripts**: 4
- **Guides & Docs**: 5

*Last Updated: December 2026*

---

## 🗂️ Projects (Standalone Repositories)

| Name | Description | Language | Status |
|------|-------------|----------|--------|
| [`usrname1git/GodBrain`](https://github.com/usrname1git/GodBrain) | Local-first Windows C++ AI kernel, shared MongoDB memory/RAG, native tools, Reclaim11, and Creation Lab (`24/24`-course autonomous Frontend University + DB-verified site/webshop builder) | C++ / PowerShell / JS | Active |
| [`usrname1git/UEFITool`](https://github.com/usrname1git/UEFITool) | Upgraded UEFITool NE fork with image editing, reconstruction, Intel FIT/microcode sync, NVRAM rebuild, `UEFIReplace`, and `UEFIPatch` | C++ / Qt | Active |
| [`usrname1git/Chrome-MFA-extension`](https://github.com/usrname1git/Chrome-MFA-extension) | Local TOTP/MFA browser extension *(supersedes legacy snapshot in `projects/autom8ed-MFA`)* | JavaScript / HTML / CSS | Stable |

---

## 📜 Scripts

| Name | Description | Language | Category |
|------|-------------|----------|----------|
| [`Build-Z790ApexEncore1801BattleBios.ps1`](scripts/powershell/Build-Z790ApexEncore1801BattleBios.ps1) | Deterministic Z790 Apex Encore 1801 Battle BIOS builder (`A5470.CAP` + raw 32 MiB `.bin`) via `UEFIPatch.exe` | PowerShell | Firmware |
| [`Deploy-Autom8ed.ps1`](scripts/powershell/Deploy-Autom8ed.ps1) | Autom8ed environment deployment script | PowerShell | Automation |
| [`Deploy-Autom8ed-mini.ps1`](scripts/powershell/Deploy-Autom8ed-mini.ps1) | Minimal Autom8ed deployment helper | PowerShell | Automation |
| [`resetcmd.ps1`](scripts/powershell/resetcmd.ps1) | Windows console/shell reset utility | PowerShell | Utility |

---

## 🔧 Tools

Standalone single-purpose utilities live under [`tools/`](tools/README.md).

| Name | Description | Language | Purpose |
|------|-------------|----------|---------|
| *See [`tools/README.md`](tools/README.md)* | Curated home for standalone utilities (ISO builder, monitor controls, firmware helpers) | PowerShell / C++ | Utilities |

---

## 📖 Documentation & Guides

| Title | Description | Type |
|-------|-------------|------|
| [Lean Devuan 6 (Excalibur) + Xorg + `xfwm4` from Bare TTY](docs/Devuan6-Minimal-TTY-Install-Guide.md) | Zero-systemd, native-X11 Devuan 6 desktop install guide with dark mode & hotkeys | Guide |
| [ROG MAXIMUS Z790 APEX ENCORE — 1801 Battle-Tuned BIOS Mod & Patcher](docs/Z790-Apex-Encore-1801-Battle-BIOS.md) | Byte-verified 1801 mod breakdown (`PchInitDxeTgl` HPET fix, AURA kill, Stealth, `FLMSTR1`/`HAP`) + FlashBack workflow | Guide |
| [ROG MAXIMUS Z790 APEX ENCORE — FDO Strap, SPI Header & BIOS 1801 Reference](docs/Z790-Apex-Encore-FDO-SPI-FlashBack-Guide.md) | Boardview-verified FDO pin-strap, SPI header pinout, and FlashBack notes | Hardware Reference |
| [systemd TLDR](docs/systemd_TLDR.md) | Summary notes on systemd architecture and trade-offs | Reference |
| [systemd CVEs & Wayland Issues](docs/systemd_CVEs_Wayland_issues.md) | Factual reference notes on systemd CVEs and Wayland issues | Reference |
| [Hydra Map](docs/hydra_map.md) | Callback intelligence report | Research |
| [README](README.md) | Main repository overview | Guide |
| [CONTRIBUTING](CONTRIBUTING.md) | Contribution guidelines | Guide |

---

## 🔍 Finding Projects

### By Language
*Projects will be tagged and organized by language once added*

### By Category
*Projects will be categorized as they are added*

### By Status
- **Active** - Currently maintained and updated
- **Stable** - Complete and tested, minimal updates
- **Archived** - No longer actively maintained
- **Experimental** - Work in progress, may change

---

## 📝 How to Use This Catalog

1. **Browse** - Scroll through the tables to see what's available
2. **Search** - Use Ctrl+F (or Cmd+F) to search for specific terms
3. **Navigate** - Click project names to go to their directories
4. **Explore** - Each project has its own README with details

---

*This catalog is automatically updated as new content is added to the repository.*
