#!/usr/bin/env bash
# DevX-Desk: full automated installer for Arch / CachyOS / EndeavourOS + portable --links mode.
#   ./install.sh              full install (pacman + yay/AUR + services + symlinks + fonts + matugen)
#   ./install.sh --links      configs/symlinks + fonts + matugen only (any distro or ready Arch)
#   ./install.sh --copy       copy configs instead of symlinking (can be combined with --links)
#   ./install.sh --no-aur     skip AUR packages
#   ./install.sh --dry-run    preview actions without modifying the system
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${TARGET_HOME:-$HOME}"
BACKUP_DIR="$TARGET_HOME/.config/devx-backup-$(date +%Y%m%d_%H%M%S)"
BACKED_UP=0

MODE="link"         # link | copy
DO_PACKAGES=1
DO_AUR=1
DO_SERVICES=1
DRY_RUN=0

for arg in "$@"; do
    case "$arg" in
        --links)        DO_PACKAGES=0; DO_SERVICES=0 ;;
        --copy)         MODE="copy" ;;
        --link|--stow)  MODE="link" ;;
        --install-deps) DO_PACKAGES=1 ;;
        --no-aur)       DO_AUR=0 ;;
        --no-services)  DO_SERVICES=0 ;;
        --dry-run)      DRY_RUN=1 ;;
        -h|--help)
            cat << 'EOF'
DevX-Desk Installer

Usage:
  ./install.sh [options]

Options:
  (no flags)      Full install on Arch/CachyOS: packages + yay/AUR + services + symlinks + matugen
  --links         Install configs, scripts, fonts, PATH & initial theme only (works on any distro)
  --copy          Copy config files into $HOME instead of symlinking
  --no-aur        Skip AUR package installation
  --no-services   Skip systemd services and user groups setup
  --dry-run       Show all planned actions without modifying anything
  -h, --help      Show this help
EOF
            exit 0
            ;;
        *)
            printf '\033[1;31m[ERR]\033[0m Unknown option: %s (try --help)\n' "$arg" >&2
            exit 1
            ;;
    esac
done

