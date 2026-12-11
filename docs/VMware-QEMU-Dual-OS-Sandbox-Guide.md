# VMware Workstation & QEMU: Dual-OS Workstations and Zero-Fear Sandboxes

Run a complete second OS inside your daily driver — and turn scary Linux administration, PowerShell automation, registry/service surgery, or unfamiliar software into a **zero-consequence sandbox** where you take a snapshot before running a command and rewind in seconds if it blows up.

Zero dual-boot reboot tax. Zero risk of bricking your host OS. Every command below works with real copy-on-write disk snapshots.

---

## Architecture Overview

```text
Host Machine (Windows 11 / Linux)
├── Host OS (daily driver, GPU, gaming, primary files)
└── Hypervisor (VMware Workstation Pro / QEMU + KVM or WHPX)
    ├── Virtual Hardware (CPU VT-x/AMD-V, RAM slice, virtio/NVMe disk, virtual NIC)
    ├── Disk Chain (Copy-on-Write Snapshots)
    │   ├── base-clean.qcow2 / base.vmdk        (frozen golden install — read-only)
    │   └── snapshot-delta.vmdk                 (only bytes changed since snapshot)
    │       └── Revert = drop delta -> instant clean OS in seconds
    └── Guest OSes
        ├── Devuan 6 Linux VM (SysVinit + Xorg — full Linux toolchain beside Windows)
        ├── Windows 11 Test VM (test PowerShell, debloat scripts, registry/service edits)
        └── Disposable Lab VM (untrusted binaries, kernel/network experiments)
```

---

## 1. How a VM Actually Works (In 30 Seconds)

A modern VM is **not** slow software emulation:

- **CPU:** Hardware virtualization (`Intel VT-x` / `AMD-V`) executes guest instructions natively on your real CPU cores at near bare-metal speed.
- **RAM:** The hypervisor reserves a bounded chunk of host RAM (e.g. 4–8 GB). When the VM shuts down, 100% of it returns to the host.
- **Disk:** The guest's entire hard drive is just a single file on your host (`*.vmdk` in VMware, `*.qcow2` in QEMU).
- **Snapshots (the killer feature):** Taking a snapshot freezes the base disk file read-only and routes all new writes into a small delta file. If `rm -rf`, a bad `iptables`/`netsh` rule, or a destructive PowerShell script wrecks the guest, **Reverting simply deletes the delta file** — your VM snaps straight back to the exact second before you ran the command.

---

## 2. VMware Workstation vs QEMU — When to Pick Which

| Feature | VMware Workstation Pro | QEMU (`qemu-system-x86_64`) |
|---|---|---|
| **Best on** | Windows hosts (polished GUI, easy clipboard/drag-drop, `vmrun` CLI) | Linux hosts (`-enable-kvm` near bare-metal) & scripted/headless CI labs |
| **Cost** | Free for personal & commercial use (Broadcom) | Free & open source |
| **Snapshots** | One-click Snapshot Manager + `vmrun snapshot` / `revertToSnapshot` | `qcow2` internal snapshots (`savevm`/`loadvm`) or external backing-file overlays (`qemu-img create -b`) |
| **Acceleration** | Native Windows monitor (or WHP if Hyper-V/VBS is enabled) | KVM on Linux (fastest); WHPX (`-accel whpx`) on Windows |
| **CLI Automation** | `vmrun.exe` | 100% CLI-native, scriptable in one command |
| **Sweet spot** | Daily dual-OS Linux VM inside Windows (Devuan + Xorg, zero friction) | Headless test VMs, reproducible OS labs, cross-arch (`aarch64`/`riscv64`) |

---

## 3. VMware Workstation Setup (Windows Host)

### Baseline VM Specs (Fast & Lean)

| Setting | Lean Linux VM (e.g. Devuan 6 + Xorg) | Windows 11 Test Sandbox |
|---|---|---|
| **vCPU** | 4 cores | 4–6 cores |
| **RAM** | 4–6 GB | 8 GB |
| **Disk** | 30–40 GB NVMe/SCSI (single file or split, thin-provisioned) | 60 GB NVMe (thin-provisioned) |
| **3D Acceleration** | Off (lowest idle overhead for Xorg/TTY) | Optional |
| **Guest Tools** | `open-vm-tools-desktop` | VMware Tools |

### Automate Snapshots & Instant Rewind via `vmrun`

You don't even have to click through menus — script the exact snapshot/test/rewind loop from PowerShell:

