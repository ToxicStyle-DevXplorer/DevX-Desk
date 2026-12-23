<div align="center">

# DevX-Desk

**A kinetic, anime-edit-inspired Hyprland & Quickshell desktop environment — built for speed, aesthetics, and everyday productivity.**

[![Platform](https://img.shields.io/badge/OS-Arch%20Linux%20%7C%20CachyOS%20%7C%20EndeavourOS-1793d1?style=flat-square&logo=archlinux&logoColor=white)](#installation)
[![Compositor](https://img.shields.io/badge/Compositor-Hyprland%20(Lua)-00b4d8?style=flat-square)](#keybindings)
[![Shell](https://img.shields.io/badge/Shell-Quickshell%20%2F%20Qt6-cba6f7?style=flat-square)](#what-is-inside)
[![Theming](https://img.shields.io/badge/Theming-Matugen%20(10%20targets)-ff2a6d?style=flat-square)](#live-theming--styles)
[![License](https://img.shields.io/badge/License-GPL--3.0-22c55e?style=flat-square)](LICENSE)

[**Features**](#what-is-inside) · [**Styles & Lock Screens**](#live-theming--styles) · [**Studio Suite**](#devx-studio-suite--code-editor) · [**Requirements**](#requirements--dependencies) · [**Installation**](#installation) · [**Keybindings**](#keybindings) · [**Architecture**](ARCHITECTURE.md)

</div>

---

## Why DevX-Desk?

Most Wayland setups give you a bar, a launcher, and a wallpaper — then leave you jumping between heavy external apps for everything else.

**DevX-Desk** turns **Hyprland + Quickshell** into a cohesive, self-contained workspace with one unified design language, instant hot-reloaded theming, and **22 modular QML UI components** backed by **21 lightweight Python helpers**:

- **Instant visual identity:** switch between **12 OS style presets** and **13 animation profiles** live — no restarts required.
- **Wallpaper-driven palette:** **Matugen** automatically recolors Quickshell, Hyprland, Kitty, Fuzzel, btop, Cava, GTK 3/4, Fastfetch, and Firefox/Zen browsers in one pass.
- **Zero-bloat built-in tools:** file manager, local music player, clipboard manager with OCR, surgical code editor, and **7 lightweight engineering studios** right inside the shell.
- **Portable, non-destructive installer:** backs up existing configs automatically, deploys clean symlinks, and installs dependencies on Arch-based systems.

---

## What Is Inside

| Module | What it does |
|---|---|
| **Vertical Bar** (`Bar`) | Dual-island left bar with Katana Slash FX, workspace switcher, live window previews, screen-recording indicator, and auto-hide support. |
| **Dynamic Island** (`island`) | Top 3-state capsule (`dormant` → `compact` → `expanded`) with **9 interactive modes**: Clock, Media, System, Weather, Network, Pomodoro, Notifications, DevX (git status, ports, `qs log`, OTA pull), and Feeds. |
| **Control Center** (`ControlCenter`) | Quick connectivity toggles, Bluetooth/Wi-Fi popover, clock, weather, calendar, media tab, notifications tab, and live system strip. |
| **File Manager** (`FileManager`) | Multi-tab (`VOL.01`, `VOL.02`), grid/list views, instant filter (`/`), hidden-file toggle, studio file preview (`studio_peek.py`), clipboard ops, trash, and Yazi/Thunar handoff. |
| **App Launcher** (`Launcher`) | Standalone overlay (`Super + R`) with app search, CLI launching, and built-in **Kaomoji / Emoji / Symbols** picker (`charms.js`). |
| **Clipboard Deck** (`Clipboard`) | NLE-inspired timeline history (`Super + V`) backed by `clip_daemon.py` (up to 200 unpinned items, text & PNG) with built-in **Tesseract OCR** (`ocr_helper.py`). |
| **Music Player** (`Player`) | Full-screen Y2K CD Deck powered by event-driven **MPV JSON IPC**, 160-bar ffmpeg waveform, live CAVA visualizer, playlists, pitch/speed/reverb controls, and synced lyrics (`.lrc`/`.elrc`/`.srt`/`.vtt`/`.ass` + embedded tags + online fallback). |
| **Wallpaper Picker** (`Wallpaper`) | Carousel & CD Deck views for static, GIF, and **live video wallpapers** (`mpvpaper` / `awww` / `swww`) with multithreaded dominant-color analysis (`wall_analyzer.py`). |
| **Workspace Overview** (`Overview`) | Blueprint/metro-style workspace overview with drag-and-drop window routing and token search. |
| **Blueteeth** (`Blueteeth`) | Dedicated Bluetooth device manager + PipeWire/PulseAudio output sink switcher (`bluetoothctl`, `pactl`, `wpctl`). |
| **Power Console** (`Power`) | Dedicated power menu with power profiles, eco-mode flag (`~/.cache/devx-on-battery`), timers, and activity watchers (idle, Wi-Fi stall, torrent hold). |
| **Telemetry Dashboard** (`Telemetry`) | Artbook-style system dashboard for live metrics and hardware overview. |
| **Settings** (`Settings`) | 8-tab hub: `Display`, `Cursor`, `Keybindings`, `Widgets`, `Appearance`, `Motion`, `Screenshot`, and `Lock Screen Studio`. |
| **Desktop Widgets & Dock** (`Widgets`, `shortcuts`) | 22 **OneUI** + 6 **Material You** desktop widgets (`widgets.json`, NASA moon/sun `astro_fetch.py`), plus a customizable bottom app dock with minimized window restore (`special:minimized`). |
| **Screenshot Overlay** (`Screenshot`) | Freeze-frame region/window capture with loupe, crosshair, dimensions badge, copy/save/OCR via `tesseract`, and live cursor toggle. |
| **DENPA Hub** (`YouTube`) | Unified overlay for YouTube, AniList anime tracking, local/Jellyfin media, and Suwayomi/Tachidesk manga reading (`yt_helper.py`). |
| **Fastfetch Logo Picker** (`Fastfetch`) | Split-stage picker (`ffpick` / `fflogo-apply`) for Fastfetch logos. |

---

## Live Theming & Styles

### 12 OS Style Presets (`Theme.qml`)
Switch everything from radii, opacity, fonts, icons, and switches to animation curves instantaneously:

`system` (Matugen) · `oneui` · `material` · `coloros` · `hyperos` · `ios` · `nothing` · `fluent` · `macos` · `gnome` · `kde` · `lite`

### 13 Motion Profiles
`manga` · `oneui` · `m3` · `coloros` · `hyperos` · `ios` · `fluent` · `macos` · `gnome` · `kde` · `playful` · `minimal` · `off`

### 10 Lock Screen Styles (`LockScreen`)
Authenticated natively with `WlSessionLock` and PAM (`pam_faillock` + `pam_unix`) + live synced lyrics:

| Style | Highlights |
|---|---|
| **Aether Lotus (3D)** | Interactive 360° HiDPI glass flower with faceted petals |
| **Chronos Astrolabe (3D)** | 360° 3-axis crystal armillary with 3D clock & satellites |
| **Phonk Tunnel** | 3D beat-tilting tunnel with CAVA and lyrics |
| **Vinyl Lyric Deck** | Spinning platter, radial CAVA, studio lyrics |
| **Editorial Poster** | Manga cover layout with mirrored CAVA & dialogue lyrics |
| **Prism HUD** | Dual-ring radar, telemetry wings, console |
| **Minimal BIOS Matrix** | Clean TUI-inspired POST cascade & block CAVA |
| **Ace Combat HUD** | Collimator pitch ladder, target lock, comms |
| **Synthwave Horizon** | Split sun & 3D grid horizon with hyperjump & VHS OSD |
| **Biometric Vault** | 3-ring bolt lock, dial, and blast-door animation |

### 10 Matugen Recolor Targets
Every wallpaper change automatically regenerates:
`quickshell/config/colors.json` · `hypr/colors.lua` · `kitty/colors-matugen.conf` · `fuzzel/fuzzel.ini` · `btop/themes/devx.theme` · `cava/themes/devx` · `gtk-3.0/colors.css` · `gtk-4.0/colors.css` · `~/.cache/wal/devx-browser.css` (Zen/Firefox `userChrome.css`) · `fastfetch/config.jsonc`

---

## DevX Studio Suite & Code Editor

Lightweight, instant tools built right into the shell — no need to launch DBeaver, draw.io, Logisim, Xarchiver, or VS Code for quick edits:

- **`CodeEditor`** (`Super + N` / `qedit <file>`) — multi-tab surgical editor with style presets (`devx`, `oled`, `hud`, `glass`, `soft`), syntax themes, atomic saves, self-reload guard, `pkexec` save for read-only files, and seamless morphing from `FileManager`.
- **7 Integrated Studios** (`Super + ALT + B` / `qstudio <file>`):
  1. **`DataGrid`** — paginated viewer/editor for SQLite, CSV, TSV, and tabular JSON (200 rows/page, SQL console, transactional Commit/Rollback, export).
  2. **`SchemaEditor`** — visual SQLite table/index/FK drag-to-connect designer with live SQL migration preview and auto-backups.
  3. **`ArchiveStudio`** — browse, extract, pack, and safely edit files inside `.zip`, `.tar.*`, `.tar.zst`, `.7z`, and `.rar` (`archive_safety.py` protects against path traversal & unsafe symlinks).
  4. **`LogicEditor`** — digital logic circuit simulator (4-value logic `0/1/X/ERR`, gates, muxes, adders, flip-flops, clock, truth table, `.logic.json`).
  5. **`DiagramEditor`** — split DSL editor with live SVG/PNG preview for **Mermaid**, **Graphviz**, and **PlantUML**.
  6. **`FormulaEditor`** — visual **LaTeX** and **Typst** formula studio with symbol palette and SVG/PNG export.
  7. **`WidgetEditor`** — visual builder for `DesktopWidgets` with live Theme token bindings and QML validation.

> Missing optional render engines (`mmdc`, `plantuml`, `graphviz`, `typst`, `latex`/`dvisvgm`) never crash the shell — `StudioDepsService` detects them asynchronously and displays an inline install card.

---

## Requirements & Dependencies

### Supported Systems
- **Full automatic install:** Arch Linux, CachyOS, EndeavourOS
- **Configs & symlinks only (`--links`):** any Linux distribution running Hyprland + Quickshell

### Core Packages (installed automatically by `./install.sh`)
- **Base & Python:** `base-devel`, `git`, `curl`, `jq`, `socat`, `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`
- **Hyprland & Session:** `hyprland` *(config targets `0.57.x` Lua API)*, `hypridle`, `hyprsunset`, `hyprpicker`, `hyprpolkitagent`, `polkit-gnome`, `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `upower`, `xdg-user-dirs`
- **Audio, Network, Bluetooth & Power:** `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `power-profiles-daemon`
- **Qt6 Modules:** `qt6-5compat`, `qt6-declarative`, `qt6-imageformats`, `qt6-multimedia`, `qt6-multimedia-ffmpeg`, `qt6-svg`, `qt6-wayland`
- **Apps & CLI Utilities:** `kitty`, `fastfetch`, `fuzzel`, `btop`, `dolphin`, `yazi`, `grim`, `slurp`, `wl-clipboard`, `cliphist`, `swappy`, `imagemagick`, `tesseract`, `tesseract-data-eng`, `tesseract-data-rus`, `brightnessctl`, `playerctl`, `libnotify`, `ffmpeg`, `mpv`, `yt-dlp`, `trash-cli`
- **Fonts & Themes:** `ttf-jetbrains-mono-nerd`, `noto-fonts`, `noto-fonts-cjk`, `noto-fonts-emoji`, `papirus-icon-theme`, `adw-gtk-theme`
- **AUR / Repo Extras (via `yay` or `paru`):** `quickshell` (`quickshell-git`), `matugen` (`matugen-bin`), `awww` (fallback `swww`), `cava`, `mpvpaper`, `wf-recorder`, `gpu-screen-recorder`, `satty`, `bibata-cursor-theme-bin`

### Optional Tools (for Studio Suite engines)
Install only the engines you actually use:

| Studio | Tools | Arch Package / Source |
|---|---|---|
| `DataGrid` / `SchemaEditor` | `sqlite3` *(optional; Python stdlib handles SQLite)* | `sqlite` |
| `ArchiveStudio` | `7z` / `7za`, `zstd`, `unzip`, `unrar` | `7zip`, `zstd`, `unzip`, `unrar` |
| `DiagramEditor` | `dot`/`neato`/`fdp`/`circo`, `plantuml`, `mmdc` | `graphviz`, `plantuml`, `npm i -g @mermaid-js/mermaid-cli` |
| `FormulaEditor` | `typst`, `latex`/`pdflatex`, `dvisvgm`, `rsvg-convert` | `typst`, `texlive-basic`, `dvisvgm`, `librsvg` |

---

## Installation

### 1. Quick Start (Arch Linux / CachyOS / EndeavourOS)

```bash
git clone https://github.com/ToxicStyle-DevXplorer/DevX-Desk.git ~/DevX-Desk
cd ~/DevX-Desk
chmod +x install.sh
./install.sh
```

> Do **not** run `./install.sh` with `sudo` — the script asks for `sudo` only when installing packages or enabling system services.

What `install.sh` does for you:
1. Installs required `pacman` and AUR packages (bootstraps `yay-bin` if neither `paru` nor `yay` is present).
2. Enables `NetworkManager`, `bluetooth`, `power-profiles-daemon`, `pipewire-pulse.socket`, `wireplumber`, and `hyprpolkitagent`; adds your user to `input` and `video` groups.
3. Backs up any conflicting existing configs to `~/.config/devx-backup-YYYYMMDD_HHMMSS`.
4. Symlinks all 12 config/font directories, deploys CLI tools (`devx-wall`, `fflogo-apply`, `ffpick`, `qedit`, `qstudio`) into `~/.local/bin/`, and merges wallpapers into `~/Pictures/Wallpapers` and `~/Pictures/LiveWallpapers`.
5. Updates font cache, sets dark GTK/icon/cursor defaults, adds `~/.local/bin` to your shell `PATH`, and generates your initial Matugen palette.

### 2. Installer Flags

| Flag | Description |
|---|---|
| *(none)* | Full install: packages + AUR + services + symlinks + post-setup |
| `--links` | Deploy configs/symlinks and run post-setup only (skip packages & services) |
| `--copy` | Copy files instead of symlinking (can be combined with `--links`) |
| `--link` / `--stow` | Explicit symlink mode (uses `ln -s`, does not require GNU `stow`) |
| `--install-deps` | Explicitly enable package installation |
| `--no-aur` | Skip AUR packages |
| `--no-services` | Skip enabling systemd services |
| `--dry-run` | Print planned actions without modifying the system |
| `-h` / `--help` | Show help and exit |

### 3. Preview Before Installing

```bash
./install.sh --dry-run
```

### 4. Finish & Launch

Log out and select **Hyprland** in your display manager (or start `Hyprland` from a TTY). Reload your shell (or run `source ~/.bashrc` / `source ~/.zshrc`) so `~/.local/bin` is on your `PATH`.

---

## Keybindings

Default `mainMod` is **`SUPER`** (`hypr/.config/hypr/hyprland.lua`).

### Shell & Overlays

| Shortcut | Action |
|---|---|
| `SUPER + R` | App Launcher (`AppLauncher.qml`) |
| `SUPER + V` | Clipboard History & OCR (`ClipboardHistory.qml`) |
| `SUPER + E` | File Manager (`FileManager.qml`) |
| `SUPER + N` | Code Editor (`CodeEditorOverlay.qml`) |
| `SUPER + SHIFT + N` | Cycle Code Editor window size |
| `SUPER + B` | Blueteeth (Bluetooth & Audio Output) |
| `SUPER + ALT + B` | Toggle Studio Dock |
| `SUPER + SHIFT + B` | Cycle Studio window size |
| `SUPER + P` | Music Player (`MusicPlayer.qml`) |
| `SUPER + S` | Settings (`Settings.qml`) |
| `SUPER + Y` | DENPA (YouTube / Anime / Manga) |
| `SUPER + W` | Wallpaper Picker (`WallpaperPicker.qml`) |
| `SUPER + A` | Control Center (`ControlCenter.qml`) |
| `SUPER + F` | Toggle Vertical Bar |
| `SUPER + O` | Workspace Overview (`WorkspaceOverview.qml`) |
| `SUPER + M` | Power Console (`PowerMenu.qml`) |
| `SUPER + L` | Lock Screen (`lock.qml`) |
| `CTRL + SHIFT + `` ` `` | Telemetry Dashboard (`Dashboard.qml`) |
| `SUPER + I` | Toggle Dynamic Island |
| `SUPER + ALT + M/P/N/D/F/W` | Open Island mode (`media`, `pomo`, `notifs`, `devx`, `feeds`, `weather`) |
| `SUPER + ALT + [` / `]` / `Enter` | Previous / Next / Action on Dynamic Island |

### Apps, Screenshots & Windows

| Shortcut | Action |
|---|---|
| `SUPER + Q` / `SUPER + Return` | Terminal (`kitty`) |
| `SUPER + D` | Terminal Editor (`$EDITOR`, default `nvim`) |
| `SUPER + SHIFT + E` | Graphical File Manager (`dolphin`) |
| `SUPER + K` | Fastfetch Logo Picker (`ffpick`) |
| `SUPER + SHIFT + S` | Interactive Screenshot Overlay (`devx-screenshot.sh`) |
| `Print` | Instant fullscreen screenshot → `~/Pictures/Screenshots/` + clipboard |
| `SUPER + C` | Close window |
| `SUPER + SHIFT + M` | Minimize window to `special:minimized` *(restore via dock)* |
| `SUPER + SHIFT + F` | Fullscreen (keeping bar visible) |
| `SUPER + SHIFT + V` | Toggle floating |
| `SUPER + H` / `SUPER + J` | Pseudo-tile / Toggle split |
| `SUPER + Arrows` / `1–0` | Focus direction / Switch workspace (`+ SHIFT` to move window) |
| `XF86 Audio / Brightness / Media` | Volume (`wpctl`), brightness (`brightnessctl`), playback (`playerctl`) |

---

## CLI Utilities (`~/.local/bin/`)

| Command | Usage |
|---|---|
| `devx-wall <path>` | Set static/GIF/video wallpaper, regenerate Matugen theme, reload Hyprland/Kitty/Cava. |
| `DEVX_ONLY_MATUGEN=1 devx-wall "$(cat ~/.cache/devx-current-wall)"` | Regenerate the color palette without restarting the wallpaper daemon. |
| `qedit [file[:line]]` | Open a file (or jump to a line) in the built-in `CodeEditor`. |
| `qstudio [file]` | Open a file directly in the matching `DevX Studio Suite` tool (or toggle the dock). |
| `ffpick` | Launch the visual Fastfetch logo picker. |
| `fflogo-apply <image> [--no-fetch]` | Apply a PNG/GIF logo to Fastfetch. |

---

## Repository Layout

```text
DevX-Desk/
├── install.sh              # Portable Arch installer (--links, --copy, --dry-run, ...)
├── ARCHITECTURE.md         # Complete technical map (AI- and contributor-friendly)
├── hypr/                   # Hyprland Lua config, hypridle, colors
├── quickshell/             # Shell entrypoints, theme, services, 22 UI modules, 21 Python helpers
├── matugen/                # 10 color templates & post-hooks
├── kitty/                  # Kitty terminal configuration
├── fastfetch/              # Fastfetch configuration & logo slots
├── gtk/                    # GTK 3 & GTK 4 stylesheets
├── btop/ & cava/           # Generated color themes
├── fuzzel/                 # Launcher fallback config
├── font/                   # Bundled typography (Space Grotesk, Space Mono, Doto)
├── scripts/                # CLI launchers (devx-wall, qedit, qstudio, ffpick) & screenshot helpers
└── wallpapers/             # Static & live wallpaper packs
```

> Looking to customize, debug, or contribute? Read **[ARCHITECTURE.md](ARCHITECTURE.md)** for the full map of IPC handlers, layer namespaces, config files, Python backends, and mega-file line ranges.

---

## Notes Before Publishing / Forking

- **Optional external tools:** `mmdc`, `plantuml`, `graphviz`, `typst`, and LaTeX (`latex`/`dvisvgm`) are not installed by `install.sh` — install only what you need for `DiagramEditor` / `FormulaEditor`.
- **Personal configs:** if you fork or share this repository, double-check local state files like `quickshell/.config/quickshell/denpa-jellyfin.json`, `github_user.txt`, and `reminders.json` so personal data or API keys are not committed.

---

## License

Licensed under the **GNU General Public License v3.0** — see [LICENSE](LICENSE) for details.
