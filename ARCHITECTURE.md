# DevX-Desk — Architecture Reference (AI-oriented)

> **Назначение документа:** техническая карта репозитория DevX-Desk с привязкой к реальному коду (`файл:строка`). Используется как единый источник правды при модификации конфигов, скриптов и QML-интерфейса.
> **Правило путей:** расположение в репозитории указывается от корня репо (`quickshell/.config/quickshell/...`); runtime-пути и команды запуска — через `~/.config/...`, `~/.local/bin/...`, `~/.cache/...`, `/tmp/...`.

---

## 0. Критичные инварианты и частые ловушки (AI Traps)

1. **Не редактируй автогенерируемые файлы из `output_path` Matugen.** Правь исходные шаблоны в `matugen/.config/matugen/templates/`. Исключение: файлы, которые **не** генерируются Matugen (например `kitty/.config/kitty/kitty.conf`, `gtk/.config/gtk-3.0/gtk.css`, `gtk/.config/gtk-4.0/gtk.css`). Список всех 10 `output_path` — в разделе 2.
2. **Прямые симлинки директорий (`DIR_MAP`).** `install.sh:331-344` линкует 12 каталогов целиком (не пофайлово). Это предотвращает ситуацию, когда оставшийся дефолтный `~/.config/hypr/hyprland.conf` перекроет `hyprland.lua`. Бинарники в `scripts/.local/bin/` линкуются поштучно (`install.sh:353-360`), чтобы не затирать пользовательский `~/.local/bin`.
3. **Точное имя `blueteeth` (не «исправлять» на `bluetooth`).** Оно прошито сквозным контрактом:
   - каталог и файл UI: `quickshell/.config/quickshell/components/Blueteeth/Blueteeth.qml`;
   - Python-бэкенд: `quickshell/.config/quickshell/scripts/blueteeth_helper.py`;
   - IPC target: `blueteeth` (`quickshell/.config/quickshell/shell.qml:244`);
   - layer namespace: `devx-blueteeth` (`quickshell/.config/quickshell/components/Blueteeth/Blueteeth.qml:447`, `hypr/.config/hypr/hyprland.lua:287`);
   - хоткей: `Super + B` (`hypr/.config/hypr/hyprland.lua:148`).
4. **Регистр подпапок в `quickshell/.config/quickshell/components/`.** Ровно 22 подпапки: **20 в PascalCase** (`Bar`, `Blueteeth`, `Clipboard`, `CodeEditor`, `ControlCenter`, `Fastfetch`, `FileManager`, `Launcher`, `LockScreen`, `Overview`, `Player`, `Power`, `Screenshot`, `Settings`, `Shared`, `Studios`, `Telemetry`, `Wallpaper`, `Widgets`, `YouTube`) и **2 в lowercase** (`island`, `shortcuts`). На чувствительных к регистру ФС перепутанный регистр ломает загрузку модулей.
5. **Легаси-путь `~/.cache/wal/devx-browser.css`.** Имя каталога `wal` осталось от pywal, но реально файл генерирует `matugen` (`matugen/.config/matugen/config.toml:36-39`, шаблон `browser-userChrome.css`).
6. **Layer Namespaces с тремя разными префиксами.** В `hypr/.config/hypr/hyprland.lua:285-290` правило `quickshell-blur` матчит ровно **9** namespace: `quickshell-launcher`, `quickshell-clipboard`, `devx-filemanager`, `devx-codeeditor`, `devx-studio`, `devx-studio-dock`, `devx-settings`, `devx-youtube`, `devx-blueteeth`. Отдельно с двоеточием заданы два сайдбара End4 (`hypr/.config/hypr/hyprland.lua:311-320`): `quickshell:sidebarRight` (`slide right`) и `quickshell:sidebarLeft` (`slide left`).
7. **`astro_fetch.py` — это не просто заглушка, а реальный астро-модуль.** `quickshell/.config/quickshell/scripts/astro_fetch.py` читает координаты `latitude`/`longitude` из `~/.config/quickshell/config/settings.json` (дефолт `41.2995, 69.2401`), считает фазу луны по синодическому периоду `29.530588853`, приблизительные восход/заход луны и скачивает изображения из API NASA (`https://svs.gsfc.nasa.gov/api/dialamoon/...`), кэшируя их в `~/.cache/quickshell/astro/{astro.json,moon.jpg,sun.jpg}`.
8. **`bridge.py` — это оффлайн-тест, а не HTTP/IPC-мост.** `quickshell/.config/quickshell/scripts/bridge.py:1` содержит оффлайн-интеграционные тесты для `yt_helper.py` с временным `ThreadingHTTPServer(("127.0.0.1", 0), Handler)`. Никакой рантайм-сервис или QML-компонент к нему не подключается.
9. **Разделение JSON-файлов между `quickshell/.config/quickshell/config/` и корнем `quickshell/.config/quickshell/`.** В `config/` лежат `colors.json`, `editor_state.json`, `formula_library.json`, `settings.json`, `studio_state.json`. В корне `quickshell/` лежат `devx-ui.json`, `devx-power.json`, `filemanager_state.json`, `music_state.json`, `island.json`, `reminders.json`, `screenshot.json`, `shortcuts.json`, `ui_style.json`, `widgets.json`, `denpa-anime.json`, `denpa-anime.example.json`, `denpa-jellyfin.json`, `github_user.txt`.
10. **`fastfetch/.config/fastfetch/.mode` записывается `fflogo-apply`, но `config.jsonc` всегда указывает на `logo.png`.** `scripts/.local/bin/fflogo-apply:30,41` пишет `anim` или `static` в `.mode`, а строки `45-54` перезаписывают `"source"` в `config.jsonc` на `"~/.config/fastfetch/logo.png"`. При следующем запуске `matugen` шаблон `matugen/.config/matugen/templates/fastfetch.jsonc` перезаписывает весь `~/.config/fastfetch/config.jsonc` (`matugen/.config/matugen/config.toml:41-43`).
11. **`~/.cache/devx-on-battery` (флаг энергосбережения).** Пишет `1` или `0`: `quickshell/.config/quickshell/services/BatteryService.qml:70` и `quickshell/.config/quickshell/components/Power/PowerMenu.qml:746`. Читает: `scripts/.local/bin/devx-wall:153` (после `hyprctl reload` повторно отключает `decoration:blur:enabled` и `decoration:shadow:enabled`, если файл содержит `1`).
12. **`special:minimized` имеет бинд сворачивания, но не имеет бинда разворачивания.** Сворачивание: `Super + Shift + M` (`hypr/.config/hypr/hyprland.lua:164`) и жёлтая кнопка `hyprbars` (`hypr/.config/hypr/hyprland.lua:377`). Разворачивание выполняется кликом по иконке в доке `quickshell/.config/quickshell/components/shortcuts/ShortcutsDock.qml` (отслеживает `minimizedOriginMap`).
13. **`qs` vs `quickshell`.** В `hyprland.lua`, `hypridle.conf`, `devx-screenshot.sh`, `ffpick`, `PowerMenu.qml` вызывается `quickshell`. В `scripts/.local/bin/qedit:11-14` и `scripts/.local/bin/qstudio:13-16` приоритет отдан `qs` с fallback на `quickshell`. В `components/island/Devx/DevxFilter.qml:258,314` жёстко вызывается `qs log`.
14. **`chmod +x` в `install.sh:396` не включает `qedit` и `qstudio`.** `chmod +x` применяется только к `devx-wall`, `ffpick`, `fflogo-apply`. Если у `qedit`/`qstudio` в git сброшен executable-бит, вызов из терминала сломается.
15. **`devx-wall` без аргументов завершается с кодом `1`.** `scripts/.local/bin/devx-wall:2-3` проверяет `[ -z "$WALL" ] || [ ! -f "$WALL" ] && exit 1`. Для повторной генерации палитры нужно передавать путь к файлу (например `"$(cat ~/.cache/devx-current-wall)"`).

