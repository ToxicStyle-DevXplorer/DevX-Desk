# DevX-Desk — Architecture Reference (AI-oriented)

> **Назначение документа:** техническая карта репозитория DevX-Desk с привязкой к реальному коду (`файл:строка`). Используется как единый источник правды при модификации конфигов, скриптов и QML-интерфейса.
> **Правило путей:** расположение в репозитории указывается от корня репо (`quickshell/.config/quickshell/...`); runtime-пути и команды запуска — через `~/.config/...`, `~/.local/bin/...`, `~/.cache/...`, `/tmp/...`.

---

## 0. Критичные инварианты и частые ловушки (AI Traps)

1. **Не редактируй автогенерируемые файлы из `output_path` Matugen.** Правь исходные шаблоны в `matugen/.config/matugen/templates/`. Ручные правки допустимы только в файлах вне `output_path` (например `kitty/.config/kitty/kitty.conf`, `gtk/.config/gtk-3.0/gtk.css`, `gtk/.config/gtk-4.0/gtk.css`). Список всех 10 `output_path` — в разделе 2.
2. **Прямые симлинки директорий (`DIR_MAP`).** `install.sh:331-344` линкует 12 каталогов целиком (не пофайлово). Это предотвращает ситуацию, когда оставшийся дефолтный `~/.config/hypr/hyprland.conf` перекроет `hyprland.lua`. Бинарники в `scripts/.local/bin/` линкуются поштучно (`install.sh:353-360`), чтобы не затирать пользовательский `~/.local/bin`.
3. **Точное имя `blueteeth` (не «исправлять» на `bluetooth`).** Оно прошито сквозным контрактом:
   - каталог и файл UI: `quickshell/.config/quickshell/components/Blueteeth/Blueteeth.qml`;
   - Python-бэкенд: `quickshell/.config/quickshell/scripts/blueteeth_helper.py`;
   - IPC target: `blueteeth` (`quickshell/.config/quickshell/shell.qml:244`);
   - layer namespace: `devx-blueteeth` (`quickshell/.config/quickshell/components/Blueteeth/Blueteeth.qml:447`, `hypr/.config/hypr/hyprland.lua:287`);
   - хоткей: `Super + B` (`hypr/.config/hypr/hyprland.lua:148`).
4. **Регистр подпапок в `quickshell/.config/quickshell/components/`.** Ровно 22 подпапки: **20 в PascalCase** (`Bar`, `Blueteeth`, `Clipboard`, `CodeEditor`, `ControlCenter`, `Fastfetch`, `FileManager`, `Launcher`, `LockScreen`, `Overview`, `Player`, `Power`, `Screenshot`, `Settings`, `Shared`, `Studios`, `Telemetry`, `Wallpaper`, `Widgets`, `YouTube`) и **2 в lowercase** (`island`, `shortcuts`). На чувствительных к регистру ФС перепутанный регистр ломает загрузку модулей.
5. **Легаси-путь `~/.cache/wal/devx-browser.css`.** Имя каталога `wal` осталось от pywal, но реально файл генерирует `matugen` (`matugen/.config/matugen/config.toml:36-39`, шаблон `browser-userChrome.css`).
6. **Layer Namespaces с тремя разными префиксами.** В `hypr/.config/hypr/hyprland.lua:285-290` правило `quickshell-blur` матчит ровно **9** namespace: `quickshell-launcher`, `quickshell-clipboard`, `devx-filemanager`, `devx-codeeditor`, `devx-studio`, `devx-studio-dock`, `devx-settings`, `devx-youtube`, `devx-blueteeth`. Отдельно с двоеточием заданы два легаси-правила, унаследованные от чужих конфигов `end-4` (`hypr/.config/hypr/hyprland.lua:311-320`): `quickshell:sidebarRight` (`slide right`) и `quickshell:sidebarLeft` (`slide left`; в текущем QML-коде DevX-Desk эти слои не создаются).
7. **`astro_fetch.py` — это не просто заглушка, а реальный астро-модуль.** `quickshell/.config/quickshell/scripts/astro_fetch.py` читает координаты `latitude`/`longitude` из `~/.config/quickshell/config/settings.json` (дефолт `41.2995, 69.2401`), считает фазу луны по синодическому периоду `29.530588853`, приблизительные восход/заход луны и скачивает изображения из API NASA (`https://svs.gsfc.nasa.gov/api/dialamoon/...`), кэшируя их в `~/.cache/quickshell/astro/{astro.json,moon.jpg,sun.jpg}`.
8. **`bridge.py` — это оффлайн-тест, а не HTTP/IPC-мост.** `quickshell/.config/quickshell/scripts/bridge.py:1` содержит оффлайн-интеграционные тесты для `yt_helper.py` с временным `ThreadingHTTPServer(("127.0.0.1", 0), Handler)`. Никакой рантайм-сервис или QML-компонент к нему не подключается.
9. **Разделение JSON-файлов между `quickshell/.config/quickshell/config/` и корнем `quickshell/.config/quickshell/`.** В `config/` лежат `colors.json`, `editor_state.json`, `formula_library.json`, `settings.json`, `studio_state.json`. В корне `quickshell/` лежат `devx-ui.json`, `devx-power.json`, `filemanager_state.json`, `music_state.json`, `island.json`, `reminders.json`, `screenshot.json`, `shortcuts.json`, `ui_style.json`, `widgets.json`, `denpa-anime.json`, `denpa-anime.example.json`, `denpa-jellyfin.json`, `github_user.txt`; внутри подпапок компонентов дополнительно лежат `components/Clipboard/clipboard_state.json` и `components/Launcher/launcher_state.json`.
10. **`fastfetch/.config/fastfetch/.mode` записывается `fflogo-apply`, но `config.jsonc` всегда указывает на `logo.png`.** `scripts/.local/bin/fflogo-apply:30,41` пишет `anim` или `static` в `.mode`, а строки `45-54` перезаписывают `"source"` в `config.jsonc` на `"~/.config/fastfetch/logo.png"`. По grep по всему репозиторию (`.sh`, `.qml`, `.py`, конфиги) ни один файл не читает `.mode` или `logo.gif` — оба артефакта только записываются `fflogo-apply`. При следующем запуске `matugen` шаблон `matugen/.config/matugen/templates/fastfetch.jsonc` перезаписывает весь `~/.config/fastfetch/config.jsonc` (`matugen/.config/matugen/config.toml:41-43`).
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
| **Python** | Python 3 (пакеты из pacman: `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`; модуль `graphql` — пакет `python-graphql-core` или `graphql-core` — импортируется в оффлайн-тестах `bridge.py:7` и в текущем окружении не установлен) | `install.sh:91`, `quickshell/.config/quickshell/scripts/bridge.py:7` |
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
  - `wallpapers/Pictures/LiveWallpapers` → `Pictures/LiveWallpapers`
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
  - База и Python: `base-devel`, `git`, `curl`, `jq`, `socat`, `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus` (пакет `python-graphql-core` или `graphql-core` для модуля `graphql`, импортируемого в оффлайн-тестах `bridge.py:7`, в `PACMAN_PKGS` не включён и в текущем окружении не установлен).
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
- Из 10 `output_path` Matugen только 2 указаны в `.gitignore` (`colors.lua` и `fuzzel.ini`), остальные 7 внутри репо **отслеживаются в git** (подтверждено `git ls-files`): `quickshell/.config/quickshell/config/colors.json`, `kitty/.config/kitty/colors-matugen.conf`, `btop/.config/btop/themes/devx.theme`, `cava/.config/cava/themes/devx`, `gtk/.config/gtk-3.0/colors.css`, `gtk/.config/gtk-4.0/colors.css` и `fastfetch/.config/fastfetch/config.jsonc` (`tracked`).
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
| `[templates.fastfetch]` | `fastfetch.jsonc` | `~/.config/fastfetch/config.jsonc` | *(нет)* | Нет (tracked) |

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
- **`fastfetch/`:** `config.jsonc` (`logo.type = "kitty"`, `logo.source = "~/.config/fastfetch/logo.png"`, `logo.width = 28`, секции `SYSTEM` / `ENVIRONMENT` / `HARDWARE`), `.mode`, `logo.png`, `logo.gif`, `logos/anime.gif`, `logos/anime_girl.png`. При запуске `fflogo-apply` обновляет `logo.png` (и `logo.gif` для GIF), пишет `anim` или `static` в `.mode` и патчит `"source"` в `config.jsonc` на `"~/.config/fastfetch/logo.png"`, причём `.mode` и `logo.gif` ни одним скриптом/QML/конфигом в репозитории не читаются.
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
  - `DEVX_SHOT_SAVE` (дефолт `"1"`): сохранение в `Screenshots/Screenshot_YYYY-MM-DD_HH-MM-SS.png` (из `XDG_PICTURES_DIR` в `~/.config/user-dirs.dirs`, fallback `~/Pictures/Screenshots`); `get_screenshots_dir()` (`screenshot_action.py:183`) всегда выполняет `os.makedirs(out_dir, exist_ok=True)`.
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
  - Статика/GIF: приоритет `awww` → `swww` → `swaybg` → `hyprpaper` (с остановкой конкурентов); для `awww`/`swww` передаются одинаковые флаги `--resize crop --fill-color 000000 --transition-type "$TRANSITION" --transition-pos "$POS" --transition-duration 0.7 --transition-fps 60`, а если ни один демон обоев не найден, скрипт молча пропускает смену фона (без ошибки и fallback) и переходит к `matugen`.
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
- **С аргументом:** разбирает хвост `:([0-9]+)` только если буквальный путь с двоеточием не существует (нечисловой `:LINE` остаётся частью пути `RAW` и передаётся в `editor open` целиком); разворачивает лидирующий `~`; нормализует через `realpath -m`; вызывает `editor openAt "$ABS_PATH" "$LINE"` или `editor open "$ABS_PATH"`, а при незапущенном `quickshell` не стартует его и просто пробрасывает ненулевой код выхода `qs`/`quickshell ipc call`.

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

- Разворачивает `~`, нормализует через `realpath -m`; вызывает `studio openWith "$STUDIO" "$ABS_PATH"` (если указан `STUDIO`) или `studio open "$ABS_PATH"` (авто-роутинг в `StudioRouter.qml`). При `-s` без файла передаёт пустую строку `""` вторым аргументом, неизвестный `StudioId` и несуществующий файл скрипт не валидирует — передаёт их как есть в IPC (`realpath -m` не требует существования пути).

---

## 4. `quickshell/` — точки входа, `config/`, `pam/` и корневые JSON/TXT

### 4.1. Точки входа QML

#### `quickshell/.config/quickshell/shell.qml` (376 строк)
Основной `ShellRoot` рабочего окружения:
- **Предзагруженные компоненты (активны всегда):**
  - `DesktopWidgets { id: desktopWidgets }`
  - `Bar {}`
  - `MainIsland {}`
  - `ShortcutsDock {}`
  - `ControlCenter {}` (в закрытом состоянии `visible=false`, предзагружен для мгновенного открытия без фриза на компиляции 9 QML-файлов)
  - `Settings { id: settingsWin }` (в закрытом состоянии `visible=false`, предзагружен для `Super+S` — 10523 строки QML)
  - Через `Loader { active: true; source: Qt.resolvedUrl(...) }` (для безопасного hot-reload):
    - `codeEditorLoader` → `components/CodeEditor/CodeEditorOverlay.qml`
    - `studioShellLoader` → `components/Studios/StudioShell.qml`
    - `studioDockLoader` → `components/Studios/StudioDock.qml`
- **Ленивые оверлеи (`Loader { active: false }` + unload-таймер):**
  - `fileManagerLoader` (`FileManager {}`, `fmUnloadTimer: 550ms`, не выгружается, пока `EditorService.openedFromFileManager && EditorService.visible` или `StudioRouter.visible && StudioRouter.navStack.length > 0`)
  - `playerLoader` (`MusicPlayer {}`, `playerUnloadTimer: 600ms`, не выгружается при `hasActiveAudio`)
  - `youtubeLoader` (`YouTubeOverlay {}`, `ytUnloadTimer: 550ms`)
  - `blueteethLoader` (`Blueteeth {}`, `btUnloadTimer: 550ms`)
  - `overviewLoader` (`WorkspaceOverview {}`, `ovUnloadTimer: 450ms`, привязан к `SystemState.overviewOpen`)
  - `wallpaperLoader` (`WallpaperPicker {}`, `wallUnloadTimer: 450ms`, привязан к `SystemState.wallpaperPickerOpen`)
  - `dashLoader` (`Dashboard {}`, `dashUnloadTimer: 450ms`, привязан к `SystemState.dashboardOpen`)
  - `powerLoader` (`PowerMenu {}`, `powerUnloadTimer: 450ms`, не выгружается при `hasBackgroundJob`: `timerRunning || watcherArmed || isGraceActive`)
- **IPC-обработчики в `shell.qml`:**
  - `filemanager`: `toggle()`
  - `player`: `toggle()`, `open()`, `playPause()`, `next()`, `prev()`, `playFile(path)`
  - `settings`: `toggle()`, `power()`, `powerAction(action)`, `setStyle(id)`, `tab(name)`, `perf(on)`
  - `youtube`: `toggle()`, `open()`, `close()`
  - `blueteeth`: `toggle()`, `open()`, `close()`
  *(Остальные IPC объявлены в сервисах: `devx` в `SystemState.qml`, `editor` в `EditorService.qml`, `studio` в `StudioRouter.qml`.)*
- **Связи (`Connections`):**
  - `StudioRouter`: `onReturnToFileManagerRequested(dirPath, filePath)` (восстанавливает `FileManager`), `onToggleWidgetsEditModeRequested()` (переключает `desktopWidgets.editMode` и сохраняет).
  - `EditorService`: `onRequestFileManagerCheckForToggle()` (морф-переход из `FileManager` в редактор, если выбран не-каталог), `onReturnToFileManagerRequested(dirPath, filePath)`.

#### `quickshell/.config/quickshell/lock.qml` (92 строки)
Отдельный `ShellRoot` блокировки экрана (`WlSessionLock`):
- `settings.watchFiles: false` (отключён hot-reload, чтобы правки файлов не пересоздавали `WlSessionLock`).
- `PamContext`: `config: "lock"`, `configDirectory: Quickshell.shellPath("pam")`.
- Объект `gate`: `buffer`, `errorMsg`, `fail`, `leaving`, `busy`, `submit()`. При `PamResult.Success` ждёт `unlockT` (`470ms`) и снимает `lock.locked = false`; при `onSecureChanged: if (!secure) Qt.quit()`.
- Отслеживает раскладку (`EN` / `RU` / первые 2 символа) через стартовый `Process` (`hyprctl devices -j` / `jq`, fallback `awk`) и `Hyprland.onRawEvent` (`activelayout`).
- `LockSurface`: прокидывает `onPowerActionRequested` (`suspend`, `reboot`, `poweroff`) → `systemctl`.

#### `quickshell/.config/quickshell/screenshot.qml` (27 строк)
Отдельный `ShellRoot` для скриншотера:
- `PanelWindow` на `WlrLayer.Overlay`, namespace `devx-screenshot`, `WlrKeyboardFocus.Exclusive`, `ExclusionMode.Ignore`, прозрачный фон, якоря на все 4 стороны.
- Внутри `ScreenshotOverlay { anchors.fill: parent; onRequestQuit: Qt.quit() }`.

### 4.2. `pam/`

- **`quickshell/.config/quickshell/pam/lock` (5 строк, `tracked`):**
  ```
  #%PAM-1.0
  auth    required                    pam_faillock.so     preauth
  auth    [success=1 default=bad]     pam_unix.so         nullok
  auth    [default=die]               pam_faillock.so     authfail
  auth    required                    pam_faillock.so     authsucc
  ```
  Используется исключительно из `lock.qml:32-33` (аутентификация с защитой `pam_faillock`).

### 4.3. Файлы в `quickshell/.config/quickshell/config/`

| Файл | Размер | Git-статус | Ключи верхнего уровня | Владелец / назначение |
|---|---|---|---|---|
| `colors.json` | 249 B | `tracked` | `bgBase`, `bgCard`, `bgElevated`, `borderDefault`, `borderActive`, `textPrimary`, `textSecondary`, `accentPrimary`, `matrixOff` | Генерируется Matugen (`matugen/.config/matugen/templates/devx-colors.json`, `matugen/.config/matugen/config.toml:4-5`); читается с `watchChanges: true` в `theme/Theme.qml` |
| `editor_state.json` | 2969 B | `tracked` | `stylePreset`, `syntaxTheme`, `fontFamily`, `fontSize`, `tabWidth`, `wordWrap`, `sizeMode`, `recentFiles` | `services/EditorService.qml` (состояние встроенного редактора кода) |
| `formula_library.json` | 481 B | `tracked` | `history`, `favorites` | `FormulaEditor` (`components/Studios/FormulaEditor/`) — история и избранные формулы LaTeX/Typst |
| `settings.json` | 200 B | `tracked` | `city`, `latitude`, `longitude`, `wallpaperDir`, `timeFormat24h`, `autoPowerSaveOnBattery`, `nightLightTemp` | `services/SystemState.qml`, `scripts/settings_manager.py`, `scripts/astro_fetch.py` (дефолт: Tashkent, `41.2995, 69.2401`, `nightLightTemp: 4200`) |
| `studio_state.json` | 2060 B | `tracked` | `sizeMode`, `recentByStudio` | `services/StudioRouter.qml` (размер окна студий и список последних файлов по каждому `StudioId`, до 10 на студию) |

### 4.4. Корневые `*.json` и `*.txt` в `quickshell/.config/quickshell/`

| Файл | Размер | Git-статус | Тип / ключи верхнего уровня | Владелец / примечания |
|---|---|---|---|---|
| `denpa-anime.example.json` | 253 B | `tracked` | dict: `12345` | Пример локальной БД прогресса/настроек аниме для YouTube/Denpa-модуля |
| `denpa-anime.json` | 2 B | `tracked` | dict: *(пусто `{}`)* | Рабочие данные аниме-модуля (права `600`) |
| `denpa-jellyfin.json` | 84 B | `tracked` | dict: `url`, `apiKey` | Подключение к Jellyfin (права `600`; **не** копировать значения ключей в документацию) |
| `devx-power.json` | 365 B | `untracked` | dict: `idleEnabled`, `screenOffSec`, `lockSec`, `suspendSec`, `respectInhibit`, `adaptiveIdle`, `nightFrom`, `nightTo`, `nightScreenOffSec`, `keepAwake`, `keepAwakeUntil`, `confirmSec`, `cmdScreenOff`, `cmdScreenOn`, `cmdLock`, `wifiStopMinutes`, `torrentHoldSec` | Настройки питания / `PowerMenu` |
| `devx-ui.json` | 1137 B | `tracked` | dict: `stylePreset`, `lockStyle`, `colorMode`, `autoDarkFrom`, `autoDarkTo`, `accentMode`, `customAccent`, `dynamicColor`, `radiusOverride`, `opacityOverride`, `fontScale`, `density`, `iconStyle`, `selStyle`, `switchStyle`, `fontOverride`, `winScale`, `solidSurfaces`, `animProfile`, `animSpeed`, `overshootMul`, `reduceMotion`, `animWindow`, `animTabs`, `animHover`, `tabAnimOverride`, `perfMode`, `lazyPages`, `showFps`, `idleEnabled`, `screenOffSec`, `lockSec`, `suspendSec`, `respectInhibit`, `adaptiveIdle`, `nightFrom`, `nightTo`, `nightScreenOffSec`, `keepAwake`, `keepAwakeUntil`, `confirmSec`, `schedAction`, `schedMode`, `schedMinutes`, `schedAtH`, `schedAtM`, `schedTarget`, `schedStart`, `cmdScreenOff`, `cmdScreenOn`, `cmdLock`, `dockLaunchAnim`, `dockAnimStatic`, `dockHoverMode`, `dockIconSize`, `dockAutoHide`, `dockTransparency`, `hiddenWindowControlsClasses` | Главный конфиг оформления и поведения UI: читается `theme/Theme.qml` (`watchChanges: true`), пишется `components/Settings/` и `ShortcutsDock` |
| `filemanager_state.json` | 2254 B | `untracked` | dict: `currentPath`, `showHidden`, `gridView`, `sortBy`, `activeTabIndex`, `tabs` | Состояние `FileManager` |
| `github_user.txt` | 22 B | `tracked` *(несмотря на `.gitignore`)* | plain text (`ToxicStyle-DevXplorer`) | Никнейм GitHub для виджетов/телеметрии |
| `island.json` | 842 B | `tracked` | dict: `devx`, `weather`, `network`, `system` | Конфиг Dynamic Island (`services/Config.qml`) |
| `music_state.json` | 1577 B | `untracked` | dict: `musicDirs`, `cavaMode`, `cavaGain`, `cavaBgOpacity`, `carrierMode`, `lyricMode`, `lyricFontScale`, `volume`, `muted`, `shuffle`, `loopMode`, `playbackSpeed`, `pitchLock`, `reverbOn`, `gridView`, `shakeEnabled`, `safeImpactFlash`, `stopAudioOnClose`, `favoritesMap`, `recentPaths`, `playlists`, `trackOffsets`, `trackSources`, `lastTrackPath` | Состояние `MusicPlayer` |
| `reminders.json` | 3 B | `tracked` *(несмотря на `.gitignore`)* | list: `[]` | Список напоминаний (Dynamic Island / виджеты) |
| `screenshot.json` | 399 B | `tracked` | dict: `defaultMode`, `followSystemStyle`, `followSystemMotion`, `backdropDim`, `showCrosshair`, `showLoupe`, `showDimensionBadge`, `showShortcutHints`, `dockPosition`, `captureFlash`, `copyToClipboard`, `saveToFile`, `includeCursor`, `playShutterSound`, `showNotification` | `components/Screenshot/ScreenshotOverlay.qml` и `scripts/.config/scripts/devx-screenshot.sh` (читает `includeCursor`) |
| `screentime.json` | 146 B | `untracked` | dict: `date`, `last_ts`, `apps` | Учёт экранного времени по приложениям |
| `shortcuts.json` | 2461 B | `tracked` | dict: `pinned` | Закреплённые элементы `ShortcutsDock` |
| `ui_style.json` | 335 B | `tracked` | dict: `styleId`, `animCurveMode`, `animSpeedScale`, `radiusScale`, `perfMode`, `accentMode`, `customAccent`, `glassOpacityOverride`, `reduceMotion`, `screenOffMinutes`, `autoLockBeforeOff`, `lockDelaySeconds`, `autoSuspendMinutes` | Легаси/доп. конфиг стиля UI и автовыключения |
| `widgets.json` | 2005 B | `tracked` | dict: `editMode`, `widgets` | Расположение и список виджетов `DesktopWidgets` |

