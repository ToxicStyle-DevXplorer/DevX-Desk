# DevX-Desk

Портативный Wayland-десктоп на базе **Hyprland (Lua)**, **Quickshell** и **Matugen** с единым движком 12 стилей ОС, Dynamic Island, Control Center, Wallpaper Picker, File Manager, Workspace Overview, LockScreen и адаптивной вёрсткой под любые разрешения.

---

## Требования

- **Arch Linux** (или производный дистрибутив с `pacman` и AUR-хелпером `paru` / `yay`)
- **Hyprland >= 0.54+** с поддержкой конфигурации `hyprland.lua`
- **Quickshell**, **Matugen**, **swww** / **awww** (ставятся автоматически флагом `--install-deps`)

---

## Быстрая установка

```bash
git clone https://github.com/ToxicStyle-DevXplorer/DevX-Desk.git
cd DevX-Desk
./install.sh --install-deps
```

После установки перезапусти сессию Hyprland (или выйди и зайди снова).

### Опции `install.sh`

| Флаг | Описание |
| --- | --- |
| `--install-deps` | Устанавливает системные пакеты (`pacman`) и AUR-пакеты (`quickshell-git`, `matugen-bin`, `swww`, `mpvpaper`, `bibata-cursor-theme`) |
| `--stow` | Раскладывает конфиги симлинками через GNU Stow *(по умолчанию, с бэкапом конфликтов в `~/.config/devx-backup-*`)* |
| `--copy` | Копирует файлы в `$HOME` вместо симлинков |
| `--dry-run` | Показывает действия без изменения файлов |

> Убедись, что `$HOME/.local/bin` добавлен в `PATH` (для `devx-wall`, `ffpick`, `fflogo-apply`).

---

## Зависимости

Если устанавливаешь зависимости вручную (без `--install-deps`), понадобятся следующие пакеты:

### Официальные репозитории Arch Linux (`pacman`)

- **Композитор и сессия:** `hyprland`, `hypridle`, `hyprpolkitagent`
- **Терминал и утилиты UI:** `kitty`, `fuzzel`, `dolphin`, `fastfetch`, `btop`, `cava`
- **Скриншоты и буфер обмена:** `grim`, `slurp`, `wl-clipboard`, `libnotify`
- **Система, звук и сеть:** `wireplumber`, `brightnessctl`, `playerctl`, `networkmanager`, `bluez-utils`
- **Медиа и оверлеи:** `ffmpeg`, `mpv`, `yt-dlp`
- **Скрипты и деплой:** `python`, `python-pillow`, `stow`, `curl`, `jq`
- **Шрифты:** `ttf-jetbrains-mono-nerd`

```bash
sudo pacman -S --needed \
  hyprland hypridle hyprpolkitagent kitty fastfetch fuzzel btop cava \
  grim slurp wl-clipboard brightnessctl playerctl wireplumber \
  networkmanager bluez-utils python python-pillow stow \
  ttf-jetbrains-mono-nerd libnotify ffmpeg mpv yt-dlp dolphin curl jq
```

### AUR (`paru` или `yay`)

- **Обязательные:** `quickshell-git`, `matugen-bin`, `swww` *(оболочка, генерация палитры и обои)*
- **Опциональные:** `mpvpaper` *(живые `.mp4`-обои)*, `bibata-cursor-theme` *(тема курсора `Bibata-Modern-Classic`)*

```bash
yay -S --needed quickshell-git matugen-bin swww mpvpaper bibata-cursor-theme
```

---

## Основные хоткеи

| Сочетание | Действие |
| --- | --- |
| `Super + Q` / `Super + Enter` | Терминал (`kitty`) |
| `Super + R` | App Launcher |
| `Super + I` | Раскрыть / свернуть Dynamic Island |
| `Super + Alt + M / P / N / D / F / W` | Открыть вкладку Island (`Media`, `Pomo`, `Notifs`, `DevX`, `Feeds`, `Weather`) |
| `Super + A` | Control Center |
| `Super + S` | Настройки DevX Settings (12 стилей ОС, Light/Dark, анимации, дисплей) |
| `Super + W` | Выбор обоев (статичные + живые `.mp4` + генерация палитры Matugen) |
| `Super + E` / `Super + Shift + E` | File Manager Overlay / Dolphin |
| `Super + O` | Workspace Overview |
| `Super + V` | История буфера обмена |
| `Super + Y` | YouTube Overlay (`mpv` + `yt-dlp`) |
| `Super + Shift + S` / `Print` | Скриншот области / всего экрана |
| `Super + L` | Экран блокировки (LockScreen) |
| `Super + M` | Меню питания (Power Menu) |
| `Super + F` | Скрыть / показать верхнюю и нижнюю панели |
| `Super + K` | Выбор логотипа Fastfetch (`ffpick`) |
| `Ctrl + Shift + ~` | Панель телеметрии (Dashboard) |

---

## Настройка под себя

- **Стиль и тема:** `Super + S` → *Appearance* — выбирай любой из 12 стилей ОС (`DevX System`, `One UI 8`, `Material You`, `ColorOS 17`, `HyperOS 3`, `iOS 26`, `Nothing OS 3`, `Windows 11`, `macOS Tahoe`, `GNOME 49`, `KDE Plasma 6`, `Lite`), Light/Dark/Auto, акцент и скорость анимаций. Все окна и Dynamic Island синхронизируются мгновенно.
- **Погода и город:** отредактируй `city`, `latitude`, `longitude` в `~/.config/quickshell/config/settings.json` и `~/.config/quickshell/island.json`.
- **Обои:** клади свои картинки в `~/Pictures/Wallpapers` и видео в `~/Pictures/LiveWallpapers`, затем нажимай `Super + W`.