---

## Стек и версии

| Компонент | Версия / ориентир | Источник |
|---|---|---|
| **Hyprland** | `0.57.2` (комментарий конфигурации Lua), min для `hyprbars` правил `>= 0.53` | `hypr/.config/hypr/hyprland.lua:326,384` |
| **Quickshell** | `UNVERIFIED` (версия не зафиксирована в репо; в `install.sh:139-141` ставится `quickshell` или `quickshell-git`) | `install.sh:139-142` |
| **Qt / QML** | Qt6 (`qt6-5compat`, `qt6-declarative`, `qt6-imageformats`, `qt6-multimedia`, `qt6-multimedia-ffmpeg`, `qt6-svg`, `qt6-wayland`); импорты без номеров версий (`import QtQuick`, `import Quickshell`, `import Quickshell.Io`) | `install.sh:100-101`, `quickshell/.config/quickshell/theme/Theme.qml:2-4` |
| **Matugen** | `UNVERIFIED` (в `install.sh:144-145` ставится `matugen` или `matugen-bin`; используется схема `scheme-tonal-spot`, режим `dark`, `--source-color-index 0`) | `install.sh:144-146,434` |
| **Python** | Python 3 (пакеты из pacman: `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`; `graphql` используется в `bridge.py` для тестов) | `install.sh:91`, `quickshell/.config/quickshell/scripts/bridge.py:7` |
| **Kitty** | `UNVERIFIED` (конфиг использует `cursor_trail`, `cursor_blink_interval cubic-bezier(...)`, `modify_font cell_height`) | `kitty/.config/kitty/kitty.conf:8,22-25` |
| **ОС-таргеты** | Arch Linux, CachyOS, EndeavourOS (полная установка); любой дистрибутив в режиме `--links` | `install.sh:2,4,69-72` |
| **Лицензия** | **GNU General Public License v3 (29 June 2007)**, Copyright (C) 2007 Free Software Foundation, Inc. | `LICENSE:1-4` |

---

## 1. Корень проекта и деплой

### 1.1. Флаги `install.sh` (475 строк)

| Флаг | Поведение | Строки |
|---|---|---|
| *(без флагов)* | `MODE=link`, `DO_PACKAGES=1`, `DO_AUR=1`, `DO_SERVICES=1`, `DRY_RUN=0`: пакеты pacman + AUR + сервисы + симлинки + `post_setup` + `final_check` | `install.sh:15-19,471-475` |
| `--links` | `DO_PACKAGES=0; DO_SERVICES=0` — только деплой конфигов, `post_setup`, `final_check` | `install.sh:23` |
| `--copy` | `MODE="copy"` — копирование через `cp -a` вместо `ln -s` (можно сочетать с `--links`) | `install.sh:24,290` |
| `--link`, `--stow` | `MODE="link"` — собственные `ln -s`, GNU `stow` **не** вызывается | `install.sh:25,282` |
| `--install-deps` | `DO_PACKAGES=1` | `install.sh:26` |
| `--no-aur` | `DO_AUR=0` — пропуск AUR-пакетов | `install.sh:27,174-177` |
| `--no-services` | `DO_SERVICES=0` — пропуск `setup_services` | `install.sh:28,472` |
| `--dry-run` | `DRY_RUN=1` — печать команд `[dry-run]` без изменений в системе; обходит `root`-защиту | `install.sh:29,55,63` |
| `-h`, `--help` | Вывод справки и `exit 0` | `install.sh:30-47` |