---

## 5. `quickshell/` — `theme/` и `services/`

### 5.1. `theme/` (`qmldir`, `Theme.qml` — 360 строк)

Синглтон `Theme` (`pragma Singleton`), зарегистрирован в `theme/qmldir` (`singleton Theme 1.0 Theme.qml`).

- **Базовая палитра Matugen (`colors.json`):** `bgBase`, `bgCard`, `bgElevated`, `borderDefault`, `borderActive`, `textPrimary`, `textSecondary`, `accentPrimary`, `matrixOff` — все с `ColorAnimation { duration: root.animNormal }` (`260ms`). Базовые шрифты: `fontDisplay = fontMono = "JetBrainsMono Nerd Font"`, `radiusOuter = 18`, `radiusInner = 12`, `animFast = 160`.
- **Hot-reload:**
  - `colorsFile`: `FileView` на `~/.config/quickshell/config/colors.json`, `watchChanges: true`, дебаунс `reloadDebounce` (`60ms`).
  - `uiCfgFile`: `FileView` на `~/.config/quickshell/devx-ui.json`, `watchChanges: true`, дебаунс `uiCfgDebounce` (`40ms`).
  - `hourSyncTimer`: `interval: 60000ms`, работает только при `uiColorMode === "auto"`, обновляет `_nowHour`.
- **Все 12 пресетов ОС (`_stylePresets`, `Theme.qml:71-108`):**

| `#` | `id` | `accent` | `r` | `op` | `font` | `icon` | `sel` | `sw` | `anim` | `border` | `dyn` |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `system` | *(из `colors.json`)* | `0.48` | `0.95` | `sans-serif` | `manga` | `manga` | `manga` | `manga` | `1` | `false` |
| 2 | `oneui` | `#3e91ff` | `1.0` | `0.96` | `SamsungOne` | `circle` | `tint` | `oneui` | `oneui` | `0` | `false` |
| 3 | `material` | `#6750a4` | `1.2` | `0.97` | `Google Sans` | `plain` | `fill` | `m3` | `m3` | `0` | `true` |
| 4 | `coloros` | `#1cb36b` | `1.1` | `0.95` | `OPPO Sans` | `squircle` | `tint` | `oneui` | `coloros` | `0` | `false` |
| 5 | `hyperos` | `#3482ff` | `1.05` | `0.95` | `MiSans` | `squircle` | `fill` | `ios` | `hyperos` | `0` | `false` |
| 6 | `ios` | `#0a84ff` | `1.1` | `0.80` | `SF Pro Display` | `squircle` | `fill` | `ios` | `ios` | `1` | `false` |
| 7 | `nothing` | `#d71921` | `0.7` | `1.0` | `Space Grotesk` | `plain` | `outline` | `m3` | `minimal` | `1` | `false` |
| 8 | `fluent` | `#4cc2ff` | `0.32` | `0.93` | `Segoe UI Variable Text` | `plain` | `indicator` | `fluent` | `fluent` | `1` | `false` |
| 9 | `macos` | `#0a84ff` | `0.55` | `0.86` | `SF Pro Text` | `squircle` | `fill` | `ios` | `macos` | `1` | `false` |
| 10 | `gnome` | `#3584e4` | `0.55` | `1.0` | `Adwaita Sans` | `plain` | `tint` | `ios` | `gnome` | `0` | `false` |
| 11 | `kde` | `#3daee9` | `0.25` | `0.96` | `Noto Sans` | `plain` | `fill` | `fluent` | `kde` | `1` | `false` |
| 12 | `lite` | `#22c55e` | `0.35` | `1.0` | `sans-serif` | `square` | `tint` | `fluent` | `off` | `1` | `false` |

- **13 профилей анимации (`_animProfiles`, `Theme.qml:110-124`):** `manga`, `oneui`, `m3`, `coloros`, `hyperos`, `ios`, `fluent`, `macos`, `gnome`, `kde`, `playful`, `minimal`, `off`.
- **Дополнительно:** семантические цвета (`uiDanger`, `uiSuccess`, `uiWarning`, `uiInfo`), `uiLockStyle` (дефолт `"editorial"`), `uiHiddenWindowControlsClasses` + `isWindowControlsHidden(winClass, winTitle)`, хелперы `uiRad(base)` и `uiDur(ms)`.

### 5.2. `services/` (`qmldir` — 10 синглтонов)

| Синглтон | Строк | IPC | Внешние команды / файлы | Ключевая роль |
|---|---|---|---|---|
| `AudioService.qml` | 211 | — | `wpctl`, `pactl`, `brightnessctl` | Управление громкостью, mute, списком audio sinks и яркостью (с дебаунсом и `pactl` event-watcher) |
| `BatteryService.qml` | 192 | — | `powerprofilesctl`, `hyprctl`, `pkexec`, `/sys/class/power_supply/*`, `~/.cache/devx-on-battery` | Заряд/статус батареи, профили питания, порог заряда, запись флага `~/.cache/devx-on-battery` (`1`/`0`), сигнал `hwOsdRequested(...)` |
| `Config.qml` | 149 | — | `~/.config/quickshell/island.json` | Конфиг для `MainIsland` (`services/Config.qml:12-38`). Ключи: `devx` (`repos` → `devRepos`, `watchPorts` → `devWatchPorts`, `tunnelPort` → `devTunnelPort`), `weather` (`lat` → `weatherLat`, `lon` → `weatherLon`, `city` → `weatherCity`, `defaultProvider` → `weatherDefaultProvider`: `0` Open-Meteo, `1` wttr.in, `2` ECMWF-HiRes), `network` (`httpProxyHost`, `httpProxyPort`, `socksProxyHost`, `socksProxyPort`, `fallbackCountry`, `portalCheckUrl`, `hotspotSsid`, `hotspotDefaultPass`, `enterpriseSsidKeywords`), `system` (`batteryConservationThreshold`: дефолт `75`, clamp `50–100`; `batteryLowAlertPercent`: дефолт `25`, clamp `5–50`) |
| `EditorService.qml` | 954 | `target: "editor"` (`toggle`, `open`, `openAt`, `cycleSize`, `setMode`, `close`) | `~/.config/quickshell/config/editor_state.json`, `pkexec tee` (для read-only) | Мульти-вкладочный буфер кода (`maxFileBytes: 1572864` / 1.5 MB), бинарный фильтр `_binaryExts`, атомарное сохранение, self-reload guard, `stylePreset` (`devx\|oled\|hud\|glass\|soft`), `syntaxTheme`, `fontFamily` (`JetBrainsMono Nerd Font`), `fontSize: 13`, `tabWidth: 4`, морф-переходы с `FileManager` |
| `NetworkService.qml` | 296 | — | `nmcli`, `bluetoothctl`, `/proc/net/dev`, `/sys/class/net/` | Сеть (Wi-Fi/Ethernet), скорости rx/tx, статус Bluetooth, сигнал `hwOsdRequested(...)` |
| `NotifService.qml` | 172 | — | `Quickshell.Services.Notifications` (`NotificationServer`, `NotifService.qml:42-48`) | DBus-сервер уведомлений (`bodySupported: true`, `bodyMarkupSupported: false`, `actionsSupported: true`, `inlineReplySupported: true`, `imageSupported: true`); модели `history` (лимит `25`, строки `82-84`) и `popups` (лимит `4`, строки `104-109`); in-memory флаг `dndEnabled` (в файл не сохраняется, `urgency === 2` обходит DND, строки `86-89`); `_liveNotifs` + методы `toggleDnd`, `setDnd`, `sendInlineReply`, `invokeAction`, `removePopupOnly`, `dismissById`, `clearHistory`; таймеров нет |
| `StatsService.qml` | 176 | — | `/proc/stat`, `/proc/meminfo`, `/proc/uptime`, `/sys/class/hwmon/*`, `/sys/class/thermal/*`, `df` | Телеметрия CPU, RAM, температуры, uptime и дисков (таймеры `3000ms` и `60000ms`) |
| `StudioDepsService.qml` | 220 | — | Async probe 21 CLI-утилиты (`sqlite3`, `python3`, `7z`, `7za`, `tar`, `zstd`, `unzip`, `unrar`, `mmdc`, `plantuml`, `dot`, `neato`, `fdp`, `circo`, `typst`, `latex`, `pdflatex`, `dvisvgm`, `rsvg-convert`, `wl-copy`, `file`) | Проверка зависимостей для `DataGrid`/`SchemaEditor`, `ArchiveStudio`, `DiagramEditor`, `FormulaEditor` с graceful degradation |
| `StudioRouter.qml` | 617 | `target: "studio"` (`open`, `openWith`, `toggle`, `toggleDock`, `cycleSize`, `close`) | `~/.config/quickshell/config/studio_state.json`, `scripts/studio_peek.py`, inline `python3` probe для `.json` | Единый диспетчер 7 студий, стек возврата `navStack`, история `recentByStudio` (до 10 файлов), морф-переходы с `FileManager`/`CodeEditor` |
| `SystemState.qml` | 898 | `target: "devx"` (`toggleOverview`, `toggleWall`, `toggleCc`, `toggleDash`, `togglePower`, `toggleBar`, `toggleRecord`, `toggleDnd`, `lock` — вызывается из `hypridle.conf:2` и `hyprland.lua:169`) | `~/.config/quickshell/config/settings.json`, `~/.cache/devx-external-sync.txt`, `$HOME/Videos/Recordings/` (`SystemState.qml:535-536`; строка OSD в `SystemState.qml:526` выводит `"~/VIDEOS/RECORDINGS"` в верхнем регистре), `hyprctl`, `pactl`, `wf-recorder`, `gpu-screen-recorder`, `hyprsunset`, `gammastep` | Глобальное состояние оверлеев (`SystemState.qml:106-112`: `overviewOpen`, `wallpaperPickerOpen`, `controlCenterOpen`, `dashboardOpen`, `powerMenuOpen`, плюс `barVisible`, `locked`), настройки из `settings.json`, авто-DND, запись экрана (`toggleScreenRecord`, `SystemState.qml:522-550`), индикаторы CapsLock/USB/git/screenShare |

#### Полная таблица роутинга `StudioRouter.qml` (`routeOptionsForFile`, строки 118-225)

| Приоритет | Маска / условие | `defaultId` | Доступные `options` |
|---|---|---|---|
| 1 | `.db`, `.sqlite`, `.sqlite3` | `DataGrid` | `DataGrid` (`studio`), `SchemaEditor` (`studio`) |
| 2 | `.csv`, `.tsv` | `DataGrid` | `DataGrid` (`studio`), `CodeEditor` (`editor`, если `size <= 1572864`) |
| 3 | `.zip`, `.tar`, `.tar.gz`, `.tgz`, `.tar.xz`, `.txz`, `.tar.bz2`, `.tbz2`, `.tar.zst`, `.tzst`, `.7z`, `.rar` | `ArchiveStudio` | `ArchiveStudio` (`studio`), `ExtractHere` (`extract_here`) |
| 4 | `.logic.json` | `LogicEditor` | `LogicEditor` (`studio`), `CodeEditor` (`editor`) |
| 5 | `.mmd`, `.mermaid`, `.puml`, `.plantuml`, `.dot`, `.gv` | `DiagramEditor` | `DiagramEditor` (`studio`), `CodeEditor` (`editor`) |
| 6 | `.math.json`, `.tex`, `.typ` | `FormulaEditor` (для `.math.json` или `size <= 4096`), иначе `CodeEditor` | `FormulaEditor` (`studio`), `CodeEditor` (`editor`) |
| 7 | `.widget.json` или `.qml` внутри `/components/widgets/` | `WidgetEditor` (для `.widget.json`), иначе `CodeEditor` | `WidgetEditor` (`studio`), `CodeEditor` (`editor`) |
| 8 | `.json` *(в `open()` / `openSmartFromFileManager()` дополнительно пробируется первые 128 KB на массив dict-ов `[:20]`)* | `CodeEditor` (либо `DataGrid` при `TABULAR`) | `CodeEditor` (`editor`), `DataGrid` (`studio`) |
| 9 | Всё, что проходит `EditorService.isLikelyEditableFile(p, category)` | `CodeEditor` | `CodeEditor` (`editor`) |
| 10 | Прочее | `""` | `[]` |

**7 встроенных студий (`studioDefs`, `StudioRouter.qml:21-29`):** `DataGrid`, `SchemaEditor`, `ArchiveStudio`, `LogicEditor`, `DiagramEditor`, `FormulaEditor`, `WidgetEditor` (плюс виртуальный peer `CodeEditor`).

---

## 6. `quickshell/` — все Python- и Shell-бэкенды

В дереве `quickshell/.config/quickshell/` обнаружен ровно **21** `.py`-файл (`17` в `scripts/`, `4` в `components/`) и **0** `.sh`-файлов (все Shell-скрипты лежат в `scripts/.config/scripts/` и `scripts/.local/bin/`, см. раздел 3).

### 6.1. `components/Clipboard/clip_daemon.py` (281 строка, права `0o755`)
- **Назначение:** фоновый демон истории буфера обмена и CLI-управление ею.
- **Вызывающие:** `hypr/.config/hypr/hyprland.lua:39` (`--watch` при автозапуске), `quickshell/.config/quickshell/components/Clipboard/ClipboardHistory.qml:404,813,847,858,871,883`, `install.sh:400` (`chmod +x`).
- **Флаги CLI (`clip_daemon.py:265-281`):** `--watch`, `--capture-now`, `--ingest-text` (stdin), `--ingest-image` (stdin bytes), `--save-ocr <id> <text> <mode>`, `--pin <id>`, `--delete <id>`, `--clear`.
- **Захват и лимиты (`clip_daemon.py:16-18,44-53,230-255`):** два `wl-paste --watch` (`--type text` и `--type image/png`) плюс разовый `--capture-now` (`wl-paste --list-types`, приоритет `image/png`, затем `--no-newline`). Лимиты: `MAX_ITEMS = 200` (только для незакреплённых; закреплённые не обрезаются), `MAX_TEXT_CHARS = 262144` (256 KB), `MAX_IMAGE_BYTES = 16777216` (16 MB). При вытеснении/удалении PNG-файл с диска удаляется через `Path(p).unlink()`; запись `history.json` атомарна через `.tmp`.
- **Пути:** `~/.local/share/quickshell/clipboard/history.json`, `~/.local/share/quickshell/clipboard/images/`.

### 6.2. `components/Clipboard/ocr_helper.py` (150 строк, права `0o755` в git и на ФС)
- **Назначение:** распознавание текста на изображениях из истории буфера через `tesseract`.
- **Вызывающие:** `quickshell/.config/quickshell/components/Clipboard/ClipboardHistory.qml:799`.
- **Флаги CLI:** `--image`, `--id`, `--mode` (включая ветку `latex`).
- **Пути:** `~/.local/share/quickshell/clipboard/history.json`.
- **Замечание:** `install.sh:396-400` не запускает на нём `chmod +x`, но в git зафиксирован режим `100755`, и QML вызывает его через `python3`. При отсутствии `tesseract` возвращает JSON-ошибку с подсказкой `sudo pacman -S tesseract tesseract-data-eng tesseract-data-rus` (`ocr_helper.py:13-14`).

### 6.3. `components/Launcher/emoji.py` (49 строк, права `0o644`)
- **Назначение:** оффлайн-генератор таблицы эмодзи `EMOJI` внутри `components/Launcher/charms.js` (Unicode `emoji-test.txt` + CLDR `en`/`ru`).
- **Вызывающие:** в рантайме не вызывается; упоминается только в комментарии `components/Launcher/charms.js:50`.
- **Параметры:** позиционный аргумент — максимальная версия Emoji (по умолчанию `17.0`).
- **Сеть:** `https://unicode.org/Public/emoji/latest/emoji-test.txt`, `https://raw.githubusercontent.com/unicode-org/cldr-json/main/cldr-json/`.
- **Замечание:** единственный `.py`-файл в `quickshell/` с правами `0o644` (`100644` в git); в `install.sh` не получает `chmod +x`.

### 6.4. `components/LockScreen/lyrics_sync.py` (326 строк, права `0o755`)
- **Назначение:** демон синхронизированной лирики для экрана блокировки.
- **Вызывающие:** `quickshell/.config/quickshell/components/LockScreen/LockSurface.qml:313` (запуск `python3 -u ... --daemon`), `install.sh:399` (`chmod +x`).
- **Флаги CLI (`lyrics_sync.py:315-322`):** `--daemon` (непрерывный цикл `run_daemon`, опрос `playerctl` раз в `1.6s`/`1.8s`/`2.4s`, вывод JSON только при изменении видимого состояния, `sleep` `0.25s`/`0.8s`); без флагов — одиночный JSON-снимок в stdout.
- **Кэш и сеть:** память `MEM_LYRICS_CACHE` до `64` записей (`lyrics_sync.py:229-230`), диск `/tmp/devx-lyrics-cache/{key}.json` (`lyrics_sync.py:13-14,198`, без TTL и автоочистки); запросы к `https://lrclib.net/api/get?{q}` и `https://lrclib.net/api/search?{q}`.

### 6.5. `scripts/archive_safety.py` (322 строки, права `0o755`)
- **Назначение:** общий модуль защиты от path traversal и небезопасных symlink при чтении/распаковке архивов (`ARCHIVE_EXTS`: `.zip`, `.tar`, `.tar.gz`, `.tgz`, `.tar.xz`, `.txz`, `.tar.bz2`, `.tbz2`, `.tar.zst`, `.tzst`, `.7z`, `.rar`).
- **Вызывающие:** импортируется из `scripts/studio_peek.py:18` и `scripts/studio_archive.py:24`.

### 6.6. `scripts/astro_fetch.py` (152 строки, права `0o755`)
- **Назначение:** расчёт фазы луны (синодический период `29.530588853`), приблизительного восхода/захода и скачивание снимков Солнца/Луны NASA.
- **Вызывающие:** `quickshell/.config/quickshell/components/Widgets/OneUI/WeatherPackWidget.qml:108`.
- **Пути и сеть:** читает `latitude`/`longitude` из `~/.config/quickshell/config/settings.json` (дефолт `41.2995, 69.2401`); кэш в `~/.cache/quickshell/astro/{astro.json,moon.jpg,sun.jpg}`; URL: `https://svs.gsfc.nasa.gov/api/dialamoon/...`, `https://sdo.gsfc.nasa.gov/assets/img/latest/latest_512_0304.jpg`.

