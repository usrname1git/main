# Compounding Terminal Leverage: PowerShell `$PROFILE`, `$env`, `zsh`/`bash` & `~/.ssh/config`

Stop burning time and mental energy clicking through file explorers, retyping long SSH addresses, hunting down script paths, or pasting API tokens. Spend ten minutes wiring three native layers once — **`~/.ssh/config`**, **shell functions/aliases**, and **environment variables** — and save seconds on every single transition across Windows, macOS, and Linux forever.

Each shortcut saves 10–30 seconds on its own. Stacked across 50+ transitions a day, you eliminate context-switch drag, reclaim ~20% of your week, and keep your energy for work (or free time) you actually care about.

![Custom PowerShell winram alias showing 1.94 GB Windows OS+Kernel footprint and opening a file directly with code](assets/winram-pwsh-alias.jpg)

---

## Architecture Overview

```text
One-Word Muscle Memory (Windows / macOS / Linux)
├── Layer 1: ~/.ssh/config (identical syntax on all 3 OSes)
│   └── ssh winbox  ──> expands IP, custom port, username, SSH key, keepalive
│       └── Automatically works for ssh, scp, rsync, git, and VS Code Remote
│
├── Layer 2: Shell Profile ($PROFILE / ~/.zshrc / ~/.bashrc)
│   ├── Functions (arguments + real logic) ──> aai "check BIOS", switch uncensored, mkcd
│   ├── Aliases (1-word doors)             ──> winram, flex, models, gs, code <path>
│   └── Zero-click path jumping            ──> copy path -> type "code " + paste -> instant edit
│
└── Layer 3: Environment Variables ($env: / export)
    ├── Persistent User/Shell vars         ──> API tokens, repo roots, model paths
    └── Never hardcode secrets in scripts, commits, or shell history
```

---

## 1. `~/.ssh/config` — The Single Highest-ROI File You Can Write

Instead of typing `ssh -i ~/.ssh/id_ed25519 -p 2222 user@100.x.y.z` every time you connect to a Windows box, Linux VM, or VPS, define it once in `~/.ssh/config`.

The exact same file format works natively on **Windows (`C:\Users\<you>\.ssh\config`)**, **macOS (Kitty/zsh)**, and **Linux (Alacritty/bash/zsh)**:

```sshconfig
Host winbox
    HostName 100.x.y.z
    Port 2222
    User youruser
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
    ServerAliveInterval 30
    ServerAliveCountMax 3

Host devuan
    HostName 192.168.x.y
    User youruser
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes

Host vps
    HostName 203.0.113.10
    Port 22
    User ops
    IdentityFile ~/.ssh/id_ed25519_vps
    IdentitiesOnly yes
```

Once saved, **every SSH-aware tool inherits it automatically**:

```sh
ssh winbox                          # connect in 10 keystrokes
scp report.md winbox:C:/Temp/       # copy files without remembering IP/port/key
ssh devuan "uname -a"               # run one-shot remote commands
```