- **Защита от запуска под `root`:** при `EUID == 0` и `DRY_RUN == 0` скрипт завершается с `exit 1` (`install.sh:55-58`).
- **Повторный запуск поверх симлинков:** `deploy_entry` (`install.sh:261-292`) сравнивает `readlink -f "$dst"` и `readlink -f "$src"`; если они совпадают, запись пропускается без бэкапа.
- **Бэкап:** при конфликте существующие файлы/каталоги/чужие симлинки переносятся в `$TARGET_HOME/.config/devx-backup-YYYYMMDD_HHMMSS` (`install.sh:12,246-259`). Каталог бэкапа создаётся лениво при первом конфликте (`BACKED_UP=0 -> 1`).
- **Переопределение цели:** поддерживается переменная окружения `TARGET_HOME` (по умолчанию `$HOME`, `install.sh:11`).

### 1.2. Таблица `DIR_MAP` (`install.sh:331-344`)

| Источник в репо | Цель в `$TARGET_HOME` |
|---|---|
| `hypr/.config/hypr` | `.config/hypr` |
| `quickshell/.config/quickshell` | `.config/quickshell` |
| `matugen/.config/matugen` | `.config/matugen` |
| `kitty/.config/kitty` | `.config/kitty` |
| `fastfetch/.config/fastfetch` | `.config/fastfetch` |
| `gtk/.config/gtk-3.0` | `.config/gtk-3.0` |
| `gtk/.config/gtk-4.0` | `.config/gtk-4.0` |
| `btop/.config/btop` | `.config/btop` |
| `cava/.config/cava` | `.config/cava` |
| `fuzzel/.config/fuzzel` | `.config/fuzzel` |
| `scripts/.config/scripts` | `.config/scripts` |
| `font/.local/share/fonts/DevX-Desk` | `.local/share/fonts/DevX-Desk` |

### 1.3. Бинарники `scripts/.local/bin/*`, медиа и runtime-каталоги

- **Поштучный деплой в `~/.local/bin/`** (`install.sh:353-360`):
  `devx-wall`, `fflogo-apply`, `ffpick`, `qedit`, `qstudio`. Линкуются по одному, чтобы не затрагивать другие инструменты пользователя в `~/.local/bin`.
- **Медиа (`deploy_media_dir`, `install.sh:296-325,363-364`):**
  - `wallpapers/Pictures/Wallpapers` → `Pictures/Wallpapers`
  - `wallpapers/Pictures/LiveWallpapers` → `LiveWallpapers` → `Pictures/LiveWallpapers`
  Если целевой каталог уже существует и не является симлинком на репо, выполняется недеструктивный мерж (добавляются только отсутствующие файлы).
- **Runtime-каталоги (`install.sh:367-372`):**
  - `~/Music` (используется `music_backend.py`)
  - `~/Pictures/Screenshots` (используется `screenshot_action.py`, биндом `Print` в `hyprland.lua:194`)
  - `~/.cache/devx-wall-thumbs` (используется `devx-wall`, `wall_analyzer.py`)
  - `~/.cache/devx-music` (используется `music_backend.py`)
  - `~/.cache/wal` (используется `matugen` для `devx-browser.css`)

### 1.4. `post_setup` (`install.sh:392-440`)

1. **`chmod +x` (`install.sh:396-400`):**
   - `~/.local/bin/devx-wall`, `~/.local/bin/ffpick`, `~/.local/bin/fflogo-apply` (`qedit` и `qstudio` **отсутствуют** в списке!);
   - `~/.config/scripts/*`;
   - `~/.config/quickshell/scripts/*.py`;
   - `~/.config/quickshell/components/LockScreen/lyrics_sync.py`;
   - `~/.config/quickshell/components/Clipboard/clip_daemon.py`.
   - Замечание: `components/Clipboard/ocr_helper.py` и `components/Launcher/emoji.py` не получают `chmod +x` (запускаются через `python3`).
2. **Добавление `~/.local/bin` в `PATH` (`install.sh:404-408`):**
   - `~/.bashrc`: `export PATH="$HOME/.local/bin:$PATH"`;
   - `~/.zshrc` (если файл существует): `export PATH="$HOME/.local/bin:$PATH"`;
   - `~/.config/fish/config.fish` (если есть `fish` или каталог `~/.config/fish`): `fish_add_path -g "$HOME/.local/bin"`.
3. **Кэш шрифтов (`install.sh:411-413`):** `fc-cache -f "$TARGET_HOME/.local/share/fonts"`.
4. **Вызовы `gsettings` (`install.sh:416-421`):**
   - `org.gnome.desktop.interface color-scheme 'prefer-dark'`
   - `org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'` (пакет `adw-gtk-theme` ставится в `install.sh:108`)
   - `org.gnome.desktop.interface icon-theme 'Papirus-Dark'` (пакет `papirus-icon-theme` ставится в `install.sh:108`)
   - `org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Classic'` (пакет `bibata-cursor-theme-bin` добавляется в `AUR_EXTRA` в `install.sh:158`)
5. **Стартовые обои и первичный `matugen` (`install.sh:424-436`):**
   - Поиск первого по сортировке файла `*.jpg`, `*.jpeg`, `*.png`, `*.webp` в `~/Pictures/Wallpapers` (`LiveWallpapers` **не** используется как fallback в `install.sh`!).
   - Если `~/.cache/devx-current-wall` ещё не существует: записывает путь в `~/.cache/devx-current-wall` и создаёт симлинк `~/.cache/devx-current-wall.img`.
   - Если доступны `matugen` и `~/.config/matugen/config.toml`:
     `HOME="$TARGET_HOME" matugen image "$first_wall" --source-color-index 0 -t scheme-tonal-spot -m dark -c "$TARGET_HOME/.config/matugen/config.toml"`.