### 6.7. `scripts/blueteeth_helper.py` (335 строк, права `0o755`)
- **Назначение:** мост к BlueZ (`bluetoothctl`) и переключению аудиовыходов PipeWire/PulseAudio.
- **Вызывающие:** `quickshell/.config/quickshell/components/Blueteeth/Blueteeth.qml:51`.
- **Команды CLI (`blueteeth_helper.py:236-327`):** `status` (по умолчанию), `power <on|off>` (с `rfkill unblock bluetooth` при `on`), `scan` (`btctl --timeout 6 scan on`), `connect <MAC>` (`pair` при необходимости + `trust` + `connect`), `disconnect <MAC>`, `remove <MAC>`, `set-sink <sink_id>` (`pactl` с переносом `sink-inputs` или `wpctl`), `set-volume <0..100>`, `toggle-mute`.
- **Формат JSON stdout (`blueteeth_helper.py:203-214,330-335`):** при успехе — `{ ok: true, controller, devices, sinks, activeSink }` (+ `message` для мутирующих команд); при ошибке — `{ ok: false, error }`.
- **Внешние зависимости:** `bluetoothctl`, `rfkill` (опц.), `pactl`, `wpctl` (вызовы через `subprocess.run` списком аргументов).

### 6.8. `scripts/bridge.py` (195 строк, права `0o755`)
- **Назначение:** оффлайн-интеграционные тесты для `yt_helper.py` с временным `ThreadingHTTPServer(("127.0.0.1", 0), Handler)` и подменой `XDG_STATE_HOME`, `DENPA_VIDEO_DIR`, `XDG_RUNTIME_DIR`.
- **Вызывающие:** `0` (в рантайме никем не используется).
- **Блокер запуска:** `scripts/bridge.py:7` содержит `from graphql import parse`; пакет `python-graphql-core` / `graphql-core` не входит в `install.sh` и в текущем окружении не установлен (`ModuleNotFoundError: No module named 'graphql'`).

### 6.9. `scripts/file_manager.py` (179 строк, права `0o755`)
- **Назначение:** листинг каталогов, классификация расширений (`EXT_CATEGORIES`: `image`, `video`, `audio`, `archive`, `code`), предпросмотр файлов и работа с корзиной.
- **Вызывающие:** `quickshell/.config/quickshell/components/FileManager/FileManager.qml:1619`.
- **Флаги CLI:** `--list`, `--hidden`, `--sort`, `--preview`, `--trash`.

### 6.10. `scripts/lyrics_reader.py` (149 строк, права `0o755`)
- **Назначение:** чтение встроенных текстов из FLAC (`read_flac_lyrics`, бинарный разбор блоков `fLaC`) с fallback на `https://lrclib.net/api/get?{qs}`.
- **Вызывающие:** `quickshell/.config/quickshell/components/Widgets/MaterialYou/M3MusicPackWidget.qml:55`.
- **Кэш:** `/tmp/devx_lyrics_{key}.txt`.

### 6.11. `scripts/music_backend.py` (1914 строк, права `0o755`)
- **Назначение:** полный бэкенд `MusicPlayer`: инкрементальный скан библиотеки, BPM/метаданные/обложки, извлечение синхронизированных/пословных/обычных текстов (FLAC, MP4/M4A/ALAC, MP3 SYLT/USLT, OGG/Opus, WAV/AIFF, APE/WavPack, WMA, MKV/WebM, sidecar `.elrc`/`.lrc`/`.srt`/`.vtt`/`.ass`), генерация 160-столбцового waveform через `ffmpeg` + `array`, экспорт `.lrc` с оффсетом и событийный мост к `mpv` JSON IPC (`observe_property`).
- **Вызывающие:** `quickshell/.config/quickshell/components/Player/MusicPlayer.qml:17`.
- **Флаги CLI:** `--daemon`, `--export-lrc`, `--force-online`, `--lyrics`, `--offset`, `--probe`, `--query`, `--scan`, `--source`, `--waveform`.
- **Команды daemon-протокола:** `load`, `loop`, `mute`, `pause`, `pitch_lock`, `quit`, `reverb`, `seek`, `shuffle`, `speed`, `stop`, `volume`.
- **Пути и сеть:** `~/.cache/devx-music/library_index.json`, `/tmp/devx-music-mpv.sock`; запросы к `https://lrclib.net/api/get?`, `https://lrclib.net/api/search?`, `https://api.lyrics.ovh/v1/...`.

### 6.12. `scripts/power_status.py` (117 строк, права `0o755`)
- **Назначение:** единичный JSON-снимок статуса питания и сессии (`uptime`, `host`/`user`, `profile` через `powerprofilesctl get`, батарея/AC из `/sys/class/power_supply/{BAT*,AC*,ADP*}`, eco-флаг, путь текущих обоев).
- **Вызывающие:** `quickshell/.config/quickshell/components/Power/PowerMenu.qml:75`.
- **Важное расхождение:** `power_status.py:97` читает `~/.cache/devx-on-battery` и `~/.cache/devx-current-wall.img` (`power_status.py:99`), но **не** читает `devx-power.json` (`devx-power.json` читает/пишет сам `PowerMenu.qml:76,336`).

### 6.13. `scripts/settings_manager.py` (612 строк, права `0o755`)
- **Назначение:** чтение/изменение системных настроек Hyprland (разрешения/масштаб мониторов, тема/размер курсора, хоткеи в `hyprland.lua`, GTK `settings.ini`).
- **Вызывающие:** `quickshell/.config/quickshell/components/Settings/Settings.qml:1130`.
- **Флаги CLI:** `--state`, `--set-display`, `--monitor`, `--mode`, `--scale`, `--set-cursor`, `--theme`, `--size`, `--set-keybind`, `--line`, `--combo`.
- **Пути:** `os.path.realpath("~/.config/hypr/hyprland.lua")` (`settings_manager.py:13`), `~/.config/gtk-3.0/settings.ini`.

### 6.14. `scripts/studio_archive.py` (472 строки, права `0o755`)
- **Назначение:** бэкенд `ArchiveStudio` и редактирования файлов внутри архивов из `EditorService` (все проверки путей и symlink переиспользуются из `archive_safety.py:24`).
- **Вызывающие:** `quickshell/.config/quickshell/components/Studios/ArchiveStudioView.qml:24`, `quickshell/.config/quickshell/services/EditorService.qml:544,560`.
- **Команды CLI:** `--list`, `--extract`, `--extract-temp`, `--update-entry`, `--save-copy`, `--pack` (потоковые JSON-строки прогресса).
- **Кэш:** `~/.cache/devx-studio/archive-tmp`.

### 6.15. `scripts/studio_data.py` (1046 строк, права `0o755`)
- **Назначение:** stdlib-бэкенд для `DataGrid` и `SchemaEditor`: SQLite (инспекция, пагинация по 200 строк, SQL-консоль, транзакционные параметризованные правки, чтение/дифф/миграция схемы с авто-бэкапами и `PRAGMA integrity_check`) и плоские файлы CSV/TSV/табличный JSON (сортировка, фильтр, поиск, атомарное сохранение, экспорт).
- **Вызывающие:** `quickshell/.config/quickshell/components/Studios/DataGridView.qml:21`, `quickshell/.config/quickshell/components/Studios/SchemaEditorView.qml:22`.
- **Команды CLI:** `--inspect`, `--query-page`, `--run-sql`, `--commit-sqlite`, `--save-flat`, `--export`, `--create-db`, `--schema-read`, `--schema-diff`, `--schema-apply`.
- **Кэш:** `~/.cache/devx-studio/db-backups/`.

### 6.16. `scripts/studio_peek.py` (361 строка, права `0o755`)
- **Назначение:** безопасный асинхронный превью-хелпер для `FileManager` и `StudioRouter`, плюс быстрая распаковка архивов через `archive_safety.py:18`.
- **Вызывающие:** `quickshell/.config/quickshell/services/StudioRouter.qml:562`, `quickshell/.config/quickshell/components/FileManager/FileManager.qml:1591`.
- **Команды CLI:** `--peek <path>`, `--extract-safe <path>`.

### 6.17. `scripts/studio_render.py` (429 строк, права `0o755`)
- **Назначение:** асинхронный рендер-бэкенд для `DiagramEditor`, `FormulaEditor`, `LogicEditor` и `WidgetEditor` (строго `subprocess.run([...])` массивом аргументов без `bash -c`/`sh -c`; при отсутствии движка возвращает JSON с `missingEngine`).
- **Вызывающие:** `DiagramEditorView.qml:22`, `FormulaEditorView.qml:23`, `LogicEditorView.qml:23`, `WidgetEditorView.qml:25`.
- **Команды CLI:** `--render-diagram`, `--render-formula`, `--convert-svg-png`, `--copy-png`, `--write-text`.
- **Кэш:** `~/.cache/devx-studio/render-tmp`.

### 6.18. `scripts/ui.py` (158 строк, права `0o755`)
- **Назначение:** standalone тестовый скрипт проверки QML inline MP4 и seek (`ffmpeg lavfi` → `/tmp/test.png` / видео, финальный вывод `PASS • QML inline MP4, seek +85`).
- **Вызывающие:** `0` (в рантайме никем не используется).

### 6.19. `scripts/wall_analyzer.py` (376 строк, права `0o755`)
- **Назначение:** многопоточный (`ThreadPoolExecutor`) анализатор доминантных цветов и генератор миниатюр обоев (через `PIL.Image` при наличии `python-pillow`).
- **Вызывающие:** `quickshell/.config/quickshell/components/Wallpaper/WallpaperPicker.qml:279`.
- **Согласованность с `devx-wall`:** `scripts/.local/bin/devx-wall:41-43` использует **тот же** ключ кэша `md5(f"{path}:{st_mtime_ns}:{st_size}")` в `~/.cache/devx-wall-thumbs/{key}.webp` (с fallback на `ffmpeg` в `~/.cache/devx-current-wall.webp`, `devx-wall:50-55`).

### 6.20. `scripts/widgets_devices.py` (278 строк, права `0o755`)
- **Назначение:** бэкенд состояния и устройств для виджетов (напоминания, экранное время, список/статусы виджетов).
- **Вызывающие:** `quickshell/.config/quickshell/components/Widgets/DesktopWidgets.qml:27`, `quickshell/.config/quickshell/components/Settings/Settings.qml:1132`, `quickshell/.config/quickshell/components/Studios/WidgetEditorView.qml:26`.
- **Флаги CLI (`widgets_devices.py:228-276`):** `--get-config`, `--save-config <json>`, `--add-widget <json>`, `--get-reminders`, `--save-reminders <json>`, `--list-images`; без флагов — телеметрия устройств и экранного времени.
- **Формат JSON stdout:** для `--get-config` — содержимое `widgets.json`; для `--save-config`/`--add-widget` — `{ ok: true, config }`; для `--get-reminders` — `{ reminders }`; для `--save-reminders` — `{ ok: true, reminders }`; для `--list-images` — `{ images }`; без флагов — `{ devices, screentime, sys }` (поля `sys` включают `memUsed`, `memTotal`, `memPct`, `diskUsed`, `diskTotal`, `diskPct`).
- **Файлы состояния:** `~/.config/quickshell/widgets.json`, `~/.config/quickshell/screentime.json`, `~/.config/quickshell/reminders.json` (`widgets_devices.py:11-13`).

### 6.21. `scripts/yt_helper.py` (1456 строк, права `0o755`)
- **Назначение:** JSON-бэкенд оверлея `YouTubeOverlay` / DENPA (по одному JSON-ответу на вызов, без shell-интерполяции): YouTube, AniList GraphQL (`https://graphql.anilist.co`), локальный Suwayomi/Tachidesk (`http://127.0.0.1:4567`), Jellyfin (локальный HTTP-сервер, адрес и ключ берутся из `denpa-jellyfin.json`), скачивание/очередь, расширения и чтение манги/глав.
- **Вызывающие:** `quickshell/.config/quickshell/components/YouTube/YouTubeOverlay.qml:722`, оффлайн-тесты `quickshell/.config/quickshell/scripts/bridge.py:15`.
- **Ключевые команды:** `anime4k`, `audio`, `categories`, `chapter-action`, `chapters`, `chapters-fetch`, `chapters-mark-below`, `download-enqueue`, `download-status`, `extension-action`, `extension-install-apk`, `extensions`, `extensions-fetch`, `extensions-update-all`, `library`, `manga-add`, `manga-details`, `pages`, `pip`, `source-list`, `source-search`, `store-add`, `store-remove`.

---

## 7. `quickshell/` — компоненты интерфейса (`components/`)

### 7.1. Сводная таблица всех 22 подпапок `components/`

| Подпапка | Файлов | `wc -l` | Хост | `WlrLayershell.namespace` | IPC target |
|---|---:|---:|---|---|---|
| `Bar` | 3 | 3005 | `shell.qml:25` (прямое монтирование) | — | `bar` (`Bar.qml:201`) |
| `Blueteeth` | 1 | 2774 | `shell.qml:258` (`blueteethLoader`) | `devx-blueteeth` (`Blueteeth.qml:447`) | `blueteeth` (`shell.qml:244`) |
| `Clipboard` | 9 | 3861 | Standalone (`quickshell -p ClipboardHistory.qml`, `hyprland.lua:156`) | `quickshell-clipboard` (`ClipboardHistory.qml:984`) | — |
| `CodeEditor` | 7 | 2891 | `shell.qml:34` (`codeEditorLoader`) | `devx-codeeditor` (`CodeEditorOverlay.qml:19`) | `editor` (`EditorService.qml:82`) |
| `ControlCenter` | 9 | 4253 | `shell.qml:30` (прямое монтирование) | — | `cc` (`ControlCenter.qml:216`) |
| `Fastfetch` | 3 | 1882 | Вызывается из `scripts/.local/bin/ffpick` | — | — |
| `FileManager` | 7 | 8025 | `shell.qml:114` (`fileManagerLoader`) | `devx-filemanager` (`FileManager.qml:1719`) | `filemanager` (`shell.qml:103`) |
| `Launcher` | 9 | 4618 | Standalone (`quickshell -p AppLauncher.qml`, `hyprland.lua:155`) | `quickshell-launcher` (`AppLauncher.qml:801`) | — |
| `LockScreen` | 16 | 8596 | Standalone (`quickshell -p Quickshell.shellPath("lock.qml")`, `SystemState.qml:219`) | — *(WlrSessionLock)* | — |
| `Overview` | 4 | 3366 | `shell.qml:280` (`overviewLoader`) | `devx-overview` (`WorkspaceOverview.qml:20`) | `overview` (`WorkspaceOverview.qml:34`) |
| `Player` | 9 | 4153 | `shell.qml:165` (`playerLoader`) | `devx-musicplayer` (`MusicPlayer.qml:281`) | `player` (`shell.qml:148`) |
| `Power` | 8 | 3209 | `shell.qml:349` (`powerLoader`) | `devx-power-console` (`PowerMenu.qml:17`) | — *(через `devx togglePower` / `settings power`)* |
| `Screenshot` | 5 | 1534 | Standalone (`quickshell -p "$HOME/.config/quickshell/screenshot.qml"`, `devx-screenshot.sh:108`) | — | — |
| `Settings` | 11 | 10523 | `shell.qml:194` (прямое монтирование `settingsWin`) | `devx-settings` (`Settings.qml:1745`) | `settings` (`shell.qml:197`) |
| `Shared` | 3 | 603 | Импортируется другими компонентами | — | — |
| `Studios` | 14 | 9710 | `shell.qml:40` (`studioShellLoader`), `shell.qml:45` (`studioDockLoader`) | `devx-studio` (`StudioShell.qml:19`), `devx-studio-dock` (`StudioDock.qml:17`) | `studio` (`StudioRouter.qml:61`) |
| `Telemetry` | 9 | 4842 | `shell.qml:326` (`dashLoader`) | — | — *(через `devx toggleDash`)* |
| `Wallpaper` | 6 | 4316 | `shell.qml:303` (`wallpaperLoader`) | — | — *(через `devx toggleWall`)* |
| `Widgets` | 31 | 9106 | `shell.qml:24` (`desktopWidgets`) | `devx-widget-<id>` (`DesktopWidgets.qml:196`), `devx-widget-edit` (`:303`), `devx-add-reminder` (`:567`), `devx-photo-picker` (`:631`) | `widgets` (`DesktopWidgets.qml:122`) |
| `YouTube` | 10 | 5452 | `shell.qml:221` (`youtubeLoader`) | `devx-youtube` (`YouTubeOverlay.qml:791`) | `youtube` (`shell.qml:207`) |
| `island` | 32 | 13777 | `shell.qml:26` (прямое монтирование) | — | `island` (`MainIsland.qml:32`) |
| `shortcuts` | 4 | 2031 | `shell.qml:27` (прямое монтирование) | `devx-shortcuts-dock` (`ShortcutsDock.qml:729`) | `shortcuts` (`ShortcutsDock.qml:507`) |

### 7.2. Подробный разбор ключевых подсистем

#### `Settings/` (11 файлов, 10523 строки)
- **Файлы:** `Settings.qml` (`3221`), `SettingsWidgets_UI.qml` (`2305`), `SettingsAppearance_UI.qml` (`1838`), `SettingsKit_UI.qml` (`944`), `SettingsScreenshot_UI.qml` (`878`), `SettingsLockScreen_UI.qml` (`615`), `SettingsMotion_UI.qml` (`408`), `WDock.qml` (`166`), `WCard.qml` (`75`), `HalftonePattern.qml` (`44`), `SScrollBar.qml` (`29`). Сумма = `10523`.
- **8 вкладок (`navItems`, `Settings.qml:1136-1155`):**
  - `0` (`Display`, `Settings.qml:2828`) — разрешение и масштаб мониторов (`settings_manager.py`).
  - `1` (`Cursor`, `Settings.qml:2962`) — тема и размер курсора (`settings_manager.py`).
  - `2` (`Keybindings`, `Settings.qml:3056`) — редактирование хоткеев в `hyprland.lua` (`settings_manager.py`).
  - `3` (`Widgets`, `Settings.qml:3139-3147`) — ленивый `Loader` на `SettingsWidgets_UI.qml` (`widgets_devices.py`, IPC `widgets reload`).
  - `4` (`Appearance`, `Settings.qml:3152-3160`) — ленивый `Loader` на `SettingsAppearance_UI.qml` (12 стилей ОС, цвета, скругления, настройки дока `ShortcutsDock`).
  - `5` (`Motion`, `Settings.qml:3165-3173`) — ленивый `Loader` на `SettingsMotion_UI.qml` (профили анимации, `perfMode`, скорость).
  - `6` (`Screenshot`, `Settings.qml:3178-3195`) — ленивый `Loader` на `SettingsScreenshot_UI.qml` (`screenshot.json`).
  - `7` (`Lock Screen`, `Settings.qml:3205-3213`) — ленивый `Loader` на `SettingsLockScreen_UI.qml` (10 стилей: `aether`, `chrono`, `phonk`, `vinyl`, `editorial`, `prism`, `bios`, `fighter`, `synth`, `vault`, строки `26-35`).
- **Примечание:** вкладка питания (`Power`) из `Settings` вынесена в отдельный оверлей `Power/PowerMenu.qml`, но IPC `settings power` и `settings powerAction` (`shell.qml:199-200`) сохранены для совместимости.

#### `Studios/` (14 файлов, 9710 строк)
- **Каркас:** `qmldir` (`11`), `StudioShell.qml` (`466`, `devx-studio`), `StudioDock.qml` (`456`, `devx-studio-dock`), `StudioDepCard.qml` (`185`), `StudioPlaceholderView.qml` (`169`).
- **7 студий:**
  1. `DataGridView.qml` (`1617`) → `scripts/studio_data.py`.
  2. `SchemaEditorView.qml` (`1363`) → `scripts/studio_data.py`.
  3. `ArchiveStudioView.qml` (`1015`) → `scripts/studio_archive.py` (+ `scripts/archive_safety.py`).
  4. `LogicEditorView.qml` (`1087`) + `LogicEngine.js` (`620`) → сохранение/экспорт через `scripts/studio_render.py`.
  5. `DiagramEditorView.qml` (`753`) → `scripts/studio_render.py` (`mmdc`, `dot`, `neato`, `fdp`, `circo`, `plantuml`).
  6. `FormulaEditorView.qml` (`905`) → `scripts/studio_render.py` (`typst`, `latex`, `pdflatex`, `dvisvgm`, `rsvg-convert`).
  7. `WidgetEditorView.qml` (`804`) + `WidgetQmlValidator.js` (`259`) → `scripts/studio_render.py`, `scripts/widgets_devices.py`, IPC `qs ipc call widgets reload` (`WidgetEditorView.qml:267`).
- **Связанные синглтоны:** `StudioRouter.qml` (IPC `target: "studio"`) и `StudioDepsService.qml` (проверка 21 CLI-утилиты).

