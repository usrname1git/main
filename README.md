# autom8ed: main

[![CI](https://github.com/usrname1git/main/actions/workflows/CI.yml/badge.svg)](https://github.com/usrname1git/main/actions/workflows/CI.yml)
[![Gitleaks](https://github.com/usrname1git/main/actions/workflows/gitleaks.yml/badge.svg)](https://github.com/usrname1git/main/actions/workflows/gitleaks.yml)
[![Release](https://github.com/usrname1git/main/actions/workflows/release.yaml/badge.svg)](https://github.com/usrname1git/main/actions/workflows/release.yaml)

Central engineering hub for **Autom8edIT** — bare-metal Linux/Windows guides, firmware patching recipes, PowerShell automation, and links to standalone projects.

## Repository Map

- **[`docs/`](docs/README.md)** — verified engineering guides & hardware/OS references:
  - [Lean Devuan 6 (Excalibur) + Xorg + `xfwm4` from Bare TTY](docs/Devuan6-Minimal-TTY-Install-Guide.md)
  - [ROG MAXIMUS Z790 APEX ENCORE — 1801 Battle-Tuned BIOS Mod & Patcher](docs/Z790-Apex-Encore-1801-Battle-BIOS.md)
  - [ROG MAXIMUS Z790 APEX ENCORE — FDO Strap, SPI Header & BIOS 1801 Reference](docs/Z790-Apex-Encore-FDO-SPI-FlashBack-Guide.md)
  - [systemd TLDR](docs/systemd_TLDR.md) · [systemd CVEs & Wayland Issues](docs/systemd_CVEs_Wayland_issues.md) · [Hydra Map](docs/hydra_map.md)
- **[`scripts/powershell/`](scripts/README.md)** — Windows & firmware PowerShell tooling:
  - [`Build-Z790ApexEncore1801BattleBios.ps1`](scripts/powershell/Build-Z790ApexEncore1801BattleBios.ps1) — deterministic Z790 Apex Encore 1801 Battle BIOS builder (pairs with [`usrname1git/UEFITool`](https://github.com/usrname1git/UEFITool))
  - `Deploy-Autom8ed.ps1`, `Deploy-Autom8ed-mini.ps1`, `resetcmd.ps1`
- **[`modules/Autom8ed/`](modules/Autom8ed.psd1)** — PowerShell module scaffolding
- **[`tools/`](tools/README.md)** — standalone single-purpose utilities
- **[`CATALOG.md`](CATALOG.md)** — full index of guides, scripts, and standalone repos

## Standalone Flagship Repositories

- **[`usrname1git/GodBrain`](https://github.com/usrname1git/GodBrain)** — local-first Windows C++ AI kernel, shared MongoDB memory/RAG, native host tools, Reclaim11, CS2/desktop automation, and **Creation Lab** (`24/24`-course autonomous Frontend University with `437` browser-qualified lessons + DB-verified client site/webshop builder)
- **[`usrname1git/UEFITool`](https://github.com/usrname1git/UEFITool)** — upgraded UEFITool NE fork with full image editing, reconstruction, Intel FIT/microcode sync, NVRAM rebuild, `UEFIReplace`, and `UEFIPatch`
- **[`usrname1git/Chrome-MFA-extension`](https://github.com/usrname1git/Chrome-MFA-extension)** — production-ready local TOTP/MFA browser extension *(supersedes the older snapshot in `projects/autom8ed-MFA`)*
- **[`autom8ed.me/case-studies/`](https://autom8ed.me/case-studies/)** — full hardware, firmware, and systems engineering write-ups

## Security
Secret scanning (`gitleaks`) is enforced via CI. No proprietary firmware binaries, DMI dumps, or credentials are stored in this repository.