### 1.5. Пакеты в `install.sh` (`install.sh:88-158`)

- **Pacman (`PACMAN_PKGS`):**
  - База и Python: `base-devel`, `git`, `curl`, `jq`, `socat`, `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`.
  - Hyprland и порталы: `hyprland`, `hypridle`, `hyprsunset`, `hyprpicker`, `hyprpolkitagent`, `polkit-gnome`, `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `upower`, `xdg-user-dirs`.
  - Аудио, сеть, BT, питание: `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `power-profiles-daemon` (предварительно удаляет конфликтующие модули `pulseaudio-{bluetooth,jack,lirc,rtp,zeroconf,equalizer,equalizer-ladspa}`, `install.sh:77-81`).
  - Qt6: `qt6-5compat`, `qt6-declarative`, `qt6-imageformats`, `qt6-multimedia`, `qt6-multimedia-ffmpeg`, `qt6-svg`, `qt6-wayland`.
  - Утилиты: `kitty`, `fastfetch`, `fuzzel`, `btop`, `dolphin`, `yazi`, `grim`, `slurp`, `wl-clipboard`, `cliphist`, `swappy`, `imagemagick`, `tesseract`, `tesseract-data-eng`, `tesseract-data-rus`, `brightnessctl`, `playerctl`, `libnotify`, `ffmpeg`, `mpv`, `yt-dlp`, `trash-cli`.
  - Шрифты и темы: `ttf-jetbrains-mono-nerd`, `noto-fonts`, `noto-fonts-cjk`, `noto-fonts-emoji`, `papirus-icon-theme`, `adw-gtk-theme`.
- **Динамический выбор repo vs AUR (`add_pkg_or_aur`, `install.sh:124-158`):**
  - `AUR_CORE`: `quickshell` (`quickshell-git`, если не установлен), `matugen` (`matugen-bin`, если не установлен), `awww` (fallback `swww`, если не установлен ни один), `cava`.
  - `AUR_EXTRA`: `mpvpaper`, `wf-recorder`, `gpu-screen-recorder`, `satty`, `bibata-cursor-theme-bin`.
  - Если нет `paru`/`yay`, автоматически собирает `yay-bin` (`install.sh:185-206`).

### 1.6. `setup_services` (`install.sh:224-241`)

- Системные (`sudo systemctl enable --now`): `NetworkManager`, `bluetooth`, `power-profiles-daemon`.
- Пользовательские (`systemctl --user enable`): `pipewire-pulse.socket`, `wireplumber`, `hyprpolkitagent`.
- Группы: `sudo usermod -aG input,video "$USER"`.
- Обновление XDG-папок: `xdg-user-dirs-update`.

### 1.7. `final_check` (`install.sh:445-468`)

Проверяет ровно **13** бинарников: `hyprland`, `quickshell`, `matugen`, `kitty`, `fastfetch`, `grim`, `slurp`, `wl-copy`, `python3`, `mpv`, `ffmpeg`, `cava`, `playerctl`.
Критичные утилиты, которых **не хватает** в `final_check`: `wpctl`, `brightnessctl`, `wl-paste`, `tesseract`, `satty`/`swappy`, `awww`/`swww`, `mpvpaper`, `wf-recorder`/`gpu-screen-recorder`, `yt-dlp`, `hypridle`, `notify-send`.

### 1.8. `.gitignore` (37 строк) vs `git ls-files`

Правила `.gitignore`:
- Python: `__pycache__/`, `*.py[cod]`, `*$py.class`
- Бэкапы и временные: `*.bak`, `*.backup`, `*.old`, `*.orig`, `*.tmp`, `*~`, `*.swp`, `*.swo`, `*.bak*`
- Архивы: `quickshell-code.zip`, `quickshell-code.tar.gz`
- ОС/IDE: `.DS_Store`, `Thumbs.db`, `.vscode/`, `.idea/`
- Runtime-файлы: `quickshell/.config/quickshell/screentime.json`, `filemanager_state.json`, `music_state.json`, `devx-power.json`, `github_user.txt`, `reminders.json`, `hypr/.config/hypr/colors.lua`, `fuzzel/.config/fuzzel/fuzzel.ini`.

**Расхождение с `git ls-files`:**
- Файлы `quickshell/.config/quickshell/github_user.txt` и `quickshell/.config/quickshell/reminders.json` указаны в `.gitignore`, но **отслеживаются в git** (были закоммичены ранее).
- Из 10 `output_path` Matugen только 2 указаны в `.gitignore` (`colors.lua` и `fuzzel.ini`), остальные 6 внутри репо **отслеживаются в git**: `quickshell/.config/quickshell/config/colors.json`, `kitty/.config/kitty/colors-matugen.conf`, `btop/.config/btop/themes/devx.theme`, `cava/.config/cava/themes/devx`, `gtk/.config/gtk-3.0/colors.css`, `gtk/.config/gtk-4.0/colors.css`, а также `fastfetch/.config/fastfetch/config.jsonc` (проверка `git ls-files` на `fastfetch` отдельно не отменяет, что он в репо).
- `README.md` (32 строки) — тестовая заглушка с QML-сниппетом (`Rectangle { id: btn ... }`), а не документация.

---

## 2. Системные конфиги, темы и пайплайн Matugen

### 2.1. `matugen/.config/matugen/config.toml` (43 строки, 10 шаблонов)

Генерация при установке: `matugen image "$first_wall" --source-color-index 0 -t scheme-tonal-spot -m dark -c "$TARGET_HOME/.config/matugen/config.toml"` (`install.sh:434`).
Генерация из `devx-wall`: см. раздел 3.3 (флаг `-c` явно **не** передаётся — используется дефолтный `~/.config/matugen/config.toml`).