#### `ControlCenter/` (9 файлов, 4253 строки)
- **Файлы:** `ControlCenter.qml` (`984`), `CcMediaTab_UI.qml` (`664`), `CcNetworkPopover_UX.qml` (`504`), `CcClockCard_UI.qml` (`500`), `CcWeatherCard_UI.qml` (`489`), `CcCalendarCard_UI.qml` (`311`), `CcSystemStrip_UI.qml` (`292`), `CcConnectivityRow_UI.qml` (`288`), `CcNotifsTab_UI.qml` (`221`).
- **Архитектура команд:** ни один файл внутри `ControlCenter/` не запускает `wf-recorder`, `gpu-screen-recorder`, `wpctl`, `pactl` или `playerctl` напрямую — все действия делегируются синглтонам `SystemState`, `AudioService`, `BatteryService`, `NetworkService`, `NotifService`. Прямой `Process` в `ControlCenter/` найден в `CcNetworkPopover_UX.qml:35-37` (`wl-paste -n`).
- **Реальная запись экрана:** реализована в `services/SystemState.qml:522-550` (`toggleScreenRecord()`), кнопка остановки/запуска находится в `components/Bar/BarDown_UI.qml:479` (плюс IPC `quickshell ipc call devx toggleRecord`). Выбор бэкенда: сначала `wf-recorder -f "$OUT"`, затем `gpu-screen-recorder -w screen -f 60 -a default_output -o "$OUT"`. Остановка: `pkill -INT -x wf-recorder` и `pkill -INT -f gpu-screen-recorder`. Файл сохраняется в `"$HOME/Videos/Recordings/rec_$(date +%Y-%m-%d_%H-%M-%S).mp4"` (`SystemState.qml:535-536`), при этом текст OSD (`SystemState.qml:526`) выводит `"~/VIDEOS/RECORDINGS"`.

#### `island/` (32 файла, 13777 строк)
- **Ядро:** `MainIsland.qml` (`1247`, IPC `target: "island"`, `anchors.top/left/right`, `implicitHeight: 340`, 3 состояния: dormant strip → compact pill → expanded card, `autoHideStrip: true`, `dormantTimeoutMs: 4500`, `hoverExpandDelayMs: 420`), `IslandExpandedView_UI.qml` (`212`), `IslandNotificationToast_UI.qml` (`333`), `DetachedPill_UX.qml` (`354`).
- **9 режимов (`filterItems`, `MainIsland.qml:159-169`):**
  1. `ClockFilter_UI.qml` (`952`) — часы/календарь/будильники.
  2. `Media/MediaFilter.qml` (`825`) + `MediaTopRow.qml` (`325`), `MediaWaveformRow.qml` (`243`), `MediaLyricsPane.qml` (`175`).
  3. `System/SystemFilter.qml` (`783`) + `SystemHeaderBar.qml` (`404`), `SystemScopeDrawer.qml` (`321`), `SystemToolsDrawer.qml` (`190`).
  4. `Weather/WeatherFilter.qml` (`664`) + `WeatherTopRow.qml` (`297`), `WeatherHourlyDrawer.qml` (`118`).
  5. `Network/NetworkFilter.qml` (`772`) + `NetworkTopRow.qml` (`365`), `NetworkMetaRow.qml` (`149`), `NetworkDrawers.qml` (`209`).
  6. `Pomo/PomoFilter.qml` (`522`) + `PomoModeBar.qml` (`126`), `PomoTimerStage.qml` (`528`), `PomoWaveformBar.qml` (`259`), `PomoDrawer.qml` (`232`).
  7. `NotifsFilter_UI.qml` (`621`) — лента уведомлений с ответом.
  8. `Devx/DevxFilter.qml` (`756`) + `DevxTopRow.qml` (`403`), `DevxGeneratorsRow.qml` (`119`), `DevxPortsDrawer.qml` (`82`), `DevxUpdateDrawer_UI.qml` (`168`) — git-статус, `ss -tln`, проверка ошибок через `qs log --no-follow` (`DevxFilter.qml:314`), открытие терминала с `qs log` (`DevxFilter.qml:258`), OTA-обновление репозитория с сохранением JSON (`DevxFilter.qml:539`, включает `devx-power.json` и `island.json`).
  9. `FeedsFilter_UI.qml` (`1023`) — ленты новостей/RSS.
- **Конфиг:** `~/.config/quickshell/island.json` читается через синглтон `services/Config.qml:9` (ключи `devx`, `weather`, `network`, `system`).

#### `Shared/` (3 файла, 603 строки)
- **`LiquidPillTrack_UX.qml` (`245`):** анимированный трек-переключатель (`items`, `currentId`, `defaultTint`, `equalWidth`, `showTrackBorder`, `showSlotBorders`, `trackRadius`, `padding`, `spacing`, `fontSize`, сигнал `selected(string itemId)`).
- **`MangaEditChrome_UI.qml` (`243`):** декоративная рамка/FX-слой в стиле манга-эдитов (`accent`, `editPink`, `editCyan`, `radius`, `isDark`, `perfMode`, `fxEnabled`, `durMul`, `tagText`, `showHalftone`, `showBrackets`, `showBeams`, `showAmbient`, `chromaSplit`, `impactGlow`, `sweepProg`, методы `triggerImpact()`, `triggerChromaOnly()`).
- **`WindowControls_UI.qml` (`115`):** кнопки управления окном с фильтрацией по `Theme.isWindowControlsHidden(windowClass, windowTitle)` (`showWindowControls`, `windowClass`, `windowTitle`, `isMaximized`, `buttonSize`, `buttonSpacing`, сигналы `closeRequested()`, `minimizeRequested()`, `maximizeToggled()`).

#### Остальные 17 папок `components/`
- **`Bar/` (3 файла, 3005 строк):** `Bar.qml` (`676`, IPC `target: "bar"`), `BarUp_UI.qml` (`1341`), `BarDown_UI.qml` (`988`, индикатор и кнопка остановки записи экрана `BarDown_UI.qml:479`).
- **`Blueteeth/` (1 файл, 2774 строки):** `Blueteeth.qml` (`devx-blueteeth`, вызов `scripts/blueteeth_helper.py`).
- **`Clipboard/` (9 файлов, 3861 строка):** `ClipboardHistory.qml` (`1385`, `quickshell-clipboard`), `ClipboardTimeline_UX.qml` (`726`), `ClipboardTransportBar_UI.qml` (`417`), `ClipboardMonitor_UI.qml` (`394`), `ClipboardInspector_UI.qml` (`387`), `ClipboardDopesheet_UX.qml` (`120`), `clipboard_state.json` (`1`), `clip_daemon.py` (`281`), `ocr_helper.py` (`150`).
- **`CodeEditor/` (7 файлов, 2891 строка):** `CodeEditorOverlay.qml` (`1125`, `devx-codeeditor`), `EditorCanvas.qml` (`746`), `EditorStylePicker.qml` (`432`), `EditorTopBar.qml` (`373`), `EditorStatusBar.qml` (`141`), `SyntaxHighlighterBridge_UX.qml` (`68`), `qmldir` (`6`).
- **`Fastfetch/` (3 файла, 1882 строки):** `LogoPicker.qml` (`853`), `LogoSplitStage_UX.qml` (`661`), `LogoTopBar_UI.qml` (`368`).
- **`FileManager/` (7 файлов, 8025 строк):** `FileManager.qml` (`4542`, `devx-filemanager`), `FileManagerTopBar_UI.qml` (`1266`), `FileManagerGridView_UX.qml` (`716`), `FileManagerListView_UX.qml` (`702`), `FileManagerPreview_UI.qml` (`454`), `FileManagerSidebar_UI.qml` (`211`), `FileManagerBottomBar_UI.qml` (`134`).
- **`Launcher/` (9 файлов, 4618 строк):** `AppLauncher.qml` (`1150`, `quickshell-launcher`), `charms.js` (`1967`), `LauncherTopDock_UI.qml` (`429`), `LauncherHeroCard_UI.qml` (`383`), `LauncherListMode_UX.qml` (`269`), `LauncherFlowMode_UX.qml` (`216`), `LauncherCardsMode_UX.qml` (`154`), `emoji.py` (`49`), `launcher_state.json` (`1`).
- **`LockScreen/` (16 файлов, 8596 строк):** `LockScreen.qml` (`3`), `SessionLock_Core.qml` (`118`), `LockSurface.qml` (`726`), `lyrics_sync.py` (`326`), `AetherLotus_UX.qml` (`927`), `ChronosAstrolabe_UX.qml` (`671`), и 10 тем: `LockPhonkTunnel_UI.qml` (`951`), `LockBiosMatrix_UI.qml` (`741`), `LockVinylDeck_UI.qml` (`735`), `LockPrismHud_UI.qml` (`657`), `LockFighterHud_UI.qml` (`646`), `LockEditorialPoster_UI.qml` (`580`), `LockSynthHorizon_UI.qml` (`553`), `LockCyberVault_UI.qml` (`490`), `LockAetherLotus_UI.qml` (`259`), `LockChronosAstrolabe_UI.qml` (`213`).
- **`Overview/` (4 файла, 3366 строк):** `WorkspaceOverview.qml` (`2366`, `devx-overview`, IPC `target: "overview"`), `OverviewTopBar_UI.qml` (`449`), `OverviewDepartureBoard_UI.qml` (`389`), `OverviewDragGhost_UX.qml` (`162`).
- **`Player/` (9 файлов, 4153 строки):** `MusicPlayer.qml` (`1304`, `devx-musicplayer`), `MusicCdStage_UX.qml` (`696`), `MusicLyrics_UI.qml` (`572`), `MusicLibraryViews_UI.qml` (`429`), `MusicSettingsDrawer_UI.qml` (`372`), `MusicCava_UI.qml` (`254`), `MusicWaveform_UX.qml` (`193`), `MusicBottomDock_UI.qml` (`176`), `MusicLibraryDrawer_UI.qml` (`157`).
- **`Power/` (8 файлов, 3209 строк):** `PowerMenu.qml` (`1369`, `devx-power-console`), `PowerWatcherView_UX.qml` (`480`), `PowerTimerView_UX.qml` (`380`), `PowerTelemetryWing_UI.qml` (`302`), `PowerHeader_UI.qml` (`253`), `PowerActionsWing_UI.qml` (`243`), `PowerSegmentedTrack_UX.qml` (`137`), `PowerToggle_UX.qml` (`45`).
- **`Screenshot/` (5 файлов, 1534 строки):** `ScreenshotOverlay.qml` (`890`), `ScreenshotDock_UI.qml` (`333`), `ScreenshotTopCard_UI.qml` (`125`), `ScreenshotSelection_UX.qml` (`104`), `ScreenshotLoupe_UX.qml` (`82`).
- **`Telemetry/` (9 файлов, 4842 строки):** `TelemetryArtbookShell_UI.qml` (`1085`), `Dashboard.qml` (`1065`), `TelemetryPageFlip_UX.qml` (`807`), `TelemetryCenterWing_UI.qml` (`519`), `TelemetryRightWing_UI.qml` (`447`), `TelemetryLeftWing_UI.qml` (`354`), `TelemetryHeader_UI.qml` (`287`), `TelemetryPolygonPanel_UI.qml` (`167`), `TelemetryGraph_UI.qml` (`111`).
- **`Wallpaper/` (6 файлов, 4316 строк):** `WallpaperCdDeck_UX.qml` (`1346`), `WallpaperPicker.qml` (`1086`), `WallpaperCarousel_UX.qml` (`819`), `WallpaperHeroPane_UI.qml` (`489`), `WallpaperHeader_UI.qml` (`306`), `WallpaperGridPane_UI.qml` (`270`).
- **`Widgets/` (31 файл, 9106 строк):** `.gitkeep` (`0`), `DesktopWidgets.qml` (`685`, IPC `target: "widgets"`), `CustomWidgetRenderer.qml` (`306`), 22 виджета `OneUI/` (`ActivityWidget`, `AnalogClockWidget`, `BatteryCirclesWidget`, `BatteryPackWidget`, `CalculatorPackWidget`, `CalendarPackWidget`, `ClockPackWidget`, `DigitalClockPackWidget`, `DualAnalogWidget`, `DualClockWidget`, `GamesPackWidget`, `GitHubPackWidget`, `MonthCalendarWidget`, `MusicPackWidget`, `PhotoWidget`, `RemindersWidget`, `ScreenTimePackWidget`, `ScreenTimeWidget`, `SkillsPackWidget`, `TelemetryPackWidget`, `TodayCalendarWidget`, `WeatherPackWidget`) и 6 виджетов `MaterialYou/` (`M3BatteryPackWidget`, `M3CalendarPackWidget`, `M3MusicPackWidget`, `M3ScreenTimePackWidget`, `M3ShapesPackWidget`, `M3WeatherPackWidget`).
- **`YouTube/` (10 файлов, 5452 строки):** `YouTubeOverlay.qml` (`2425`, `devx-youtube`), `DenpaReader.qml` (`1096`), `DenpaExtensions.qml` (`615`), `YouTubePlayerCard_UX.qml` (`412`), `DenpaCard.qml` (`377`), `YouTubeKeybindsModal_UI.qml` (`250`), `YouTubeSidebar_UI.qml` (`174`), `DenpaChip.qml` (`64`), `DenpaKey.qml` (`27`), `DenpaTxt.qml` (`12`).
- **`shortcuts/` (4 файла, 2031 строка):** `ShortcutsDock.qml` (`1099`, `devx-shortcuts-dock`, IPC `target: "shortcuts"`), `ShortcutsItem_UI.qml` (`421`), `ShortcutsFx_UX.qml` (`304`), `ShortcutsContextMenu_UI.qml` (`207`).

---

## 8. Сводные матрицы и сквозные потоки

### 8.1. Матрица IPC (все 14 `IpcHandler` — обработчики и вызывающие)

| `target` | Файл:строка | Методы | Вызывающие в репозитории |
|---|---|---|---|
| `filemanager` | `shell.qml:103` | `toggle()` | `hyprland.lua:27` → `Super + E` (`hyprland.lua:145`) |
| `player` | `shell.qml:148` | `toggle()`, `open()`, `playPause()`, `next()`, `prev()`, `playFile(path)` | `toggle`: `hyprland.lua:151` (`Super + P`); остальные методы — без вызывающих в репо |
| `settings` | `shell.qml:197` | `toggle()`, `power()`, `powerAction(action)`, `setStyle(id)`, `tab(name)`, `perf(on)` | `toggle`: `hyprland.lua:28,152` (`Super + S`), `MusicPlayer.qml:911`; `tab`: `ShortcutsDock.qml:1035`; **ошибка вызова:** `WorkspaceOverview.qml:698` зовёт несуществующий `openTab` |
| `youtube` | `shell.qml:207` | `toggle()`, `open()`, `close()` | `toggle`: `hyprland.lua:153` (`Super + Y`); `open`/`close` — без вызывающих в репо |
| `blueteeth` | `shell.qml:244` | `toggle()`, `open()`, `close()` | `toggle`: `hyprland.lua:148` (`Super + B`); `open`/`close` — без вызывающих в репо |
| `editor` | `services/EditorService.qml:82` | `toggle()`, `open(path)`, `openAt(path, line)`, `cycleSize()`, `setMode(mode)`, `close()` | `toggle`: `hyprland.lua:146` (`Super + N`), `qedit:21`; `cycleSize`: `hyprland.lua:147` (`Super + SHIFT + N`); `open`: `AppLauncher.qml:429,444`, `qedit:45`; `openAt`: `qedit:43` |
| `studio` | `services/StudioRouter.qml:61` | `open(path)`, `openWith(studioId, path)`, `toggle(studioId)`, `toggleDock()`, `cycleSize()`, `close()` | `toggleDock`: `hyprland.lua:149` (`Super + ALT + B`), `qstudio:37`; `cycleSize`: `hyprland.lua:150` (`Super + SHIFT + B`); `openWith`: `AppLauncher.qml:473,487`, `qstudio:85`; `open`: `qstudio:87` |
| `devx` | `services/SystemState.qml:209` | `toggleOverview()`, `toggleWall()`, `toggleCc()`, `toggleDash()`, `togglePower()`, `toggleBar()`, `toggleRecord()`, `toggleDnd()`, `lock()` | `toggleWall`: `hyprland.lua:158`; `toggleCc`: `:159`; `toggleBar`: `:160`; `toggleDash`: `:161`; `toggleOverview`: `:170` (`:162` закомментирован); `togglePower`: `:168`; `lock`: `:169`, `hypridle.conf:2`; `toggleRecord`/`toggleDnd` — без IPC-вызывающих в репо |
| `island` | `components/island/MainIsland.qml:32` | `toggle()`, `open(filterId)`, `wake()`, `setAutoHide(enabled)`, `next()`, `prev()`, `action()`, `close()` | `toggle`: `hyprland.lua:174`; `open`: `:177-182` (`media`, `pomo`, `notifs`, `devx`, `feeds`, `weather`); `next`: `:185`; `prev`: `:186`; `action`: `:187` |
| `bar` | `components/Bar/Bar.qml:201` | `reloadStyle()` | Без вызывающих в репо |
| `cc` | `components/ControlCenter/ControlCenter.qml:216` | `reloadStyle()` | Без вызывающих в репо |
| `overview` | `components/Overview/WorkspaceOverview.qml:34` | `reloadStyle()`, `toggle()` | Без вызывающих в репо (для открытия используется `devx toggleOverview`) |
| `widgets` | `components/Widgets/DesktopWidgets.qml:122` | `reload()`, `toggleEdit()` | `reload`: `Settings.qml:1973,2005`, `WidgetEditorView.qml:267`; `toggleEdit` — без вызывающих в репо |
| `shortcuts` | `components/shortcuts/ShortcutsDock.qml:507` | `reload()`, `toggleAutoHide()`, `setLaunchAnim(mode)` | Без вызывающих в репо |

### 8.2. JSON- и TXT-конфиги (`quickshell/.config/quickshell/`), `.gitignore` и git-статус

| Путь от `quickshell/.config/quickshell/` | В `.gitignore` | Git-статус | Примечание |
|---|---|---|---|
| `config/colors.json` | нет | `tracked` | Автогенерируемый `output_path` Matugen (`config.toml:5`) |
| `config/editor_state.json` | нет | `tracked` | Состояние `EditorService` |
| `config/formula_library.json` | нет | `tracked` | Избранное и история `FormulaEditor` |
| `config/settings.json` | нет | `tracked` | Координаты `Tashkent` (`41.2995, 69.2401`), `wallpaperDir`, `nightLightTemp` |
| `config/studio_state.json` | нет | `tracked` | `sizeMode` и `recentByStudio` (`StudioRouter`) |
| `components/Clipboard/clipboard_state.json` | нет | `tracked` | Состояние UI `ClipboardHistory` |
| `components/Launcher/launcher_state.json` | нет | `tracked` | Состояние UI `AppLauncher` |
| `denpa-anime.example.json` | нет | `tracked` | Пример БД аниме |
| `denpa-anime.json` | нет | `tracked` | Рабочая БД аниме (права `600`) |
| `denpa-jellyfin.json` | нет | `tracked` | Содержит ключи `url` и `apiKey` (оба **непустые**; значения намеренно не приводятся) |
| `devx-power.json` | да (`.gitignore:33`) | `untracked` | Дублирует 15 ключей из `devx-ui.json`, уникальны `torrentHoldSec`, `wifiStopMinutes` |
| `devx-ui.json` | нет | `tracked` | Главный конфиг стиля, анимаций, дока и питания |
| `filemanager_state.json` | да (`.gitignore:31`) | `untracked` | Папка, скрытые файлы, вкладки `FileManager` |
| `github_user.txt` | да (`.gitignore:34`) | `tracked` *(нарушает `.gitignore`)* | Имя пользователя GitHub |
| `island.json` | нет | `tracked` | Конфиг `Config.qml` для `MainIsland` (дублирует `city`/`lat`/`lon` из `settings.json`) |
| `music_state.json` | да (`.gitignore:32`) | `untracked` | Состояние `MusicPlayer` |
| `reminders.json` | да (`.gitignore:35`) | `tracked` *(нарушает `.gitignore`)* | Напоминания для виджетов и острова |
| `screenshot.json` | нет | `tracked` | Конфиг `ScreenshotOverlay` и `devx-screenshot.sh` |
| `screentime.json` | да (`.gitignore:30`) | `untracked` | Учёт экранного времени (`widgets_devices.py`) |
| `shortcuts.json` | нет | `tracked` | Закреплённые приложения `ShortcutsDock` |
| `ui_style.json` | нет | `tracked` | **0** ссылок в коде (устаревший файл) |
| `widgets.json` | нет | `tracked` | Список и координаты `DesktopWidgets` |

### 8.3. Runtime-, cache- и tmp-пути