*(Paired with Tailscale's stable `100.x.y.z` address, `ssh winbox` works identically from home LAN, coffee-shop Wi-Fi, or mobile hotspot without ever changing.)*

---

## 2. PowerShell 7 `$PROFILE`: Functions, Aliases & Zero-Click File Opening

Find and open your PowerShell profile directly from the terminal:

```powershell
# Create profile if missing, then open straight in VS Code (zero Explorer clicking)
if (-not (Test-Path $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force | Out-Null }
code $PROFILE
```

### Functions vs Aliases in PowerShell

PowerShell's `Set-Alias` only maps one command name to another — it **cannot** include parameters. Use **functions** whenever you want arguments or flags:

```powershell
# $PROFILE — drop-in productivity doors
$script:Repo = Join-Path $env:USERPROFILE "Documents\GitHub\GodBrain"

# 1-word diagnostics & status (matches the screenshot above)
function winram { & (Join-Path $script:Repo "scripts\Show-WinRam.ps1") @args }
function flex   { & (Join-Path $script:Repo "scripts\Show-SystemFlex.ps1") @args }

# 1-word local AI & model switching
function aai    { & (Join-Path $script:Repo "scripts\Invoke-LocalLLM.ps1") @args }
function models { & (Join-Path $script:Repo "scripts\Switch-GodBrainModel.ps1") -List }
function swm    { param([string]$m) & (Join-Path $script:Repo "scripts\Switch-GodBrainModel.ps1") -Model $m }

# Fast directory & git helpers
function mkcd   { param([string]$Path) New-Item -ItemType Directory -Path $Path -Force | Out-Null; Set-Location $Path }
function gs     { git status -sb }
function gl     { git --no-pager log -n 12 --oneline }
function docs   { Set-Location (Join-Path $env:USERPROFILE "Documents\GitHub\main\docs") }

# Reload profile in place after editing
function reload { . $PROFILE; Write-Host "Profile reloaded." -ForegroundColor Green }
```

### The `code <paste>` Trick (Never Browse Explorer Again)

Whenever a terminal command, build log, or assistant prints a file path:
- **Old way:** Open Explorer → click through 6 folders → right-click → Open with VS Code (15–25 seconds + broken focus).
- **Fast way:** Copy the path → type `code ` → paste → Enter (<2 seconds, hands never leave the keyboard).

---

## 3. `$env:` (Windows) & `export` (macOS / Linux) — Clean Config Without Hardcoding

Environment variables separate **machine-specific paths and secrets** from your scripts so every script stays portable and safe to commit to Git.

### Windows (PowerShell 7)

```powershell
# Temporary (current shell only)
$env:EDITOR = "code --wait"

# Persistent across all future shells (User scope — never prints to git/scripts)
[Environment]::SetEnvironmentVariable("MY_MODELS_DIR", "C:\nvme", "User")
[Environment]::SetEnvironmentVariable("MY_API_TOKEN", "<your-secret>", "User")

# Read cleanly inside any script with a fallback
$modelsDir = if ($env:MY_MODELS_DIR) { $env:MY_MODELS_DIR } else { "C:\models" }
```

### macOS (`~/.zshrc`) & Linux (`~/.bashrc` / `~/.zshrc`)

```sh
# Keep secrets out of tracked dotfiles by sourcing an ignored local file
[ -f "$HOME/.env.local" ] && set -a && . "$HOME/.env.local" && set +a

# Add personal scripts to PATH once
export PATH="$HOME/.local/bin:$PATH"
export EDITOR="vim"
```

Lock permissions on `~/.env.local` so only your user can read it:

```sh
chmod 600 ~/.env.local
```

---

## 4. macOS (Kitty / `zsh`) & Linux (`bash` / `zsh`) Parity

Mirror the exact same muscle memory across your MacBook and Linux VMs so your fingers never hesitate when switching machines:

```sh
# ~/.zshrc (macOS Kitty) or ~/.bashrc (Linux)

# SSH one-word doors (backed by ~/.ssh/config)
alias win='ssh winbox'
alias dev='ssh devuan'

# Git & navigation
alias gs='git status -sb'
alias gl='git --no-pager log -n 12 --oneline'
alias ll='ls -lah'
alias ..='cd ..'
alias ...='cd ../..'

# Create and enter a folder in one step
mkcd() { mkdir -p "$1" && cd "$1"; }

# Reload shell config instantly
alias reload='source ~/.zshrc'   # or ~/.bashrc on bash
```

---

## 5. Why Small Shortcuts Compound Into Real Free Time

| Daily Friction | Manual Cost | 1-Time Shortcut | Daily Frequency |
|---|---|---|---|
| Connecting to remote PC / VM | Retype IP + port + key (~12s) | `ssh winbox` (~1s) | 10× / day |
| Opening a deep file path | Explorer click-tree (~20s) | `code <paste>` (~2s) | 15× / day |
| Checking RAM / system state | Open Task Manager + dig (~20s) | `winram` (~1s) | 8× / day |
| Querying AI / switching models | Switch window + browser (~25s) | `aai "..."` / `swm` (~2s) | 15× / day |
| Typing 2FA codes | Grab phone + unlock + type (~20s) | Auto-fill / local MFA (~1s) | 6× / day |

None of these feels dramatic once. Together, they stop dozens of tiny context switches every single day — turning 10 minutes of one-time setup into hours of reclaimed time and mental energy every week.