| Секция | `input_path` (`~/.config/matugen/templates/...`) | `output_path` | `post_hook` (дословно) | В `.gitignore`? |
|---|---|---|---|---|
| `[templates.devx]` | `devx-colors.json` | `~/.config/quickshell/config/colors.json` | *(нет)* | Нет (tracked) |
| `[templates.kitty]` | `kitty-colors.conf` | `~/.config/kitty/colors-matugen.conf` | `pkill -USR1 kitty \|\| true` *(без `-x`!)* | Нет (tracked) |
| `[templates.hyprland]` | `hyprland-colors.lua` | `~/.config/hypr/colors.lua` | *(нет)* | Да |
| `[templates.fuzzel]` | `fuzzel.ini` | `~/.config/fuzzel/fuzzel.ini` | *(нет)* | Да |
| `[templates.btop]` | `btop.theme` | `~/.config/btop/themes/devx.theme` | *(нет)* | Нет (tracked) |
| `[templates.cava]` | `cava` | `~/.config/cava/themes/devx` | *(нет — сигнал `SIGUSR1` шлёт только `devx-wall:160`)* | Нет (tracked) |
| `[templates.gtk3]` | `gtk-colors.css` | `~/.config/gtk-3.0/colors.css` | *(нет)* | Нет (tracked) |
| `[templates.gtk4]` | `gtk-colors.css` | `~/.config/gtk-4.0/colors.css` | *(нет)* | Нет (tracked) |
| `[templates.browser]` | `browser-userChrome.css` | `~/.cache/wal/devx-browser.css` | `sh -c 'mkdir -p "$HOME/.cache/wal"; for d in "$HOME/.zen"/*/ "$HOME/.mozilla/firefox"/*/; do [ -d "$d" ] \|\| continue; mkdir -p "${d}chrome" && cp -f "$HOME/.cache/wal/devx-browser.css" "${d}chrome/userChrome.css"; done; exit 0'` | Вне репо |
| `[templates.fastfetch]` | `fastfetch.jsonc` | `~/.config/fastfetch/config.jsonc` | *(нет)* | Нет |

- **Неподключённый шаблон:** `matugen/.config/matugen/templates/hyprlock.conf` лежит в каталоге, но в `config.toml` не зарегистрирован.
- **Особенности `browser-userChrome.css`:** hook безопасно завершается с `exit 0`, создаёт `chrome/` в каждом найденном профиле Zen/Firefox, но для применения стилей в браузере требуется включённый `toolkit.legacyUserProfileCustomizations.stylesheets`.

### 2.2. `hypr/`

#### `hypr/.config/hypr/hyprland.lua` (420 строк, целевой Hyprland `0.57.2`)

- **Fallback `colors.lua` (`hyprland.lua:2-9`):** если `pcall(dofile, home .. "/.config/hypr/colors.lua")` не удался:
  `active_1 = "rgba(e3b7f4ee)"`, `active_2 = "rgba(f5b8d0ee)"`, `inactive = "rgba(4c444d88)"`.
- **Мониторы (`hyprland.lua:15-20`):** `output = ""`, `mode = "preferred"`, `position = "auto"`, `scale = "1"`.
- **Переменные окружения (`hyprland.lua:45-50`):** `XCURSOR_SIZE=16`, `HYPRCURSOR_SIZE=16`, `XCURSOR_THEME=Bibata-Modern-Classic`, `HYPRCURSOR_THEME=Bibata-Modern-Classic`, `TERMINAL=kitty`, `PATH=$HOME/.local/bin:$PATH`.
- **Ввод (`hyprland.lua:105-113`):** `kb_layout = "us,ru"`, `kb_options = "grp:win_space_toggle"`, `follow_mouse = 1`, `sensitivity = 0`, `touchpad.natural_scroll = false`.
- **Внешний вид (`hyprland.lua:56-103`):** `gaps_in=5`, `gaps_out=14`, `border_size=2`, `layout="dwindle"`, `rounding=10`, `rounding_power=2`, `shadow` (`enabled=true, range=4, render_power=3, color=0xee1a1a1a`), `blur` (`enabled=true, size=8, passes=3, vibrancy=0.1696`), `misc.force_default_wallpaper=0`, `misc.disable_hyprland_logo=true`, `layers.allow_new_top_layers_over_existing_fullscreen=true`.
- **Autostart `hl.on("hyprland.start")` (`hyprland.lua:35-40`):**
  1. Читает `~/.cache/devx-current-wall`; если файла нет, ищет первый файл по `find -L "$HOME/Pictures/Wallpapers" "$HOME/Pictures/LiveWallpapers" -maxdepth 1` (`*.jpg|jpeg|png|webp|gif|mp4|webm|mkv|mov`) `| sort | head -n1`; запускает `"$HOME/.local/bin/devx-wall" "$WALL"`; затем `pgrep -x quickshell >/dev/null || quickshell &` (защита от двойного запуска).
  2. `systemctl --user start hyprpolkitagent` → fallback `/usr/lib/hyprpolkitagent` → fallback `/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1` → `true`.
  3. `hypridle`.
  4. `python3 ~/.config/quickshell/components/Clipboard/clip_daemon.py --watch`.
- **Layer rules (`hyprland.lua:285-320`):**
  - `quickshell-blur`: `match.namespace = "^(quickshell-launcher|quickshell-clipboard|devx-filemanager|devx-codeeditor|devx-studio|devx-studio-dock|devx-settings|devx-youtube|devx-blueteeth)$"`, `blur = true`, `ignore_alpha = 0.25`.
  - `sidebar-right-slide`: `^quickshell:sidebarRight$`, `animation = "slide right"`.
  - `sidebar-left-slide`: `^quickshell:sidebarLeft$`, `animation = "slide left"`.
- **Window rules (`hyprland.lua:230-308`):**