| Путь | Писатель | Читатель |
|---|---|---|
| `~/.cache/devx-current-wall` | `install.sh:428`, `devx-wall` | Пользовательские/OTA-команды |
| `~/.cache/devx-current-wall.img` | `install.sh:429`, `devx-wall` | `power_status.py:99` |
| `~/.cache/devx-current-wall.webp` | `devx-wall:50-55` (`ffmpeg` fallback) | `devx-wall` (при возврате на статичную картинку старый файл **не** удаляется) |
| `~/.cache/devx-wall-thumbs/{md5}.webp` | `wall_analyzer.py` | `wall_analyzer.py`, `devx-wall:43` |
| `~/.cache/devx-on-battery` | `BatteryService.qml:70`, `PowerMenu.qml:746` | `devx-wall:153`, `power_status.py:97` |
| `~/.cache/devx-external-sync.txt` | Внешняя синхронизация | `SystemState.qml` |
| `~/.cache/devx-music/library_index.json` | `music_backend.py` | `music_backend.py` |
| `~/.cache/devx-studio/archive-tmp/` | `studio_archive.py` | `EditorService.qml`, `ArchiveStudioView.qml` |
| `~/.cache/devx-studio/db-backups/` | `studio_data.py` | `SchemaEditorView.qml` (откат/архив) |
| `~/.cache/devx-studio/render-tmp/` | `studio_render.py` | `DiagramEditorView.qml`, `FormulaEditorView.qml` |
| `~/.cache/quickshell/astro/{astro.json,moon.jpg,sun.jpg}` | `astro_fetch.py:8-12` | `WeatherPackWidget.qml` |
| `~/.cache/wal/devx-browser.css` | `matugen` (`config.toml:38`) | `matugen` `post_hook` → Zen/Firefox `chrome/userChrome.css` |
| `~/.local/share/quickshell/clipboard/{history.json,images/}` | `clip_daemon.py:13-15` | `clip_daemon.py`, `ocr_helper.py:9`, `ClipboardHistory.qml` |
| `/tmp/devx-lyrics-cache/` | `lyrics_sync.py:13` | `lyrics_sync.py` |
| `/tmp/devx_lyrics_{key}.txt` | `lyrics_reader.py` | `M3MusicPackWidget.qml` |
| `/tmp/devx-music-mpv.sock` | `music_backend.py` (`mpv`) | `music_backend.py` |
| `/tmp/devx-shot-freeze.png`, `/tmp/devx-shot-meta.json` | `devx-screenshot.sh:15-16,92,103-105` | `ScreenshotOverlay.qml`, `screenshot_action.py` (удаляются в `cleanup`) |
| `/tmp/devx-shot-<pid>.png` | `screenshot_action.py` (`capture` при `want_save=false`) | Удаляется после копирования и уведомления |
| `/tmp/devx-ocr-<pid>.png` | `screenshot_action.py` (`ocr`) | `tesseract` (удаляется после OCR, но **без** `try/finally`) |
| `/tmp/devx-ota-preserve-$$/` | `DevxFilter.qml:537` | `DevxFilter.qml` |
| `$HOME/Videos/Recordings/rec_*.mp4` | `SystemState.qml:535-536` (`wf-recorder` или `gpu-screen-recorder`) | Пользователь |
| `$HOME/Pictures/Screenshots/*.png` | `Print` bind (`hyprland.lua:194`), `screenshot_action.py` | Пользователь |

### 8.4. Процессы и все `WlrLayershell.namespace`

- **Входят в правило `quickshell-blur` (`hypr/.config/hypr/hyprland.lua:285-290`, ровно 9):**
  1. `quickshell-launcher` (`Launcher/AppLauncher.qml:801`)
  2. `quickshell-clipboard` (`Clipboard/ClipboardHistory.qml:984`)
  3. `devx-filemanager` (`FileManager/FileManager.qml:1719`)
  4. `devx-codeeditor` (`CodeEditor/CodeEditorOverlay.qml:19`)
  5. `devx-studio` (`Studios/StudioShell.qml:19`)
  6. `devx-studio-dock` (`Studios/StudioDock.qml:17`)
  7. `devx-settings` (`Settings/Settings.qml:1745`)
  8. `devx-youtube` (`YouTube/YouTubeOverlay.qml:791`)
  9. `devx-blueteeth` (`Blueteeth/Blueteeth.qml:447`)
- **Прочие namespace в QML (без `quickshell-blur`, 9 объявлений — итого `18` в QML):**
  10. `devx-screenshot` (`screenshot.qml:10`)
  11. `devx-overview` (`Overview/WorkspaceOverview.qml:20`)
  12. `devx-musicplayer` (`Player/MusicPlayer.qml:281`)
  13. `devx-power-console` (`Power/PowerMenu.qml:17`)
  14. `devx-shortcuts-dock` (`shortcuts/ShortcutsDock.qml:729`)
  15. `devx-widget-<id>` — динамический (`Widgets/DesktopWidgets.qml:196`)
  16. `devx-widget-edit` (`Widgets/DesktopWidgets.qml:303`)
  17. `devx-add-reminder` (`Widgets/DesktopWidgets.qml:567`)
  18. `devx-photo-picker` (`Widgets/DesktopWidgets.qml:631`)
  *(в `hyprland.lua:311-320` дополнительно заданы 2 легаси-правила `slide`, унаследованные от чужих конфигов `end-4`: `quickshell:sidebarRight` и `quickshell:sidebarLeft` — в текущем QML-коде DevX-Desk эти слои не создаются).*
- **Фоновые процессы оболочки:** `quickshell` (главный процесс `shell.qml`), `python3 clip_daemon.py --watch` (`hyprland.lua:39`), по требованию — `quickshell -p Quickshell.shellPath("lock.qml")` (`lyrics_sync.py --daemon` внутри), `quickshell -p "$HOME/.config/quickshell/screenshot.qml"`, `quickshell -p ~/.config/quickshell/components/Launcher/AppLauncher.qml`, `quickshell -p ~/.config/quickshell/components/Clipboard/ClipboardHistory.qml`, `mpv` (под управлением `music_backend.py --daemon`).

### 8.5. Все `hl.bind` из `hypr/.config/hypr/hyprland.lua`

Переменные: `mainMod = "SUPER"` (`hyprland.lua:139`), `terminal = "kitty"` (`:25`), `fileManager = "dolphin"` (`:26`), `editor = os.getenv("EDITOR") or "nvim"` (`:30`), цикл рабочих столов `for i = 1, 10 do` с `local key = i % 10` (`:203-207`).

| Строка | Комбинация | Действие |
|---|---|---|
| `142` | `mainMod + Q` | `exec_cmd(terminal)` |
| `143` | `mainMod + Return` | `exec_cmd(terminal)` |
| `144` | `mainMod + D` | `exec_cmd(terminal .. " -e " .. editor)` |
| `145` | `mainMod + E` | `quickshell ipc call filemanager toggle` |
| `146` | `mainMod + N` | `quickshell ipc call editor toggle` |
| `147` | `mainMod + SHIFT + N` | `quickshell ipc call editor cycleSize` |
| `148` | `mainMod + B` | `quickshell ipc call blueteeth toggle` |
| `149` | `mainMod + ALT + B` | `quickshell ipc call studio toggleDock` |
| `150` | `mainMod + SHIFT + B` | `quickshell ipc call studio cycleSize` |
| `151` | `mainMod + P` | `quickshell ipc call player toggle` |
| `152` | `mainMod + S` | `quickshell ipc call settings toggle` |
| `153` | `mainMod + Y` | `quickshell ipc call youtube toggle` |
| `154` | `mainMod + SHIFT + E` | `exec_cmd(fileManager)` |
| `155` | `mainMod + R` | `quickshell -p ~/.config/quickshell/components/Launcher/AppLauncher.qml` |
| `156` | `mainMod + V` | `quickshell -p ~/.config/quickshell/components/Clipboard/ClipboardHistory.qml` |
| `157` | `mainMod + SHIFT + V` | `window.float({ action = "toggle" })` |
| `158` | `mainMod + W` | `quickshell ipc call devx toggleWall` |
| `159` | `mainMod + A` | `quickshell ipc call devx toggleCc` |
| `160` | `mainMod + F` | `quickshell ipc call devx toggleBar` |
| `161` | `CTRL + SHIFT + grave` | `quickshell ipc call devx toggleDash` |
| `162` | *(закомментировано)* `mainMod + grave` | `quickshell ipc call devx toggleOverview` |
| `163` | `mainMod + C` | `window.close()` |
| `164` | `mainMod + SHIFT + M` | `hyprctl dispatch movetoworkspacesilent special:minimized` |
| `165` | `mainMod + SHIFT + F` | `hyprctl dispatch fullscreen 1` |
| `166` | `mainMod + H` | `window.pseudo()` |
| `167` | `mainMod + J` | `layout("togglesplit")` |
| `168` | `mainMod + M` | `quickshell ipc call devx togglePower` |
| `169` | `mainMod + L` | `quickshell ipc call devx lock` |
| `170` | `mainMod + O` | `quickshell ipc call devx toggleOverview` |
| `174` | `mainMod + I` | `quickshell ipc call island toggle` |
| `177` | `mainMod + ALT + M` | `quickshell ipc call island open media` |
| `178` | `mainMod + ALT + P` | `quickshell ipc call island open pomo` |
| `179` | `mainMod + ALT + N` | `quickshell ipc call island open notifs` |
| `180` | `mainMod + ALT + D` | `quickshell ipc call island open devx` |
| `181` | `mainMod + ALT + F` | `quickshell ipc call island open feeds` |
| `182` | `mainMod + ALT + W` | `quickshell ipc call island open weather` |
| `185` | `mainMod + ALT + bracketright` | `quickshell ipc call island next` |
| `186` | `mainMod + ALT + bracketleft` | `quickshell ipc call island prev` |
| `187` | `mainMod + ALT + Return` | `quickshell ipc call island action` |
| `190` | `mainMod + K` | `"$HOME/.local/bin/ffpick"` |
| `193` | `mainMod + SHIFT + S` | `$HOME/.config/scripts/devx-screenshot.sh` |
| `194` | `Print` | `grim` → `$HOME/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png` + `wl-copy` |
| `197–200` | `mainMod + left/right/up/down` | `focus({ direction = ... })` |
| `205–206` | `mainMod + [SHIFT +] key` (цикл воркспейсов) | `focus({ workspace = i })` / `window.move({ workspace = i })` |
| `210–211` | `mainMod + mouse_down/mouse_up` | `focus({ workspace = "e+1" / "e-1" })` |
| `212–213` | `mainMod + mouse:272/273` | `window.drag()` / `window.resize()` |
| `216–219` | `XF86AudioRaiseVolume/LowerVolume/Mute/MicMute` | `wpctl` (`locked = true, repeating = true`) |
| `220–221` | `XF86MonBrightnessUp/Down` | `brightnessctl -e4 -n2 set 5%+ / 5%-` (`locked = true, repeating = true`) |
| `222–225` | `XF86AudioNext/Pause/Play/Prev` | `playerctl next / play-pause / play-pause / previous` (`locked = true`) |

### 8.6. Зависимости (устанавливаемые + опциональные 21 инструмент `StudioDepsService.qml`)

- **Pacman и AUR:** полный перечень приведён в разделе `1.5`.
- **21 инструмент, асинхронно проверяемый в `services/StudioDepsService.qml:15-37`:**

| # | Бинарник | Студия / назначение | Соответствующий Arch-пакет | Ставит `install.sh` | Проверяет `final_check` | Обязательность |
|---|---|---|---|---|---|---|
| 1 | `sqlite3` | `DataGrid` / `SchemaEditor` (доп. CLI; база работает через stdlib Python) | `sqlite` | нет | нет | опц. |
| 2 | `python3` | `DataGrid`, `SchemaEditor`, `ArchiveStudio`, бэкенды | `python` | `PACMAN_PKGS` (`:91`) | да (`:447`) | обяз. |
| 3 | `7z` | `ArchiveStudio` (`.7z`/`.zip`/`.rar`) | `7zip` | нет | нет | опц. |
| 4 | `7za` | `ArchiveStudio` (альтернатива `7z`) | `7zip` / `p7zip` | нет | нет | опц. |
| 5 | `tar` | `ArchiveStudio` (`.tar.*`) | `tar` *(базовый пакет Arch)* | нет (явно) | нет | обяз. (для `.tar.*`) |
| 6 | `zstd` | `ArchiveStudio` (`.tar.zst`) | `zstd` | нет (явно) | нет | опц. |
| 7 | `unzip` | `ArchiveStudio` (`.zip`) | `unzip` | нет | нет | опц. |
| 8 | `unrar` | `ArchiveStudio` (`.rar`) | `unrar` | нет | нет | опц. |
| 9 | `mmdc` | `DiagramEditor` (Mermaid) | `mermaid-cli` (или `npm i -g @mermaid-js/mermaid-cli`) | нет | нет | опц. |
| 10 | `plantuml` | `DiagramEditor` (PlantUML) | `plantuml` | нет | нет | опц. |
| 11 | `dot` | `DiagramEditor` (Graphviz) | `graphviz` | нет | нет | опц. |
| 12 | `neato` | `DiagramEditor` (Graphviz) | `graphviz` | нет | нет | опц. |
| 13 | `fdp` | `DiagramEditor` (Graphviz) | `graphviz` | нет | нет | опц. |
| 14 | `circo` | `DiagramEditor` (Graphviz) | `graphviz` | нет | нет | опц. |
| 15 | `typst` | `FormulaEditor` (Typst) | `typst` | нет | нет | опц. |
| 16 | `latex` | `FormulaEditor` (LaTeX) | `texlive-basic` / `texlive-latex` | нет | нет | опц. |
| 17 | `pdflatex` | `FormulaEditor` (LaTeX) | `texlive-basic` / `texlive-latex` | нет | нет | опц. |
| 18 | `dvisvgm` | `FormulaEditor` (LaTeX → SVG) | `texlive-binextra` / `dvisvgm` | нет | нет | опц. |
| 19 | `rsvg-convert` | `DiagramEditor` / `FormulaEditor` (SVG → PNG) | `librsvg` | нет | нет | опц. |
| 20 | `wl-copy` | Копирование PNG/текста в буфер | `wl-clipboard` | `PACMAN_PKGS` (`:104`) | да (`:447`) | обяз. |
| 21 | `file` | Определение типа файла | `file` *(базовый пакет Arch)* | нет (явно) | нет | обяз. |
- **Прочее:** `graphql` (`python-graphql-core` или `graphql-core`) нужен только для запуска оффлайн-тестов `scripts/bridge.py:7`.

### 8.7. 10 сквозных потоков (`→`)

1. **Смена обоев и перекраска:** `WallpaperPicker.qml` → `scripts/.local/bin/devx-wall <path>` → `~/.cache/devx-current-wall` + `~/.cache/devx-current-wall.img` → `matugen image` → 10 `output_path` (`config/colors.json`, `hypr/colors.lua`, `kitty/colors-matugen.conf`, `fuzzel.ini`, `btop`, `cava`, `gtk-3.0`, `gtk-4.0`, `wal/devx-browser.css`, `fastfetch/config.jsonc`) → `post_hook` `pkill -USR1 kitty` (`config.toml:10`) → `hyprctl reload` (`devx-wall:152`) → повторное отключение `blur`/`shadow` при `~/.cache/devx-on-battery == 1` (`devx-wall:153-156`) → `pkill -USR1 -x kitty` и `pkill -USR1 -x cava` (`devx-wall:159-160`) → `Theme.qml` `FileView` (`watchChanges: true`) обновляет UI.
2. **Блокировка экрана:** `Super + L` (`hyprland.lua:169`) или `hypridle.conf:2` → `quickshell ipc call devx lock` → `SystemState.qml:219` → `closeAllOverlays()` → `quickshell -p Quickshell.shellPath("lock.qml")` → `SessionLock_Core.qml` + `pam/lock` (`pam_faillock` + `pam_unix`) + `LockSurface.qml` → активная тема `Lock*_UI.qml` из `Theme.uiLockStyle` + `lyrics_sync.py --daemon`.
3. **Интерактивный скриншот:** `Super + Shift + S` (`hyprland.lua:193`) → `scripts/.config/scripts/devx-screenshot.sh` → `hyprctl monitors -j` + `hyprctl clients -j` → `/tmp/devx-shot-meta.json` → `grim [-c] -o <mon> /tmp/devx-shot-freeze.png` → `quickshell -p "$HOME/.config/quickshell/screenshot.qml"` → `ScreenshotOverlay.qml` → `env DEVX_SHOT_* python3 screenshot_action.py` → буфер обмена / `~/Pictures/Screenshots/` / очистка `/tmp`.
4. **Открытие файла из `FileManager` в `CodeEditor` или студию:** `Super + E` → `FileManager.qml` → `studio_peek.py --peek` (превью) → двойной клик или `Enter` → `StudioRouter.routeOptionsForFile()` → `EditorService.openFromFileManager()` (`CodeEditorOverlay.qml`, `devx-codeeditor`) либо `StudioShell.qml` (`devx-studio`, одна из 7 студий).
5. **Редактирование файла внутри архива:** `ArchiveStudioView.qml` → `studio_archive.py --extract-temp` (с проверкой `archive_safety.py`) → `~/.cache/devx-studio/archive-tmp/...` → `EditorService` сохраняет правки → `EditorService.qml:544,560` вызывает `studio_archive.py --update-entry` → атомарная перепаковка в исходный архив.
6. **Открытие настроек и применение пресета ОС:** `Super + S` (`hyprland.lua:152`) → `quickshell ipc call settings toggle` → `Settings.qml` (`SettingsAppearance_UI.qml`) → запись `~/.config/quickshell/devx-ui.json` → `Theme.qml` (`uiCfgFile`, дебаунс `40ms`) + `ShortcutsDock.qml` (`uiCfgFile`, дебаунс `40ms`) применяют стиль/анимации/док.
7. **Воспроизведение локальной музыки:** `Super + P` (`hyprland.lua:151`) → `quickshell ipc call player toggle` → `playerLoader` (`shell.qml:165`) → `MusicPlayer.qml` → `scripts/music_backend.py --daemon` → `mpv` JSON IPC `/tmp/devx-music-mpv.sock` + waveform (`ffmpeg`) + тексты (embedded/sidecar/lrclib/lyrics.ovh) + кэш `~/.cache/devx-music/library_index.json`.
8. **Буфер обмена и OCR:** автозапуск `hyprland.lua:39` → `clip_daemon.py --watch` → `~/.local/share/quickshell/clipboard/{history.json,images/}` → `Super + V` (`hyprland.lua:156`) → `ClipboardHistory.qml` → клик OCR → `ocr_helper.py --image --id --mode` → `tesseract` → обновление `history.json`.
9. **Запись экрана:** `BarDown_UI.qml:479` (или `quickshell ipc call devx toggleRecord`) → `SystemState.qml:522-550` → `wf-recorder` или `gpu-screen-recorder` → `$HOME/Videos/Recordings/rec_YYYY-MM-DD_HH-MM-SS.mp4` → повторный вызов → `pkill -INT` → OSD `"~/VIDEOS/RECORDINGS"`.
10. **Смена стиля/данных виджета:** `SettingsWidgets_UI.qml` или `WidgetEditorView.qml` → `widgets_devices.py` / `widgets.json` → `quickshell ipc call widgets reload` (`qs ipc call widgets reload` в `WidgetEditorView.qml:267`) → `DesktopWidgets.qml` пересоздаёт слои `devx-widget-<id>` и `CustomWidgetRenderer.qml`.

---

## 9. Шпаргалка: «Задача → какие файлы править»

| Задача | Основные файлы |
|---|---|
| Поменять цвета/токены Matugen | `matugen/.config/matugen/templates/devx-colors.json`, `matugen/.config/matugen/config.toml` *(не `config/colors.json`!)* |
| Добавить/изменить пресет ОС или профиль анимации | `quickshell/.config/quickshell/theme/Theme.qml:71-124`, `quickshell/.config/quickshell/components/Settings/SettingsAppearance_UI.qml` |
| Добавить глобальный хоткей Hyprland | `hypr/.config/hypr/hyprland.lua:142-225`, `quickshell/.config/quickshell/scripts/settings_manager.py` |
| Добавить/изменить правило размытия слоя | `hypr/.config/hypr/hyprland.lua:285-290` (`quickshell-blur`) |
| Изменить глобальный оверлей / запись экрана / `devx` IPC | `quickshell/.config/quickshell/services/SystemState.qml`, `quickshell/.config/quickshell/shell.qml` |
| Добавить вкладку в `Settings` | `quickshell/.config/quickshell/components/Settings/Settings.qml:1136-1155,2828-3215` + новый `Settings*_UI.qml` |
| Добавить стиль `LockScreen` | Новый `Lock*_UI.qml` в `components/LockScreen/`, регистрация в `LockSurface.qml` и `SettingsLockScreen_UI.qml:26-35` |
| Изменить фильтр/модуль `MainIsland` | `components/island/MainIsland.qml:159-169`, соответствующая подпапка в `components/island/`, `services/Config.qml` |
| Добавить расширение в роутинг студий | `services/StudioRouter.qml:118-225`, `scripts/studio_peek.py`, `services/EditorService.qml` |
| Поправить одну из 7 студий | `components/Studios/<Studio>View.qml` + соответствующий бэкенд (`studio_data.py`, `studio_archive.py`, `studio_render.py`, `archive_safety.py`) |
| Изменить логику деплоя/пакетов | `install.sh` (`PACMAN_PKGS`, `AUR_CORE`, `AUR_EXTRA`, `DIR_MAP`, `post_setup`, `final_check`) |
| Изменить переключение обоев / fallback | `scripts/.local/bin/devx-wall`, `quickshell/.config/quickshell/scripts/wall_analyzer.py`, `components/Wallpaper/WallpaperPicker.qml` |
| Починить меню Bluetooth / аудио | `components/Blueteeth/Blueteeth.qml`, `scripts/blueteeth_helper.py`, `services/AudioService.qml` |
| Перегенерировать палитру без смены обоев | `DEVX_ONLY_MATUGEN=1 ~/.local/bin/devx-wall "$(cat ~/.cache/devx-current-wall)"` (`devx-wall:63` пропускает перезапуск демона обоев) |
| Сверить актуальность `ARCHITECTURE.md` | Команды быстрой проверки в разделе `11.5` |