```powershell
$vmrun = "C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe"
$vmx   = "C:\VMs\Devuan6\Devuan6.vmx"

# 1. Take a clean baseline snapshot before experimenting
& $vmrun -T ws snapshot $vmx "pre-experiment"

# 2. Run whatever risky Linux / PowerShell / OS change you want inside the VM...

# 3. Broke everything? Rewind to the exact clean state in seconds:
& $vmrun -T ws revertToSnapshot $vmx "pre-experiment"
& $vmrun -T ws start $vmx

# List or remove old snapshots when done
& $vmrun -T ws listSnapshots $vmx
& $vmrun -T ws deleteSnapshot $vmx "pre-experiment"
```

> **Tip:** Shut down cleanly before taking your **Golden Base** snapshot (cold snapshot = tiny disk footprint, zero RAM dump file). Take **live snapshots** right before risky commands when you want 2-second memory+disk rewind.

---

## 4. QEMU Setup (CLI-Native & Backing-File Overlays)

### Create a Golden Base Image + Disposable Overlay (`qcow2`)

QEMU's **backing file** pattern is unbeatable for learning and testing: your base OS image stays untouched forever, and every experiment boots a fresh copy-on-write overlay you can throw away in 1 second.

```sh
# 1. Create the base virtual disk (thin-provisioned — only uses bytes actually written)
qemu-img create -f qcow2 devuan6-base.qcow2 32G

# 2. Install the OS once (Linux host with KVM; on Windows replace -enable-kvm with -accel whpx)
qemu-system-x86_64 \
    -enable-kvm -cpu host -smp 4 -m 4096 \
    -drive file=devuan6-base.qcow2,format=qcow2,if=virtio \
    -cdrom devuan_excalibur_amd64_netinstall.iso \
    -boot d \
    -nic user,model=virtio-net-pci

# 3. Freeze the base image and spin up a disposable overlay for testing
qemu-img create -f qcow2 -F qcow2 -b devuan6-base.qcow2 experiment.qcow2

# 4. Boot the disposable overlay with SSH forwarded to localhost:2223 on the host
qemu-system-x86_64 \
    -enable-kvm -cpu host -smp 4 -m 4096 \
    -drive file=experiment.qcow2,format=qcow2,if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2223-:22

# 5. Nuked the guest? Delete the overlay and recreate it in <1 second:
rm -f experiment.qcow2
qemu-img create -f qcow2 -F qcow2 -b devuan6-base.qcow2 experiment.qcow2
```

### Windows Host Note (`WHPX`)

On Windows with QEMU installed (`winget install SoftwareFreedomConservancy.QEMU`):
- Enable **Windows Hypervisor Platform** in Windows Features (if not already on).
- Swap `-enable-kvm -cpu host` for `-accel whpx,kernel-irqchip=off -cpu qemu64` (or run QEMU inside a Linux host / nested KVM when you want maximum Linux VM speed).

---

## 5. Virtual Networking: NAT vs Bridged vs Host-Only

Picking the right NIC mode determines who can reach your VM:

| Mode | Guest gets Internet? | Host can SSH into Guest? | LAN devices can see Guest? | Best for |
|---|---|---|---|---|
| **NAT** (default) | Yes | Yes (via VMnet8 IP or port-forward) | No | Daily Devuan/Linux VM & safe dev sandboxes |
| **Bridged** | Yes | Yes (real LAN IP from router) | Yes | Self-hosted servers you want visible on your home network |
| **Host-Only** | **No** | Yes | No | Offline malware/script testing, air-gapped OS strip labs |

> **Zero-risk rule for scary experiments:** Flip the VM NIC to **Host-Only** (or disconnect the virtual NIC completely) + disable Shared Folders before running untrusted code or destructive scripts.

---

## 6. Why VMs Change How Fast You Learn Linux & PowerShell

Most people learn Linux or advanced Windows administration slowly because breaking their actual PC means losing a weekend to a reinstall.

With a snapshot-backed VM:
1. **Break things on purpose:** Delete services, rewrite firewall rules, test `systemd`-free init scripts, compile kernels, or run aggressive Windows debloat scripts — observe exact failure modes firsthand instead of guessing from blog posts.
2. **Reproduce cleanly:** Every test starts from the exact same `base-clean` snapshot, so you change **one variable at a time** and prove what actually worked.
3. **Dual-OS power without dual-boot:** Keep Windows 11 tuned for games/GPU work while your Devuan Linux VM sits one hotkey or SSH hop away with the entire Unix toolchain ready — and reachable over Tailscale from your phone too.

See the companion [Lean Devuan 6 (Excalibur) + Xorg + `xfwm4` from Bare TTY](Devuan6-Minimal-TTY-Install-Guide.md) guide for a complete ~780 MB RSS Linux guest built specifically to fly inside a VM.