| Имя правила | Matcher | Эффект |
|---|---|---|
| `suppress-maximize-events` | `class = ".*"` | `suppress_event = "maximize"` |
| `fix-xwayland-drags` | `class="^$", title="^$", xwayland=true, float=true, fullscreen=false, pin=false` | `no_focus = true` |
| `float-polkit-and-utils` | `class = "^(hyprpolkitagent\|org\.kde\.polkit-kde-authentication-agent-1\|pavucontrol\|org\.pulseaudio\.pavucontrol\|blueman-manager\|nm-connection-editor\|xdg-desktop-portal-gtk)$"` | `float = true, center = true` |
| `float-file-dialogs` | `title = "^(Open File\|Select a File\|Choose wallpaper\|Open Folder\|Save As\|Library\|File Upload)(.*)$"` | `float = true, center = true` |
| `picture-in-picture` | `title = "^(Picture-in-Picture\|Картинка в картинке)$"` | `float = true, pin = true, keep_aspect_ratio = true` |
| `kitty-motion` | `class = "^(kitty)$"` | `animation = "popin 92%", opacity = "1.0 0.95"` |
| `mpv-floating` | `class = "^mpv$"` | `float = true, center = true` |
| `mpv-pip` | `class = "^mpv-pip$"` | `float = true, pin = true, keep_aspect_ratio = true, no_initial_focus = true` |

- **Hyprbars (`hyprland.lua:347-420`):** `ENABLE_HYPRBARS = false` (плагин не установлен). При включении настраивает `bar_height=26`, `bar_text_font="JetBrainsMono Nerd Font"`, 3 кнопки слева (закрыть `closewindow`, свернуть в `special:minimized`, `fullscreen 1`) и скрывает бар для `CSD_NO_BAR_CLASSES`.

*(Полная таблица всех `hl.bind` — в разделе 8.5.)*

#### `hypr/.config/hypr/hypridle.conf` (31 строка)

- `lock_cmd = quickshell ipc call devx lock`
- `before_sleep_cmd = loginctl lock-session` (связывает сон с `lock_cmd`)
- `after_sleep_cmd = hyprctl dispatch dpms on`
- Таймауты: `150s` (`brightnessctl -s set 15%` / resume `brightnessctl -r`), `300s` (`loginctl lock-session`), `330s` (`hyprctl dispatch dpms off` / resume `hyprctl dispatch dpms on`), `900s` (`systemctl suspend`).

### 2.3. `kitty/`, `fuzzel/`, `gtk/`, `btop/`, `cava/`, `fastfetch/`, `font/`, `wallpapers/`

- **`kitty/.config/kitty/kitty.conf` (68 строк):** `font_family JetBrainsMono Nerd Font` (совпадает с `Theme.qml:32-33`), `font_size 11.0`, `disable_ligatures never`, `modify_font cell_height 112%`, `hide_window_decorations yes`, `window_padding_width 12 14`, `background_opacity 0.55`, `background_blur 64`, `dynamic_background_opacity yes`, `cursor_shape beam`, `cursor_beam_thickness 2.0`, `cursor_trail 1`, `cursor_trail_decay 0.10 0.42`, `cursor_trail_start_threshold 0`, `cursor_blink_interval 0.55 cubic-bezier(0.22, 1.0, 0.36, 1.0)`, `enable_audio_bell no`, `visual_bell_duration 0.18`, `scrollback_lines 10000`, `tab_bar_edge bottom`, `tab_bar_style powerline`, `tab_powerline_style slanted`, `enabled_layouts splits,stack`, в конце `include colors-matugen.conf`. Хоткеи вкладок/сплитов на `Ctrl+Shift`.
- **`fuzzel/.config/fuzzel/fuzzel.ini` (23 строки):** генерируется Matugen (`matugen/.config/matugen/templates/fuzzel.ini`), `font=JetBrainsMono Nerd Font:size=11`, `prompt="❯ "`, `icons-enabled=yes`, `lines=10`, `width=46`, `border.width=1`, `border.radius=12`. Также в каталоге есть `.gitkeep`.
- **`gtk/`:** `gtk-3.0/gtk.css`, `gtk-3.0/colors.css` (генерируется Matugen), `gtk-4.0/gtk.css`, `gtk-4.0/colors.css` (генерируется Matugen).
- **`btop/` и `cava/`:** в репо лежат только темы (`btop/.config/btop/themes/devx.theme`, `cava/.config/cava/themes/{devx,solarized_dark,tricolor}`). Файлы `btop.conf` и `cava/config` в репо отсутствуют — тему `devx` пользователь выбирает в своих конфигах вручную.
- **`fastfetch/`:** `config.jsonc` (`logo.type = "kitty"`, `logo.source = "~/.config/fastfetch/logo.png"`, `logo.width = 28`, секции `SYSTEM` / `ENVIRONMENT` / `HARDWARE`), `.mode`, `logo.png`, `logo.gif`, `logos/anime.gif`, `logos/anime_girl.png`. При запуске `fflogo-apply` обновляет `logo.png` (и `logo.gif` для GIF), пишет `anim` или `static` в `.mode` и патчит `"source"` в `config.jsonc` на `"~/.config/fastfetch/logo.png"`.
- **`font/.local/share/fonts/DevX-Desk/`:**
  - `Doto[ROND,wght].ttf`
  - `SpaceGrotesk-{Bold,Light,Medium,Regular,SemiBold}.otf`
  - `SpaceMono-{Bold,Regular}.ttf`
  - **Фактическое использование:** в `Theme.qml:32-33` и `EditorService.qml:44` используется `JetBrainsMono Nerd Font` (ставится пакетом `ttf-jetbrains-mono-nerd`). `Space Grotesk` упоминается как шрифт пресета `nothing` в `Theme.qml:90`. `Doto` и `SpaceMono` не найдены ни в одном `.qml`/`.conf`/`.ini` через поиск по репо.
