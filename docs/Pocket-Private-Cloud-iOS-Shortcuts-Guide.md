# Pocket Private Cloud: Dual-OS Workstation, Local EXL3 AI & MongoDB Vault via iOS Shortcuts

Turn an iPhone (or Android) into a thin, zero-subscription remote into your own workstation — full **Windows 11**, a **Devuan Linux VM**, local **27B–35B EXL3** models on your home GPU, and a private **MongoDB memory vault** — using only native OS shortcuts, SSH keys, and Tailscale.

No third-party mobile AI wrapper apps, no public router port forwarding, and no cloud tier gating your context. Over ~1 Gbit / <20 ms mobile connectivity, a phone becomes a pocket portal into a dual-OS environment that does more than most laptops.

![Local EXL3 assistant querying MongoDB shared memory, verifying live Windows BIOS 1801 against cached BIOS 2107, and listing iOS Shortcuts](assets/pocket-private-cloud-terminal.jpg)

---

## Architecture Overview

```text
iPhone (Native iOS Shortcuts) / Android (Key-Auth SSH + HTTP Client)
└── Tailscale (private WireGuard mesh — zero public ports, no exit node required)
    ├── Read-Only HTTPS Dashboard (:443 -> 127.0.0.1:8085 via Tailscale Serve)
    │   └── Live VRAM, active EXL3 model, core services, Speech/OCR (10s poll, zero controls)
    │
    ├── Authenticated OpenSSH (key-only, stdin-piped PowerShell 7)
    │   ├── Ask GodBrain (Invoke-PhoneAai.ps1)
    │   │   ├── Local EXL3 model (:8888, RTX 4080 SUPER) + MongoDB memory + read-only PC tools
    │   │   └── Automatic zero-GPU fallback -> MongoDB Vault Recall when GPU is off or gaming
    │   ├── Vault Recall (Invoke-PhoneRecall.ps1 — zero GPU, Verified Golden Records + Research)
    │   ├── Model Switcher (Switch-GodBrainModel.ps1 — list & hot-swap EXL3 / LoRA checkpoints)
    │   ├── Dual-OS Reach: Windows 11 IoT LTSC + Devuan Linux VM (native Windows & Linux tools)
    │   ├── On-Demand RustDesk (Start-RustDesk.ps1 — backend stays OFF until tapped)
    │   └── Self-Healing (WMI check/restart, scoped Kernel/RAG start without waking GPU)
    │
    ├── Private Tailnet API (:8083 — Bearer-gated)
    │   └── Save Ideas, Read Pending/Last/History, Invoke Librarian, Verify/Reject Golden Records
    │
    └── Local Speech & OCR Helper (:8001 — X-API-Key gated, zero cloud APIs)
        ├── Share-Sheet OCR (idle Qwen-VL or local CPU EasyOCR)
        ├── Speech-to-Text (local faster-whisper-large-v3 — Swedish / English)
        └── Text-to-Speech (local Piper neural WAV voices)
```

---

## 1. Prerequisites (One-Time Setup)

1. **Tailscale** installed and signed in on both the workstation and phone (private tailnet only — leave public Funnel **off**).
2. **Windows OpenSSH Server** configured for **key-only authentication** (password auth disabled, custom non-public port bound to tailnet/local network).
3. **Administrator key placement** on Windows:
   - Admin accounts: `C:\ProgramData\ssh\administrators_authorized_keys` (ACL restricted to `Administrators` and `SYSTEM` only).
   - Standard accounts: `%USERPROFILE%\.ssh\authorized_keys`.
4. **PowerShell 7** set as the OpenSSH default shell (or invoked explicitly via `pwsh.exe`).
5. **Private keys stay on the phone.** Never commit API tokens, tailnet IPs, or exported secret-bearing Shortcuts.

---

## 2. "Ask GodBrain" — Personal Local AI App in 4 Shortcut Actions

Instead of a stateless cloud chatbot that knows nothing about your setup, this Shortcut routes straight to your home GPU's EXL3 model backed by your MongoDB memory vault and read-only live host inspection.

### iOS Shortcut Wiring

```text
1. Ask for Input (Text, Prompt: "Ask GodBrain")
2. Run Script Over SSH
   - Host: <PC_TAILNET_IP>  |  Port: <SSH_PORT>  |  Auth: SSH Key
   - Input: Provided Input  (pipes directly to stdin — zero quote/pipe escaping bugs)
   - Script:
     & "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Invoke-PhoneAai.ps1"
3. Copy to Clipboard (Shell Script Result)
4. Show Result (Shell Script Result)
```

### Key Behavior
- **Live ground-truth checking:** As shown in the terminal capture above, the assistant reads the cached hardware snapshot from MongoDB, runs a live Windows BIOS check (`1801`), explicitly flags the mismatch against stale cached data (`2107`), and distinguishes untrusted notes from verified Golden Records.
- **Automatic zero-GPU fallback:** If the GPU model on `:8888` is stopped or held by gaming/CS2 pause, `Invoke-PhoneAai.ps1` does not fail empty — it prints the reason and automatically falls back to zero-GPU MongoDB Vault Recall.

---

## 3. "Vault Recall" — Instant Zero-GPU Memory Search