if [ "${EUID:-$(id -u)}" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    printf '\033[1;31m[ERR]\033[0m Run ./install.sh as your regular user, NOT root (sudo will be asked when needed).\n' >&2
    exit 1
fi

log()  { printf '\033[1;35m[DevX]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*" >&2; }
run()  { if [ "$DRY_RUN" -eq 1 ]; then printf '  [dry-run] %s\n' "$*"; else "$@"; fi; }

# =============================================================================
# 1. PACKAGES (Arch / CachyOS / EndeavourOS)
# =============================================================================
install_packages() {
    if ! command -v pacman >/dev/null 2>&1; then
        warn "pacman not found — skipping package installation (use your distro's package manager; see README.md)."
        return 0
    fi

    log "Resolving audio conflicts and preparing Arch package list..."
    if [ "$DRY_RUN" -eq 0 ]; then
        local pa_mods
        pa_mods="$(pacman -Qq pulseaudio-{bluetooth,jack,lirc,rtp,zeroconf,equalizer,equalizer-ladspa} 2>/dev/null || true)"
        if [ -n "$pa_mods" ]; then
            warn "Removing conflicting pulseaudio modules before installing pipewire-pulse..."
            # shellcheck disable=SC2086
            sudo pacman -R --noconfirm $pa_mods || true
        fi
        if pacman -Q pulseaudio >/dev/null 2>&1; then
            warn "pacman will ask to replace pulseaudio with pipewire-pulse — answer 'y'."
        fi
    fi

    local PACMAN_PKGS=(
        # Base & Python runtime (MusicPlayer MPRIS/tags, Wallpaper analyzer, Clipboard, Settings)
        base-devel git curl jq socat
        python python-pillow python-mutagen python-gobject python-dbus
        # Hyprland session, portals, polkit & power
        hyprland hypridle hyprsunset hyprpicker hyprpolkitagent polkit-gnome
        xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
        upower xdg-user-dirs
        # Audio, network, bluetooth & power profiles
        pipewire pipewire-pulse pipewire-alsa pipewire-audio wireplumber
        networkmanager bluez bluez-utils power-profiles-daemon
        # Qt6 modules required by Quickshell overlays & effects
        qt6-5compat qt6-declarative qt6-imageformats qt6-multimedia qt6-multimedia-ffmpeg
        qt6-svg qt6-wayland
        # Desktop apps & CLI utilities invoked by keybinds, bar, island & overlays
        kitty fastfetch fuzzel btop dolphin yazi zenity
        grim slurp wl-clipboard cliphist swappy imagemagick tesseract tesseract-data-eng tesseract-data-rus
        brightnessctl playerctl libnotify ffmpeg mpv yt-dlp trash-cli
        # Fonts (CJK for Katakana SFX, Nerd icons, Emoji) & GTK/icon theme
        ttf-jetbrains-mono-nerd noto-fonts noto-fonts-cjk noto-fonts-emoji
        papirus-icon-theme adw-gtk-theme
    )

    # Cache available repo packages in one fast pacman call (~0.1s instead of 70x pacman -Si)
    declare -A REPO_DB=()
    local _rp
    while IFS= read -r _rp; do
        [ -n "$_rp" ] && REPO_DB["$_rp"]=1
    done < <(pacman -Ssq 2>/dev/null || true)
    while IFS= read -r _rp; do
        [ -n "$_rp" ] && REPO_DB["$_rp"]=1
    done < <(pacman -Sg 2>/dev/null || true)

    local AUR_CORE=()
    local AUR_EXTRA=()

    add_pkg_or_aur() {
        local repo_pkg="$1"
        local aur_pkg="${2:-$1}"
        local target_arr="${3:-core}"
        if [ -n "${REPO_DB[$repo_pkg]+x}" ]; then
            PACMAN_PKGS+=("$repo_pkg")
        else
            if [ "$target_arr" = "core" ]; then
                AUR_CORE+=("$aur_pkg")
            else
                AUR_EXTRA+=("$aur_pkg")
            fi
        fi
    }

    # Quickshell: skip if already installed (e.g., noctalia-qs or quickshell-git) to avoid conflicts
    if ! command -v quickshell >/dev/null 2>&1; then
        add_pkg_or_aur quickshell quickshell-git core
    fi
    # Matugen: skip if already installed
    if ! command -v matugen >/dev/null 2>&1; then
        add_pkg_or_aur matugen matugen-bin core
    fi
    # Animated wallpaper daemon: prefer repo awww, fallback to swww
    if ! command -v awww >/dev/null 2>&1 && ! command -v swww >/dev/null 2>&1; then
        add_pkg_or_aur awww swww core
    fi
    # Cava visualizer
    add_pkg_or_aur cava cava core
    # Video wallpapers, screen recorder, screenshot editor, cursor theme
    add_pkg_or_aur mpvpaper mpvpaper extra
    add_pkg_or_aur wf-recorder wf-recorder extra
    add_pkg_or_aur gpu-screen-recorder gpu-screen-recorder extra
    add_pkg_or_aur satty satty extra
    add_pkg_or_aur bibata-cursor-theme-bin bibata-cursor-theme-bin extra

    # Filter out any package name that doesn't exist in this Arch mirror's pacman DB
    local VALID_PACMAN=()
    for p in "${PACMAN_PKGS[@]}"; do
        if [ -n "${REPO_DB[$p]+x}" ]; then
            VALID_PACMAN+=("$p")
        else
            warn "Skipping unavailable repo package: $p"
        fi
    done

    log "Installing official repository packages (${#VALID_PACMAN[@]})..."
    # Without --noconfirm so pacman can resolve package replacements (e.g. pulseaudio -> pipewire-pulse)
    run sudo pacman -Syu --needed "${VALID_PACMAN[@]}"

    if [ "$DO_AUR" -eq 0 ]; then
        log "Skipping AUR packages (--no-aur)."
        return 0
    fi

    if [ "${#AUR_CORE[@]}" -eq 0 ] && [ "${#AUR_EXTRA[@]}" -eq 0 ]; then
        ok "All AUR packages already satisfied from repositories or system."
        return 0
    fi

    # Find or bootstrap yay-bin automatically
    local aur_helper=""
    for h in paru yay; do
        if command -v "$h" >/dev/null 2>&1; then
            aur_helper="$h"
            break
        fi
    done

    if [ -z "$aur_helper" ]; then
        log "No AUR helper found — bootstrapping yay-bin..."
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '  [dry-run] clone & build https://aur.archlinux.org/yay-bin.git\n'
            aur_helper="yay"
        else
            local tmp_yay
            tmp_yay="$(mktemp -d)"
            git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp_yay/yay-bin"
            (cd "$tmp_yay/yay-bin" && makepkg -si --noconfirm)
            rm -rf "$tmp_yay"
            aur_helper="yay"
        fi
    fi

    if [ "${#AUR_CORE[@]}" -gt 0 ]; then
        log "Installing core AUR packages via $aur_helper: ${AUR_CORE[*]}"
        run "$aur_helper" -S --needed --noconfirm "${AUR_CORE[@]}" || warn "Some core AUR packages failed; check output above."
    fi

    if [ "${#AUR_EXTRA[@]}" -gt 0 ]; then
        log "Installing optional AUR extras via $aur_helper: ${AUR_EXTRA[*]}"
        for ep in "${AUR_EXTRA[@]}"; do
            run "$aur_helper" -S --needed --noconfirm "$ep" || warn "Optional AUR package skipped/failed: $ep"
        done
    fi
}

# =============================================================================
# 2. SYSTEM & USER SERVICES
# =============================================================================
setup_services() {
    if ! command -v systemctl >/dev/null 2>&1; then
        return 0
    fi
    log "Enabling system & user services..."
    run sudo systemctl enable --now NetworkManager 2>/dev/null || true
    run sudo systemctl enable --now bluetooth 2>/dev/null || true
    run sudo systemctl enable --now power-profiles-daemon 2>/dev/null || true
    run systemctl --user enable pipewire-pulse.socket wireplumber 2>/dev/null || true
    run systemctl --user enable hyprpolkitagent 2>/dev/null || true

    if [ "$DRY_RUN" -eq 0 ]; then
        sudo usermod -aG input,video "$USER" 2>/dev/null || true
        command -v xdg-user-dirs-update >/dev/null 2>&1 && xdg-user-dirs-update || true
    else
        printf '  [dry-run] sudo usermod -aG input,video %s && xdg-user-dirs-update\n' "$USER"
    fi
}

# =============================================================================
# 3. CONFIG DEPLOYMENT (clean symlinks or copy + automatic timestamped backup)
# =============================================================================
backup_target() {
    local dst="$1"
    local rel="${dst#"$TARGET_HOME"/}"
    if [ "$BACKED_UP" -eq 0 ]; then
        log "Backing up existing conflicting configs to $BACKUP_DIR"
        BACKED_UP=1
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '  [dry-run] mv %s -> %s/%s\n' "$dst" "$BACKUP_DIR" "$rel"
    else
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        mv "$dst" "$BACKUP_DIR/$rel"
    fi
}

deploy_entry() {
    local src_rel="$1"
    local dst_rel="$2"
    local src="$REPO_DIR/$src_rel"
    local dst="$TARGET_HOME/$dst_rel"

    [ -e "$src" ] || return 0

    if [ "$MODE" = "link" ]; then
        local resolved_src resolved_dst
        resolved_src="$(readlink -f "$src" 2>/dev/null || echo "$src")"
        if [ -L "$dst" ]; then
            resolved_dst="$(readlink -f "$dst" 2>/dev/null || true)"
            if [ "$resolved_dst" = "$resolved_src" ]; then
                return 0
            fi
        fi
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            backup_target "$dst"
        fi
        run mkdir -p "$(dirname "$dst")"
        run ln -s "$src" "$dst"
    else
        if [ -L "$dst" ]; then
            backup_target "$dst"
        elif [ -e "$dst" ]; then
            backup_target "$dst"
        fi
        run mkdir -p "$(dirname "$dst")"
        run cp -a "$src" "$dst"
    fi
}

# For Wallpapers: if user already has their own ~/Pictures/Wallpapers folder, link bundled
# wallpapers inside it instead of moving their personal collection away!
deploy_media_dir() {
    local src_rel="$1"
    local dst_rel="$2"
    local src="$REPO_DIR/$src_rel"
    local dst="$TARGET_HOME/$dst_rel"
    [ -d "$src" ] || return 0

    if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
        deploy_entry "$src_rel" "$dst_rel"
        return 0
    fi
    if [ -L "$dst" ] && [ "$(readlink -f "$dst" 2>/dev/null || true)" = "$(readlink -f "$src")" ]; then
        return 0
    fi

    run mkdir -p "$dst"
    while IFS= read -r -d '' file; do
        local base
        base="$(basename "$file")"
        local target_file="$dst/$base"
        if [ -e "$target_file" ] || [ -L "$target_file" ]; then
            continue
        fi
        if [ "$MODE" = "link" ]; then
            run ln -s "$file" "$target_file"
        else
            run cp -a "$file" "$target_file"
        fi
    done < <(find "$src" -maxdepth 1 -type f -print0)
}

install_configs() {
    log "Deploying DevX-Desk configs into $TARGET_HOME (mode: $MODE)..."

    # Core config directories (direct directory links ensure no leftover default hyprland.conf blocks hyprland.lua!)
    local DIR_MAP=(
        "hypr/.config/hypr                  .config/hypr"
        "quickshell/.config/quickshell      .config/quickshell"
        "matugen/.config/matugen            .config/matugen"
        "kitty/.config/kitty                .config/kitty"
        "fastfetch/.config/fastfetch        .config/fastfetch"
        "gtk/.config/gtk-3.0                .config/gtk-3.0"
        "gtk/.config/gtk-4.0                .config/gtk-4.0"
        "btop/.config/btop                  .config/btop"
        "cava/.config/cava                  .config/cava"
        "fuzzel/.config/fuzzel              .config/fuzzel"
        "scripts/.config/scripts            .config/scripts"
        "font/.local/share/fonts/DevX-Desk  .local/share/fonts/DevX-Desk"
    )

    local pair src_rel dst_rel
    for pair in "${DIR_MAP[@]}"; do
        read -r src_rel dst_rel <<<"$pair"
        deploy_entry "$src_rel" "$dst_rel"
    done

    # Helper binaries in ~/.local/bin (linked individually so user's other ~/.local/bin tools stay intact)
    run mkdir -p "$TARGET_HOME/.local/bin"
    if [ -d "$REPO_DIR/scripts/.local/bin" ]; then
        while IFS= read -r -d '' binfile; do
            local bname
            bname="$(basename "$binfile")"
            deploy_entry "scripts/.local/bin/$bname" ".local/bin/$bname"
        done < <(find "$REPO_DIR/scripts/.local/bin" -maxdepth 1 -type f -print0)
    fi

    # Wallpapers & LiveWallpapers (non-destructive merge if user already has wallpapers)
    deploy_media_dir "wallpapers/Pictures/Wallpapers" "Pictures/Wallpapers"
    deploy_media_dir "wallpapers/Pictures/LiveWallpapers" "Pictures/LiveWallpapers"

    # Standard runtime directories
    run mkdir -p \
        "$TARGET_HOME/Music" \
        "$TARGET_HOME/Pictures/Screenshots" \
        "$TARGET_HOME/.cache/devx-wall-thumbs" \
        "$TARGET_HOME/.cache/devx-music" \
        "$TARGET_HOME/.cache/wal"
}

# =============================================================================
# 4. PERMISSIONS, SHELL PATH, FONTS, GTK & INITIAL MATUGEN PALETTE
# =============================================================================
ensure_path_in_shell() {
    local rc_file="$1"
    local line="$2"
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '  [dry-run] ensure PATH in %s\n' "$rc_file"
        return 0
    fi
    mkdir -p "$(dirname "$rc_file")"
    touch "$rc_file"
    if ! grep -qxF "$line" "$rc_file" 2>/dev/null; then
        printf '\n# DevX-Desk local scripts\n%s\n' "$line" >> "$rc_file"
    fi
}

post_setup() {
    log "Setting executable permissions, fonts, PATH & initial theme..."

    if [ "$DRY_RUN" -eq 0 ]; then
        chmod +x "$TARGET_HOME/.local/bin/devx-wall" "$TARGET_HOME/.local/bin/ffpick" "$TARGET_HOME/.local/bin/fflogo-apply" "$TARGET_HOME/.local/bin/qedit" "$TARGET_HOME/.local/bin/qstudio" 2>/dev/null || true
        chmod +x "$TARGET_HOME/.config/scripts/"* 2>/dev/null || true
        chmod +x "$TARGET_HOME/.config/quickshell/scripts/"*.py 2>/dev/null || true
        find "$TARGET_HOME/.config/quickshell/scripts" -maxdepth 1 -type f ! -name '*.cpp' ! -name '*.py' -exec chmod +x {} + 2>/dev/null || true
        chmod +x "$TARGET_HOME/.config/quickshell/components/LockScreen/lyrics_sync.py" 2>/dev/null || true
        chmod +x "$TARGET_HOME/.config/quickshell/components/Clipboard/clip_daemon" "$TARGET_HOME/.config/quickshell/components/Clipboard/ocr_helper" "$TARGET_HOME/.config/quickshell/components/Clipboard/ocr_helper.py" 2>/dev/null || true
    fi

    # Ensure ~/.local/bin is on PATH for bash, zsh, and fish
    ensure_path_in_shell "$TARGET_HOME/.bashrc" 'export PATH="$HOME/.local/bin:$PATH"'
    [ -f "$TARGET_HOME/.zshrc" ] && ensure_path_in_shell "$TARGET_HOME/.zshrc" 'export PATH="$HOME/.local/bin:$PATH"'
    if command -v fish >/dev/null 2>&1 || [ -d "$TARGET_HOME/.config/fish" ]; then
        ensure_path_in_shell "$TARGET_HOME/.config/fish/config.fish" 'fish_add_path -g "$HOME/.local/bin"'
    fi

    # Rebuild font cache
    if command -v fc-cache >/dev/null 2>&1; then
        run fc-cache -f "$TARGET_HOME/.local/share/fonts" >/dev/null 2>&1 || true
    fi

    # GTK & Cursor defaults
    if command -v gsettings >/dev/null 2>&1; then
        run gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
        run gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' 2>/dev/null || true
        run gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
        run gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Classic' 2>/dev/null || true
    fi

    # Seed starter wallpaper + generate initial Matugen colors BEFORE first Hyprland boot
    if [ "$DRY_RUN" -eq 0 ]; then
        local first_wall
        first_wall="$(find -L "$TARGET_HOME/Pictures/Wallpapers" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n1 || true)"
        if [ -n "$first_wall" ]; then
            if [ ! -f "$TARGET_HOME/.cache/devx-current-wall" ]; then
                printf '%s\n' "$first_wall" > "$TARGET_HOME/.cache/devx-current-wall"
                ln -sf "$first_wall" "$TARGET_HOME/.cache/devx-current-wall.img"
            fi
            if command -v matugen >/dev/null 2>&1 && [ -f "$TARGET_HOME/.config/matugen/config.toml" ]; then
                log "Generating initial Matugen color palette..."
                HOME="$TARGET_HOME" matugen image "$first_wall" --source-color-index 0 -t scheme-tonal-spot -m dark -c "$TARGET_HOME/.config/matugen/config.toml" >/dev/null 2>&1 || true
            fi
        fi
    else
        printf '  [dry-run] seed starter wallpaper & run matugen\n'
    fi
}

# =============================================================================
# 5. HEALTH CHECK & SUMMARY
# =============================================================================
final_check() {
    local missing=()
    for bin in hyprland quickshell matugen kitty fastfetch grim slurp wl-copy python3 mpv ffmpeg cava playerctl; do
        command -v "$bin" >/dev/null 2>&1 || missing+=("$bin")
    done

    if command -v hyprland >/dev/null 2>&1; then
        local hver
        hver="$(hyprland --version 2>/dev/null | head -n1 || true)"
        log "Detected $hver"
    fi

    if [ "${#missing[@]}" -gt 0 ]; then
        warn "Still missing tools: ${missing[*]}"
    else
        ok "All core DevX-Desk binaries are installed and ready!"
    fi

    ok "DevX-Desk installation complete!"
    if [ "$BACKED_UP" -eq 1 ]; then
        log "Previous configs were safely backed up to: $BACKUP_DIR"
    fi
    log "Log out (or reboot) and select Hyprland — or press Super+H (Player), Super+E (Files), Super+S (Settings), Super+W (Wallpapers)."
}

# Execute pipeline
[ "$DO_PACKAGES" -eq 1 ] && install_packages
[ "$DO_SERVICES" -eq 1 ] && setup_services
install_configs
post_setup
final_check