---

## 10. Техдолг, баги, заглушки, расхождения и `UNVERIFIED`

### 10.1. Критичные / безопасность и git-гигиена
1. **Секретный/персональный файл `denpa-jellyfin.json` в git:** `quickshell/.config/quickshell/denpa-jellyfin.json` имеет статус `tracked`, не внесён в `.gitignore` и содержит непустые ключи `url` и `apiKey` (значения в документацию не копировались).
2. **Файлы в git вопреки `.gitignore`:** `quickshell/.config/quickshell/github_user.txt` (`.gitignore:34`) и `quickshell/.config/quickshell/reminders.json` (`.gitignore:35`) остаются `tracked` (требуется `git rm --cached`).
3. **Автогенерируемые выходы Matugen в git:** отслеживаются 7 из 10 `output_path`: `colors.json`, `colors-matugen.conf`, `devx.theme`, `cava/themes/devx`, `gtk-3.0/colors.css`, `gtk-4.0/colors.css`, `fastfetch/config.jsonc` (`hypr/colors.lua` и `fuzzel/fuzzel.ini` уже в `.gitignore`).

### 10.2. Реальные баги и расхождения в коде
4. **Несуществующий IPC-вызов:** `components/Overview/WorkspaceOverview.qml:698` вызывает `quickshell ipc call settings openTab appearance`, тогда как `shell.qml:197-204` экспортирует `tab(name: string)`, а не `openTab`.
5. **Дублирование ключей питания:** `devx-power.json` дублирует **15** ключей из `devx-ui.json` (`adaptiveIdle`, `cmdLock`, `cmdScreenOff`, `cmdScreenOn`, `confirmSec`, `idleEnabled`, `keepAwake`, `keepAwakeUntil`, `lockSec`, `nightFrom`, `nightScreenOffSec`, `nightTo`, `respectInhibit`, `screenOffSec`, `suspendSec`); уникальными для `devx-power.json` остаются только `torrentHoldSec` и `wifiStopMinutes`. При этом `power_status.py` не читает ни один из них (только `~/.cache/devx-on-battery` и `~/.cache/devx-current-wall.img`).
6. **Неиспользуемый файл `ui_style.json`:** `quickshell/.config/quickshell/ui_style.json` отслеживается в git, но имеет **0** ссылок по всему репозиторию.
7. **Дублирование координат погоды:** `config/settings.json` (`city`, `latitude`, `longitude`) и `island.json` (`weather.city`, `weather.lat`, `weather.lon`) независимо хранят координаты Ташкента (`41.2995, 69.2401`).
8. **Двойной `SIGUSR1`, `pkill` без `-x` и `pkill -f`:**
   - `matugen/.config/matugen/config.toml:10` шлёт `pkill -USR1 kitty || true` (без `-x`);
   - `scripts/.local/bin/devx-wall:159-160` повторно шлёт `pkill -USR1 -x kitty` (двойной сигнал на каждую смену обоев) и `pkill -USR1 -x cava`, тогда как у `[templates.cava]` в `config.toml:24-26` отсутствует `post_hook`;
   - `pkill -f` используется в `SystemState.qml:525` (`gpu-screen-recorder`), `ffpick:7`, `devx-screenshot.sh:10`.
9. **Регистр пути записи экрана:** OSD в `SystemState.qml:526` показывает `"~/VIDEOS/RECORDINGS"`, тогда как реальный каталог записи — `"$HOME/Videos/Recordings/"` (`SystemState.qml:535-536`).
10. **`devx-wall` без аргументов, при пустом `CACHED_THUMB` и без `-c`:** при отсутствии аргумента/файла завершается с `exit 1` (`devx-wall:2-3`); при видео с пустым `CACHED_THUMB` вызывает `ffmpeg -y -ss 00:00:01 -i "$WALL" -vframes 1 ~/.cache/devx-current-wall.webp` (`devx-wall:50-55`, для роликов короче 1 сек кадр может не создаться, а при возврате на статичную картинку файл не удаляется); все 3 ветки `matugen` (`devx-wall:140,142,144`) вызываются **без** явного `-c ~/.config/matugen/config.toml`.
11. **`chmod +x` в `install.sh:396`:** пропущены `qedit` и `qstudio` (сейчас в git у них стоит `100755`, но `install.sh` не восстанавливает бит).
12. **Мёртвые артефакты `fastfetch`:** `scripts/.local/bin/fflogo-apply:30,41` пишет `anim`/`static` в `.mode` и копирует `logo.gif`, но никто в репозитории не читает `.mode` или `logo.gif`; `config.jsonc` всегда переписывается на `logo.png` и затирается при запуске `matugen`.
13. **Неиспользуемый env-параметр `DEVX_SHOT_CURSOR`:** `ScreenshotOverlay.qml:363` передаёт `DEVX_SHOT_CURSOR` в `screenshot_action.py`, хотя флаг курсора `-c` для `grim` применяется раньше в `devx-screenshot.sh:76-106`.
14. **Лишние шрифты в `font/.local/share/fonts/DevX-Desk/`:** `Doto[ROND,wght].ttf`, `SpaceMono-Bold.ttf`, `SpaceMono-Regular.ttf` установлены в пакет шрифтов, но имеют **0** ссылок в коде (используется только `Space Grotesk` в `Theme.qml:90`).
15. **Отсутствующий `graphql` для `scripts/bridge.py`:** `bridge.py:7` требует модуль `graphql` (`python-graphql-core` / `graphql-core`), не включённый в `install.sh` и отсутствующий в текущем окружении.
16. **Жёсткий вызов `qs log` в `DevxFilter.qml`:** строки `258` и `314` вызывают `qs` без fallback на `quickshell`.
17. **Отсутствие бинда разворачивания `special:minimized`:** `Super + Shift + M` (`hyprland.lua:164`) прячет окно, но вернуть его клавиатурой нельзя — только кликом в `ShortcutsDock`.
18. **Устаревшие комментарии и `README.md`:**
    - `shell.qml:146` упоминает `Super + H` для плеера (реально `Super + P`, а `Super + H` — `pseudo()`).
    - `shell.qml:193` указывает `8900 строк QML` для `Settings` (реально `components/Settings/` = `10523` строки, `Settings.qml` = `3221`).
    - `README.md` (`32` строки) содержит случайный тестовый QML-сниппет (`Rectangle { id: btn ... }`), а не документацию проекта (совпадает с описанием в разделе `1.8`).
19. **Невызываемые изнутри репозитория IPC-методы (таблица `8.1`):**
    - (а) вероятно мёртвые внутренние хендлеры: `bar reloadStyle`, `cc reloadStyle`, `overview reloadStyle`, `overview toggle` (открытие идёт через `devx toggleOverview`);
    - (б) потенциальный внешний CLI-API (не зовутся из репо, но осмысленны для скриптов/пользователя): `player` (`open`, `playPause`, `next`, `prev`, `playFile`), `youtube` (`open`, `close`), `blueteeth` (`open`, `close`), `editor` (`setMode`, `close`), `studio` (`toggle`, `close`), `island` (`wake`, `setAutoHide`, `close`), `devx` (`toggleRecord`, `toggleDnd`), `settings` (`power`, `powerAction`, `setStyle`, `perf`), `widgets` (`toggleEdit`), `shortcuts` (`reload`, `toggleAutoHide`, `setLaunchAnim`).
20. **Отсутствующие конфиги, пустые артефакты и крайние случаи:** `cava/.config/cava/config` и `btop/.config/btop/btop.conf` отсутствуют в репозитории (есть только сгенерированные Matugen выходы `cava/themes/devx` и `btop/themes/devx.theme`); `scripts/.local/share/applications/qedit.desktop` — пустой файл (`0` байт); `matugen/.config/matugen/templates/hyprlock.conf` — пустой неподключённый шаблон (`0` байт); `scripts/ui.py` — standalone тестовый скрипт без вызывающих; `components/Launcher/emoji.py` — оффлайн-генератор с правами `0o644`.
21. **`quickshell:sidebarRight` и `quickshell:sidebarLeft`:** легаси-правила в `hyprland.lua:311-320`, унаследованные от чужих конфигов `end-4`; в текущем QML-коде `DevX-Desk` эти слои не создаются.

### 10.3. `UNVERIFIED`
- Точные версии `Quickshell` и `Matugen` в целевой системе (не зафиксированы в репозитории; в `install.sh` используются пакеты без пиннинга версий).
- Фактическая совместимость `scripts/studio_render.py` с необязательными внешними пакетами (`mmdc`, `plantuml`, `latex`, `pdflatex`, `dvisvgm`, `typst`, `dot`/`neato`/`fdp`/`circo`), если они не установлены.
- Поведение `DevxFilter.qml` OTA-обновления (строки `530-550`) при конфликте веток и не-symlink установке.
- Поведение `quickshell -p` при старте на чужих конфигурациях мониторов и отсутствии `pam_faillock`.

### 10.4. Приоритетный чеклист улучшений DevX-Desk (P0–P3)

> План на будущее; в рамках обновления `ARCHITECTURE.md` код не меняется.

- **`P0` (безопасность и гигиена git):** убрать `denpa-jellyfin.json` из git (`git rm --cached`), добавить в `.gitignore`, создать `denpa-jellyfin.example.json` и ротировать ключ; выполнить `git rm --cached` для `github_user.txt`, `reminders.json` и 7 tracked выходов Matugen.
- **`P1` (явные баги и проверки):** исправить `WorkspaceOverview.qml:698` (`openTab` → `tab`), `SystemState.qml:526` (`"~/VIDEOS/RECORDINGS"` → `"~/Videos/Recordings"`), убрать мёртвый `DEVX_SHOT_CURSOR` в `ScreenshotOverlay.qml:363` (или использовать в `screenshot_action.py`), обернуть удаление `tmp_ocr` в `try/finally`, добавить smoke-чек скрипт для IPC / `+x` / `.gitignore` / JSON (и решить судьбу `bridge.py` + `python-graphql-core`).
- **`P2` (надёжность и чистка):** добавить `qedit`/`qstudio` в `chmod +x` (`install.sh:396`), расширить `final_check` (`wpctl`, `brightnessctl`, `wl-paste`, `tesseract`, `satty`/`swappy`, `awww`/`swww`, `mpvpaper`, `wf-recorder`/`gpu-screen-recorder`, `yt-dlp`, `hypridle`, `notify-send`), передавать `-c ~/.config/matugen/config.toml` во всех ветках `matugen` в `devx-wall`, убрать двойной `SIGUSR1` и `pkill` без `-x` / `pkill -f`, добавить `post_hook` для `cava`, положить базовые `btop.conf` и `cava/config`, добавить бинд возврата из `special:minimized`, сделать fallback `qs`/`quickshell` в `DevxFilter.qml:258,314`, учитывать `transform` монитора в `devx-screenshot.sh`, обработать видео `< 1s` в `devx-wall`, объединить дубли (`devx-power.json` ↔ `devx-ui.json`, `settings.json` ↔ `island.json`), заменить QML-сниппет в `README.md` на документацию, принять решение по мёртвым артефактам (`ui_style.json`, `fastfetch/.mode` + `logo.gif`, `Doto`, `SpaceMono`, `hyprlock.conf`, `qedit.desktop`, комментарии `shell.qml:146,193`).
- **`P3` (масштабирование и сопровождение):** декомпозировать мега-файлы (`FileManager.qml`, `Settings.qml`, `Blueteeth.qml`), перевести вкладки `0–2` в `Settings.qml` на ленивые `Loader`, зафиксировать проверенные версии `Hyprland`/`Quickshell`/`Matugen`.

---

## 11. Навигация по мега-файлам, геометрии и логике

### 11.1. Карта диапазонов строк (все 19 файлов `> 1200` строк)

> Все пути указаны относительно `quickshell/.config/quickshell/`. Счётчик строк соответствует фактическому `wc -l`.

#### `components/FileManager/FileManager.qml` (4542 строки)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `21–396` | `id: root`, `findById`, `onColor`, `r()`, `dur()`, `applyUiCfg`, `FileView` (`L367`) | Окно `PanelWindow`, движок стиля/анимаций, загрузка `devx-ui.json` |
| `397–742` | `MANGA EDIT ENGINE`, `triggerShuchusenImpact`, `triggerTerritoryExpansion` | Эффекты `Shūchūsen`, `Katakana SFX` (`L497`), `Whip-Zoom` (`L541`), `Territory Grid` (`L641`) |
| `743–1426` | `focusMainKeys`, `makeTab`, `ensureTabsInitialized`, `updateActiveTabAfterLoad`, `switchToTab`, `closeTab`, `goForward` | Вкладки, история навигации, скролл и фокус клавиатуры |
| `1427–1736` | `currentWindowRect`, `morphIntoStudio`, `restoreFromEditor`, `WlrLayershell.namespace` (`L1719`), `Component.onCompleted` (`L1727`) | Морф-переходы в `CodeEditor`/студии, свойства слоя (`devx-filemanager`, `Top`, `OnDemand`) |
| `1743–2210` | `applyFmState`, `saveFmStateNow`, `id: statusToastTimer`, `toggleMarkItem`, `getTargetPaths`, `toggle`, `applyFilter` | Персистентность `filemanager_state.json`, выделение, фильтр и тосты |
| `2211–2672` | `triggerGridImpulse`, `isStudioPeekable`, `updatePreview`, `iconFor` | Физика сетки, проверка превью студий (`studio_peek.py`), иконки |
| `2673–3034` | `runShellOp`, `commitAction`, `copyOrCutTargets`, `duplicateSelected`, `copyContentToSystem`, `Timer` (`L3001`) | Операции над ФС, буфер обмена и отложенные задачи |
| `3035–4518` | `id: listProc`, `id: previewProc`, `Connections` (`L3233`), `Process` (`L3273`) | Асинхронные процессы (`file_manager.py`, `studio_peek.py`) и вёрстка главного окна |
| `4519–4542` | `id: listViewComp`, `id: gridViewComp` | Ленивые `Component` для списка и сетки (`FileManagerListView_UX`, `FileManagerGridView_UX`) |

#### `components/Settings/Settings.qml` (3221 строка)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `27–146` | `PanelWindow`, `id: root`, `Курсор` (`L75`), `Виджеты` (`L109`) | Окно настроек, состояние курсора и галереи виджетов |
| `147–660` | `СТИЛЬ-ДВИЖОК` (`L147`), `Анимации` (`L213`), `Питание / экран` (`L259`), `Вычисляемое оформление` (`L499`) | Пресеты ОС, анимационные токены, легаси-поля питания и производные цвета |
| `661–1079` | `applyPreset`, `resetMotion`, `applyCfg`, `powerCmd`, `runPower`, `cancelPending`, `screenOn`, `extendSchedule`, `setKeepAwake`, `id: replayTimer`, `id: windowAnimTimer` | Применение стилей/движения, сохранение конфига и прокси-команды питания |
| `1080–1705` | `markTabVisited`, `navItems` (`L1136-1155`), `reloadState`, `saveWidgetSettings`, `selectMonitor`, `filteredCursors`, `startCapture`, `mapKeyEventToHypr`, `applyCursorSettings`, `toggleWinMaximize`, `searchInstalledApps` | Навигация по 8 вкладкам, управление мониторами, курсором, биндами и пин-приложениями дока |
| `1706–1893` | `FileView` (`L1706`), `WlrLayershell.namespace` (`L1745`), `id: statusClearTimer`, `id: tabRevealAnim`, `Process` (`L1785`), `Timer` (`L1809`, `L1851`) | Hot-reload, свойства слоя (`devx-settings`, `Top`, `OnDemand`), анимации вкладок и `settings_manager.py` |
| `1894–2827` | `UI-КИТ` (`L1894`), `saveGithubUser` (`L1902`), `id: navFlick` (`L2243`), `id: tabHost` (`L2808`) | Каркас окна, левое меню `CH.01–CH.08`, заголовок и контейнер вкладок |
| `2828–3138` | `ВКЛАДКА 0: DISPLAY` (`L2828`), `ВКЛАДКА 1: CURSOR` (`L2962`), `ВКЛАДКА 2: KEYBINDINGS` (`L3056`) | Встроенная вёрстка вкладок `0–2` (всегда инстанцированы в `Settings.qml`) |
| `3139–3221` | `ВКЛАДКА 3` (`L3139`), `ВКЛАДКА 4` (`L3152`), `ВКЛАДКА 5` (`L3165`), `ВКЛАДКА 6` (`L3178`), `TAB 7` (`L3205`) | Ленивые `Loader` на `SettingsWidgets_UI`, `SettingsAppearance_UI`, `SettingsMotion_UI`, `SettingsScreenshot_UI`, `SettingsLockScreen_UI` |

#### `components/Blueteeth/Blueteeth.qml` (2774 строки)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `21–394` | `PanelWindow`, `DEVX STYLE ENGINE` (`L43`), `findById`, `onColor`, `r()`, `fs()`, `dur()` | Свойства стиля и хелперы масштабирования |
| `395–520` | `BLUETOOTH & AUDIO STATE` (`L395`), `WlrLayershell.namespace` (`L447`), `applyUiCfg`, `FileView` (`L475`), `triggerEditSlash` | Состояние контроллера/аудиовыходов, `devx-ui.json`, слой `devx-blueteeth` (`Overlay`, `Exclusive`) |
| `521–874` | `open`, `close`, `toggle`, `applyPayload`, `runCmd`, `refreshStatus`, `togglePower`, `startScan`, `toggleDevice`, `forgetDevice`, `switchSink`, `setVolume`, `toggleMute`, `Process` (`L833`) | IPC-жизненный цикл и вызовы `scripts/blueteeth_helper.py` |
| `875–1250` | `Main ink-framed panel` (`L1037`), `Katana slash sweep` (`L1197`) | Затемнитель, рамка панели и анимация открытия |
| `1251–1790` | `HEADER BAR` (`L1251`) | Заголовок, `WindowControls_UI`, тумблер питания и кнопка сканирования |
| `1791–2244` | `CH.01 // AUDIO OUTPUT` (`L1791`), `Output sink cards` (`L1927`) | Карточки аудиовыходов (динамики, Bluetooth, внешние) и ползунок громкости |
| `2245–2774` | `CH.02 // BLUETOOTH DEVICES` (`L2245`), `EDITORIAL FOOTER` (`L2715`) | Список сопряжённых/найденных устройств, действия connect/disconnect/forget и подвал |

#### `components/YouTube/YouTubeOverlay.qml` (2425 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `13–650` | `PanelWindow`, `ДВИЖОК СТИЛЯ И АНИМАЦИЙ` (`L17`), `findById`, `glass`, `dur` | Стилевой движок, синхронизация с `devx-ui.json`, палитра |
| `651–865` | `onExtensionsMutated`, `applyDenpaState`, `WlrLayershell.namespace` (`L791`), `MediaPlayer` (`L804`), `fmtMs` | Состояние DENPA, слой `devx-youtube` (`Overlay`, `OnDemand`/`Exclusive`), встроенный `MediaPlayer` |
| `866–1168` | `toggle`, `applyLibraryFilter`, `setSearchText`, `Component` (`L1057`), `runHelper` (`L1112`) | Открытие/закрытие, фильтры библиотеки, поиск и мост к `yt_helper.py` |
| `1169–1511` | `refresh`, `sourceFor`, `playExternalMpv`, `togglePlayback`, `saveKeybinds`, `loadLocal`, `loadChannel`, `addSubscription`, `pollMpvStatus`, `matchesKey` | YouTube/AniList/Jellyfin/Suwayomi запросы, внешний `mpv` и обработка хоткеев |
| `1512–1686` | `Process` (`L1512`, `L1566`, `L1596`) | Асинхронные процессы вызовов `yt_helper.py` |
| `1687–2425` | `Переключение вселенных` (`L1687`) | Интерфейс вкладок YouTube / Аниме / Манга / Библиотека / Расширения |