Search verified Golden Records, research notes, and personal notes in ~1 second without waking the GPU or starting a model.

```text
1. Ask for Input (Text, Prompt: "Search Vault")
2. Run Script Over SSH
   - Input: Provided Input
   - Script:
     & "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Invoke-PhoneRecall.ps1"
3. Show Result (Shell Script Result)
```

*(Pass `-Scope personal` in a separate Shortcut to query only the isolated personal shelf.)*

---

## 4. Dual-OS Reach & On-Demand Remote Desktop (Windows 11 + Devuan Linux)

Because the workstation hosts both **Windows 11 IoT LTSC** and a **Devuan Linux VM**, the same phone workflow exposes native Windows and Linux tooling from anywhere.

### On-Demand RustDesk (Zero Always-On Remote Desktop)

Leave the RustDesk backend completely stopped until needed. One Shortcut tap starts the SYSTEM service, verifies the real `--server` backend child is live (not just a GUI tray process), and opens the mobile RustDesk client automatically:

```powershell
# Run Script Over SSH (Input: empty)
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Start-RustDesk.ps1"
```

```text
If Shell Script Result contains "RustDesk remote-desktop service ready."
    Open App -> RustDesk
Otherwise
    Show Result
```

*(Keep **Open App** inside the `If` success branch so failures surface cleanly instead of opening an unconnected client.)*

---

## 5. Model Switching & Self-Healing Over SSH

### List & Hot-Swap Local EXL3 / LoRA Models

```powershell
# List all installed EXL3 & LoRA-merged checkpoints (* = live :8888 model)
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Switch-GodBrainModel.ps1" -List

# Hot-swap by id, partial name, or index (respects CS2/busy gates, launches detached)
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Switch-GodBrainModel.ps1" -Model uncensored

# Stop :8888 cleanly
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Switch-GodBrainModel.ps1" -Stop
```

### Pocket Service Recovery (No Model Required)

```powershell
# Check/start Windows WMI via SCM (no CIM dependency, no reboot)
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Invoke-WmiRecovery.ps1"

# Explicit WMI restart (snapshots and restores running dependent services)
& "$env:USERPROFILE\Documents\GitHub\GodBrain\scripts\Invoke-WmiRecovery.ps1" -Restart

# Scoped listener recovery without waking the GPU
& "$env:USERPROFILE\Documents\GitHub\GodBrain\Start-GodBrain.ps1" -Only kernel
& "$env:USERPROFILE\Documents\GitHub\GodBrain\Start-GodBrain.ps1" -Only rag
```

---

## 6. Read-Only Remote Dashboard (Home-Screen Web App)

A dedicated loopback listener (`127.0.0.1:8085`) exposed privately over **Tailscale Serve** (HTTPS `:443`, Funnel disabled) and added to the phone home screen:

```powershell
# One-time mapping on the PC (keeps existing Serve config intact; never enable Funnel)
& 'C:\Program Files\Tailscale\tailscale.exe' serve --bg --https=443 http://127.0.0.1:8085
& 'C:\Program Files\Tailscale\tailscale.exe' serve status
```

- Refreshes active model, VRAM, GPU busy state, core services, RustDesk/SSH/Tailscale, and Speech/OCR status every 10 seconds.
- Strictly read-only — rejects POST/bodies/query params, embeds no bearer tokens in HTML/URLs, and verifies the live Tailscale Serve peer process before trusting owner identity headers.

---

## 7. Pocket Capture, Share-Sheet OCR & Local Speech

All endpoints run locally over the private tailnet with zero cloud AI/speech APIs:

| Shortcut | Trigger / Input | Endpoint / Script | Output |
|---|---|---|---|
| **Save Idea** | Quick text prompt | `POST http://<PC_TAILNET_IP>:8083/api/remember` (`Bearer`) | Stored as candidate in MongoDB (never auto-verified) |
| **Invoke Librarian** | Text / transcript | `scripts\Invoke-Librarian.ps1` via SSH | Extracts structured claims into candidate vault |
| **Remote OCR** | Share Sheet image -> Convert to JPEG | `POST http://<PC_TAILNET_IP>:8001/ocr` (`X-API-Key`, File body) | `text` from idle Qwen-VL or local CPU EasyOCR |
| **Local STT** | Record Audio (M4A/WAV) | `POST http://<PC_TAILNET_IP>:8001/v1/audio/transcriptions?language=sv` | `text` from local `faster-whisper-large-v3` |
| **Local TTS** | Text prompt | `POST http://<PC_TAILNET_IP>:8001/v1/audio/speech` (JSON `{"input":"..."}`) | Local Piper neural WAV played on phone |

---

## Android Parity

Nothing in this architecture requires Apple Shortcuts:
- Replace **Run Script Over SSH** with any key-authenticated Android SSH client (e.g. Termux / JuiceSSH / Termius shortcuts) running the exact same PowerShell scripts.
- Use any HTTP shortcut app (e.g. HTTP Shortcuts) against `:8083` (Bearer) and `:8001` (`X-API-Key`).
- Bookmark or Add to Home Screen the private Tailscale Serve HTTPS dashboard in any mobile browser.
