# Autom8ed CS2 GameMode

> Lightweight native PowerShell CS2 launchers & Process Lasso alternative: accurate Win32 CPU/L3 affinity pinning, anti-cheat-friendly Steam inheritance, background browser EcoQoS throttling, and optional custom/GodBrain service suspension.

**Quick download:** Grab [`CS2-GameMode-Shortcuts.zip` (v1 release)](https://github.com/usrname1git/main/releases/tag/v1), extract it anywhere, and double-click [`Create_Desktop_Shortcut.cmd`](./Create_Desktop_Shortcut.cmd) to automatically create a Desktop shortcut for either the simple affinity launcher, the all-inclusive dark-mode launcher UI, or both.

## Three-Script Suite

| # | Script | Purpose | Admin Required? | Background Loop? |
|---|---|---|---|---|
| **1** | [`Start-CS2-Affinity.ps1`](./Start-CS2-Affinity.ps1) | **Simple CPU affinity only** — detects P-cores / primary X3D L3 CCD minus Core 0, pins via `steam.exe` inheritance (zero `cs2.exe` handles), restores `steam.exe`, and exits immediately. | No | No |
| **2** | [`Start-Autom8ed_CS2_GameMode.ps1`](./Start-Autom8ed_CS2_GameMode.ps1) + [`Autom8ed_CS2_GameMode.ps1`](./Autom8ed_CS2_GameMode.ps1) | **All-inclusive launcher + dark-mode options UI** — lets you pick **one-shot apply & exit** or **resident polling loop**, CPU affinity (Steam inheritance vs Direct), CS2 High priority + EcoQoS OFF, browser starving (`BelowNormal` + EcoQoS ON), and optional GodBrain / custom service stops. | Only when elevated options are selected | Optional (user choice) |
| **3** | [`GodBrain\Start-CS2.ps1`](https://github.com/usrname1git/GodBrain/blob/main/Start-CS2.ps1) + [`GodBrain-Cs2.ps1`](https://github.com/usrname1git/GodBrain/blob/main/GodBrain-Cs2.ps1) *(in [usrname1git/GodBrain](https://github.com/usrname1git/GodBrain))* | **Dedicated GodBrain & host services** — pauses local AI models/GPU slots, gym training, Watch/Logon tasks, RustDesk, ClipShare, disconnects Tailscale, and launches CS2 with the same L3 + Steam-inheritance affinity path. | Yes (for tasks/services) | No |

## Requirements

- **Windows 10 / 11** (EcoQoS requires Windows 11 22H2+ for full effect)
- **Windows PowerShell 5.1** or **PowerShell 7+** (`pwsh`)
- **Administrator** privileges only when using browser throttling, CS2 priority/EcoQoS changes, `-Direct` affinity, or service/GodBrain suspension (`Start-CS2-Affinity.ps1`, `-DryRun`, and Steam-affinity-only one-shot runs work as a standard user)

## Files in this folder

| File | Purpose |
|---|---|
| [`Start-CS2-Affinity.ps1`](./Start-CS2-Affinity.ps1) | **Standalone affinity launcher** — pure CPU/L3 affinity via `steam.exe` inheritance, then exits immediately. |
| [`Start-Autom8ed_CS2_GameMode.ps1`](./Start-Autom8ed_CS2_GameMode.ps1) | **All-inclusive GUI launcher** — opens a native dark-mode WinForms window showing live detected CPU topology and all toggles (persisted to `%LOCALAPPDATA%\Autom8ed\cs2-gamemode-prefs.json`). Also supports `-NoGui` / CLI flags. |
| [`Autom8ed_CS2_GameMode.ps1`](./Autom8ed_CS2_GameMode.ps1) | **Core engine** — Win32 topology detection, Steam affinity inheritance, EcoQoS P/Invoke, browser starving/restoring, optional GodBrain/service pause, and one-shot or polling execution. |
| [`Create_Desktop_Shortcut.cmd`](./Create_Desktop_Shortcut.cmd) | **Automatic Desktop shortcut creator** — double-click to choose whether to create a Desktop shortcut for `Start-CS2-Affinity.ps1`, `Start-Autom8ed_CS2_GameMode.ps1` (options UI), or both. |

## Quick start

![CS2 GameMode Desktop Shortcut Creator](./assets/create-desktop-shortcut.jpg)

![CS2 GameMode All-Inclusive Dark-Mode Launcher UI](./assets/CS2_GameMode.jpg)

### Option 1: All-inclusive dark-mode launcher UI (recommended)

```powershell
.\Start-Autom8ed_CS2_GameMode.ps1
```

Opens the native dark-mode options window where you can:
- Inspect your live detected CPU topology, L3 domains, and computed affinity mask.
- Choose **Apply once & exit (one-shot)**, **Resident polling loop** (customizable interval), or **Restore now (GameOff)**.
- Toggle **Launch CS2 via Steam**, **Pin CPU affinity** (**Steam inheritance** vs **Direct**), **Boost CS2** (`High` + EcoQoS OFF), **Starve browsers** (editable process list), **Pause GodBrain**, and **Stop extra Windows services**.
- Click **Dry Run Preview** to inspect the exact command and elevation requirement before running.
- Save your selections as defaults (`%LOCALAPPDATA%\Autom8ed\cs2-gamemode-prefs.json`). Auto-elevates via UAC only when the selected options require Administrator.

### Option 2: Simple CPU affinity only (zero background process, no UAC)

```powershell
# Launch CS2 with inherited affinity from steam.exe, then exit
.\Start-CS2-Affinity.ps1

# Preview detected CPU/L3 topology and affinity mask without launching
.\Start-CS2-Affinity.ps1 -DryRun

# Set affinity directly on cs2.exe instead of inheriting from steam.exe
.\Start-CS2-Affinity.ps1 -Direct
```

### Option 3: Headless CLI / shortcuts (`Autom8ed_CS2_GameMode.ps1`)

```powershell
# Inspect detected CPU topology and computed affinity mask (no Admin required)
.\Autom8ed_CS2_GameMode.ps1 -DryRun

# One-shot: launch CS2 with Steam-inherited affinity + starve browsers, then exit (no cs2.exe handle)
.\Autom8ed_CS2_GameMode.ps1 -LaunchCS2 -GameOn -NoBoost

# One-shot: launch CS2 + starve browsers + boost CS2 + pause GodBrain, then exit
.\Autom8ed_CS2_GameMode.ps1 -LaunchCS2 -GameOn -PauseGodBrain

# Resident polling loop (re-starves newly opened browser tabs, restores on CS2 exit)
.\Autom8ed_CS2_GameMode.ps1 -LaunchCS2 -PollSeconds 3

# One-shot: apply to already-running CS2 and browsers now
.\Autom8ed_CS2_GameMode.ps1 -GameOn

# One-shot: restore browsers and reset CS2 priority/affinity
.\Autom8ed_CS2_GameMode.ps1 -GameOff

# Bypass the GUI from the starter script
.\Start-Autom8ed_CS2_GameMode.ps1 -NoGui -NoCS2
```

## Anti-cheat handle matrix

| Feature | Opens handle to `cs2.exe`? | Notes |
|---|---|---|
| CPU affinity via **Steam inheritance** (default) | **No** | Temporarily pins `steam.exe` before `-applaunch 730` and restores `steam.exe` in `finally`. Safe with kernel anti-cheats. |
| Browser starving (`BelowNormal` + EcoQoS ON) | **No** | Touches only listed browser processes. |
| Pause GodBrain / stop custom services | **No** | Stops host/AI processes and selected Windows services before launch. |
| CPU affinity with `-Direct` | **Yes** | Sets `ProcessorAffinity` directly on `cs2.exe`; may be blocked by kernel AC. |
| Boost CS2 (`High` priority + EcoQoS OFF) | **Yes** | Calls `PriorityClass` / `SetProcessInformation` on `cs2.exe`; unchecked by default in the GUI (`-NoBoost` in CLI) so you can opt in when not under kernel AC. |

## Desktop shortcut (one-time setup)

### Automatic (recommended — included in the release zip)

Download [`CS2-GameMode-Shortcuts.zip`](https://github.com/usrname1git/main/releases/tag/v1), extract it to a permanent folder, and double-click [`Create_Desktop_Shortcut.cmd`](./Create_Desktop_Shortcut.cmd).

It asks whether you want to create a Desktop shortcut for:
1. **Simple CPU Affinity only** (`Start-CS2-Affinity.ps1` → `CS2 Affinity.lnk`)
2. **All-Inclusive Launcher + Dark-Mode Options UI** (`Start-Autom8ed_CS2_GameMode.ps1` → `CS2 GameMode.lnk`)
3. **Both shortcuts**

### Manual PowerShell setup

Run this once **from the script's directory** to create a desktop shortcut for the all-inclusive launcher UI:

```powershell
$ScriptDir = $PSScriptRoot
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut("$env:USERPROFILE\Desktop\CS2 GameMode.lnk")
$sc.TargetPath       = "powershell.exe"   # or C:\pwsh\pwsh.exe
$sc.Arguments        = "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptDir\Start-Autom8ed_CS2_GameMode.ps1`""
$sc.WorkingDirectory = $ScriptDir
$sc.Description      = "Launch CS2 + Autom8ed GameMode (Options UI)"
$sc.Save()
```

For the simple affinity-only shortcut (no UAC, exits immediately), point `-File` at `Start-CS2-Affinity.ps1` instead.

## Logs & Preferences

- **Event log:** `C:\Tools\autom8ed\Logs\GameMode.log`
- **Saved GUI defaults:** `%LOCALAPPDATA%\Autom8ed\cs2-gamemode-prefs.json`

## CPU affinity notes

Both `Start-CS2-Affinity.ps1` and `Autom8ed_CS2_GameMode.ps1` read exact physical core and L3 cache topology dynamically via Win32 `GetLogicalProcessorInformationEx` (Processor Group 0):

- **Intel hybrid (P + E cores):** selects P-cores only (highest `EfficiencyClass`).
- **AMD multi-CCD / X3D:** selects the single L3 domain with the largest cache size (X3D V-Cache CCD, or CCD 0 on ties).
- **Core 0 exclusion:** drops physical Core 0 (logical CPU 0 plus its HT/SMT sibling if enabled) so CS2 avoids Windows DPC/interrupt traffic, with a safe fallback on single-core topologies.
- **64-CPU / 32-bit safety:** uses `BitConverter` (`ConvertTo-AffinityIntPtr` / `ConvertFrom-AffinityIntPtr`) to avoid bit-63 overflow and cleanly guard 32-bit hosts.
- **Fullscreen safety:** uses disposed `[System.Diagnostics.Process]::GetProcessesByName()` calls instead of `Get-Process` to avoid handle leaks and exclusive-fullscreen focus steals.

## Stopping (Polling mode)

- **Close the console window** or press **Ctrl+C**.
- The `finally` block automatically restores browser priorities and disables EcoQoS on exit.

## License

[MIT](../../../LICENSE)

---

*Part of [usrname1git/main](https://github.com/usrname1git/main) — I got tired of doing things manually, so I autom8ed.it.*
