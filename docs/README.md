# Documentation

This directory contains general documentation, guides, and resources that apply across multiple projects.

## Contents

- **Guides** - How-to guides and tutorials
- **Best Practices** - Coding standards and conventions
- **Architecture** - System design and architecture docs
- **References** - Quick reference materials and cheat sheets

## Available Documentation

### Guides
- [Compounding Terminal Leverage: PowerShell `$PROFILE`, `$env`, `zsh`/`bash` & `~/.ssh/config`](Shell-Shortcuts-Env-SSH-Config-Guide.md) — eliminate daily friction across Windows, macOS, and Linux with `~/.ssh/config` (`ssh winbox`), PowerShell functions/aliases, clean `$env:` secret separation, and cross-OS shell parity
- [Pocket Private Cloud: Dual-OS Workstation, Local EXL3 AI & MongoDB Vault via iOS Shortcuts](Pocket-Private-Cloud-iOS-Shortcuts-Guide.md) — native iOS Shortcuts / Android SSH + Tailscale remote control over Windows 11, Devuan Linux VM, local EXL3/LoRA models, MongoDB vault recall, on-demand RustDesk, and local OCR/Whisper/Piper
- [VMware Workstation & QEMU: Dual-OS Workstations and Zero-Fear Sandboxes](VMware-QEMU-Dual-OS-Sandbox-Guide.md) — how VMs and copy-on-write snapshots work, VMware vs QEMU comparison, `vmrun` / `qcow2` backing-file rewind loops, and NAT/Bridged/Host-Only networking for safe Linux & PowerShell learning
- [Lean Devuan 6 (Excalibur) + Xorg + `xfwm4` from Bare TTY](Devuan6-Minimal-TTY-Install-Guide.md) — zero-systemd, native-X11 desktop install guide with dark mode, Plank Reloaded, Brave Origin, `skippy-xd`, Rofi, and `sxhkd` hotkeys
- [ROG MAXIMUS Z790 APEX ENCORE — 1801 Battle-Tuned BIOS Mod & Patcher](Z790-Apex-Encore-1801-Battle-BIOS.md) — deterministic patcher + byte-verified mod reference (HPET `PchInitDxeTgl` fix, AURA EC kill, Stealth Mode, `PchBiosLock=0`, `FLMSTR1`/`HAP`) built with [`usrname1git/UEFITool`](https://github.com/usrname1git/UEFITool)
- [ROG MAXIMUS Z790 APEX ENCORE — FDO Strap, SPI Header & BIOS 1801 Reference](Z790-Apex-Encore-FDO-SPI-FlashBack-Guide.md) — hardware boardview, FDO pin-strap, SPI header, and FlashBack reference

### Research & Notes
- [Hydra Map](hydra_map.md) — callback intelligence report
- [systemd TLDR](systemd_TLDR.md) — summary notes on systemd architecture and trade-offs
- [systemd CVEs & Wayland Issues](systemd_CVEs_Wayland_issues.md) — factual reference notes on systemd CVEs and Wayland issues

### Getting Started

If you're new to this repository, start with the main [README.md](../README.md) in the root directory.

### Contributing Documentation

When adding documentation:
- Use clear, concise language
- Include code examples where applicable
- Keep formatting consistent
- Update the index when adding new docs

---

*Check back regularly as more documentation is added.*
