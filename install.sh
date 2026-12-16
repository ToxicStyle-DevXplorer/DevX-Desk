#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${TARGET_HOME:-$HOME}"
MODE="stow"       # stow | copy
INSTALL_DEPS=0
DRY_RUN=0

for arg in "$@"; do
    case "$arg" in
        --copy)         MODE="copy" ;;
        --stow)         MODE="stow" ;;
        --install-deps) INSTALL_DEPS=1 ;;
        --dry-run)      DRY_RUN=1 ;;
        -h|--help)
            cat << 'EOF'
DevX-Desk Installer

Usage:
  ./install.sh [options]

Options:
  --stow          Symlink packages into $HOME using GNU Stow (default, falls back to --copy if stow is missing)
  --copy          Copy config files into $HOME instead of symlinking
  --install-deps  Install core packages on Arch Linux (pacman / paru / yay)
  --dry-run       Show actions without modifying files
  -h, --help      Show this help
EOF
            exit 0
            ;;
    esac
done

PACKAGES=(
    hypr
    quickshell
    matugen
    kitty
    fastfetch
    gtk
    btop
    cava
    fuzzel
    scripts
    wallpapers
    font
)

log()  { printf '\033[1;34m[DevX]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*" >&2; }
run()  { if [ "$DRY_RUN" -eq 1 ]; then printf '  [dry-run] %s\n' "$*"; else "$@"; fi; }

# 1. Опциональная установка зависимостей (Arch Linux)
if [ "$INSTALL_DEPS" -eq 1 ] && command -v pacman >/dev/null 2>&1; then
    PACMAN_PKGS=(
        hyprland hypridle hyprpolkitagent kitty fastfetch fuzzel btop cava
        grim slurp wl-clipboard brightnessctl playerctl wireplumber
        networkmanager bluez-utils python python-pillow stow
        ttf-jetbrains-mono-nerd libnotify ffmpeg mpv yt-dlp
        dolphin curl jq
    )
    log "Installing Arch Linux packages..."
    run sudo pacman -S --needed "${PACMAN_PKGS[@]}"
    for aur_helper in paru yay; do
        if command -v "$aur_helper" >/dev/null 2>&1; then
            log "Installing core AUR packages via $aur_helper (quickshell, matugen, swww)..."
            run "$aur_helper" -S --needed quickshell-git matugen-bin swww || true
            log "Installing optional AUR extras via $aur_helper (mpvpaper, bibata-cursor-theme)..."
            run "$aur_helper" -S --needed mpvpaper bibata-cursor-theme || true
            break
        fi
    done
fi

if [ "$MODE" = "stow" ] && ! command -v stow >/dev/null 2>&1; then
    warn "GNU Stow is not installed — falling back to --copy mode."
    MODE="copy"
fi

# 2. Проверка базовых бинарников
MISSING=()
for bin in hyprland quickshell matugen kitty fastfetch grim wl-copy python3; do
    command -v "$bin" >/dev/null 2>&1 || MISSING+=("$bin")
done
if [ "${#MISSING[@]}" -gt 0 ]; then
    warn "Missing recommended tools: ${MISSING[*]}"
    warn "Tip (Arch Linux): run './install.sh --install-deps' or install them manually."
fi

# 3. Подготовка базовых директорий и бэкап конфликтующих файлов
BACKUP_DIR="$TARGET_HOME/.config/devx-backup-$(date +%Y%m%d_%H%M%S)"
BACKED_UP=0

backup_if_conflict() {
    local rel="$1"
    local dst="$TARGET_HOME/$rel"
    local src_pkg_path="$2"

    # Если это уже симлинк внутрь нашего репозитория — не трогаем
    if [ -L "$dst" ]; then
        local resolved
        resolved="$(readlink -f "$dst" 2>/dev/null || true)"
        case "$resolved" in
            "$REPO_DIR"/*) return 0 ;;
        esac
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        if [ -d "$dst" ] && [ ! -L "$dst" ] && [ -d "$src_pkg_path" ]; then
            return 0
        fi
        if [ "$BACKED_UP" -eq 0 ]; then
            log "Backing up existing conflicting configs to $BACKUP_DIR"
            BACKED_UP=1
        fi
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '  [dry-run] mv %s -> %s/%s\n' "$dst" "$BACKUP_DIR" "$rel"
        else
            mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
            mv "$dst" "$BACKUP_DIR/$rel"
        fi
    fi
}

for pkg in "${PACKAGES[@]}"; do
    pkg_dir="$REPO_DIR/$pkg"
    [ -d "$pkg_dir" ] || continue
    while IFS= read -r -d '' item; do
        rel="${item#"$pkg_dir"/}"
        backup_if_conflict "$rel" "$item"
    done < <(find "$pkg_dir" -type f -print0)
done

run mkdir -p \
    "$TARGET_HOME/.config" \
    "$TARGET_HOME/.local/bin" \
    "$TARGET_HOME/.local/share/fonts" \
    "$TARGET_HOME/Pictures" \
    "$TARGET_HOME/.cache/devx-wall-thumbs"

# 4. Установка пакетов (Stow или копирование)
log "Installing DevX-Desk packages into $TARGET_HOME (mode: $MODE)..."
for pkg in "${PACKAGES[@]}"; do
    [ -d "$REPO_DIR/$pkg" ] || continue
    if [ "$MODE" = "stow" ]; then
        run stow --no-folding -R -d "$REPO_DIR" -t "$TARGET_HOME" "$pkg"
    else
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '  [dry-run] cp -a %s/. -> %s/\n' "$REPO_DIR/$pkg" "$TARGET_HOME"
        else
            cp -a "$REPO_DIR/$pkg/." "$TARGET_HOME/"
        fi
    fi
done

# 5. Права на выполнение скриптов и кэш шрифтов
if [ "$DRY_RUN" -eq 0 ]; then
    chmod +x "$TARGET_HOME/.local/bin/"* 2>/dev/null || true
    chmod +x "$TARGET_HOME/.config/scripts/"* 2>/dev/null || true
fi

if command -v fc-cache >/dev/null 2>&1; then
    log "Updating font cache..."
    run fc-cache -f "$TARGET_HOME/.local/share/fonts" || true
fi

# 6. Первичная генерация цветовой схемы Matugen и выбор стартовых обоев
if [ "$DRY_RUN" -eq 0 ]; then
    FIRST_WALL="$(find -L "$TARGET_HOME/Pictures/Wallpapers" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n1 || true)"
    if [ -n "$FIRST_WALL" ]; then
        if [ ! -f "$TARGET_HOME/.cache/devx-current-wall" ]; then
            printf '%s\n' "$FIRST_WALL" > "$TARGET_HOME/.cache/devx-current-wall"
            ln -sf "$FIRST_WALL" "$TARGET_HOME/.cache/devx-current-wall.img"
        fi
        if command -v matugen >/dev/null 2>&1 && [ -f "$TARGET_HOME/.config/matugen/config.toml" ]; then
            log "Generating initial Matugen color palette..."
            HOME="$TARGET_HOME" matugen image "$FIRST_WALL" --source-color-index 0 -t scheme-tonal-spot -m dark -c "$TARGET_HOME/.config/matugen/config.toml" >/dev/null 2>&1 || true
        fi
    fi
fi

# Проверка наличия ~/.local/bin в PATH
case ":$PATH:" in
    *":$TARGET_HOME/.local/bin:"*) ;;
    *) warn "Add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to your ~/.bashrc or ~/.zshrc so devx-wall and ffpick are in PATH." ;;
esac

log "DevX-Desk installation complete!"