#### `components/Overview/WorkspaceOverview.qml` (2365 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `13–369` | `PanelWindow`, `IpcHandler` (`L33`), `ДВИЖОК СТИЛЯ` (`L40`), `lineMeta`, `applyUiCfg` | Слой `devx-overview` (`Overlay`, `Exclusive`), IPC `overview`, движок стиля |
| `370–680` | `normalizeAddr`, `unregisterWinTile`, `pinCurrentWaypoint`, `resolveDropTargets`, `updateDrag`, `finishDrag`, `matchesSearchTokens`, `initOverview` | Drag-and-drop окон между воркспейсами и токен-поиск |
| `681–905` | `refreshHyprState`, `focusClient`, `forceKillWindow`, `moveWindowToWorkspace`, `dispatchAppOnWorkspace`, `clearWorkspace`, `cycleOpacityPreset`, `videoThumbPath`, `wallForWorkspace` | Команды `hyprctl`, битый вызов `settings openTab` (`L698`), превью обоев |
| `906–1058` | `FileView` (`L920`), `Timer` (`L935`, `L947`, `L953`), `Process` (`L997`, `L1002`) | Опрос Hyprland, трекинг скорости wobble и `devx-ui.json` |
| `1059–1358` | `id: containerBox` (`L1075`) | Главный контейнер Blueprint-обзора, сетка воркспейсов |
| `1359–2365` | `TransitNetworkCanvas` (`L1359`) | Канвас метро-схемы маршрутов, миниатюры окон и интерактивные карточки |

#### `components/Settings/SettingsWidgets_UI.qml` (2305 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `1–195` | `id: widgetsTabRoot` (`L17`), `УРОВЕНЬ 1: Список папок стилей` (`L24`), `id: packM` (`L170`) | Корневая галерея паков (`Galaxy OneStyle`, `Material You 3`) |
| `196–395` | `УРОВЕНЬ 2: Внутри папки "Galaxy OneStyle"` (`L196`), `id: galNavFlick` (`L258`), `id: galCol` (`L392`) | Навигация внутри пака OneUI |
| `396–1117` | `// BATTERY` (`L396`), `PHOTO` (`L524`), `SCREEN TIME` (`L572`), `GAMES` (`L658`), `MUSIC` (`L706`), `WEATHER PACK` (`L778`), `CALCULATOR PACK` (`L872`), `TELEMETRY & COUNTERS PACK` (`L902`), `GITHUB PACK` (`L968`, `id: ghIn`), `SKILLS PACK` (`L1060`) | Карточки добавления/настройки виджетов первой группы OneUI |
| `1118–1631` | `// CALENDAR` (`L1118`), `TODAY` (`L1226`), `REMINDERS` (`L1274`), `ACTIVITY` (`L1322`), `ANALOG CLOCK` (`L1370`), `DUAL & DIGITAL CLOCK` (`L1468`) | Карточки календарей, напоминаний, активности и часов OneUI |
| `1632–1811` | `УРОВЕНЬ 2: Внутри папки "Material You 3"` (`L1632`), `id: m3NavFlick` (`L1694`), `id: m3Col` (`L1808`) | Навигация внутри пака Material You 3 |
| `1812–2305` | `Battery Pack` (`L1812`), `Calendars & Clock` (`L1900`), `Music` (`L1968`), `Screen Time` (`L2048`), `Weather & NASA Moon` (`L2096`), `Shapes` (`L2200`) | Карточки всех 6 виджетов `MaterialYou/` |

#### `scripts/music_backend.py` (1914 строк)

| Строки | Якорь (`def` / константа) | За что отвечает |
|---|---|---|
| `46–69` | `CACHE_ROOT`, `COVER_CACHE`, `LYRICS_CACHE`, `WAVE_CACHE`, `INDEX_CACHE`, `MPV_SOCK`, `AUDIO_EXTS`, `LRC_TS_RE`, `WORD_TS_RE` | Константы путей (`~/.cache/devx-music`, `/tmp/devx-music-mpv.sock`), расширений и regex лирики |
| `70–325` | `ensure_dirs`, `decode_bytes`, `parse_lrc_or_plain`, `parse_srt_vtt`, `parse_ass`, `find_case_insensitive_sidecar` | Парсеры `.lrc`/`.elrc`/`.srt`/`.vtt`/`.ass` и поиск sidecar-файлов |
| `326–563` | `ffprobe_info`, `parse_sylt_frame`, `extract_embedded_lyrics_candidates` | Извлечение встроенной лирики из FLAC, MP4/M4A, MP3 SYLT/USLT, OGG/Opus, WAV/AIFF, MKV/WebM |
| `564–886` | `clean_query_text`, `_http_get_json`, `_plain_to_auto_timed`, `fetch_online_lyrics_candidates`, `get_lyrics` | Онлайн-поиск (`lrclib.net`, `lyrics.ovh`) и приоритет источников лирики |
| `887–1042` | `format_lrc_ts`, `export_lrc`, `extract_cover`, `parse_bpm_val` | Экспорт `.lrc` с оффсетом, извлечение и кэширование обложек, парсинг BPM |
| `1043–1315` | `probe_track`, `scan_library` | Полный метаданный скан трека и инкрементальный индекс `library_index.json` |
| `1316–1376` | `compute_waveform` | Генерация 160-столбцового waveform через `ffmpeg` + `array` (без `numpy`) |
| `1377–1914` | `run_mpv_daemon`, `main`, `if __name__ == "__main__"` | Событийный мост к `mpv` JSON IPC (`observe_property`) и CLI-диспетчер |

#### `components/Settings/SettingsAppearance_UI.qml` (1838 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `31–478` | `Живое превью` (`L31`), `runPrimary`, `resetPreview`, `Wi-Fi` (`L135`), `Bluetooth` (`L149`), `Battery` (`L163`) | Интерактивная мини-карточка предпросмотра активного стиля |
| `479–648` | `Галерея системных стилей` (`L479`), `title: "System style"` (`L485`) | Сетка переключения 12 пресетов ОС (`Theme._stylePresets`) |
| `649–1414` | `id: dockSettingsCard` (`L651`), `selectSearchResult`, `Auto-hide` (`L989`), `id: searchDropList` (`L1153`) | Полный блок настроек дока `ShortcutsDock` (анимация запуска/наведения, размер иконок, автоскрытие, прозрачность, пин-приложения) |
| `1415–1448` | `Lock Screen Studio (10 Styles)` (`L1418`) | Переход на вкладку `7` (`SettingsLockScreen_UI.qml`) |
| `1449–1654` | `Цвет` (`L1449`), `Theme mode` (`L1469`), `Dark hours` (`L1491`), `Accent source` (`L1507`), `Custom hue` (`L1565`), `pick()`, `Dynamic color` (`L1643`) | Тёмная/светлая/авто тема, источник акцента, цветовой круг и Material You |
| `1655–1838` | `Микро-фильтр` (`L1655`), `Corner roundness` (`L1675`), `Window transparency` (`L1691`), `Density` (`L1713`), `Window size` (`L1729`), `Solid surfaces` (`L1815`) | Тонкая настройка скруглений, прозрачности, плотности, масштаба и плотных фонов |

#### `components/Studios/DataGridView.qml` (1617 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `24–150` | `Dataset & Pagination` (`L24`), `Sort & Filter` (`L39`), `SQL Console` (`L46`), `statusClearTimer` (`L97`), `resetAllState`, `syncColWidths`, `setColWidth` | Состояние таблицы, пагинации (`200` строк), Undo/Redo буфера и ширин колонок |
| `151–387` | `inspectFile`, `loadPage`, `runSqlQuery`, `stageCellEdit`, `stageInsertBlankRow`, `stageDeleteRow`, `undoPending`, `redoPending`, `rollbackPending`, `commitOrSave`, `exportData`, `openCellPopover` | Буфер pending changes, параметризованный Commit/Rollback и экспорт |
| `388–521` | `Process` (`L389`, `L414`, `L442`, `L473`, `L497`) | Асинхронные вызовы `scripts/studio_data.py` |
| `522–699` | `LEFT SIDEBAR` (`L522`) | Список таблиц SQLite, переход в `SchemaEditor` и метаданные файла |
| `700–1014` | `RIGHT WORKSPACE` (`L700`), `SQL Query Console Bar` (`L775`), `Search, Column Filter & Pending Transaction Bar` (`L869`) | SQL-строка, поиск, фильтр по колонке и кнопки Commit/Rollback |
| `1015–1617` | `Virtualized Data Table` (`L1015`), `Bottom Pagination & Telemetry Footer` (`L1511`) | Виртуализированная сетка с ресайзом заголовков, NULL/BLOB и подвал пагинации |

#### `scripts/yt_helper.py` (1455 строк)

| Строки | Якорь (`def` / константа) | За что отвечает |
|---|---|---|
| `22–41` | `STATE`, `CONFIG`, `MEDIA`, `SERVER`, `JELLYFIN_CFG`, `DRM_HOSTS`, `ANI`, `SOCK`, `FIELDS`, `EXT_FIELDS` | Константы путей, Env-переменных, Suwayomi/AniList/Jellyfin и GraphQL-полей |
| `42–162` | `read`, `load`, `update`, `auth_headers`, `request`, `gql_upload`, `gql`, `clock`, `card` | Хелперы состояния, HTTP/GraphQL-клиент и нормализация карточек |
| `163–336` | `_index_local_anime`, `_match_local_anime`, `jellyfin_cfg`, `jf_request`, `_index_jellyfin_anime`, `_jellyfin_episodes`, `_is_drm_url`, `save_anime_sources` | Локальный индекс аниме, интеграция с Jellyfin и фильтр DRM-хостов |
| `337–505` | `anime`, `local_url`, `classification`, `book` | Поиск/каталог AniList и нормализация тайтлов манги |
| `506–919` | `suwa` | Клиент локального сервера Suwayomi/Tachidesk (библиотека, главы, расширения, загрузка) |
| `920–1095` | `cookie_spec`, `yt`, `web`, `youtube`, `recommendations`, `mix` | Мост к `yt-dlp`, YouTube-поиск, рекомендации и миксы |
| `1096–1235` | `ipc`, `status`, `media` | Управление внешним `mpv` по JSON IPC (`denpa-mpv.sock`) и воспроизведение |
| `1236–1455` | `main`, `if __name__ == "__main__"` | Единый JSON CLI-диспетчер команд |

#### `components/Clipboard/ClipboardHistory.qml` (1384 строки)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `9–183` | `id: root`, `ДВИЖОК СТИЛЯ И АНИМАЦИЙ` (`L12`), `findById`, `glass`, `r()`, `fs()`, `dur()`, `applyUiCfg` | Синхронизация стиля с `devx-ui.json` и утилиты масштаба |
| `184–512` | `NLE MOTION ENGINE` (`L184`), `triggerWhipCut`, `triggerLinearWipe`, `triggerEqPulse`, `triggerRazorSlice`, `finishWithExportSlam` | Анимации монтажного стола, whip-cut и wipe при OCR/трансформации |
| `513–874` | `СОСТОЯНИЕ И ЛОГИКА` (`L513`), `syncInspectorForCurrent`, `applyTextTransform`, `setViewMode`, `runOcr`, `copyAndSaveOcr`, `activateCurrentItem`, `togglePinItem`, `deleteHistoryItem`, `requestClearUnpinned` | Управление историей буфера, фильтрами, трансформациями текста и OCR |
| `875–980` | `Timer` (`L875`), `Process` (`L881`, `L887`), `FileView` (`L910`, `L922`, `L941`, `L960`) | Вызовы `clip_daemon.py`/`ocr_helper.py`, чтение `history.json` и `clipboard_state.json` |
| `981–1238` | `PanelWindow` (`L981`), `WlrLayershell.namespace` (`L984`) | Полноэкранный слой `quickshell-clipboard` (`Overlay`, `Exclusive`), верхняя панель и инспектор |
| `1239–1384` | `MULTI-TRACK MAGNETIC TIMELINE` (`L1239`), `Component` (`L1241`) | Делегат таймлайна/ленты записей (`ClipboardTimeline_UX`) |

#### `components/Power/PowerMenu.qml` (1369 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `10–225` | `PanelWindow` (`L10`), `WlrLayershell.namespace` (`L17`), `r()`, `dur()`, `fs()` | Слой `devx-power-console` (`Overlay`, `Exclusive`), константы и состояния питания |
| `226–334` | `fmtDur`, `fmtClock`, `fmtLeft`, `formatSpeed`, `formatEta`, `powerCmd`, `screenOn`, `setKeepAwake`, `startTimerAtTarget` | Форматирование таймеров/скоростей и системные команды питания |
| `335–441` | `applyPowerCfg`, `savePowerCfg`, `id: saveCfgProc` (`L383`), `Process` (`L385`) | Персистентность `devx-power.json` и опрос `scripts/power_status.py` |
| `442–715` | `Process` (`L442`, `L462`), `updateClock`, `refreshStatus`, `evaluateWatcher`, `beginGraceCountdown`, `cancelGraceCountdown`, `Timer` (`L638–L715`) | Наблюдатель активности (Wi-Fi/торренты/простой) и отсчёт до действия |
| `728–892` | `cancelConfirmation`, `cyclePowerProfile`, `toggleHyprEcoMode` (`L740`), `switchCenterTab`, `triggerAction`, `executeAction`, `handleEscape` | Профили питания, запись `~/.cache/devx-on-battery` (`L746`), действия кнопок |
| `893–1369` | Вёрстка консоли | Композиция `PowerHeader_UI`, `PowerActionsWing_UI`, `PowerTelemetryWing_UI`, `PowerTimerView_UX`, `PowerWatcherView_UX` |

#### `components/Studios/SchemaEditorView.qml` (1363 строки)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `28–101` | `Schema Model State` (`L28`), `New DB Creation` (`L35`), `Live Migration Diff` (`L39`), `Drag-to-Connect FK` (`L49`), `Index & CHECK` (`L58`) | Модель схемы SQLite, состояние перетаскивания FK и создания новой БД |
| `102–308` | `startNewDbDraft`, `mutateTables`, `addNewTable`, `deleteSelectedTable`, `addColumnToSelected`, `removeColumnFromSelected`, `cycleColType`, `toggleColFlag`, `completeFkDrop` | Мутации таблиц, колонок, первичных/внешних ключей и `ON DELETE` правил |
| `309–414` | `loadSchema`, `refreshMigrationDiff`, `applyMigrationOrCreate`, `Process` (`L345`, `L368`, `L385`) | Асинхронные вызовы `scripts/studio_data.py` (чтение, дифф, применение миграции) |
| `415–834` | `VISUAL CANVAS WORKSPACE` (`L502`), `id: canvasFlick` (`L509`), `fkCanvas` (`L609`), `id: cardHdr` (`L635`) | Интерактивный холст карточек таблиц и кривых Безье внешних ключей |
| `835–1363` | `RIGHT INSPECTOR PANEL` (`L835`), `Status Bar` (`L1304`) | Инспектор колонок, составных индексов, `CHECK` и живой предпросмотр SQL-миграции |

#### `components/Wallpaper/WallpaperCdDeck_UX.qml` (1346 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `11–90` | `SHARED CLOCK` (`L11`), `luma`, `contrastOn`, `wrapIndex`, `syncActiveArtwork` | Общий таймер вращения, расчёт контраста и синхронизация обложки |
| `91–332` | `stepWallpaper`, `onVisibleChanged`, `onCurrentIndexChanged`, `triggerDiscDrop` | Переключение обоев, физика сброса диска и реакция на видимость |
| `333–443` | `ОСНОВНАЯ СЦЕНА` (`L333`), `MultiEffect` (`L373`) | Композиция диска CD/Blu-ray, бокса Jewel Case и револьверной орбиты |
| `444–1346` | `Маска кольца` (`L444`) | Суперсэмплинг маски (2x без `layer.samples: 4`), визуальные слои и интеракции |

#### `components/Bar/BarUp_UI.qml` (1340 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `21–139` | `triggerKatanaSlash`, `triggerChromaBurst`, `triggerMicroShake`, `triggerSheathGlint`, `triggerClipScan`, `Timer` (`L134`) | Состояния и анимации визуальных эффектов Katana Slash |
| `140–392` | `luaStr`, `hyprWorkspace`, `hyprFocusWindow`, `hyprCloseWindow`, `hyprCycleWindow`, `handleClipboardModifiers`, `matchAppRule`, `wsBestGlyph`, `focusClient`, `closeClient` | Диспетчеры Hyprland, иконки окон и обработка кликов/колёсика |
| `393–623` | `Ink-Matte Dual-Rim` (`L403`), `Halftone Screentone` (`L483`), `Katana Slash Line` (`L521`), `Sheath Slide` (`L547`), `Clipboard Blade Scan` (`L559`) | Фон верхней капсулы бара и декоративные эффекты |
| `624–849` | `ТРЕК ВОРКСПЕЙСОВ` (`L624`), `Magnetic Hover Ghost` (`L642`), `Split-Shift Reassembly` (`L689`), `Liquid Blade Stretch` (`L706`) | Вертикальный трек рабочих столов и жидкостная анимация индикатора |
| `850–997` | `SPECIAL WORKSPACE` (`L850`), `id: winModeBtn` (`L908`), `id: winCycleBtn` (`L952`) | Индикаторы special workspace, режима окна, submap и статуса буфера |
| `998–1340` | `МАНГА-ПАНЕЛЬ ЖИВОГО ПРЕВЬЮ ОКОН` (`L998`), `COPY LIST` (`L1128`) | Всплывающее превью окон (`ScreencopyView`) и копирование списка |

#### `components/Player/MusicPlayer.qml` (1304 строки)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `9–284` | `PanelWindow`, `id: root`, `findById`, `FileView` (`L165`), `anchors` (`L277`), `WlrLayershell.namespace` (`L281`) | Полноэкранный слой `devx-musicplayer` (`Top`, `ExclusionMode.Ignore`, `OnDemand`), стиль из `devx-ui.json` |
| `285–368` | `musicStateFile` (`L288`), `saveStateTimer` (`L295`), `toastTimer` (`L296`), `gridImpulseAnim` (`L302`), `scheduleSaveState`, `showToast` | Персистентность `music_state.json` и уведомления плеера |
| `369–603` | `MPV EVENT-DRIVEN DAEMON` (`L369`), `sendMpv`, `id: cavaProc` (`L427`), `Process` (`L485`, `L551`, `L580`) | Мост к `scripts/music_backend.py --daemon`, CAVA, сканирование и загрузка лирики/waveform |
| `604–939` | `toggle`, `closePlayer`, `toggleFavorite`, `switchSection`, `searchLyricsOnline`, `playTrackWithRitual`, `playPause`, `nextTrack`, `seekToMs`, `cycleSpeed`, `toggleReverb`, `nudgeOffset`, `exportCurrentLrc`, `createPlaylist`, `moveSelection` | Вся логика воспроизведения, очереди, плейлистов, эффектов и оффсета `.lrc` |
| `940–1304` | `FULLSCREEN MINIMALIST INTERFACE` (`L940`) | Сцена Y2K CD Deck, `MusicCdStage_UX`, `MusicLyrics_UI`, `MusicCava_UI`, `MusicWaveform_UX`, `MusicBottomDock_UI` |

#### `components/FileManager/FileManagerTopBar_UI.qml` (1266 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `1–240` | `id: topBarRoot` (`L27`) | Прокси-свойства, стили и левые кнопки навигации (назад/вперёд/вверх) |
| `241–642` | `хлебные крошки` (`L241`), `id: tabsFlick` (`L399`), `id: tabsRow` (`L457`), `id: tabsRepeater` (`L467`) | Интерактивные крошки пути и полоска вкладок-томов `VOL.01`, `VOL.02` |
| `643–972` | `Кнопка новой вкладки` (`L643`), `id: searchCapsule` (`L715`), `id: searchInput` (`L761`), `Filter (/)` (`L905`) | Добавление вкладки и строка мгновенного фильтра |
| `973–1266` | `Сортировка` (`L973`), `Скрытые файлы` (`L1037`), `Grid / List` (`L1097`), `Yazi` (`L1159`), `Thunar` (`L1213`) | Кнопки сортировки, скрытых файлов, вида и внешнего открытия (`Yazi`, `Thunar`) |

#### `components/island/MainIsland.qml` (1247 строк)

