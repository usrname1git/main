1. Data Leaks, Privacy & Credential Exposure

• systemd-coredump leaking /etc/shadow (CVE-2025-4598, Qualys, May 2025): A TOCTOU PID-swap race between the kernel invoking systemd-coredump and grant_user_access() reading /proc/$PID/auxv. An unprivileged local user crashes a SUID binary, replaces it with a non-SUID process on the same PID, and gets read access to the privileged coredump (e.g., /etc/shadow hashes / in-memory secrets).

• systemd-resolved compiled-in DNS fallback leaks (ongoing, e.g. systemd/systemd#40183, #39389): Ships compiled-in fallback resolvers (1.1.1.1, 8.8.8.8, 9.9.9.9). 

During roaming or link-state quirks, resolved silently fails over to Google/Cloudflare and stays stuck there—leaking private/internal queries even when a reachable local DNS server is configured.

• journald Forward Secure Sealing bypass (IACR 2023/867, fixed v255): Cryptographic flaws let an attacker forge arbitrary historical log entries without journalctl --verify catching it.

• /etc/machine-id tracking surface: machine-id(5) warns the ID is "confidential" and must not touch the network, yet it is world-readable (0444) by default to every unprivileged process unless explicitly sandboxed.


2. Destructive Defaults & "NOTABUG" Maintainer Scandals

• systemd-tmpfiles --purge wiping /home (v256, June 2024): Running systemd-tmpfiles --purge with no arguments deleted every path declared in /usr/lib/tmpfiles.d/, including /home (defined in home.conf).
Emergency-patched in v256.1 to require explicit config file paths.

• User=0day silently running as root (2017, systemd/systemd#6237): Any User= starting with a digit violated systemd's username regex; systemd logged a warning, ignored User=, and executed the service as root. Lennart Poettering closed it notabug until public backlash forced a fix rejecting the unit.

• KillUserProcesses=yes breaking tmux/screen/nohup (v230, 2016): Upstream flipped the default to kill all user background processes on logout unless launched via systemd-run --user + lingering; Debian/Ubuntu had to patch it back to no.

• Linus Torvalds banning Kay Sievers from kernel commits (April 2014): systemd hijacked the generic kernel debug boot arg, flooding logs until systems failed to boot.
Sievers closed the bug NOTABUG ("generic terms are generic"), prompting Torvalds' public ban.

3. Major Security, PID 1 & Supply-Chain Failures

• XZ Utils sshd backdoor chain (CVE-2024-3094, CVSS 10.0, March 2024): Upstream OpenSSH does not link liblzma. Distros patching sshd for systemd's sd_notify pulled in sshd → libsystemd → liblzma, creating the exact dynamic-link path the backdoor hooked. Vanilla OpenSSH / BSD / non-systemd builds were untouched.

• PID 1 Stack Overwrite & Freezes:

• CVE-2021-33910 (Qualys, 2021): Unprivileged user mounts an >8 MB path → strdupa() overflows PID 1's stack → instant kernel panic.

• CVE-2026-29111 (March 2026): Unprivileged IPC call freezes PID 1 via assert on v250–v259, and performs an attacker-controlled stack overwrite in PID 1 on v249 and older.

• Qualys "System Down" journald root exploits (CVE-2018-16864 / 16865 / 16866, 2019): Unbounded alloca() + out-of-bounds memory leak yielded reliable local root shells across systemd distros.

• Remote Network RCEs: CVE-2017-9445 (systemd-resolved heap overflow from malicious DNS TCP response) and CVE-2018-15688 (systemd-networkd DHCPv6 client heap overflow from rogue DHCPv6 server).

• 2026 LPE / Process-Kill Wave: CVE-2026-16742 (systemd-homed missing signature verification → arbitrary system group addition)

CVE-2026-40224 (systemd-machined Varlink LPE to root namespace)
CVE-2026-40225 (udev local root via malicious hardware + unsanitized kernel output)

CVE-2026-40226 (systemd-nspawn host escape), and CVE-2026-15060 / 15059 (unprivileged desktop/local users killing arbitrary root processes via machined/oomd).


4. Ecosystem Lock-In: Killing X11 & Non-Systemd Distros

• Debian 8 Init War (2013–2014): Forced resignations and birthed Devuan.

• GNOME 49 → 50 (2025–2026): GNOME 49 disabled X11 by default, removed gnome-session's built-in non-systemd service manager, and tied GDM to systemd-userdb (upstream told non-systemd distros to adopt systemd or reimplement userdb/session leader/units). 

GNOME 50 (March 2026) completely deleted X11 from Mutter/Shell/GDM, bound session save/restore to systemd, and replaced pkexec with run0 in Initial Setup.

• KDE Plasma 6: Made systemd --user the canonical session bootstrap; non-systemd X11 setups lose upstream session-startup support unless patched/shimmed by the distro.

• Mullvad VPN: Confirmed hard dependency in official packages.
Their .deb/.rpm rely on mullvad-daemon/mullvad-early-boot-blocking units and systemd-resolved, and their docs explicitly list non-systemd distros as unsupported (only manual mullvad-daemon -v, community init scripts, or ditching the app for raw wg-quick).

• Kitty: Slightly different—upstream lists libsystemd as optional (dlopen), so Kitty can run on X11 without systemd.

However, prebuilt/Arch-derived binaries spam Failed to load libsystemd.so + D-Bus portal errors on non-systemd distros, and Kovid Goyal closed kovidgoyal/kitty#7628 refusing to add a flag to suppress/disable the probe.