- **`wallpapers/`:**
  - `Wallpapers/`: `hatsune-miku-3840x2160-25942.jpg`, `jujutsu-kaisen-3840x2160-27211.png`, `jujutsu-kaisen-3840x2160-27948.jpg`, `zenitsu-agatsuma-3840x2160-24356.jpg`.
  - `LiveWallpapers/`: `10177.mp4`, `10193.mp4`, `10280.mp4`, `10349.mp4`, `10483.mp4`, `10504.mp4`.

---

## 3. Внешние скрипты и бинарники (`scripts/`)

- **`scripts/.local/share/applications/qedit.desktop`:** пустой файл (1 пустая строка), не деплоится в `install.sh`.

### 3.1. `scripts/.config/scripts/devx-screenshot.sh` (108 строк)

- **Toggle:** `pgrep -f "quickshell.*screenshot\.qml"` → при повторном запуске делает `pkill -f`, вызывает `python3 "$ACTION_PY" --action cleanup` и `exit 0`.
- **Сбор геометрии:** `hyprctl monitors -j` и `hyprctl clients -j`. Выбирает монитор с `focused == true`, fallback `monitors[0]`. Фильтрует окна: `mapped && !hidden`, совпадает `activeWorkspace.id`. Пересчитывает координаты: `(at - m) * scale`, `size * scale`, обрезает по `[0..mw, 0..mh]`, отбрасывает `<= 4px`. Сортировка: `(0 if floating else 1, focusHistoryID)`. Поворот (`transform`) не учитывается.
- **Чтение настроек:** читает `includeCursor` из `~/.config/quickshell/screenshot.json` (дефолт `false`).
- **Схема `/tmp/devx-shot-meta.json`:** `{ monitor, width, height, scale, includeCursor, windows: [{ class, title, floating, focusHistoryID, x, y, w, h }] }`.
- **Снимок:** `grim [-c] [-o "$MON_NAME"] /tmp/devx-shot-freeze.png` (`-c` добавляется, если `includeCursor == true`).
- **Запуск UI:** `exec quickshell -p "$HOME/.config/quickshell/screenshot.qml"`.

### 3.2. `scripts/.config/scripts/screenshot_action.py` (283 строки)

- **CLI-флаги:** `--action {capture,edit,ocr,color,cleanup}` (required), `--x`, `--y`, `--w`, `--h` (float, default `0`), `--hex` (str, default `""`).
- **Env-переменные** (передаются из `quickshell/.config/quickshell/components/Screenshot/ScreenshotOverlay.qml:361-365`):
  - `DEVX_SHOT_NOTIFY` (дефолт `"1"`): `0` отключает `notify-send -a DevX-Screenshot`.
  - `DEVX_SHOT_SOUND` (дефолт `"0"`): `1` проигрывает `camera-shutter.oga` или `screen-capture.oga` через `paplay` → `pw-play`.
  - `DEVX_SHOT_COPY` (дефолт `"1"`): копирование PNG в буфер через `wl-copy --type image/png`.
  - `DEVX_SHOT_SAVE` (дефолт `"1"`): сохранение в `Screenshots/Screenshot_YYYY-MM-DD_HH-MM-SS.png` (из `XDG_PICTURES_DIR` в `~/.config/user-dirs.dirs`, fallback `~/Pictures/Screenshots`).
  - `DEVX_SHOT_CURSOR`: передаётся из `ScreenshotOverlay.qml:363`, но внутри `screenshot_action.py` **не** читается (курсор управляется `devx-screenshot.sh` через `screenshot.json`).
- **Поведение действий:**
  - `cleanup`: удаляет `/tmp/devx-shot-freeze.png` и `/tmp/devx-shot-meta.json`.
  - `color`: копирует `--hex` через `wl-copy` (валидация формата HEX отсутствует), шлёт уведомление, вызывает `cleanup()`.
  - `capture`: кроп, при `want_save=false` пишет во временный `/tmp/devx-shot-<pid>.png` и удаляет его после копирования и уведомления.
  - `edit`: принудительно выставляет `want_save=true`, запускает `satty --filename <path> --output-filename <path>` → fallback `swappy -f <path> -o <path>`.
  - `ocr`: кропает в `/tmp/devx-ocr-<pid>.png`, вызывает `cleanup()`, запускает `tesseract` с `rus+eng` (если в `--list-langs` нет `rus`, fallback на `eng`), удаляет `tmp_ocr` (без `try/finally`!), копирует текст, в уведомлении обрезает превью до 120 символов.
- **4-уровневый fallback `crop_image` (`screenshot_action.py:141-166`):** `PIL.Image` → `magick` → `ffmpeg` → `pure_python_crop_png` (`zlib` + `struct`, поддерживает только 8-bit RGB/RGBA, `color_type` 2 или 6, все 5 PNG-фильтров; palette/grayscale/16-bit/interlaced выбрасывают `ValueError`).

### 3.3. `scripts/.local/bin/devx-wall` (160 строк)

- **Вход:** `$1` (`WALL`). Если пустой или файл не существует — `exit 1`.
- **Подготовка:** создаёт `~/.config/kitty`, `~/.config/fuzzel`, `~/.cache`, `~/.cache/devx-wall-thumbs`; пишет путь в `~/.cache/devx-current-wall`.
- **Видеорасширения (`devx-wall:20`):** `mp4`, `mkv`, `webm`, `mov`, `m4v`.
- **Кэш-ключ для видео (`devx-wall:43`):** `md5(f"{p}:{st.st_mtime_ns}:{st.st_size}".encode()).hexdigest()` → `~/.cache/devx-wall-thumbs/{hash}.webp`. Если превью нет — извлекает кадр `ffmpeg -y -ss 00:00:01 -i "$WALL" -vframes 1 ~/.cache/devx-current-wall.webp` (edge case: для видео короче 1 сек кадр может не создаться). При переключении обратно на картинку старый `~/.cache/devx-current-wall.webp` **не** удаляется. Создаёт симлинк `~/.cache/devx-current-wall.img -> "$STATIC_IMG"`.
- **Все 9 env-переменных `DEVX_*`:**

