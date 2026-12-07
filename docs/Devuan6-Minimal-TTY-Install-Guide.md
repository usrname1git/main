# Lean Devuan 6 (Excalibur) + Xorg + `xfwm4` from Bare TTY

Build a zero-systemd, native-X11 **Devuan 6 (Excalibur)** desktop straight from a bare TTY — no bloated desktop metapackages, no i3/xterm/dmenu boilerplate, native dark mode everywhere (including Task Manager), and macOS + Windows hotkeys wired directly in config.

Runs smoothly on bare metal or in a low-spec VM (zero 3D acceleration, 4 vCPU, 6 GB RAM) with ~780 MB RSS / ~1.09 GiB total memory in use and <1% idle CPU.

![Devuan 6 desktop with dark-mode lxtask and fastfetch](assets/devuan6-desktop-lxtask.jpg)

![Devuan 6 skippy-xd live Expose with Brave Origin, lxtask, and Alacritty](assets/devuan6-skippy-expose.jpg)

---

## Architecture Overview

```text
Devuan 6 (Excalibur)
├── SysVinit (PID 1 — zero systemd)
├── SSH server
├── Xorg (native X11)
│   └── xfwm4 (window manager + compositor)
│       ├── Alacritty (terminal, JetBrains Mono)
│       ├── Rofi (Spotlight-style launcher: Alt+Space)
│       ├── skippy-xd (Exposé: Super+Tab, live switcher: Alt+Tab)
│       ├── PCManFM (desktop wallpaper + file manager)
│       ├── Plank Reloaded (dock)
│       ├── LXTask (native dark-mode Task Manager)
│       ├── Brave Origin (free on Linux, zero crypto/AI/telemetry)
│       └── open-vm-tools-desktop (optional — VMware guests only)
├── sxhkd (native macOS + Windows hotkey bindings)
└── Git / curl / ripgrep / fd / tmux / build-essential
```

---

## 1. Devuan 6 Installer (`tasksel`)

Uncheck every desktop environment and server role. Keep only:

```text
[ ] Devuan desktop environment
[ ] XFCE
[ ] Other desktop environments
[ ] Print server
[ ] Web server
[X] Standard system utilities
[X] SSH server (optional)
```

Reboot into the bare TTY and log in.

---

## 2. Core Xorg, `xfwm4`, Desktop & CLI Tools

```sh
sudo apt update
sudo apt install --no-install-recommends \
    xserver-xorg-core \
    xserver-xorg-input-libinput \
    xinit \
    xauth \
    x11-xserver-utils \
    x11-xkb-utils \
    xfwm4 \
    alacritty \
    rofi \
    pcmanfm \
    lxtask \
    sxhkd \
    xclip \
    xdotool \
    dbus-daemon \
    bamfdaemon \
    fonts-jetbrains-mono \
    git \
    curl \
    wget \
    gnupg \
    ca-certificates \
    procps \
    file \
    jq \
    ripgrep \
    fd-find \
    tmux \
    build-essential \
    pkg-config \
    unzip
```

### Optional — VMware Guest Packages

If running inside VMware Workstation / ESXi, also install:

```sh
sudo apt install --no-install-recommends \
    xserver-xorg-video-vmware \
    open-vm-tools-desktop
```

---

## 3. Plank Reloaded, Brave Origin & `skippy-xd`

```sh
# Plank Reloaded (libdbusmenu-gtk3-4 is explicitly listed because libplank.so.1 links it)
curl -fsSL https://zquestz.github.io/ppa/debian/KEY.gpg \
    | sudo gpg --dearmor -o /usr/share/keyrings/zquestz-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/zquestz-archive-keyring.gpg] https://zquestz.github.io/ppa/debian ./" \
    | sudo tee /etc/apt/sources.list.d/zquestz.list

# Brave Origin (official Brave APT repo — free on Linux, no crypto/AI/telemetry)
sudo curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg \
    https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
sudo curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources \
    https://brave-browser-apt-release.s3.brave.com/brave-browser.sources

sudo apt update
sudo apt install --no-install-recommends \
    plank-reloaded \
    libdbusmenu-gtk3-4 \
    brave-origin

# skippy-xd (Exposé + live window switcher)
curl -fsSLo /tmp/skippy-xd.deb \
    https://github.com/felixfung/skippy-xd/releases/download/v2026.11.14/skippy-xd_2026.11.14-1_amd64.deb
sudo apt install --no-install-recommends /tmp/skippy-xd.deb
rm -f /tmp/skippy-xd.deb
```

---

## 4. Hotkeys (`~/.config/sxhkd/sxhkdrc`)

Combines macOS-style launcher/close ergonomics (`Alt+Space`, `Alt+W`) with Windows-style switching/file-manager shortcuts (`Super+Tab`, `Super+E`, `Alt+Tab`) cleanly in config:

```sh
mkdir -p ~/.config/sxhkd
cat <<'EOF' > ~/.config/sxhkd/sxhkdrc
# Spotlight-style app/window launcher
alt + space
    rofi -show combi -combi-modes "window,drun,run" -modes combi

# Live Exposé and Alt+Tab window switcher
super + Tab
    skippy-xd --expose

alt + Tab
    skippy-xd --switch

# macOS-style close tab/window (instead of Alt+F4)
alt + w
    xdotool key --clearmodifiers ctrl+w

# File manager & terminal
super + e
    pcmanfm

super + Return
    alacritty
EOF
```

---

## 5. `~/.xinitrc` & Launch

Setting `GTK_THEME="Adwaita:dark"` before launching the session gives GTK apps — including `lxtask` (Task Manager) and `pcmanfm` — native dark mode out of the box.

```sh
cat <<'EOF' > ~/.xinitrc
#!/bin/sh

# Native US ANSI keyboard mapping
setxkbmap -model pc104 -layout us

# Native GTK dark mode across apps (including lxtask and pcmanfm)
export GTK_THEME="Adwaita:dark"

# Launch xfwm4 session inside its own D-Bus session
exec dbus-run-session -- sh -c '
    command -v vmware-user-suid-wrapper >/dev/null 2>&1 && vmware-user-suid-wrapper &
    sxhkd &
    pcmanfm --desktop &
    plank &
    skippy-xd --start-daemon &
    exec xfwm4
'
EOF

chmod +x ~/.xinitrc
startx
```

---

## 6. VMware Display Resolution Tip (`1920x1080`)

If a VMware guest boots into `1280x800` despite setting `1920x1080` in VM settings, add the `1920x1080` CVT mode directly with `xrandr` (or toggle **View -> Autofit Guest** once `vmware-user-suid-wrapper` is running):

```sh
OUT=$(xrandr | awk '/ connected/{print $1; exit}')
xrandr --newmode "1920x1080_60" 173.00 1920 2048 2248 2576 1080 1083 1088 1120 -hsync +vsync
xrandr --addmode "$OUT" "1920x1080_60"
xrandr --output "$OUT" --mode "1920x1080_60"
```