| Строки | Якорь (`id` / `function` / секция) | За что отвечает |
|---|---|---|
| `15–192` | `PanelWindow`, `id: islandWindow`, `IpcHandler` (`L31`), `WlrLayershell.layer` (`L73`), `filterItems` (`L159-169`) | Слой (`Top`, `ExclusionMode.Ignore`, `OnDemand`/`None`), IPC `island`, 9 режимов острова |
| `193–453` | `tabStatusColor`, `wake`, `_applyBurstItem`, `triggerTransientBurst`, `switchToFilterId`, `nextMode`, `prevMode`, `selectMode`, `collapse` | Логика 3 состояний (`dormant` → `compact` → `expanded`) и временных вспышек |
| `454–526` | `clockFilter`, `mediaFilter`, `systemFilter`, `weatherFilter`, `networkFilter`, `pomoFilter`, `notifsFilter`, `devxFilter` | Экземпляры фильтров острова (плюс `feedsFilter` далее) |
| `527–682` | `Timer` (`L527`, `L536`, `L549`, `L559`, `L572`, `L668`), `Connections` (`L589`, `L655`), `appGlyph` (`L625`) | Таймеры автоскрытия/прогресса тоста и подписки на сервисы |
| `683–1247` | `id: leftPill` (`L683`), `id: rightPill` (`L732`), `id: islandCard` (`L798`) | Левая/правая отсоединённые капсулы (`DetachedPill_UX`) и главный корпус острова |

#### `components/Launcher/charms.js` (1967 строк)

- `L4–46`: массив `KAOMOJI` (`[вставка, поисковые слова]`).
- `L47`: строка `SYMBOLS` (стрелки, матсимволы, валюты, спецзнаки).
- `L49–51`: комментарии с правилами генерации из `components/Launcher/emoji.py` (до Unicode Emoji `17.0`, `ё` → `е`).
- `L52–1967`: массив `EMOJI` (`[символ, слова en/ru]`, заканчивается флагами). Логики/функций внутри файла нет — чистый справочник данных.

### 11.2. Неочевидная связка «логика vs UI» (куда идти сразу)

| Фича / вопрос | Кажется, что лежит в | На самом деле логика в | UI / кнопка в | Конфиг / кэш |
|---|---|---|---|---|
| Запись экрана | `components/ControlCenter/` | `services/SystemState.qml:522-550` (`toggleScreenRecord`, `wf-recorder` / `gpu-screen-recorder`) | `components/Bar/BarDown_UI.qml:479` и IPC `devx toggleRecord` | `$HOME/Videos/Recordings/` |
| Вкладки `Settings` | Все в `Settings*_UI.qml` | `0–2` встроены в `Settings.qml:2828-3138`; `3–7` — ленивые `Loader` (`Settings.qml:3139-3213`) | `Settings.qml:1136-1155` (`navItems`) | `devx-ui.json`, `hyprland.lua`, `screenshot.json` |
| Управление питанием | Вкладка в `Settings.qml` | `components/Power/PowerMenu.qml` (плюс легаси-прокси `settings power`/`powerAction` в `shell.qml:199-200`) | `PowerMenu.qml` (`Super + M`) | `devx-power.json` (`power_status.py` его не читает!) |
| Standalone оверлеи | Внутри `shell.qml` | Отдельные процессы `quickshell -p ~/.config/quickshell/...` (`lock.qml`, `screenshot.qml`, `AppLauncher.qml`, `ClipboardHistory.qml`, `LogoPicker.qml`) | `hyprland.lua`, `SystemState.qml:219`, `devx-screenshot.sh`, `ffpick` | `pam/lock`, `/tmp/devx-shot-*` |
| Сворачивание окон `special:minimized` | Хоткей возврата в `hyprland.lua` | Сворачивает `hyprland.lua:164` и кнопка `hyprbars` (`:377`); возврата клавиатурой нет | Клик в `components/shortcuts/ShortcutsDock.qml` (`minimizedOriginMap`) | — |
| Флаг энергосбережения `devx-on-battery` | Только `BatteryService.qml` | Пишут `BatteryService.qml:70` и `PowerMenu.qml:746` | `PowerMenu.qml`, `BatteryService.qml` | `~/.cache/devx-on-battery` (применяет `devx-wall:153-156`) |
| Правка файла внутри архива | Только `ArchiveStudioView.qml` | `studio_archive.py` + `archive_safety.py` + `EditorService.qml:544,560` | `ArchiveStudioView.qml` → `CodeEditorOverlay.qml` | `~/.cache/devx-studio/archive-tmp/` |
| Поиск эмодзи в лаунчере | `components/Launcher/emoji.py` | Рантайм-поиск по `components/Launcher/charms.js` (`emoji.py` — оффлайн-генератор, не вызывается) | `Launcher/` (`AppLauncher.qml`) | `launcher_state.json` |
| Тексты песен (3 разных места) | Один общий модуль | `LockScreen/lyrics_sync.py` (LockScreen), `scripts/lyrics_reader.py` (`M3MusicPackWidget`), `scripts/music_backend.py` (`MusicPlayer`) | `LockSurface.qml`, `M3MusicPackWidget.qml`, `MusicPlayer.qml` | `/tmp/devx-lyrics-cache/`, `/tmp/devx_lyrics_*.txt`, `~/.cache/devx-music/lyrics/` |
| Курсор на скриншотах | `DEVX_SHOT_CURSOR` в `screenshot_action.py` | Читает `scripts/.config/scripts/devx-screenshot.sh:76-106` (флаг `-c` для `grim`); `DEVX_SHOT_CURSOR` из `ScreenshotOverlay.qml:363` не используется | `SettingsScreenshot_UI.qml`, `ScreenshotOverlay.qml` | `screenshot.json` |
| Координаты погоды | Один общий конфиг | `config/settings.json` (`astro_fetch.py`, `SystemState.qml`) vs `island.json` (`services/Config.qml`, `MainIsland.qml`) | `WeatherPackWidget.qml`, `CcWeatherCard_UI.qml`, `WeatherFilter.qml` | `~/.cache/quickshell/astro/` |
| Бэкенд виджетов и экранного времени | Отдельно в каждом виджете | Общий `scripts/widgets_devices.py` | `DesktopWidgets.qml:27`, `Settings.qml:1132`, `WidgetEditorView.qml:26` | `widgets.json`, `screentime.json`, `reminders.json` |
| Сайдбары `quickshell:sidebarRight`/`Left` | Модули внутри `DevX-Desk` | Легаси-правила в `hyprland.lua:311-320` от чужих конфигов `end-4`; в коде DevX-Desk слоёв нет | — | — |
| `denpa-jellyfin.json` | Шаблон без секретов | Отслеживаемый в git файл с непустыми `url` и `apiKey` (читает `yt_helper.py:30`) | `YouTubeOverlay.qml` | `denpa-jellyfin.json` |

### 11.3. Экранная геометрия, `WlrLayer`, `anchors`, `ExclusionMode` и `keyboardFocus`

| Окно / файл:строка | Тип | Namespace | `WlrLayer` | Anchors / размер | Margins | `ExclusionMode` / `exclusiveZone` | `keyboardFocus` | Режим показа |
|---|---|---|---|---|---|---|---|---|
| `lock.qml:77` + `SessionLock_Core.qml:105` | `WlSessionLock` | — | *(session lock)* | полный экран | — | — | *(системный lock)* | `quickshell -p ~/.config/quickshell/lock.qml` |
| `screenshot.qml:7` | `PanelWindow` | `devx-screenshot` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` | `quickshell -p ~/.config/quickshell/screenshot.qml` |
| `Bar/Bar.qml:422` | `PanelWindow` | default | default (`Top`) | `left, top, bottom`; `implicitWidth: islandMargin + islandWidth + 8` | `—` | `exclusiveZone`: `islandMargin + islandWidth` (либо `0` в autoHide) | default (`None`) | `SystemState.barVisible` (на каждый экран) |
| `island/MainIsland.qml:15` | `PanelWindow` | default | `Top` | `top, left, right`; `implicitHeight: 340` | `—` | `ExclusionMode.Ignore` | `OnDemand` при вводе / ответе на тост, иначе `None` | `SystemState.barVisible` |
| `shortcuts/ShortcutsDock.qml:724` | `PanelWindow` | `devx-shortcuts-dock` | `Top` | `bottom, left, right`; `implicitHeight: dockBodyH + 220` | `—` | `dockAutoHide ? Ignore : Normal` | `OnDemand` при `ctxMenuOpen`, иначе `None` | делегат по экранам |
| `ControlCenter/ControlCenter.qml:9` | `PanelWindow` | default | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `OnDemand` при открытии, иначе `None` | `SystemState.controlCenterOpen \|\| openProg > 0.005` |
| `Blueteeth/Blueteeth.qml:21` | `PanelWindow` | `devx-blueteeth` | `Overlay` | `top, bottom, left, right` | `—` | default | `Exclusive` при открытии, иначе `None` | `blueteethLoader` |
| `Clipboard/ClipboardHistory.qml:981` | `PanelWindow` | `quickshell-clipboard` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` | standalone (`Super + V`) |
| `CodeEditor/CodeEditorOverlay.qml:16` | `PanelWindow` | `devx-codeeditor` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `OnDemand` при `EditorService.visible`, иначе `None` | `codeEditorLoader` |
| `Fastfetch/LogoPicker.qml:739` | `PanelWindow` | default | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` | standalone (`ffpick`) |
| `FileManager/FileManager.qml:21` | `PanelWindow` | `devx-filemanager` | `Top` | `implicitWidth/Height: designW/H * fitScale` *(без `anchors`)* | `—` | default | `OnDemand` при `open`, иначе `None` | `fileManagerLoader` |
| `Launcher/AppLauncher.qml:798` | `PanelWindow` | `quickshell-launcher` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` | standalone (`Super + R`) |
| `Overview/WorkspaceOverview.qml:13` | `PanelWindow` | `devx-overview` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` при открытии, иначе `None` | `overviewLoader` |
| `Player/MusicPlayer.qml:9` | `PanelWindow` | `devx-musicplayer` | `Top` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `OnDemand` при `open`, иначе `None` | `playerLoader` |
| `Power/PowerMenu.qml:10` | `PanelWindow` | `devx-power-console` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` при `isOpen`, иначе `None` | `powerLoader` |
| `Settings/Settings.qml:27` | `PanelWindow` | `devx-settings` | `Top` | `implicitWidth/Height: designW/H * fitScale` *(без `anchors`)* | `—` | default | `OnDemand` при `open`, иначе `None` | прямое монтирование (`shell.qml:194`) |
| `Studios/StudioShell.qml:16` | `PanelWindow` | `devx-studio` | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `OnDemand` при `StudioRouter.visible`, иначе `None` | `studioShellLoader` |
| `Studios/StudioDock.qml:14` | `PanelWindow` | `devx-studio-dock` | `Overlay` | `right, top, bottom`; `implicitWidth: 320` | `—` | `ExclusionMode.Ignore` | `None` | `studioDockLoader` |
| `Telemetry/Dashboard.qml:10` | `PanelWindow` | default | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` при `isOpen`, иначе `None` | `dashLoader` |
| `Wallpaper/WallpaperPicker.qml:11` | `PanelWindow` | default | `Overlay` | `top, bottom, left, right` | `—` | `ExclusionMode.Ignore` | `Exclusive` | `wallpaperLoader` |
| `Widgets/DesktopWidgets.qml:182` | `PanelWindow` | `devx-widget-<id>` | `Bottom` | `top, left`; `implicitWidth/Height: base * wScale` | `left: x\|\|48`, `top: y\|\|48` | `exclusiveZone: -1` | `None` | `!scope.editMode` |
| `Widgets/DesktopWidgets.qml:298` | `PanelWindow` | `devx-widget-edit` | `Overlay` | `top, bottom, left, right` | `—` | `exclusiveZone: -1` | `OnDemand` | `scope.editMode` |
| `Widgets/DesktopWidgets.qml:562` | `PanelWindow` | `devx-add-reminder` | `Overlay` | `top, bottom, left, right` | `—` | default | `OnDemand` | `scope.addModalOpen` |
| `Widgets/DesktopWidgets.qml:626` | `PanelWindow` | `devx-photo-picker` | `Overlay` | `top, bottom, left, right` | `—` | default | `OnDemand` | `scope.pickerOpen` |
| `YouTube/YouTubeOverlay.qml:13` | `PanelWindow` | `devx-youtube` | `Overlay` | `top, bottom, left, right` | `—` | default | `isPinned ? OnDemand : Exclusive` при открытии, иначе `None` | `youtubeLoader` |

### 11.4. Радиус поражения (Blast Radius) ядерных файлов

| Файл | Зависимых файлов | Основные потребители | `Timer` / `Process` / `FileView` / `signal` внутри | Что сломается при правке контракта |
|---|---:|---|---|---|
| `theme/Theme.qml` | `113` | Почти весь UI (`Bar`, `ControlCenter`, `FileManager`, `Settings`, `Studios`, `island`, `Widgets`) | `reloadDebounce` (`60ms`), `uiCfgDebounce` (`40ms`), `hourSyncTimer` (`60000ms`), `colorsFile` (`watchChanges`), `uiCfgFile` (`watchChanges`) | Любое переименование `ui*`, `uiRad`, `uiDur`, `_stylePresets` ломает весь интерфейс и темы |
| `services/SystemState.qml` | `37` | `Bar`, `ControlCenter`, `Overview`, `SessionLock_Core`, `island`, `PowerMenu`, `shell.qml` | `configLoadProc`, `sunsetCheckProc`, `recStartProc`, `lyricsProc`, `layoutProc`, `activeWindowProc`, `privStateProc`, `syncProc`; таймеры `1000–60000ms`; `FileView` (`L868`); `signal settingsTabRequested` | Поломка глобальных оверлеев, записи экрана, OSD, `target: "devx"` IPC и `hypridle` блокировки |
| `services/StudioRouter.qml` | `17` | `FileManager`, `CodeEditor`, все 7 студий, `StudioDock`, `AppLauncher` | `saveStateTimer` (`160ms`), `saveStateProc`, `stateFileView`, `jsonProbeProc`, `extractQuickProc`; 9 сигналов (`morphOpenRequested`, `morphCloseRequested`, `returnToFileManagerRequested`, `applyCodeEditorBlockRequested`, `toggleWidgetsEditModeRequested`, `saveActiveStudioRequested`, `undoActiveStudioRequested`, `redoActiveStudioRequested`, `statusMessageEmitted`) | Сломается открытие файлов в студиях, стек возврата в `FileManager` и IPC `target: "studio"` |
| `services/EditorService.qml` | `16` | `CodeEditor/*`, `FileManager`, `ArchiveStudioView`, `DiagramEditorView`, `FormulaEditorView`, `StudioPlaceholderView`, `StudioShell` | `saveStateTimer` (`180ms`), `selfSaveGuardTimer` (`450ms`), `stateFileView`, `activeFileView` (`watchChanges`), `fontScanProc`, `archiveSyncProc`, `probeFileProc`, `pkexecSaveProc`, `clipOpenProc`, `clipPathCheckProc` | Сломается редактирование файлов, сохранение внутри архивов, `qedit` и IPC `target: "editor"` |
| `services/NotifService.qml` | `7` | `BarDown_UI`, `CcNotifsTab_UI`, `ControlCenter`, `IslandNotificationToast_UI`, `MainIsland`, `NotifsFilter_UI`, `SystemState` | `NotificationServer` (`Quickshell.Services.Notifications`), `ListModel popups`/`history`, таймеров нет | Потеря DBus-уведомлений, ответов и статуса DND |
| `components/Shared/MangaEditChrome_UI.qml` | `7` | `CodeEditorOverlay`, `FileManager`, `WorkspaceOverview`, `StudioShell`, `Dashboard`, `TelemetryArtbookShell_UI`, `YouTubeOverlay` | Внутренние анимации/FX, методы `triggerImpact()`, `triggerChromaOnly()` | Визуальная/рантайм-ошибка во всех 7 оверлеях сразу |
| `components/Shared/WindowControls_UI.qml` | `5` | `Blueteeth`, `EditorTopBar`, `FileManagerTopBar_UI`, `Settings`, `StudioShell` | Сигналы `closeRequested`, `minimizeRequested`, `maximizeToggled` | Поломка кнопок окна в 5 главных панелях |
| `services/Config.qml` | `4` | `DevxFilter`, `MainIsland`, `NetworkFilter`, `SystemFilter` | `FileView` на `island.json` (`watchChanges: true`) | Сброс конфигов погоды/прокси/репозиториев/порогов батареи в острове |
| `services/StudioDepsService.qml` | `4` | `DiagramEditorView`, `FormulaEditorView`, `StudioDepCard`, `StudioDock` | `probeProc` (один async-скан 21 утилиты) | Сломается проверка движков и карточки установки `StudioDepCard` |
| `scripts/archive_safety.py` | `3` | `ArchiveStudioView`, `scripts/studio_archive.py`, `scripts/studio_peek.py` | — (чистый Python-модуль) | Уязвимость path traversal / symlink при распаковке и превью архивов |
| `services/AudioService.qml` | `1` *(реэкспорт через `SystemState`)* | `SystemState.qml` (далее `Bar`, `ControlCenter`, `island`) | `volDebounce` (`60ms`), `refreshDelay` (`350ms`), `refreshFollowup` (`1400ms`), `pollTimer` (`15000ms`/`1500ms`), `FileView` (`watchChanges`), `blDetectProc`, `pactlWatchProc`, `volProc`, `sinksProc`; `signal osdRequested` | Поломка громкости/яркости/sinks во всей оболочке |
| `services/BatteryService.qml` | `1` *(реэкспорт через `SystemState`)* | `SystemState.qml` (далее `Bar`, `ControlCenter`, `PowerMenu`) | `refreshDelay` (`400ms`), `refreshFollowup` (`1500ms`), `batPollTimer` (`5000ms`), 2 `FileView`, `batDetectProc`, `powerStatusProc`; `signal hwOsdRequested` | Поломка процента батареи, профилей питания и `~/.cache/devx-on-battery` |
| `services/NetworkService.qml` | `1` *(реэкспорт через `SystemState`)* | `SystemState.qml` (далее `Bar`, `ControlCenter`, `NetworkFilter`) | `refreshDelay` (`450ms`), `refreshFollowup` (`1800ms`), `btScanRefreshTimer` (`2500ms`), `btMonitorTimer` (`6000ms`), `netTrafficTimer` (`3000ms`), `FileView`, `btScanProc`, `btMonitorProc`, `netStatusProc`; `signal hwOsdRequested` | Поломка Wi-Fi/BT-статуса и скоростей сети |
| `services/StatsService.qml` | `1` *(реэкспорт через `SystemState`)* | `SystemState.qml` (далее `Bar`, `ControlCenter`, `Dashboard`) | `statsTimer` (`3000ms`), `diskTimer` (`60000ms`), 4 `FileView`, `tempDetectProc`, `diskProc` | Поломка CPU/RAM/температур/дисков |
| `components/Shared/LiquidPillTrack_UX.qml` | `0` | Сейчас прямых ссылок из других файлов нет | `signal selected(string itemId)` | Безопасен для правок/переработки |
| `matugen/.config/matugen/config.toml` | `1` *(явная ссылка в `install.sh:432,434`)* | `install.sh` + runtime-вызов `matugen` из `devx-wall:140,142,144` | 10 секций `[templates.*]`, 2 `post_hook` (`kitty`, `browser`) | Потеря синхронной перекраски Quickshell/Hyprland/Kitty/GTK/btop/cava/fuzzel/fastfetch/браузеров |

### 11.5. Протокол быстрой проверки актуальности карты (для следующих сессий)

1. **Сходимость `IpcHandler` и `ipc call`:**
   `grep -rn 'target:\s*"' quickshell/.config/quickshell/ && grep -rn 'ipc call' hypr/ scripts/ quickshell/.config/quickshell/`
2. **Список мега-файлов `> 1200` строк и счётчик папок `components/`:**
   `find quickshell/.config/quickshell -not -path '*/__pycache__*' \( -name '*.qml' -o -name '*.py' -o -name '*.js' -o -name '*.sh' \) -exec wc -l {} + | sort -nr | awk '$1 > 1200' && find quickshell/.config/quickshell/components -mindepth 1 -maxdepth 1 -type d | wc -l`
3. **Расхождение `git ls-files` и `.gitignore` (плюс tracked выходы Matugen):**
   `git ls-files -i --cached --exclude-standard && git ls-files quickshell/.config/quickshell/config/colors.json kitty/.config/kitty/colors-matugen.conf btop/.config/btop/themes/devx.theme cava/.config/cava/themes/devx gtk/.config/gtk-3.0/colors.css gtk/.config/gtk-4.0/colors.css fastfetch/.config/fastfetch/config.jsonc`
4. **Сверка `WlrLayershell.namespace` с `hyprland.lua` (`quickshell-blur`):**
   `grep -rn 'WlrLayershell\.namespace' quickshell/.config/quickshell/ && grep -n -A6 'quickshell-blur' hypr/.config/hypr/hyprland.lua`
5. **Актуальность диапазонов `Theme.qml`:**
   `wc -l quickshell/.config/quickshell/theme/Theme.qml && grep -nE '_stylePresets|_animProfiles|Space Grotesk' quickshell/.config/quickshell/theme/Theme.qml`