| Переменная | Дефолт | Назначение |
|---|---|---|
| `DEVX_TRANSITION_TYPE` | `grow` | `--transition-type` для `awww`/`swww` |
| `DEVX_TRANSITION_POS` | `0.5,0.5` | `--transition-pos` для `awww`/`swww` |
| `DEVX_MONITOR` | *(пусто)* | `-o <mon>` для `awww`/`swww`, `TARGET_MON` для `mpvpaper` (дефолт `ALL`), монитор в `hyprpaper.conf` |
| `DEVX_MATUGEN_TYPE` | `scheme-tonal-spot` | `-t <scheme>` для `matugen` |
| `DEVX_MATUGEN_MODE` | `dark` | `-m <mode>` для `matugen` |
| `DEVX_ACCENT_HEX` | *(пусто)* | Включает ветку `matugen color hex "$ACCENT_HEX" -t "$SCHEME" -m "$MODE"` |
| `DEVX_ONLY_MATUGEN` | `0` | При `1` пропускает смену обоев и выполняет только `matugen` + reload + `SIGUSR1` |
| `DEVX_SKIP_MATUGEN` | `0` | При `1` пропускает запуск `matugen` |
| `DEVX_MONOCHROME` | `0` | При `1` запускает `matugen color hex "#808080" -t "scheme-monochrome" -m "$MODE"` |

- **Демоны обоев (при `DEVX_ONLY_MATUGEN != 1`):**
  - Видео + `mpvpaper`: останавливает `awww-daemon`, `swww-daemon`, `swaybg`, `hyprpaper`, старый `mpvpaper`; запускает `mpvpaper` с `no-audio --loop-file=inf --loop-playlist=inf --panscan=1.0 --keepaspect=yes --video-unscaled=no --no-osc --no-osd-bar --no-input-default-bindings --background=color --background-color=#000000 --hwdec=auto-safe`.
  - Статика/GIF: приоритет `awww` → `swww` → `swaybg` → `hyprpaper` (с остановкой конкурентов).
- **Matugen (3 ветки, без явного `-c`):** `DEVX_MONOCHROME=1` → `DEVX_ACCENT_HEX` → `matugen image "$STATIC_IMG" --source-color-index 0 -t "$SCHEME" -m "$MODE"`.
- **Post-actions (`devx-wall:152-160`):** `hyprctl reload`; если `~/.cache/devx-on-battery` равен `1`, отключает `decoration:blur:enabled` и `decoration:shadow:enabled`; шлёт `pkill -USR1 -x kitty` и `pkill -USR1 -x cava`.

### 3.4. `scripts/.local/bin/fflogo-apply` (58 строк)

- **Аргументы:** `<image_path> [--no-fetch]`.
- **Логика:** для `.gif` копирует в `~/.config/fastfetch/logo.gif`, конвертирует первый кадр в `logo.png` (`magick "$SRC[0]"` → `ffmpeg -vframes 1` → `cp`), пишет `anim\n` в `.mode`. Для прочих форматов конвертирует/копирует в `logo.png`, пишет `static\n` в `.mode`.
- **Патч конфига:** через `python3` меняет первое вхождение `"source"` в `~/.config/fastfetch/config.jsonc` на `"~/.config/fastfetch/logo.png"`.
- **Финал:** если не передан `--no-fetch`, запускает `fastfetch`.

### 3.5. `scripts/.local/bin/ffpick` (16 строк)

- Toggle-обёртка для `~/.config/quickshell/components/Fastfetch/LogoPicker.qml`: если найден `pgrep -f "quickshell.*LogoPicker\.qml"`, убивает его через `pkill -f`, иначе запускает `exec quickshell -p "$LOGO_PICKER"`.

### 3.6. `scripts/.local/bin/qedit` (46 строк)

- **Бинарник:** `qs` → fallback `quickshell`.
- **Без аргументов:** `exec "$QS_BIN" ipc call editor toggle`.
- **С аргументом:** разбирает хвост `:([0-9]+)` только если буквальный путь с двоеточием не существует; разворачивает лидирующий `~`; нормализует через `realpath -m`; вызывает `editor openAt "$ABS_PATH" "$LINE"` или `editor open "$ABS_PATH"`.

### 3.7. `scripts/.local/bin/qstudio` (88 строк)

- **Бинарник:** `qs` → fallback `quickshell`.
- **Без аргументов:** `exec "$QS_BIN" ipc call studio toggleDock`.
- **Флаги:** `-h|--help`, `-s|--studio <StudioId> [file]`, а также 7 шорткатов:

| Флаг | `StudioId` |
|---|---|
| `--data [file]` | `DataGrid` |
| `--schema [file]` | `SchemaEditor` |
| `--archive [file]` | `ArchiveStudio` |
| `--logic [file]` | `LogicEditor` |
| `--diagram [file]` | `DiagramEditor` |
| `--formula [file]` | `FormulaEditor` |
| `--widget [file]` | `WidgetEditor` |

- Разворачивает `~`, нормализует через `realpath -m`; вызывает `studio openWith "$STUDIO" "$ABS_PATH"` (если указан `STUDIO`) или `studio open "$ABS_PATH"` (авто-роутинг в `StudioRouter.qml`).
