# DevX-Desk — Архитектура системы

> **Дата среза:** `2026-12-25` | **Покрытие:** 31 папка `components/`, 11 `services/`, 16 нативных C++20 бинарников + оставшиеся `scripts/*.py`, `History/`, `theme/`, `pam/`, `hypr/`, `install.sh`, `.gitignore`, `kitty/`.
> **Политика секретов:** реальные значения из `denpa-jellyfin.json`, `denpa-anime.json` и `github_user.txt` в документ не включены — указаны только схемы и имена ключей.

---

## 1. Обзор системы и архитектура слоёв

**DevX-Desk** — десктопная оболочка для **Arch Linux / CachyOS** на базе **Hyprland** и **Quickshell (QtQuick 6)** с единым пайплайном динамической темизации (**Matugen**), 12 пресетами стилей ОС (`devx-ui.json`, плюс локальный 13-й пресет `tui` в `StudentCompanion.qml`), встроенным микро-редактором кода (`CodeEditor`), комплексом из 7 студий (`DevX Studio Suite`), учебным комбайном (`StudentCompanion`), медиа-хабами (`Player`, `YouTube`/DENPA), рабочими виджетами (`Widgets`) и 7 системными утилитами (`Network`, `AudioMixer`, `ScreenTools`, `DevPorts`, `HardwareLab`, `AgentDrawer`, `DeviceBridge`).

### Зафиксированные версии стека (хост среза)

| Слой | Компонент / версия |
|---|---|
| ОС / shell пользователя | Arch Linux / CachyOS, `fish` (пользовательские скрипты — `bash`/`sh`/`python3`) |
| Композитор Wayland | `Hyprland 0.57.2` (конфигурация в Lua: `hypr/.config/hypr/hyprland.lua`) |
| Оболочка QML | `Quickshell` (`noctalia-qs 0.0.12`, QtQuick 6) |
| Темизация | `matugen 4.2.0` (10 шаблонов в `matugen/.config/matugen/config.toml`) |
| Бэкенды | **C++20** (`-O3 -march=native -flto -s`, POSIX sockets/`termios`/sysfs, системный `nlohmann-json`) + `Python 3.14.10` (stdlib + `pillow`, `mutagen`, `PyGObject`/`dbus`) |

### Ключевые архитектурные инварианты

1. **Автогенерируемые файлы Matugen (не править вручную):** `quickshell/.config/quickshell/config/colors.json`, `hypr/.config/hypr/colors.lua`, `kitty/.config/kitty/colors-matugen.conf`, `fuzzel/.config/fuzzel/fuzzel.ini`, `btop/.config/btop/themes/devx.theme`, `cava/.config/cava/themes/devx`, `gtk/.config/gtk-3.0/colors.css`, `gtk/.config/gtk-4.0/colors.css`, `fastfetch/.config/fastfetch/config.jsonc` и `~/.cache/wal/devx-browser.css`.
2. **Целочисленный `font.pixelSize`:** во всех QML-компонентах размеры шрифтов задаются целыми числами или через `Math.round(...)` (в ходе аудита подтверждено **6** дробных выражений — все в `Telemetry/`).
3. **Запрет секретов и крупных payload (>128 KiB `MAX_ARG_STRLEN`) в `argv`:** эталонный паттерн — `network_helper.py` (`stdin` → `mkstemp` `0o600` в `$XDG_RUNTIME_DIR` → `unlink` в `finally`).
4. **Ленивая выгрузка с гардами:** `LazyLoader`/`Loader` в `shell.qml` не должны уничтожать компоненты с активным фоновым процессом (примеры корректных гардов: `PowerMenu` `hasBackgroundJob`, `ScreenTools` `rulerOpen || busy`; сломанные случаи разобраны в §10–§11).
5. **Единый реестр блюра:** `WlrLayershell.namespace` должен совпадать с `quickshell-blur` в `hypr/.config/hypr/hyprland.lua:295-300` либо быть осознанным исключением (`devx-screen-ruler`, `devx-screenshot`, `devx-widget-*`).

### Диаграмма архитектуры системы

```mermaid
flowchart TD
    subgraph ThemePipe["Пайплайн обоев и темизации"]
        WP["wallpapers/ (4K + mp4)"] --> WALL["scripts/.local/bin/devx-wall"]
        WALL --> MAT["matugen (config.toml, 10 шаблонов)"]
        MAT --> COL["config/colors.json"]
        MAT --> HCOL["hypr/colors.lua"]
        MAT --> APPS["kitty / fuzzel / btop / cava / gtk-3,4 / browser / fastfetch"]
        COL --> THEME["theme/Theme.qml (60ms debounce)"]
    end

    subgraph Triggers["Триггеры и внешние входы"]
        HYPR["hypr/.config/hypr/hyprland.lua (hl.bind)"]
        IDLE["hypr/.config/hypr/hypridle.conf"]
        CLI["CLI: qedit / qstudio / ffpick / devx-screenshot.sh"]
        UI_TRIG["Bar / ControlCenter / StudioDock"]
    end

    subgraph Entry["Точки входа Quickshell"]
        SHELL["shell.qml (ShellRoot, 22 IpcHandler)"]
        LOCK["lock.qml (WlSessionLock + pam/lock)"]
        SHOT["screenshot.qml (PanelWindow)"]
        STAND["Standalone: AppLauncher / ClipboardHistory / LogoPicker"]
    end

    subgraph Core["Синглтоны и сервисы (services/)"]
        SVC["SystemState / Audio / Battery / Network / Notif / Stats / Config"]
        SPEC["EditorService / StudioRouter / StudioDepsService / StudentService"]
    end

    subgraph UI["30 модулей components/*"]
        EAGER["Eager: Bar, island, ControlCenter, Settings, ShortcutsDock, Widgets"]
        LAZY["Lazy/Persistent: FileManager, CodeEditor, Studios (7), Player, YouTube, StudentCompanion, Power, Overview, Blueteeth, Wallpaper, Telemetry, 7 новых утилит"]
        LOCKUI["LockScreen (10 тем + 2 3D Canvas)"]
        SHARED["Shared (MangaEditChrome, WindowControls, LiquidPillTrack)"]
    end

    subgraph Backends["Бэкенды и системные демоны"]
        PY["25 quickshell/scripts/*.py + 4 скрипта компонентов"]
        OS["PipeWire / NetworkManager / BlueZ / UPower / mpv / cava / PAM / Obsidian / Suwayomi"]
    end

    HYPR --> SHELL
    HYPR --> STAND
    HYPR --> CLI
    IDLE --> SHELL
    CLI --> SHELL
    CLI --> SHOT
    CLI --> STAND
    UI_TRIG --> SHELL
    THEME --> EAGER
    THEME --> LAZY
    THEME --> SHARED
    HCOL --> HYPR
    SHELL --> SVC
    SHELL --> SPEC
    SHELL --> EAGER
    SHELL --> LAZY
    SVC --> LOCK
    LOCK --> LOCKUI
    LOCK --> OS
    EAGER --> PY
    LAZY --> PY
    SPEC --> PY
    PY --> OS
```

---

## 2. Полная карта репозитория и схема деплоя

### Верхнеуровневые папки (12) и корневые файлы (5)

| Путь | Тип / файлов | Роль в экосистеме |
|---|---:|---|
| `.gitignore` | файл (37L) | Исключения Python/бэкапов/runtime-файлов (расхождение: `github_user.txt` и `reminders.json` остаются `tracked`). |
| `ARCHITECTURE.md` | файл | Настоящий архитектурный справочник. |
| `LICENSE` | файл (674L) | Текст лицензии проекта. |
| `README.md` | файл (274L) | Презентационная документация и инструкции по установке. |
| `install.sh` | файл (475L) | Автоматический установщик для Arch/CachyOS/EndeavourOS и переносимый `--links` режим. |
| `btop/` | папка (1) | Тема `btop/.config/btop/themes/devx.theme` (43L, вывод Matugen). |
| `cava/` | папка (3) | Темы `cava/.config/cava/themes/devx` (6L, Matugen), `solarized_dark` (15L), `tricolor` (10L). |
| `fastfetch/` | папка (2) | `fastfetch/.config/fastfetch/.mode` (1L, `static`/`anim`) и `fastfetch/.config/fastfetch/config.jsonc` (135L, Matugen). |
| `font/` | папка (8) | `font/.local/share/fonts/DevX-Desk/`: `Doto[ROND,wght].ttf`, `SpaceGrotesk-{Light,Regular,Medium,SemiBold,Bold}.otf`, `SpaceMono-{Regular,Bold}.ttf`. |
| `fuzzel/` | папка (2) | `fuzzel/.config/fuzzel/.gitkeep` и игнорируемый `fuzzel/.config/fuzzel/fuzzel.ini` (23L, Matugen). |
| `gtk/` | папка (4) | `gtk/.config/gtk-3.0/{gtk.css,colors.css}` и `gtk/.config/gtk-4.0/{gtk.css,colors.css}` (`@import "colors.css";`, вывод Matugen). |
| `hypr/` | папка (3) | `hypr/.config/hypr/hyprland.lua` (438L), `hypr/.config/hypr/hypridle.conf` (31L), игнорируемый `hypr/.config/hypr/colors.lua` (5L, Matugen). |
| `kitty/` | папка (2) | `kitty/.config/kitty/kitty.conf` (68L, шрифт/блюр/курсор/powerline-табы) и `kitty/.config/kitty/colors-matugen.conf` (56L, Matugen). |
| `matugen/` | папка (11) | `matugen/.config/matugen/config.toml` (43L) + 10 шаблонов в `matugen/.config/matugen/templates/`. |
| `quickshell/` | папка | Вся оболочка `quickshell/.config/quickshell/` (`shell.qml`, `lock.qml`, `screenshot.qml`, `pam/`, `theme/`, `services/`, `config/`, `scripts/`, 30 папок `components/`, корневые JSON/TXT). |
| `scripts/` | папка (8) | `scripts/.local/bin/{devx-wall,fflogo-apply,ffpick,qedit,qstudio}`, `scripts/.local/share/applications/qedit.desktop` (0B), `scripts/.config/scripts/{devx-screenshot.sh,screenshot_action.py}`. |
| `wallpapers/` | папка (10) | `wallpapers/Pictures/Wallpapers/` (4 статичных 4K-изображения, ~14 МБ) и `wallpapers/Pictures/LiveWallpapers/` (6 `.mp4`, ~175 МБ прямо в git). |

### Схема деплоя (`install.sh`, 475 строк)

- **Флаги CLI (`install.sh:21-53`):** без флагов (полная установка), `--links` (только конфиги/симлинки/шрифты/Matugen без пакетов и сервисов), `--copy` (копирование вместо симлинков), `--link`/`--stow`, `--install-deps`, `--no-aur`, `--no-services`, `--dry-run`, `-h`/`--help`. Запуск от `root` заблокирован (`:55-58`).
- **Бэкапы (`install.sh:12,246-259`):** все конфликтующие существующие пути переносятся в `~/.config/devx-backup-<YYYYMMDD_HHMMSS>/`.
- **`DIR_MAP` (`install.sh:331-344`, 12 каталогов → `$TARGET_HOME`):**
  - `hypr/.config/hypr` → `~/.config/hypr`
  - `quickshell/.config/quickshell` → `~/.config/quickshell`
  - `matugen/.config/matugen` → `~/.config/matugen`
  - `kitty/.config/kitty` → `~/.config/kitty`
  - `fastfetch/.config/fastfetch` → `~/.config/fastfetch`
  - `gtk/.config/gtk-3.0` → `~/.config/gtk-3.0`
  - `gtk/.config/gtk-4.0` → `~/.config/gtk-4.0`
  - `btop/.config/btop` → `~/.config/btop`
  - `cava/.config/cava` → `~/.config/cava`
  - `fuzzel/.config/fuzzel` → `~/.config/fuzzel`
  - `scripts/.config/scripts` → `~/.config/scripts`
  - `font/.local/share/fonts/DevX-Desk` → `~/.local/share/fonts/DevX-Desk`
- **Утилиты и медиа (`install.sh:353-372`):** каждый файл из `scripts/.local/bin/` линкуется индивидуально в `~/.local/bin/<name>`; `wallpapers/Pictures/Wallpapers` и `wallpapers/Pictures/LiveWallpapers` объединяются неразрушающе (`deploy_media_dir`, `:296-325`) в `~/Pictures/Wallpapers` и `~/Pictures/LiveWallpapers`; создаются `~/Music`, `~/Pictures/Screenshots`, `~/.cache/devx-wall-thumbs`, `~/.cache/devx-music`, `~/.cache/wal`.
- **`post_setup` (`install.sh:392-440`):** `chmod +x`, добавление `~/.local/bin` в `PATH` (`.bashrc`, `.zshrc`, `fish/config.fish`), `fc-cache -f`, дефолты `gsettings` (`adw-gtk3-dark`, `Papirus-Dark`, `Bibata-Modern-Classic`) и первичная генерация палитры Matugen по первым обоям.

### Зафиксированные расхождения на хосте и в `install.sh`

- На хосте `~/.config/hypr/` является обычным каталогом (не симлинком): `~/.config/hypr/colors.lua` — устаревшая копия, `~/.config/hypr/hypridle.conf` — копия, присутствует лишний `~/.config/hypr/hyprland.conf`.
- В `~/.local/bin/` лежат устаревшие копии `ffpick`, `fflogo-apply`, `devx-menu`, `devx-overview` и мусорный `devx-wall.bak`.
- `install.sh:396` выставляет `chmod +x` только для `devx-wall`, `ffpick`, `fflogo-apply`, пропуская `qedit` и `qstudio` (в git они уже `0o755`).
- `scripts/.local/share/applications/qedit.desktop` пуст (0 байт) и не копируется/линкуется в `install.sh`.
- `install.sh:467` в итоговой подсказке называет `Super+H (Player)` вместо актуального `SUPER+P` (`hyprland.lua:152`).

---

## 3. Пайплайн темизации и дизайн-система

### Matugen (`matugen/.config/matugen/config.toml`, 43 строки, 10 шаблонов)

Смена обоев через `scripts/.local/bin/devx-wall` запускает `matugen` и обновляет все целевые приложения:

| Ключ TOML | Шаблон (`matugen/.config/matugen/templates/`) | Выходной путь (`$HOME`) | Post-hook |
|---|---|---|---|
| `templates.devx` | `devx-colors.json` (11L) | `~/.config/quickshell/config/colors.json` | `Theme.qml` (`FileView`, 60ms debounce) |
| `templates.kitty` | `kitty-colors.conf` (56L) | `~/.config/kitty/colors-matugen.conf` | `pkill -USR1 kitty \|\| true` |
| `templates.hyprland` | `hyprland-colors.lua` (5L) | `~/.config/hypr/colors.lua` | `hyprctl reload` (из `devx-wall`) |
| `templates.fuzzel` | `fuzzel.ini` (23L) | `~/.config/fuzzel/fuzzel.ini` | — |
| `templates.btop` | `btop.theme` (43L) | `~/.config/btop/themes/devx.theme` | — |
| `templates.cava` | `cava` (6L) | `~/.config/cava/themes/devx` | `pkill -USR1 cava` (из `devx-wall`) |
| `templates.gtk3` | `gtk-colors.css` (22L) | `~/.config/gtk-3.0/colors.css` | подключается из `gtk.css` |
| `templates.gtk4` | `gtk-colors.css` (22L) | `~/.config/gtk-4.0/colors.css` | подключается из `gtk.css` |
| `templates.browser` | `browser-userChrome.css` (30L) | `~/.cache/wal/devx-browser.css` | копирование в `~/.zen/*/` и `~/.mozilla/firefox/*/chrome/userChrome.css` |
| `templates.fastfetch` | `fastfetch.jsonc` (135L) | `~/.config/fastfetch/config.jsonc` | перезаписывает `"source"` целиком |

- Заглушка `matugen/.config/matugen/templates/hyprlock.conf` — **0 байт**, в `config.toml` не подключена.

### Синглтон `quickshell/.config/quickshell/theme/Theme.qml` (~980L + `theme/qmldir`)

- **Слой 1 (Matugen, `config/colors.json`):** 9 цветовых свойств (`bgBase`, `bgCard`, `bgElevated`, `borderDefault`, `borderActive`, `textPrimary`, `textSecondary`, `accentPrimary`, `matrixOff`) с `ColorAnimation { duration: 260 }` (отключены до `_colorsLoaded` и в `uiPerfMode`) + неанимируемые целевые `_raw*` свойства для мгновенного точного вычисления `resolveStyle()` без «заморозки» стартового `#E11D48` в кэше; `FileView` (`watchChanges: true`, `reloadDebounce` `60ms`).
- **Слой 2 (`devx-ui.json`):** 26 `ui*` свойств настройки стиля и анимаций (`watchChanges: true`, `uiCfgDebounce` `45ms`, атомарная запись `componentOverrides` через `overrideSaveProc.onStarted` + `_uiCfgLoaded` guard) + полное покрытие per-component `componentOverrides` (`Theme.resolveStyle(moduleId)`, `StyleTriggerBtn_UI`, ленивое окно `ComponentStyleOverlay_UI` / `devx-component-style`) во всех основных компонентах (`Telemetry`, `Wallpaper`, `YouTube`, `StudentCompanion`, `Screenshot`, `Studios`, `ScreenTools`, `Power`, `Player`, `Launcher`, `CodeEditor`, `FileManager`, `Clipboard`, `AgentDrawer`, `DevPorts`, `DropShelf`, `HardwareLab`, `Overview`, `ControlCenter`, `AudioMixer`, `Blueteeth`, `Network`, `DeviceBridge`, `MediaLab`, `VaultLab`, `ActivityPulse`, `shortcuts`, `Bar`, `island`, `LockScreen`).
- **Слой 3 (`styles/<id>/`):** модульные **DevX Style Packs** (`extends`, `layout`, `overrides`, `lockscreen`), сканируемые нативно через `settings_helper --scan-styles` (~3 мс) — подробная архитектура и гайд добавления стилей в **§3.1**.
- **13 Style Packs в `styles/<id>/` (`order: 1..13`):** `system`, `oneui`, `material`, `coloros`, `hyperos`, `ios`, `nothing`, `fluent`, `macos`, `gnome`, `kde`, `lite`, `pixel`. Встроенный `_stylePresets` в `Theme.qml` оставлен только как минимальный аварийный fallback (`system`) на случай пустой папки `styles/`. *(13-й локальный пресет `tui` живёт отдельно в `StudentCompanion.qml`.)*
- **13 профилей анимации `_animProfiles` (`:110-124`):** `manga`, `oneui`, `m3`, `coloros`, `hyperos`, `ios`, `fluent`, `macos`, `gnome`, `kde`, `playful`, `minimal`, `off`.
- **Light/Dark/Auto и контраст:** `hourSyncTimer` (`60000ms`, активен только при `uiColorMode === "auto"`). Светлота `uiAccent` (`:160-170`) зажимается в Light Mode (`l > 0.68 → 0.50` для `system`, `l > 0.62 → 0.46` для остальных) и Dark Mode (`l < 0.35 → 0.58`); при `uiDynamicColor` строятся HSL-поверхности от `_uiBaseAccent`.
- **Семантика и хелперы:** `uiDanger`, `uiDangerSolid`, `uiSuccess`, `uiSuccessSolid`, `uiWarning`, `uiWarningSolid`, `uiInfo`, `uiRad(base)`, `uiDur(ms)`, `isWindowControlsHidden(winClass, winTitle)`.
- **Шрифты и общие примитивы:** `JetBrainsMono Nerd Font` (основной/моно), бандл `Doto` / `SpaceGrotesk` / `SpaceMono` (`font/`), `Shared/` (`MangaEditChrome_UI.qml`, `WindowControls_UI.qml`, `LiquidPillTrack_UX.qml`, `StyleSlot_UX.qml`), `Settings/SettingsKit_UI.qml`, `Settings/HalftonePattern.qml`, `Settings/SScrollBar.qml`.
- **Архитектурный долг темизации:** поверх `Theme.qml` ранее было **16 локальных дубликатов** движка `devx-ui.json`; `Bar.qml`, `Settings.qml` и массив пресетов в `LockSurface.qml` уже переведены на единый источник правды `Theme.qml`. Без дубля также живут `CodeEditor`, `Studios`, `Widgets`, `Shared`, `shortcuts` и все 7 новых утилит.

### 3.1. Модульная песочница «DevX Concept / Style Packs» (`styles/<id>/`): как всё работает и как добавлять новые стили

Файловая система **Concept / Style Packs** позволяет создавать полностью изолированные стили-концепты со своей палитрой, раскладкой (`layout`), заменой любых встроенных модулей (`overrides/`), отключением ненужных слотов (`disabled[]`), добавлением совершенно новых компонентов (`addons/`), эксклюзивными `LockScreen` и локальными ресурсами (`assets/`) — **без правки `shell.qml`, `Theme.qml` или `Settings.qml`**.

#### Поток данных и архитектура

```mermaid
flowchart LR
    DIR["styles/{id}/ (style.json, overrides/, addons/, lockscreen/, assets/)"] --> SCAN["settings_helper --scan-styles / --resolve-style-pack (C++20, ~3-5 мс)"]
    SCAN -->|"fs::canonical + file:///..."| THEME["Theme.qml (allStylePresets, extends-цепочка, styleSlotErrors)"]
    THEME -->|"layout.*"| BAR["Bar / WindowControls (left/right, width, margin)"]
    THEME -->|"overrides + disabled"| SLOT["StyleSlot_UX.qml (28 слотов в shell.qml + Screenshot)"]
    THEME -->|"addons[]"| ADDONS["StyleAddonsHost_UX.qml (persistent / onDemand)"]
    SLOT --> SHELL["shell.qml (все IpcHandler + target: style снаружи)"]
    ADDONS --> SHELL
    THEME -->|"resolveLockScreenUrl()"| LOCK["LockSurface.qml (ждёт stylePacksLoaded + fallback)"]
    THEME --> SETTINGS["Settings → Appearance (Active Concept + ошибки)"]
```

#### Структура директории `quickshell/.config/quickshell/styles/`

```text
quickshell/.config/quickshell/styles/
├── _template/                       # Шаблон (префикс '_' игнорируется сканером)
│   ├── style.json
│   └── README.md
├── system/ .. lite/                 # 12 базовых Style Packs (order: 1..12)
└── pixel/                           # Эталонный Concept Pack: Pixel OS (order: 13)
    ├── style.json                   # extends="nothing", isolation="strict", layout.bar.edge="top", 4 overrides, addons[], lockscreen
    ├── overrides/                   # Активны только перечисленные в style.json: Bar, ControlCenter, Network, Wallpaper
    │   ├── Bar/                     # (также в папке лежат WIP-копии остальных модулей — неактивны в strict без записи в style.json)
    │   ├── ControlCenter/
    │   ├── Network/
    │   └── Wallpaper/
    ├── addons/
    │   └── PixelStatusRibbon.qml    # Кастомный 8-bit CRT HUD (в style.json сейчас enabled: false)
    └── lockscreen/
        └── PixelLock_UI.qml         # Эксклюзивный 8-bit CRT LockScreen (onlyForStyle: true; 144 FPS GPU-ротация divider, VSync FrameAnimation костра/искр, GPU-кэш Canvas, монолитный левый утёс)
```

#### Как работает каждый слой

1. **Нативный C++20 сканер (`settings_helper --scan-styles` и `--resolve-style-pack <id>`):**
   - Сканирует `~/.config/quickshell/styles/*/style.json` за **< 5 мс** (13 паков) без спавна Python; `--resolve-style-pack <id>` резолвит один конкретный пак за ~1–2 мс.
   - Игнорирует папки, начинающиеся с `_` (например `_template`) и `.`.
   - Проверяет валидность `id` (`^[a-z0-9][a-z0-9_-]{0,47}$`) и безопасность всех путей через `fs::canonical` (**жёстко запрещены `..`, `\`, абсолютные пути и выход за пределы папки пака**).
   - Собирает `overrides`: если в `style.json` явно задан объект `"overrides"` **или** `"isolation": "strict"`, **`style.json` — единственный источник правды** (файлы в `overrides/` на диске не автоподхватываются). Автообнаружение `overrides/<Slot>.qml` и `overrides/<Slot>/<Slot>.qml` включается только для паков без явного `"overrides"` и не в режиме `strict`.
   - Также собирает `isolation` (`"strict"` | `"inherit"`), `enabledSlots[]`, `disabledSlots[]` (принудительно фильтрует защищённые `"Settings"`, `"LockScreen"`, `"Power"`), `addons[]` (`mode: persistent|onDemand`, `defaultOpen`, `enabled`, `url`), `lockscreen.exclusive[]`, `assetsUrl` (`assets/`), сохраняет `order` и сортирует по `(order, id)`.
2. **Единый источник правды (`theme/Theme.qml`):**
   - `_stylePresets` оставлен только как минимальный аварийный fallback (`system`). Все 13 базовых стилей (`system`..`lite` + `pixel`) и пользовательские паки загружаются из `styles/` в `Theme.allStylePresets` (с заменой при совпадении `id`, без дублей). Доступ к пресету из всех модулей (включая standalone-окна) идёт через реактивный `Theme.presetFor(presetId)` (гарантированный non-null fallback и обычный JS `{}` вместо `Object.create(null)` для Qt 6 `QVariant`).
   - Рекурсивное наследование `"extends"` работает **между любыми файловыми паками** (глубина до 8, защита от циклов, глубокое слияние `layout`).
   - Режим изоляции (`Theme.isSlotEnabled(slotName)`):
     - **`"isolation": "strict"`** (включён в `pixel`): монтируются **только** слоты из `overrides` в `style.json`, белого списка `enabledSlots[]`, `addons[]` и защищённые слоты (`Settings`, `LockScreen`, `Power`); все остальные модули размонтируются (`active: false`, `source: ""`, `0%` CPU/RAM). Проверки `Theme.isSlotEnabled(...)` стоят как в `IpcHandler` и `Connections` внутри `shell.qml`, так и в сервисах (`SystemState`, `StudentService`, `EditorService`, `StudioRouter`), чтобы отключённые слоты не залипали во внутренних флагах. *(Закрытие уже открытых слотов всегда разрешено.)*
     - **`"isolation": "inherit"`** (по умолчанию для 12 базовых стилей): активны все слоты, кроме перечисленных в `disabledSlots[]`.
   - Публичный API Concept Packs:
     - `stylePacksLoaded`, `stylePackChanged()`, `reloadStylePacks()`
     - `styleProp(path, fallback)`, `stylePropFor(moduleId, path, fallback)`, `styleOverrideUrl(slotName)`
     - `isSlotEnabled(slotName)` / `isSlotDisabled(slotName)` *(защищённые `"Settings"`, `"LockScreen"`, `"Power"` всегда включены)*, `activeStyleIsolation`, `activeStyleEnabledSlots`, `activeStyleDisabledSlots`, `activeStyleDisabled`, `activeStyleOverrides`, `activeStyleAddons`, `activeStyleAssetsUrl`
     - `styleSlotErrors`, `reportStyleError(key, msg)`, `clearStyleError(key)` — ошибки загрузки видны прямо в Settings
     - `availableLockStyles`, `isBuiltinLockStyle(lockId)`, `resolveLockScreenUrl(lockId, styleId)`, `defaultLockStyleFor(styleId)`
     - `requestAddonAction(action, addonId, method, arg)` и `activeAddonStates` (мост Settings ↔ `StyleAddonsHost_UX`).
3. **Универсальный слот (`components/Shared/StyleSlot_UX.qml`):**
   - `pragma ComponentBehavior: Bound`, 0 таймеров.
   - Поддерживает `when` (для ленивых слотов с сохранением `0%` RAM в покое), `allowDisable` + `Theme.isSlotDisabled(slotName)`, и авто-откат на `defaultComponent`/`defaultSource` при `Loader.Error` с записью ошибки в `Theme.styleSlotErrors`.
   - **Инвариант IPC:** все `IpcHandler` в `shell.qml` остаются снаружи `StyleSlot_UX`.
4. **Хост кастомных аддонов (`components/Shared/StyleAddonsHost_UX.qml`) и IPC `style`:**
   - Монтирует `Theme.activeStyleAddons`: `persistent` живёт пока активен стиль, `onDemand` создаётся по `open`/`toggle` и выгружается после `close`. При переключении стиля все аддоны предыдущего стиля **полностью уничтожаются (`0%` RAM/CPU)**.
   - Контракт аддона: `property string addonId`, `property bool open`, `function toggle()`, `function close()`, `function handleAction(actionName, payload)`.
   - Универсальный `IpcHandler { target: "style" }` в `shell.qml`: `rescan()`, `use(styleId)`, `list()`, `toggle(addonId)`, `open(addonId)`, `close(addonId)`, `call(addonId, method, arg)`.
5. **Все поддерживаемые слоты (`overrides/` и `disabled[]`):**
   - **Eager (`shell.qml`):** `Bar`, `MainIsland`, `ShortcutsDock`, `ControlCenter`, `DesktopWidgets`, `CodeEditor`, `StudioShell`, `StudioDock`, `Settings` *(защищён от `disabled`)*.
   - **Lazy (`shell.qml`):** `FileManager`, `Player`, `YouTube`, `Overview`, `Wallpaper`, `Dashboard`, `Power`, `StudentCompanion`, `Network`, `AudioMixer`, `ScreenTools`, `DevPorts`, `HardwareLab`, `AgentDrawer`, `DeviceBridge`, `DropShelf`, `MediaLab`, `VaultLab`, `ActivityPulse`.
   - **Standalone:** `Screenshot` (`screenshot.qml`, ждёт `Theme.stylePacksLoaded`). `LockSurface.qml` ждёт `Theme.stylePacksLoaded` для не-встроенных локскринов (0 гонок на холодном старте). *(Отдельные `ShellRoot`-окна `AppLauncher.qml`, `ClipboardHistory.qml`, `LogoPicker.qml` вынесены на этап 2.)*
6. **Инспекция в Settings (`SettingsAppearance_UI.qml`):**
   - Карточка **Active Concept** показывает текущие `overrides`, `disabled`, `addons` (с кнопкой `Toggle`/`Open` и статусом `ACTIVE`/`ON-DEMAND`/`HIDDEN`/`ERROR`) и блок ошибок `Theme.styleSlotErrors`.

#### Как добавить новый стиль-концепт (пошаговая инструкция)

1. **Скопируй шаблон:**
   ```bash
   cp -r quickshell/.config/quickshell/styles/_template quickshell/.config/quickshell/styles/myconcept
   ```
   *(Папки с префиксом `_` или `.` сканер пропускает.)*
2. **Отредактируй `styles/myconcept/style.json`:**
   - Задай `id`, `order`, `name`, `sub`, `extends` (любой из 13 существующих паков), палитру `dark`/`light`, `layout`, опционально `isolation` (`"strict"` / `"inherit"`), `enabledSlots[]`, `disabledSlots[]`, `overrides{}`, `addons[]`, `lockscreen`.
3. *(Опционально)* **Добавь `overrides/<Slot>.qml`, `addons/<Addon>.qml`, `lockscreen/<Lock>.qml` или `assets/`:**
   - При копировании модуля из `components/` в `styles/<id>/overrides/<Slot>/` обнови относительные `import` (4 уровня `../../../../theme`, `../../../../services`, `../../../../components/Shared`, `../../../../components/Settings`), пути `Qt.resolvedUrl(...)` к `scripts/`, убери `IpcHandler`, добавь `qmldir` и явно зарегистрируй точку входа в `style.json` → `"overrides"` (подробный чеклист — в `styles/_template/README.md`).
   - Для хоткея на аддон в `hyprland.lua`: `hl.bind(mainMod .. " + Alt + P", hl.dsp.exec_cmd("quickshell ipc call style toggle <addonId>"))`.
4. **Проверь и примени без перезапуска Quickshell:**
   ```bash
   ~/.config/quickshell/scripts/settings_helper --scan-styles
   /usr/lib/qt6/bin/qmllint quickshell/.config/quickshell/styles/myconcept/**/*.qml
   ```
   Нажми **`↻ Rescan styles`** в **Settings → Appearance** (или `quickshell ipc call style rescan`) и выбери стиль.

> **Скилл для агента:** `.agent/skills/devx-style-pack/SKILL.md`.

### Покрытие Hyprland `quickshell-blur` (`hypr/.config/hypr/hyprland.lua:295-300`)

```lua
match = { namespace = "^(quickshell-launcher|quickshell-clipboard|devx-filemanager|devx-codeeditor|devx-studio|devx-studio-dock|devx-settings|devx-youtube|devx-blueteeth|devx-student-companion|devx-power-console|devx-network|devx-audiomixer|devx-screentools|devx-devports|devx-hardwarelab|devx-agentdrawer|devx-devicebridge)$" }
```

| Категория | Namespace / окна |
|---|---|
| **С блюром (19)** | `quickshell-launcher`, `quickshell-clipboard`, `devx-filemanager`, `devx-codeeditor`, `devx-studio`, `devx-studio-dock`, `devx-settings`, `devx-youtube`, `devx-blueteeth`, `devx-student-companion`, `devx-power-console`, `devx-network`, `devx-audiomixer`, `devx-screentools`, `devx-devports`, `devx-hardwarelab`, `devx-agentdrawer`, `devx-devicebridge`, `devx-dropshelf` |
| **Без блюра осознанно (6)** | `devx-screen-ruler` (линейка), `devx-screenshot` (фриз-скриншот), `devx-widget-<id>`, `devx-widget-edit`, `devx-add-reminder`, `devx-photo-picker` |
| **Без блюра — пропуск (3)** | `devx-overview`, `devx-musicplayer`, `devx-shortcuts-dock` |
| **Без явного `namespace` (6)** | `Bar.qml`, `MainIsland.qml`, `ControlCenter.qml`, `Dashboard.qml`, `WallpaperPicker.qml`, `LogoPicker.qml` |
| **Мёртвые legacy-правила (2)** | `quickshell:sidebarRight`, `quickshell:sidebarLeft` (`hyprland.lua:329-338`) |

---

## 4. Hyprland, слои, точки входа и PAM

### Конфиги `hypr/`

- `hypr/.config/hypr/hyprland.lua` (438L): раскладка `kb_layout = "us,ru"`, `kb_options = "grp:win_space_toggle"`, бинды (`:142-235`), `window_rule`, `layer_rule` (блюр `ignore_alpha = 0.25`), выключенный блок `hyprbars` (`ENABLE_HYPRBARS = false`, `:343`).
- `hypr/.config/hypr/colors.lua` (5L, gitignored): палитра Matugen для рамок/акцентов Hyprland.
- `hypr/.config/hypr/hypridle.conf` (31L): `lock_cmd = quickshell ipc call devx lock`, `before_sleep_cmd = loginctl lock-session`, `after_sleep_cmd = hyprctl dispatch dpms on`; таймеры `150s` (15% brightness), `300s` (lock), `330s` (DPMS off), `900s` (`systemctl suspend`).

### Все `window_rule` (`hypr/.config/hypr/hyprland.lua`)

| Имя правила | Строка | Назначение |
|---|---:|---|
| `suppress-maximize-events` | `:240` | Подавляет события maximize для всех классов. |
| `fix-xwayland-drags` | `:246` | `no_focus = true` для пустых XWayland floating-окон. |
| `float-polkit-and-utils` | `:259` | Float + center для polkit-агентов, `pavucontrol`, `blueman-manager`, `nm-connection-editor`, `xdg-desktop-portal-gtk`. |
| `float-file-dialogs` | `:268` | Float + center для диалогов `Open File`/`Save As`/etc. |
| `picture-in-picture` | `:277` | Float + pin + `keep_aspect_ratio` для PiP. |
| `kitty-motion` | `:287` | `popin 92%` и `opacity "1.0 0.95"` для `kitty`. |
| `scrcpy-floating` | `:303` | Float + center для `scrcpy` (`DeviceBridge`). |
| `mpv-floating` | `:312` | Float + center для `mpv`. |
| `mpv-pip` | `:319` | Float + pin + `keep_aspect_ratio` + `no_initial_focus` для `mpv-pip` (`YouTube`). |

### Точки входа QML

1. **`quickshell/.config/quickshell/shell.qml` (637L, `ShellRoot`):**
   - 29 импортов (строка `:1` `import "components/LockScreen"` — мёртвый импорт).
   - **Eager (постоянно в RAM):** `DesktopWidgets` (`:32`), `Bar` (`:33`), `MainIsland` (`:34`), `ShortcutsDock` (`:35`), `ControlCenter` (`:38`), `Settings` (`:202`) + 3 `Loader { active: true }` через `Qt.resolvedUrl`: `codeEditorLoader` (`CodeEditorOverlay.qml`, `:41-45`), `studioShellLoader` (`StudioShell.qml`, `:47-51`), `studioDockLoader` (`StudioDock.qml`, `:52-56`).
   - **Lazy `Loader` (с таймером выгрузки):** `fileManagerLoader` (`550ms`, `:121-152`), `playerLoader` (`600ms`, гард `hasActiveAudio`, `:172-199`), `youtubeLoader` (`550ms`, `:228-248`), `blueteethLoader` (`550ms`, `:265-285`), `overviewLoader` (`450ms`, `:287-308`), `wallpaperLoader` (`450ms`, `:310-331`), `dashLoader` (`450ms`, `:333-354`), `powerLoader` (`450ms`, гард `hasBackgroundJob`, `:356-383`), `studentLoader` (`550ms`, `:387-410`).
   - **Lazy `LazyLoader` (7 новых утилит):** `networkLoader` (`550ms`, `:426-444`), `audioMixerLoader` (`550ms`, `:459-477`), `screenToolsLoader` (`750ms`, гард `overlayVisible || rulerOpen || busy`, `:495-521`), `devPortsLoader` (`550ms`, `:536-554`), `hardwareLabLoader` (`550ms`, `:569-586`), `agentDrawerLoader` (**без unload-таймера** ради истории сессии, `:599-603`), `deviceBridgeLoader` (`550ms`, `:619-636`).
   - **`Connections`-мосты:** `StudioRouter` (`:58-79`: возврат в `FileManager`, toggle `desktopWidgets.editMode`), `EditorService` (`:81-107`: smart-toggle проверка `FileManager`, возврат в `FileManager`).
2. **`quickshell/.config/quickshell/lock.qml` (92L, `ShellRoot`):** standalone-процесс `WlSessionLock`, `settings.watchFiles: false` (`:12`), `PamContext` (`config: "lock"`, `configDirectory: Quickshell.shellPath("pam")`, `:30-47`), стартовый `hyprctl devices` + подписка `Hyprland.onRawEvent("activelayout")` (`:60-75`), `unlockT` (`470ms`) → `lock.locked = false`, `onSecureChanged: if (!secure) Qt.quit()` (`:80`).
3. **`quickshell/.config/quickshell/screenshot.qml` (27L, `ShellRoot`):** полноэкранный `PanelWindow` (`WlrLayer.Overlay`, `devx-screenshot`, `WlrKeyboardFocus.Exclusive`, `ExclusionMode.Ignore`), оборачивает `ScreenshotOverlay`.
4. **Прочие standalone-окна:** `AppLauncher.qml` (`SUPER+R`), `ClipboardHistory.qml` (`SUPER+V`), `LogoPicker.qml` (`SUPER+K` через `ffpick`).

### Цепочка PAM (`quickshell/.config/quickshell/pam/lock`, 5 строк)

```text
#%PAM-1.0
auth    required                    pam_faillock.so     preauth
auth    [success=1 default=bad]     pam_unix.so         nullok
auth    [default=die]               pam_faillock.so     authfail
auth    required                    pam_faillock.so     authsucc
```

- **Боевой путь:** `hypridle.conf` / `SUPER+L` / `PowerMenu.qml:357` / `SettingsAppearance_UI.qml:1441` / `SettingsLockScreen_UI.qml:417` → `SystemState.lock()` → standalone `quickshell -p .../lock.qml` → `LockSurface.qml` (10 тем).
- **Мёртвая ветка:** `components/LockScreen/LockScreen.qml` (3L) и `SessionLock_Core.qml` (118L, `/etc/pam.d/system-auth`, `8s pamWatchdog`, `capsLockOn`) не инстанцируются нигде.
- **Риски цепочки:** `lock.qml:82-90` не передаёт `capsLockOn` (индикатор CAPS LOCK мёртв во всех 10 темах), `pam/lock:3` `nullok` конфликтует с `lock.qml:23` `if (!buffer) return;`, пароль хранится в JS-строке `gate.buffer` до `onCompleted`, тихий `Qt.quit()` при `!secure`.

---

## 5. Синглтоны и общие сервисы (`services/`, `config/`, `theme/`)

### 11 синглтонов (`quickshell/.config/quickshell/services/qmldir`, 11 строк)

| Синглтон | Строк | Свойств | Сигналы | IPC | `Timer` / Lifecycle | Источники (`FileView` / `Process`) | Назначение и ключевые риски |
|---|---:|---:|---|---|---|---|---|
| `AudioService.qml` | 211 | 20 | `osdRequested(osdType)` | — | `60ms`, `350ms`, `1400ms`, `pollTimer` (`15s` при `pactl subscribe` / `1.5s` fallback) | 1 `FileView` (backlight), 4 `Process` (`pactl`) | Громкость, mute, яркость, PipeWire sinks. |
| `BatteryService.qml` | 198 | 19 | `hwOsdRequested(...)` | — | `400ms`, `1500ms`, `batPollTimer` (`5s` при `hasBattery`) | 2 `FileView` (`capacity`, `status`), 2 `Process` | Батарея, профили, порог заряда. `[FIXED 2026-12-26]` позиционные аргументы в `pkexec sh -c` с allowlist `/sys/...` и `mkdir -p "$HOME/.cache"`. |
| `Config.qml` | 149 | 20 | — | — | нет | 1 `FileView` (`island.json`) | Конфиг `Dynamic Island`. **MEDIUM:** пароль hotspot `"devx2026"`, нет debounce, неатомарная запись. |
| `EditorService.qml` | 953 | 55 | 7 сигналов | `editor` (`:81`) | 3 oneshot (`3200/180/450ms`) | 2 `FileView`, 6 `Process` | Вкладки/буферы `CodeEditor`, `pkexec`, sync архивов. **HIGH:** пароль архива и 1.5 МБ текста в `argv` (`E2BIG`). |
| `NetworkService.qml` | 296 | 26 | `hwOsdRequested(...)` | — | `450/1800ms`, `btScan 2.5s`, `6s`, `3s` | 1 `FileView` (`/proc/net/dev`), 3 `Process` | Wi-Fi, Bluetooth, VPN, RX/TX. |
| `NotifService.qml` | 172 | 16 | — | — | нет | `NotificationServer` | Уведомления, popups, history, inline reply, DND. **MEDIUM:** при DND всё равно пишет в `history`; `dismissById()` не чистит `history`. |
| `StatsService.qml` | 176 | 17 | — | — | `3s`, `60s` | 4 `FileView` (`/proc/*`), 2 `Process` (`df`) | CPU/RAM/температура/диск/uptime. |
| `StudentService.qml` | 1708 | 83 | 9 сигналов | `student` (`:153`) | `180ms`, **`1000ms` 24/7**, `250ms` (таймер) | 11 `Process` (`student_companion.py`, `zenity`) | Расписание, Obsidian, карточки, оценки, граф, авто-DND. **HIGH:** JSON/md в `argv` (`E2BIG`), 7 ФИО преподавателей в дефолтах. |
| `StudioDepsService.qml` | 220 | 3 | — | — | нет | 1 `Process` (probe CLI) | Статус доступности 21 движка студий (рассинхрон `7za` vs `7z` и `pdflatex` vs `latex`). |
| `StudioRouter.qml` | 617 | 21 | 9 сигналов | `studio` (`:60`) | `160ms` oneshot | 1 `FileView` (`studio_state.json`), 3 `Process` | Маршрутизация по 7 студиям, `navStack`, recent. **MEDIUM:** осиротевший `.studio_state_*`, дубль probe. |
| `SystemState.qml` | 898 | 123 | `settingsTabRequested` | `devx` (`:208`) | `1.5s`, `2.2s`, `260ms`, `1s`, `5s`, `30s`, `600s` | 1 `FileView`, 8 `Process` | Центральный агрегатор, OSD, скринкаст, погода/RSS, `lock()`. **LOW:** `~/VIDEOS/RECORDINGS` vs `$HOME/Videos/Recordings`. |

### Каталог `quickshell/.config/quickshell/config/` (6 файлов)

- `colors.json` (11L, Matugen, 9 токенов) — читает `Theme.qml` (60ms debounce) и standalone-окна.
- `settings.json` (9L, tracked) — `city`, `latitude`, `longitude`, `wallpaperDir`, `timeFormat24h`, `autoPowerSaveOnBattery`, `nightLightTemp`.
- `formula_library.json` (20L, tracked) — история и избранное `FormulaEditor`.
- `editor_state.json` (91L, tracked — **HIGH**: 16 личных путей `/home/noname/...` и 7 `archive-tmp`).
- `student_state.json` (523L, tracked — **HIGH**: личное расписание, ФИО преподавателей, черновики, оценки, `/home/noname/...`).
- `studio_state.json` (77L, tracked — **HIGH**: `recentByStudio` с `/home/noname/...`).

---

## 6. Полный реестр всех 31 компонента (`components/*`)

| Компонент | Папка / главные файлы (кол-во, `qmldir`) | Загрузка | IPC target & функции | Хоткей / триггер | Внешние зависимости | Персистентность |
|---|---|---|---|---|---|---|
| **AgentDrawer** | `components/AgentDrawer/` (`AgentDrawerOverlay.qml`, 2, `qmldir`) | `LazyLoader` (без unload) | `agentdrawer`: `toggle`, `open`, `close` | `SUPER+grave` | `agent_helper.py`, `git`, `wl-copy`, CLI (`DEVX_AGENT_CMD`) | `~/.config/quickshell/devx-agent.json` |
| **ActivityPulse** | `components/ActivityPulse/` (`ActivityPulseOverlay.qml`, 4 `Activity*Tab_UI.qml`, 6, `qmldir`) | `LazyLoader` (`550ms`) | `activitypulse`: `toggle`, `open`, `openTab`, `close`, `togglePrivacy` | `SUPER+N` | `activity_helper` (`--daemon`, `-lsqlite3`), Hyprland `.socket2.sock`, `/sys/class/power_supply/BAT*`, `hyprsunset`, `brightnessctl`, `notify-send` | `~/.local/share/devx-activity/activity.db` (SQLite WAL), `/run/user/<uid>/devx-activity.lock` |
| **AudioMixer** | `components/AudioMixer/` (`AudioMixerOverlay.qml`, `AudioDspTab_UI.qml`, 3, `qmldir`) | `LazyLoader` (`550ms`) | `audiomixer`: `toggle`, `open`, `close` | `SUPER+SHIFT+A` | `Pipewire`, `audio_cards_helper`, `pactl`, `wpctl`, `easyeffects` (опц., DSP/RNNoise) | `~/.cache/devx-audio-dsp.json` |
| **Bar** | `components/Bar/` (`Bar.qml`, `BarUp_UI.qml`, `BarDown_UI.qml`, 3) | Eager | `bar`: `reloadStyle` | `SUPER+F` (`devx toggleBar`) | `Hyprland`, `wl-paste`/`wl-copy`, история клипборда | читает `devx-ui.json`, `history.json` |
| **Blueteeth** | `components/Blueteeth/` (`Blueteeth.qml`, 1) | `LazyLoader` (`550ms`) | `blueteeth`: `toggle`, `open`, `close` | `SUPER+B` | `blueteeth_helper.py`, `bluetoothctl`, `pactl`, `wpctl`, `rfkill` | читает `devx-ui.json` |
| **Clipboard** | `components/Clipboard/` (`ClipboardHistory.qml`, `clip_daemon.py`, `ocr_helper.py`, 9) | Standalone (`Qt.quit()`) | — | `SUPER+V` | `wl-paste`, `wl-copy`, `tesseract` | `clipboard_state.json`, `~/.local/share/quickshell/clipboard/history.json` |
| **CodeEditor** | `components/CodeEditor/` (`CodeEditorOverlay.qml`, `EditorCanvas.qml`, `SyntaxHighlighterBridge_UX.qml`, 7, `qmldir`) | Eager `Loader` | `editor` (`EditorService`): `toggle`, `open`, `openAt`, `cycleSize`, `setMode`, `close` | `SUPER+N`, `SUPER+SHIFT+N`, `qedit` | `org.kde.syntaxhighlighting`, `pkexec`, `studio_archive.py` | `config/editor_state.json` |
| **ControlCenter** | `components/ControlCenter/` (`ControlCenter.qml`, 8 `Cc*_UI/_UX.qml`, 9) | Eager | `cc`: `reloadStyle` | `SUPER+A` (`devx toggleCc`) | `Audio`/`Battery`/`Network`/`Notif`/`Stats` сервисы, `wl-paste` | читает `devx-ui.json` |
| **DevPorts** | `components/DevPorts/` (`DevPortsOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `devports`: `toggle`, `open`, `close` | `SUPER+SHIFT+T` | `devports_helper.py`, `ss`, `docker`, `systemctl`, `journalctl`, `xdg-open` | — |
| **DeviceBridge** | `components/DeviceBridge/` (`DeviceBridgeOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `devicebridge`: `toggle`, `open`, `close` | `SUPER+SHIFT+P` | `device_bridge_helper.py`, `kdeconnect-cli`, `localsend`, `scrcpy`, `adb`, `upower`, `bluetoothctl` | — |
| **DropShelf** | `components/DropShelf/` (`DropShelfOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`, гард `overlayVisible \|\| busy`) | `dropshelf`: `toggle`, `open`, `close`, `addClipboard`, `addPath` | `SUPER+ALT+I`, `SUPER+ALT+SHIFT+I` | `dropshelf_helper.py`, `wl-paste`, `wl-copy`, `xdg-open`, `zipfile` | `devx-dropshelf.json`, `~/.cache/devx-dropshelf/` |
| **Fastfetch** | `components/Fastfetch/` (`LogoPicker.qml`, `LogoSplitStage_UX.qml`, `LogoTopBar_UI.qml`, 3) | Standalone (`ShellRoot`) | — | `SUPER+K` (`ffpick`) | `fflogo-apply`, `magick`/`ffmpeg`, `wl-copy`, `gio`/`trash` | `fastfetch/.mode`, `fastfetch/config.jsonc`, читает `colors.json`/`devx-ui.json` |
| **FileManager** | `components/FileManager/` (`FileManager.qml`, 6 `*_UI/_UX.qml`, 7) | `LazyLoader` (`550ms`) | `filemanager`: `toggle` | `SUPER+E` | `file_manager.py`, `studio_peek.py`, `gio`, `wl-copy`, `wl-paste`, `yazi`, `thunar` | `filemanager_state.json` |
| **HardwareLab** | `components/HardwareLab/` (`HardwareLabOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `hardwarelab`: `toggle`, `open`, `close` | `SUPER+SHIFT+H` | `hardware_helper.py`, `termios`, `upower`, `bluetoothctl`, `/dev/ttyUSB*` | `~/.cache/devx-kb-layer`, экспорт логов |
| **Launcher** | `components/Launcher/` (`AppLauncher.qml`, `charms.js`, `emoji.py`, 9) | Standalone (`Qt.quit()`) | — | `SUPER+R` | `python3` (скан `.desktop`), `sh -c` | `launcher_state.json` |
| **LockScreen** | `components/LockScreen/` (`LockSurface.qml`, 10 тем, 2 3D Canvas, `lyrics_sync.py`, 16; +1 мёртвый файл) | Внутри `lock.qml` | — | `SUPER+L` (`devx lock`), `hypridle` | `pam/lock`, `cava`, `playerctl`, LRCLIB HTTP, `UPower` | `/tmp/devx-lyrics-cache/` |
| **Network** | `components/Network/` (`NetworkOverlay.qml`, `NetworkQrCanvas_UI.qml`, 3, `qmldir`) | `LazyLoader` (`550ms`) | `network`: `toggle`, `open`, `close` | `SUPER+X` | `network_helper.py`, `nmcli`, `ip`, `qrencode` | `/sys/class/net/*/statistics/*` |
| **Overview** | `components/Overview/` (`WorkspaceOverview.qml`, 3 `Overview*_UI/_UX.qml`, 4) | Lazy `Loader` (`450ms`) | `overview`: `reloadStyle`, `toggle` *(внутри Loader)* | `SUPER+O` (`devx toggleOverview`) | `Hyprland`, `hyprctl`, `kill -9` | читает `devx-ui.json`, `~/.cache/devx-wall-ws.json` |
| **Player** | `components/Player/` (`MusicPlayer.qml`, 8 `Music*_UI/_UX.qml`, 9) | Lazy `Loader` (`600ms`) | `player`: `toggle`, `open`, `playPause`, `next`, `prev`, `playFile` | `SUPER+P` | `music_backend.py`, `mpv`, `cava`, `ffmpeg`, `ffprobe`, `mutagen`, `PyGObject` MPRIS2, `lrclib.net` | `music_state.json` |
| **Power** | `components/Power/` (`PowerMenu.qml`, 5 `Power*_UI/_UX.qml`, 6) | Lazy `Loader` (`450ms`, гард) | — (через `devx togglePower`) | `SUPER+M` | `power_status.py`, `systemctl`, `hyprctl`, `loginctl`, `lock.qml` | `devx-power.json` |
| **ScreenTools** | `components/ScreenTools/` (`ScreenToolsOverlay.qml`, `ScreenRulerOverlay_UI.qml`, `ColorMath.js`, 4, `qmldir`) | `LazyLoader` (`750ms`, гард) | `screentools`: `toggle`, `open`, `close`, `picker`, `ruler`, `ocr` | `SUPER+SHIFT+C` | `screentools_helper.py`, `grim`, `slurp`, `hyprpicker`, `tesseract`, `wl-copy`, `trans` | `~/.config/quickshell/devx-screentools.json` |
| **Screenshot** | `components/Screenshot/` (`ScreenshotOverlay.qml`, 4 `Screenshot*_UI/_UX.qml`, 5) | Standalone (`screenshot.qml`) | — | `SUPER+SHIFT+S` (`devx-screenshot.sh`), `SUPER+ALT+R` (`--replay-save`) | `grim`, `slurp`, `wl-copy`, `tesseract`, `swappy`, `notify-send`, `gpu-screen-recorder`, `screenshot_helper` | `screenshot.json`, `/tmp/devx-shot-*`, `/run/user/<uid>/devx-replay.pid` |
| **Settings** | `components/Settings/` (`Settings.qml`, 5 вкладок, `SettingsKit_UI.qml`, 11) | Eager | `settings` (`shell.qml:204`): `toggle`, `power`, `powerAction`, `setStyle`, `tab`, `perf` | `SUPER+S` | `settings_manager.py`, `widgets_devices.py`, `hyprctl`, `lock.qml` | `devx-ui.json`, `screenshot.json`, `github_user.txt`, `shortcuts.json` |
| **Shared** | `components/Shared/` (`MangaEditChrome_UI.qml`, `WindowControls_UI.qml`, `LiquidPillTrack_UX.qml`, 3) | Библиотека | — | импорт | `Theme` | — |
| **StudentCompanion** | `components/StudentCompanion/` (`StudentCompanion.qml`, 6 вкладок + 4 `.js`, 15, `qmldir`) | Lazy `Loader` (`550ms`) | `student` (`StudentService`): `toggle`, `open`, `openTab`, `close`, `status`, `reload` | `SUPER+D` | `student_companion.py`, `wl-paste`, `zenity`, `Obsidian`, `NotifService` | `config/student_state.json`, Obsidian Vault |
| **Studios** | `components/Studios/` (`StudioShell.qml`, `StudioDock.qml`, 7 студий, 2 `.js`, 14, `qmldir`) | Eager frame + lazy body | `studio` (`StudioRouter`): `open`, `openWith`, `toggle`, `toggleDock`, `cycleSize`, `close` | `SUPER+ALT+B`, `SUPER+SHIFT+B`, `qstudio` | `studio_data.py`, `studio_archive.py`, `archive_safety.py`, `studio_render.py`, `studio_peek.py`, `typst`/`mmdc`/`dot`/`plantuml`/`latex`/`7z`/`unrar`/`zstd` | `config/studio_state.json`, `config/formula_library.json`, `widgets.json`, `~/.cache/devx-studio/` |
| **Telemetry** | `components/Telemetry/` (`Dashboard.qml`, 8 `Telemetry*_UI/_UX.qml`, 9) | Lazy `Loader` (`450ms`) | — (через `devx toggleDash`) | `CTRL+SHIFT+grave` | `StatsService`, `BatteryService`, `SystemState` | читает `devx-ui.json` |
| **VaultLab** | `components/VaultLab/` (`VaultLabOverlay.qml`, `VaultForgeTab_UI`, `VaultEntriesTab_UI`, `VaultToolsTab_UI`, 5, `qmldir`) | `LazyLoader` (`550ms`, гард) | `vaultlab`: `toggle`, `open`, `openGenerator`, `close`, `lock` | `SUPER+I` | `vault_helper` (`-lcrypto`), `keepassxc`, `keepassxc-cli`, `secret-tool`, `ssh-keygen`, `wtype`, `qrencode`, `wl-copy` | RAM-only (0 секретов на диске), `/run/user/<uid>/devx-vault-clip.pid` |
| **Wallpaper** | `components/Wallpaper/` (`WallpaperPicker.qml`, 5 `Wallpaper*_UI/_UX.qml`, 6) | Lazy `Loader` (`450ms`) | — (через `devx toggleWall`) | `SUPER+W` | `devx-wall`, `wall_analyzer.py`, `matugen`, `mpvpaper`/`awww`/`swww`/`swaybg`/`hyprpaper` | `~/.cache/devx-current-wall`, `~/.cache/devx-wall-{index,ws}.json` |
| **Widgets** | `components/Widgets/` (`DesktopWidgets.qml`, `CustomWidgetRenderer.qml`, 6 `MaterialYou/`, 22 `OneUI/`, 31) | Eager (`WlrLayer.Bottom`) | `widgets`: `reload`, `toggleEdit` | `StudioDock`, `Settings` | `widgets_devices.py`, `lyrics_reader.py`, `astro_fetch.py`, `playerctl`, `nvidia-smi`, Open-Meteo, GitHub API, NASA | `widgets.json`, `reminders.json`, `screentime.json`, `/tmp/devx_{gh,weather}*` |
| **YouTube** | `components/YouTube/` (`YouTubeOverlay.qml`, `DenpaReader.qml`, `DenpaExtensions.qml`, 10) | Lazy `Loader` (`550ms`) | `youtube`: `toggle`, `open`, `close` | `SUPER+Y` | `yt_helper.py`, `yt-dlp`, `mpv`, `QtMultimedia`, Suwayomi, Jellyfin | `denpa-state.json`, `denpa-anime.json`, `denpa-jellyfin.json`, `~/.local/state/devx-denpa/` |
| **island** | `components/island/` (`MainIsland.qml`, 6 подпапок `Devx`/`Media`/`Network`/`Pomo`/`System`/`Weather`, 32) | Eager (ленивые `Loader` всех 9 вкладок, тоста, всех дроверов и `compactView`; `0%` CPU/процессов в свёрнутом состоянии) | `island`: `toggle`, `open`, `wake`, `setAutoHide`, `next`, `prev`, `action`, `close` | `SUPER+I`, `SUPER+ALT+*` | `island_helper` (единый C++20: Media/MPRIS/lyrics/torrents, Devx git/OTA/ports, Network `/proc`/nmcli/iw/QR/actions, System sensors/slow/updates/actions), `telemetry_helper`, `music_fast_helper --cava-run`, `/proc/*` | `island.json`, `~/.cache/devx-{clock,pomo,weather}.json` |
| **shortcuts** | `components/shortcuts/` (`ShortcutsDock.qml`, 3 `Shortcuts*_UI/_UX.qml`, 4) | Eager (`dock_off` размонтирует) | `shortcuts`: `reload`, `toggleAutoHide`, `setLaunchAnim` | клик / `special:minimized` | `Hyprland`, `hyprctl` | `shortcuts.json`, читает `devx-ui.json` |

### Ключевые подсистемы

#### 6.1 `FileManager` (7 файлов, 8 025L)
3-колоночный Manga Panel Split: сайдбар (7 статичных закладок + буфер обмена), сетка/список (`ListView`/`GridView` с 3-слойным spring Clone Afterimage, табы `VOL.01..`, история до 50), правое превью (Studio Peek, Image 512×512, Text 6 KiB, Telemetry) и нижняя панель inline-форм. Отдельного `MangaReader` нет. `file_manager.py` и `studio_peek.py` обслуживают листинг/корзину/превью; 4 файла содержат ~53% пустых строк. Морфинг в `CodeEditor` и `Studios` работает, но `Player` (`playFile`) и `Wallpaper` не подключены. Главные проблемы — невидимый статус-бар (`FileManagerBottomBar_UI.qml:18`), `Delete` в поиске открывает Trash (`FileManagerTopBar_UI.qml:831-835`), единый `opProc`, залипающий `studioPeekData` и двойной `restoreFromEditor` в `shell.qml`.

#### 6.2 `CodeEditor` (7 файлов, 2 891L + `qedit`)
Горяче-перезагружаемый `PanelWindow` (`EditorService`, `IPC: editor`), ленивый `EditorStylePicker` и асинхронный мост `SyntaxHighlighterBridge_UX.qml` к KF6 `org.kde.syntaxhighlighting` (graceful fallback при отсутствии пакета). Использует живой `Theme.qml` (0 копий `devx-ui.json`). CLI `scripts/.local/bin/qedit` поддерживает `file:line`, но `qedit.desktop` пуст (0 байт). Критическая находка — `archiveSyncTab: nuёll` (`CodeEditorOverlay.qml:53,508,534`, кириллическая `ё`).

#### 6.3 `DevX Studio Suite` (`Studios/`, 14 файлов, 9 710L + `qstudio`)
Оболочка `StudioShell.qml` и правый док `StudioDock.qml` (выгрузка тела студии через `studioBodyLoader`, `StudioPlaceholderView.qml` — мёртвый код). Все 7 под-студий используют живой `Theme.qml` и `0 sh -c`:
- **`DataGrid` (`DataGridView.qml`, 1 617L):** SQLite/CSV/TSV/JSON, пагинация по 200 строк, SQL-консоль, pending transactions, экспорт (обрезается на 1 000 строк в `studio_data.py:233,579`).
- **`SchemaEditor` (`SchemaEditorView.qml`, 1 363L):** ERD на `2200×1500` `Canvas` (~13–53 МБ), миграции и бэкапы (`shutil.copy2` без `-wal`/`-shm`, скрыты `migrationWarnings`/`fkViolations`).
- **`ArchiveStudio` (`ArchiveStudioView.qml`, 1 015L):** `.zip`/`.tar.*`/`.tar.zst`/`.7z`/`.rar`, выборочная распаковка, упаковка, правка в `CodeEditor` (критические утечки паролей в `argv` и снятие шифрования `.zip`).
- **`DiagramEditor` (`DiagramEditorView.qml`, 753L):** Mermaid (`mmdc`), Graphviz (`dot`/`neato`/`fdp`/`circo`), PlantUML + Context Pill `CodeEditor` (нет `-DPLANTUML_SECURITY_PROFILE=SANDBOX`, Graphviz чёрный-по-чёрному в Dark Mode).
- **`FormulaEditor` (`FormulaEditorView.qml`, 905L):** Typst/LaTeX, 4 вкладки палитры, `formula_library.json` (критический `latex` без `-no-shell-escape`, гонка `_libLoaded`, `^tack.b` вместо `^tack.t`).
- **`LogicEditor` (`LogicEditorView.qml`, 1 087L + `LogicEngine.js`, 620L):** 4-значный симулятор (`0`/`1`/`X`/`ERR`), 18 элементов, таблица истинности (критический многоитерационный shoot-through триггеров в `LogicEngine.js:155-195,261-317`).
- **`WidgetEditor` (`WidgetEditorView.qml`, 804L + `WidgetQmlValidator.js`, 259L):** конструктор `.widget.json` и экспорт `.qml` (критический автозапуск `cmdArgs` на превью, отсутствие sandbox/вызова валидатора, неверные импорты `../../theme` вместо `../../../theme`, поломка drag/resize после 1 шага).

#### 6.4 `Dynamic Island` (`island/`, 32 файла, lowercase)
6 вкладок и 6 подпапок (`Devx/`, `Media/`, `Network/`, `Pomo/`, `System/`, `Weather/`), открепляемая пилюля `DetachedPill_UX.qml`, тосты `IslandNotificationToast_UI.qml` и встроенный OTA-апдейтер `DevxFilter.qml` (`PRESERVE` пропускает `shortcuts.json`, `config/{student,studio,editor}_state.json`, `config/settings.json`). Главные проблемы: `WlrKeyboardFocus.None` при раскрытом острове без фокуса поля ввода, опечатки вызовов (`playPause()`, `modeLiquidTransition`, `parent.slideX`, методы `NotifService`).

#### 6.5 `Settings` (`Settings/`, 11 файлов, 10 565L + `settings_manager.py`)
Eager-окно `Settings.qml` (3 221L, ~300L мёртвого кода удалённой вкладки Power), 5 модулей вкладок (`Appearance`, `Widgets`, `Screenshot`, `LockScreen`, `Motion`), библиотека `SettingsKit_UI.qml` (`SField` стреляет `accepted` на потерю фокуса!). `SettingsWidgets_UI.qml` держит ~160+ живых превью-виджетов без `Loader` (37× 1s + 23× 10s + 19× 30s таймеров, ~950+ `Canvas`, ~240+ `MultiEffect`).

#### 6.6 `StudentCompanion` (`StudentCompanion/`, 15 файлов, 12 139L)
7 вкладок (`0` Расписание, `1` Конспекты/Obsidian, `2` Граф 5 режимов `git`/`skill`/`radial`/`metro`/`constellation`, `3` Песочные часы, `4` Журнал inline, `5` Флеш-карточки + LaTeX, `6` Успеваемость/GPA/What-If). Встраивает 13-й пресет `tui` (`Neovim TUI`). `StudentLatex.js` экранирует HTML (`_escapeHtml` защищает от XSS), но имеет prototype lookup и рекурсию без лимита глубины. Все 7 вкладок грузятся сразу без `Loader`.

#### 6.7 Медиа, обои, локскрин и виджеты
- **`Player/` (9 файлов, 4 153L):** Y2K CD Deck, 6 режимов лирики, 5 режимов `cava`, PyGObject MPRIS2 (`music_backend.py`). Проблемы: `hasActiveAudio` вечно `true`, утечка `/tmp/devx-music-cava-*.conf` (`exec cava`), бесконечный `cavaProc` в `perfMode`.
- **`YouTube/` (10 файлов, 5 452L):** DENPA (Mix/YouTube/Anime/Manga/Manhwa), `DenpaReader` (4 режима), `DenpaExtensions` (Suwayomi). Проблемы: `api_key` в `argv`/`history.json`, 1s поллинг `mpv-status`, `ytUnloadTimer` убивает активный плеер/загрузку.
- **`Widgets/` (31 файл, 9 346L):** `DesktopWidgets.qml` (`WlrLayer.Bottom`), `CustomWidgetRenderer.qml`, 6 `MaterialYou/*`, 22 `OneUI/*`. `CalculatorPackWidget.qml` — чистый shunting-yard (0 `eval`). Критические ошибки: `BatteryCirclesWidget.qml:27` (`root.surfaceOpacity`), `M3WeatherPackWidget.qml:482` (`root.astroData.moonrise24`), неатомарный `widgets_devices.py`.
- **`LockScreen/` (16+1 файлов):** 10 тем + 2 3D-движка (`AetherLotus_UX`, `ChronosAstrolabe_UX`) + `lyrics_sync.py`. Скрытый `lock.pm` (немой Suspend по `Up+Enter`) в 2 темах, утечка `/tmp/devx-lock-cava-*.conf`.
- **`Wallpaper/` (6 файлов):** `WallpaperCdDeck_UX` + `WallpaperHeader_UI` (1 578L несмонтированных файлов `Carousel`/`GridPane`/`HeroPane`). Выгрузка `wallpaperLoader` через `450ms` ломает автосмену per-workspace обоев.
- **`Fastfetch/` (3 файла):** standalone `LogoPicker.qml` (`SUPER+K` → `ffpick`). Критические `ReferenceError` (`keyScopeRef`, `logoGrid.cols`), отсутствие читателя `.mode`/`logo.gif` в репо.
- **`Telemetry/` (9 файлов):** `Dashboard.qml` (1 607L мёртвых консольных панелей при `isManga: true`, выгрузка `dashLoader` уничтожает таймер `fanBoostSecondsLeft`, 6 дробных `font.pixelSize`).
- **`Power/`, `Overview/`, `Launcher/`, `Clipboard/`, `Screenshot/`, `Blueteeth/`:** см. таблицу выше и §11.

#### 6.8 7 новых системных утилит (`LazyLoader`, живой `Theme`, `0` дробных `font.pixelSize`, `0` копий `devx-ui.json`)
- **`Network/` (`SUPER+X`, `devx-network`):** Wi-Fi/VPN/USB-тетеринг/QR/RX-TX. Эталонная передача пароля (`stdin` → `mkstemp` `0o600` → `unlink`). Мелкие баги: `\n`/`\r`, stale PSK, `con.name == ssid`, 1-тик лаг графика, нет проверки `usbmuxd`.
- **`AudioMixer/` (`SUPER+SHIFT+A`, `devx-audiomixer`):** PipeWire микшер + профили карт. `PwObjectTracker`/`PwNodePeakMonitor` полностью отключены при закрытии (`0%` CPU). **HIGH:** нет проверки `modelData !== null` при hot-unplug.
- **`ScreenTools/` (`SUPER+SHIFT+C`, `devx-screentools` + `devx-screen-ruler`):** пипетка (OKLab/OKLCH), линейка, OCR (`grim → RAM → tesseract`, 0 temp-файлов), перевод. **`ColorMath.js` проверен математически (5/5 эталонов точно):** `#000000` → `oklch(0.0% 0.000 0.0)`, `#FFFFFF` → `oklch(100.0% 0.000 0.0)`, `#FF0000` → `oklch(62.8% 0.258 29.2)`, `#00FF00` → `oklch(86.6% 0.295 142.5)`, `#0000FF` → `oklch(45.2% 0.313 264.1)`. **HIGH:** линейка в логических DIP без `Screen.devicePixelRatio`; слом биндинга `ocrEdit`/`transCmdField`.
- **`DevPorts/` (`SUPER+SHIFT+T`, `devx-devports`):** `ss`, `docker`, `systemd`, логи. Безопасный `SIGTERM` без `SIGKILL`, `sys_unit` read-only в UI. **MEDIUM:** `copyText` читает только 1-ю строку (`readline()`).
- **`HardwareLab/` (`SUPER+SHIFT+H`, `devx-hardwarelab`):** Serial (`termios`/`tcsetattr`/`os.close` в `finally`), батареи, `uucp`-проверка, слой клавиатуры. **HIGH:** `select.select` по `sys.stdin` уходит в 100% CPU busy-spin при EOF.
- **`AgentDrawer/` (`SUPER+grave`, `devx-agentdrawer`, без unload):** запуск CLI-агента (`DEVX_AGENT_CMD` / `devx-agent.json`, 0 секретов), `git diff` до 120 строк. **HIGH:** хардкод `HOME + "/Projects/DevX-Desk"` + `root.repoPath === ""` блокирует загрузку сохранённого `repoPath`.
- **`DeviceBridge/` (`SUPER+SHIFT+P`, `devx-devicebridge`):** KDE Connect, LocalSend, `scrcpy`, ADB, батареи (graceful fallback для отсутствующих утилит). **MEDIUM:** текст/путь в `argv`, нет проверки `state === "device"` для `adbDevices[0]`.

#### 6.9 Построчный справочник `components/` (разобрано 7/30 папок)

> Диапазоны `L<a>–L<b>` даны по нумерации `nl -ba`; у файлов без завершающего `\n` последняя строка равна `wc -l + 1` (помечено в заголовке файла). Счётчики в заголовках папок — сумма `wc -l`. Батч 1: `Bar`, `ControlCenter`, `Launcher`, `Overview`, `Power`, `Shared`, `shortcuts` — **38 файлов, 21323 строки**. Остальные 23 папки дописываются следующими батчами.

#### `Bar/` (3 файла, 3002 строки, `qmldir`: нет)
- **Назначение модуля и точка входа:** Единый `Scope` → по `PanelWindow` на каждый монитор с двумя вертикальными 28px-капсулами слева (верх: воркспейсы и превью окон, низ: статусы/OSD/буфер/уведомления). Подключается eager в `shell.qml:12,33` (`Bar {}`); `IpcHandler { target: "bar" }` на уровне `Scope` — `Bar.qml:200–203` (`reloadStyle()`); `WlrLayershell.namespace` **не задан** ни в `PanelWindow` (`Bar.qml:422`), ни в `PopupWindow` (`BarUp_UI.qml:1000`) → бар не входит в `quickshell-blur` (`hyprland.lua:308–313`); показ/скрытие `SUPER+SHIFT+F` → `devx toggleBar` (`hyprland.lua:165`, `SystemState.qml:449–450`, `settings_manager.py:240`).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`Bar.qml` (675 строк, L1–L676)** — корневой `Scope`: локальный движок `devx-ui.json`, буферный сервис и `PanelWindow` на экран.
    - **Построчная карта блоков:**
      - `L1–L7`: импорты `QtQuick`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `Quickshell.Hyprland`, `"../../theme"` (живой `Theme` в L123, L146–L159), `"../../services"` (`SystemState`); `pragma` нет.
      - `L15–L42`: `uiCfgPath` (`$HOME/.config/quickshell/devx-ui.json`), `_lastCfgMtime` (мёртв), поля стиля (`stylePreset`, `colorMode`, `autoDarkFrom/To`, `accentMode`, `customAccent`, `dynamicColor`, `radiusOverride`, `opacityOverride`, `fontScale`, `density`, `iconStyle`, `selStyle`, `switchStyle`, `fontOverride`, `solidSurfaces`, `animProfile`, `animSpeed`, `overshootMul`, `reduceMotion`, `animHover`, `perfMode`, `nowHour`); `L44–L81`: `stylePresets` (12); `L83–L97`: `animProfiles` (13); `L116–L164`: производные `sty/mot/isDark/isManga/useThemeBase/baseAccent/uiAccent/pal/uiBg…uiBorderDefault/uiRMul/uiSolid/uiPanelAlpha/uiFontDisplay/uiFontMono/uiDurMul/uiEaseStd/uiEaseEmph/uiOvershoot/uiKatanaFx`; `L229–L234`: `clipType/clipSeq/lastClipLabel/lastClipTarget` (L237 запись, нигде не читается) и `signal clipboardFx(...)`. **Локальная копия чтения `devx-ui.json`: да** — `L15` + `L179–L194` (`applyCfg`, 22 ключа) + `L205–L216` (`FileView cfgFileView`, `watchChanges: true`).
      - `L200–L203`: `IpcHandler bar.reloadStyle()` → `reloadStyleConfig()` (L196–L198); `L205–L216`: `FileView cfgFileView`; `L218–L223`: `Timer nowHour` (60 s, `running: true`, repeat); `L249–L253`: `Timer clipRefreshDelay` (260 мс); `L255–L261`: `FileView clipHistoryWatch` (`~/.local/share/quickshell/clipboard/history.json`); `L263–L270`: `Timer clipPollTimer` (15 s, `running: true`, repeat, `triggeredOnStart`); `L272–L330`: `Process clipProbeProc` (`wl-paste --list-types` / `wl-paste --no-newline | head -c 256`), `clipCopyProc`, `clipSmartOpenProc`, `clipShotProc` (`slurp` + `grim -g | wl-copy`), `clipInboxProc` (`wl-paste` → `$HOME/Notes/quick-clips.md`), `clipWipeProc` (`wl-copy --clear`, `cliphist wipe`); `L468–L472`: `Timer appearTimer` (60 мс, старт в L466); `L625–L635`: `Connections { target: barRoot }` → `triggerClipScan`. `WlrLayershell`/`Canvas`/`MultiEffect`/`Loader` нет; `Component.onDestruction` и `running: false` при закрытии нет (`nowHour`/`clipPollTimer` тикают и при скрытом баре, `Process` останавливаются только перед повторным запуском L335/L343/L364/L376/L392/L406).
      - `L419–L675`: `Variants { model: Quickshell.screens }` → `PanelWindow barWindow` (L422): геометрия/`exclusiveZone` L428–L449 (`islandWidth: 28`, `islandMargin: 10`, `islandHiddenX: -44`), `mask: Region` L452–L461 (только 2 капсулы + 4px fullscreen-триггер), `isFocusedMonitor` L475, `hasFullscreen` L478–L489, `edgeRevealed/effectiveAutoHide/shown` L491–L493, кэш WS L502–L509, `maxVisibleWs` L511–L523, `wsHasWindows` L525–L544, `wsWindowCount` L546–L556, `activeWindowMetadata` L558–L566, `toggleEmptyWorkspace` L568–L586, 4px-триггер с `HoverHandler` L638–L649, `barContent` L651–L673 с `BarUp_UI` L660–L665 и `BarDown_UI` L667–L672. `Keys.onPressed`/`DropArea`/`Repeater` нет.
      - `L99–L114`: `findById`/`inRange`/`onColor`; `L166–L177`: `uiDur`/`uiFs`/`uiRad` (все через `Math.round`); `L179–L198`: `applyCfg`/`reloadStyleConfig`; `L236–L247`: `emitClipFx`/`refreshClipType`; `L333–L414`: `copyTextToClipboard` (`wl-copy`), `smartPasteAction` (URL/путь → `xdg-open`, иначе Google-поиск через `python3 urllib.parse.quote_plus`), `captureRegionToClipboard` (`slurp`/`grim`/`wl-copy`), `searchPrimarySelection`, `appendClipToInbox`, `wipeClipboard`; `L525–L623`: прокси для `BarUp/BarDown` (`copyActiveWindowMeta`, `copyWorkspaceList`, `copySystemSnapshot`, `smartPaste`, `captureRegion`, `searchPrimary`, `copyAccentHex`, `appendClipInbox`, `wipeClipboard`).
  - **`BarUp_UI.qml` (1340 строк, L1–L1341)** — верхняя 28px-капсула: трек воркспейсов с Katana Slash FX и `PopupWindow` превью окон.
    - **Построчная карта блоков:**
      - `L1–L7`: импорты `QtQuick`, `QtQuick.Layouts`, `Quickshell` (`PopupWindow`), `Quickshell.Wayland` (`ScreencopyView`), `Quickshell.Hyprland`, `"../../theme"`, `"../../services"` (`SystemState`); `Theme` напрямую не читается (всё через `ui = barWindow.ui` → `barRoot`).
      - `L9–L29`: `required property var barWindow`, `readonly ui`, `slotStep: 18`, `activeIndex`, `containsPointer`, `hoveredWsId`, `popupHovered`, katana-состояния (`shakeX`, `slashProgress`, `slashY`, `impactActive`, `chromaOffset`, `sheathProgress`, `scanProgress`, `clipMiniStatus`); `L220`: `_appIconCache`; `L222–L286`: `readonly appIconRules` (~47 regex→Nerd Font глиф с `prio`); `L360–L391`: `readonly hoveredWindows`. Локального чтения `devx-ui.json` нет.
      - `L67–L75`: `Connections { target: SystemState }` → `triggerMicroShake()` + `triggerChromaBurst()`; `L78–L132`: 6 анимаций (сброс прогресса в `onStopped` L109/L120/L131); `L134–L138`: `Timer clipStatusTimer` (950 мс); `L210–L218`: `Timer closePopupTimer` (220 мс); `L684–L687`: `Timer stretchTimer` (185 мс); `L484–L519`: `Canvas halftoneCanvas`; `L1040–L1070`: `Canvas` углового скринтона попапа; `L1249–L1256`: `ScreencopyView { live: wsPreviewPopup.visible }`. `Process`/`FileView`/`IpcHandler`/`WlrLayershell`/`Component.onDestruction` нет; таймеры запускаются только по событиям.
      - `L393–L401`: геометрия (`x: shown ? islandMargin : islandHiddenX`, `y: 10`); `L404–L436`: двойной ободок + RGB-аберрация `#05d9e8`/`#ff2a6d`; `L439–L574`: `innerShell` (лучи L452–L481, `halftoneCanvas` L484–L519, Katana Slash L522–L545, sheathGlint L548–L557, clipScan L560–L573); `L576–L597`: `HoverHandler` + `WheelHandler` (`hyprWorkspace("e-1"/"e+1")`); `L600–L622`: фоновый `MouseArea` (двойной клик → `toggleEmptyWorkspace`, Ctrl+ЛКМ/СКМ/ПКМ → клипборд/`runDevxWall`/`togglePowerMenu`); `L625–L848`: `wsTrack` (`hoverGhostPill` L643–L659, `liquidPill` L662–L760, `Repeater L762–L847` с `appGlyphIndicator` L778–L794 и `MouseArea` L818–L845); `L851–L904`: `specialDot`/`midBladeNotch`; `L907–L995`: `winModeBtn`/`winCycleBtn`; `L1000–L1340`: `PopupWindow wsPreviewPopup` (шапка L1089–L1191 с `COPY LIST` L1129–L1156 и `OPEN ↗` L1158–L1190, `Grid`+`Repeater` L1205–L1337 карточек 172×118, `ScreencopyView` L1249–L1256, `thumbMouse` L1319–L1334 → `focusClient`/`closeClient`). `Keys.onPressed`/`DropArea`/`Loader` нет.
      - `L31–L64`: `triggerKatanaSlash`/`triggerChromaBurst`/`triggerMicroShake`/`triggerSheathGlint`/`triggerClipScan`; `L141–L190`: `luaStr`/`hyprWorkspace`/`hyprFocusWindow`/`hyprCloseWindow`/`hyprCycleWindow` → `Hyprland.dispatch` с Lua `hl.dsp.*`; `L192–L208`: `handleClipboardModifiers`; `L288–L330`: `matchAppRule`/`clientInfoForWindow`/`wsBestGlyph`; `L332–L358`: `focusClient`/`closeClient`.
  - **`BarDown_UI.qml` (987 строк, L1–L988)** — нижняя 28px-капсула: статусы системы, OSD громкости/яркости/раскладки, индикатор буфера и клипборд-модификаторы.
    - **Построчная карта блоков:**
      - `L1–L4`: импорты `QtQuick`, `Quickshell` (L2 не используется), `"../../theme"`, `"../../services"` (`SystemState`, `NotifService`); `Theme` напрямую не читается (`ui = barWindow.ui`).
      - `L6–L27`: `required barWindow`, `readonly ui`, `osdMode`, `layoutOsd`, `isOverheated` (`cpuTemp >= 85`), `isLowBattery` (`<=15 && status !== "Charging"`), `notifCount: NotifService.history.count`, katana-состояния; `L372`: локальный `held`. Локального чтения `devx-ui.json` нет.
      - `L69–L87`: `Connections { target: SystemState }` (`onMutedChanged`, `onPowerProfileChanged`); `L90–L148`: анимации; `L150–L154`: `Timer clipStatusTimer` (950 мс); `L262–L293`: `Canvas osdHalftone`; `L690–L739`: `Canvas bladeGaugeCanvas`; `L907–L912`: `Timer` зарядки (450 мс, `running: SystemState.batteryStatus === "Charging" && !ui.perfMode`); `L914–L973`: `Canvas batBladeCanvas`. `Process`/`FileView`/`IpcHandler`/`WlrLayershell`/`Component.onDestruction` нет; бесконечные анимации L340–L345/L456–L461/L577–L582/L591–L596 привязаны к `SystemState`, а не к закрытию окна.
      - `L156–L214`: геометрия (`x: (shown || osdMode) ? islandMargin : islandHiddenX`), градиент (алый `#ff3b5c` при перегреве/низком заряде/записи), RGB-аберрация; `L217–L322`: `innerShell`; `L339–L361`: «дыхание» opacity; `L348–L361`: `WheelHandler` (громкость ±5%, `Shift` — яркость ±5%); `L364–L423`: `MouseArea bottomIslandMouse` (`pressAndHoldInterval: 500` → `NotifService.toggleDnd()` L373–L378, клики L379–L421 → `wipeClipboard`/`copySystemSnapshot`/`searchPrimary`/`copyAccentHex`/`appendClipInbox` либо `toggleControlCenter`/`toggleMute`/`toggleDashboard`); `L426–L987`: `contentColumn` (`recSection` L434–L482, mini-статус буфера L503–L520, `notifBadge` L523–L562, `privacyLeds` L565–L598, `layoutCol` L601–L623, `osdCol` L626–L752, `statusCol` L755–L975, `gitDirty` L978–L986). `Keys.onPressed`/`DropArea`/`Repeater`/`Loader` нет.
      - `L29–L59`: `triggerChromaBurst`/`triggerMicroShake`/`triggerImpactFrame`/`triggerSheathGlint`/`triggerClipScan`; `L61–L67`: `onIsOverheatedChanged`. Внешние команды не вызывает — только `SystemState`, `NotifService` и прокси `barWindow`.
- **Куда лезть под задачу (карта правок):**
  - Тема/плотность/акцент/анимации бара → `Bar.qml:15–L216` (синхронно `Theme.qml`, `settings_manager.py:240`, `hypr/.config/hypr/hyprland.lua:165`).
  - Иконки приложений на треке → `BarUp_UI.qml:222–L330`; воркспейсы, Katana FX, выбор окон → `BarUp_UI.qml:31–L190`, `L625–L995`; превью окон → `BarUp_UI.qml:1000–L1340` (+ `services/SystemState.qml`).
  - Клипборд-модификаторы и быстрые действия → `Bar.qml:333–L414`, `BarUp_UI.qml:192–L208`, `BarDown_UI.qml:364–L423`.
  - OSD, перегрев/батарея, уведомления, бейдж DND, systemd/git-индикаторы → `BarDown_UI.qml:348–L987` (+ `services/NotifService.qml`, `services/SystemState.qml`).
- **Связи и подводные камни (фактические):**
  1. Это один `Scope` → `PanelWindow` на монитор с двумя вертикальными 28px-капсулами и `mask: Region`, а не две горизонтальные панели; `ControlCenter` держится предзагруженным (`shell.qml:36–38`) ради открытия из `BarDown_UI.qml:415` за 1 кадр.
  2. Локальный дубль движка `devx-ui.json` (`Bar.qml:15,179–L216`, один из «16×»); `density` (L28) и `switchStyle` (L31) синхронизируются, но не влияют на рендер; иконки приложений — хардкод-таблица `appIconRules`, а не конфиг.
  3. `namespace` не задан → нет блюра; таймеры (`nowHour`, `clipPollTimer`, зарядка) и `FileView` не останавливаются при скрытии бара; мёртвы `_lastCfgMtime`, `lastClipTarget`, импорт `Quickshell` в `BarDown_UI.qml:2`.

#### `ControlCenter/` (9 файлов, 4278 строк, `qmldir`: нет)
- **Назначение модуля и точка входа:** Bento-оверлей «Центр управления» с карточками Wi-Fi/Bluetooth/часов/погоды/календаря/системной полосы и двумя вкладками (MEDIA/NOTIFS) в правой карточке + Wi-Fi/BT-поповером. Подключается eager в `shell.qml:15,36–38` (`ControlCenter {}` — предзагрузка 9 QML для открытия за 1 кадр); `IpcHandler { target: "cc" }` на верхнем уровне `PanelWindow` (`ControlCenter.qml:215–218`, `reloadStyle()`); `WlrLayershell.namespace` **не задан** (`ControlCenter.qml:9–24`) → не в `quickshell-blur` (`hyprland.lua:308–313`); хоткей `SUPER+A` → `devx toggleCc` (`hyprland.lua:158`, `SystemState.qml:213`), также `BarDown_UI.qml:415,558`.
- **Разбор каждого файла (обязательно без пропусков):**
  - **`ControlCenter.qml` (983 строки, L1–L984)** — корневой `PanelWindow ccWindow`: движок стиля, анимации открытия, календарь, `wl-copy` и bento-раскладка.
    - **Построчная карта блоков:**
      - `L1–L7`: импорты `QtQuick`, `QtQuick.Layouts`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `"../../theme"`, `"../../services"`.
      - `L9–L24`: `PanelWindow ccWindow` (`visible: SystemState.controlCenterOpen || openProg > 0.005`, `layer: Overlay`, `exclusionMode: Ignore`, `anchors` L17–L22); `L29–L57,59–L112,114–L133,135–L181`: `uiCfgPath` L29 (`~/.config/quickshell/devx-ui.json`), `_lastCfgMtime` L30 (мёртв), поля стиля, `stylePresets` (12) L59–L96, `animProfiles` (13) L98–L112, производные `uiSty/uiMot/uiIsDark/uiIsManga/uiUseTheme/uiBaseAccent/uiAccent/uiPal/uiBg…uiDurMul/uiEaseStd/uiEaseEmph/uiOvershoot/uiFxEnabled/uiRadOuter/uiRadInner`; **локальная копия чтения `devx-ui.json`: да** — `L26–L29`, `L196–L209` (`applyCfg`, 23 ключа), `L220–L229` (`FileView cfgFileView`, `watchChanges: true`); `L241–L244`: `openProg/chromaSplit/openSweep/impactGlow`; `L317–L343`: `activePopover`, `rightTab`, `clockStyleIndex/clockStyles`, `pendingWifiSsid`, `now/viewYear/viewMonth/_calKey/calDays`, `copyHud*`, `signal clipboardResonance(string)` L334, `signal calendarTodayPulse()` L335, `monthNames/dayNames`.
      - `L215–L218`: `IpcHandler cc.reloadStyle()` → `reloadStyleConfig()` (L211–L213); `L220–L229`: `FileView cfgFileView`; `L231–L236`: `Timer` 60000 мс `running: SystemState.controlCenterOpen` → `nowHour`; `L420`: `Process copyProc` (`["wl-copy", payload]` задаётся L432); `L422–L426`: `Timer copyHudTimer` (1450 мс); `L465–L474`: `Timer` 1000 мс `running: SystemState.controlCenterOpen` → `now` + `SystemState.tickPlayerPosition()`; `L477–L504`: `Connections { target: SystemState }` (`onControlCenterOpenChanged` L479–L498, `onCcTargetTabChanged` L499–L503); `L506–L511`: `Component.onCompleted`. Периодические таймеры привязаны к `controlCenterOpen`; `Component.onDestruction` нет (eager-синглтон), `copyProc` явно не останавливается при закрытии.
      - `L283–L312,448–L463`: `openProgAnim`, `chromaHitAnim`, `impactGlowAnim`, `openSweepAnim`, `rightEdgePulseAnim`, `rightFractureAnim`; `L513–L524`: фоновый `MouseArea`; `L526–L983`: `FocusScope ccKeyScope` (`Keys.onEscapePressed` L531–L538, `ccFitScale` L540), RGB-рамки L543–L574, `Rectangle ccCard` L594–L982 (`x:55`, `width: 492` L603, `height: mainCol.implicitHeight + 28` L604), декор L613–L737, `ColumnLayout mainCol` L739–L978 → `CcConnectivityRow_UI` L749; `RowLayout` L752–L974: левая колонка 227px L756–L764 (`CcClockCard_UI` L761, `CcWeatherCard_UI` L762, `CcCalendarCard_UI` L763), правая `rightTabCard` L767–L973 (`Layout.preferredWidth: 227` L770, `height: 366` L772), `tabBarContainer` L844–L955 (MEDIA L901–L926, NOTIFS L928–L953), `tabContentArea` → `CcMediaTab_UI` L970, `CcNotifsTab_UI` L971; `CcSystemStrip_UI` L977; `CcNetworkPopover_UX` L981. `DropArea`/`Loader` нет.
      - `L114–L127`: `findById`/`inRange`/`onColor`; `L183–L194`: `uiRad`/`uiFs`/`uiDur`; `L196–L213`: `applyCfg`/`reloadStyleConfig`; `L246–L281`: `shardT`/`triggerChromaHit`/`startOpenAnim`/`startCloseAnim`; `L345–L417`: `pad2`/`rebuildCalendar` (**35** ячеек, `arr.slice(0,35)` L386)/`prevMonth`/`nextMonth`/`goToday`/`dayOfYear`/`weekNumber`; `L428–L440`: `copyText(text,label,sourceId)` → `wl-copy`, `copyHudTimer.restart()`, `clipboardResonance(sourceId)`; `L442–L446`: `triggerRightEdgePulse`.
  - **`CcCalendarCard_UI.qml` (310 строк, L1–L311)** — карточка календаря: навигация по месяцам, сетка 35 дней, копирование ISO-даты.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `Rectangle calCard`; `L10–L30`: `required cc`, `t: cc.shardT(0.16)`, `Layout.preferredHeight: 162`, `fractureFlash/gridShiftX/todayPulseScale/copiedIso`. Локального `devx-ui.json` нет.
      - `L38–L48`: `Connections { target: cc }` (`onClipboardResonance("calendar")`, `onCalendarTodayPulse`); `L50–L69`: `fractureAnim`/`gridShiftAnim`/`todayPulseAnim`; `L71–L75`: `Timer copiedCellTimer` (420 мс, без явной остановки при закрытии). `Process`/`FileView`/`IpcHandler`/`WlrLayershell`/`Canvas` нет.
      - `L77–L310`: `HoverHandler` L77, декор L79–L109; заголовок L117–L194 (`MouseArea` месяца → `cc.goToday()` L128–L134, `<` L155–L164 → `prevMonth`, `>` L183–L192 → `nextMonth`), дни недели L196–L214, сетка дней L216–L309 (`Repeater model: cc.calDays` L226–L308, ромб «сегодня» L235–L267, `dayMouse` L295–L305 → `cc.copyText(modelData.iso,"DATE","calendar")` L303).
      - `L32–L36`: `triggerGridShift(dir)` → `gridShiftAnim.restart()` при `cc.uiFxEnabled`.
  - **`CcClockCard_UI.qml` (499 строк, L1–L500)** — карточка часов с 4 переключаемыми стилями, датой, неделей/днём года и копированием времени.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `Rectangle clockCard`; `L10–L29`: `required cc`, `t: cc.shardT(0.06)`, `Layout.preferredHeight: 88`, `fractureFlash/flipScale/flipY`. Локального `devx-ui.json` нет.
      - `L37–L42`: `Connections { target: cc }` (`onClipboardResonance("clock")`); `L44–L60`: `fractureAnim`/`flipAnim`. Таймеров/Process/FileView/IpcHandler/WlrLayershell/Canvas нет.
      - `L62–L499`: `HoverHandler` L62, декор L64–L94, переключатель 4 стилей L97–L173 (`prevStyleMouse` L123–L132, `nextStyleMouse` L162–L171 меняют `cc.clockStyleIndex` по модулю 4), `timeBlockHost` L181–L474: MODERN L189–L304 (`SystemState.cfgTime24h` L204/L215/L226), DIGITAL L307–L356, PIXEL L359–L428, DEFAULT L431–L464; `MouseArea` L466–L473 → `cc.copyText(Qt.formatDateTime(cc.now,"yyyy-MM-dd HH:mm:ss"),"TIME","clock")` L472; дата L476–L482, Week/Day L484–L498 (`cc.weekNumber`, `cc.dayOfYear`).
      - `L31–L35`: `triggerFractureFlip()` → `fractureAnim` + `flipAnim`.
  - **`CcConnectivityRow_UI.qml` (287 строк, L1–L288)** — верхний ряд: пилюли Wi-Fi/Bluetooth, копирование HEX-акцента и HUD-плашка копирования.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `RowLayout connRow`; `L10–L16`: `required cc`, `t: cc.shardT(0.0)`, `Layout.fillWidth: true`. Локального `devx-ui.json` нет.
      - Таймеров/Process/FileView/Connections/IpcHandler/WlrLayershell/Canvas/MultiEffect **нет** (L1–L288).
      - `L19–L116`: Wi-Fi пилюля (`wifiMouse` L94–L115: Middle → `cc.copyText(ssid,"SSID","conn")` L101–L105, Right/край → `cc.activePopover="wifi"` + `SystemState.refreshControlCenter()` L107–L109, иначе `SystemState.toggleWifi()`); `L119–L208`: BT пилюля (`btMouse` L191–L207 → popover `"bt"` либо `SystemState.toggleBluetooth()` L204); `L211–L245`: HEX-кристалл (`hexMouse` → `cc.copyText(cc.uiAccent.toString().toUpperCase(),"HEX","conn")`); `L250–L287`: `copyHudBadge`.
      - Локальных именованных функций нет; внешние вызовы — `SystemState.toggleWifi/toggleBluetooth/refreshControlCenter`, `cc.copyText` → `wl-copy`.
  - **`CcMediaTab_UI.qml` (663 строки, L1–L664)** — вкладка MEDIA: обложка+эквалайзер, управление плеером, прогресс, громкость/яркость, живые тексты песни.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `ColumnLayout mediaTabPage`; `L10–L22`: `required cc`, `readonly active: cc.rightTab === "media"`, `x/scale/opacity` + `Behavior`. Локального `devx-ui.json` нет.
      - `L73–L106`: `Repeater` 5 полос эквалайзера с `SequentialAnimation on height` L98–L103 `running: eqRow.eqRun` (L81 = `SystemState.activeTrackPlaying && SystemState.controlCenterOpen && cc.openProg > 0.90 && mediaTabPage.active && !cc.perfMode`); `L259–L275`: `SequentialAnimation on scale` с тем же guard L270 — оба бесконечных цикла останавливаются при закрытии/переключении вкладки. Таймеров/Process/FileView/Connections/IpcHandler/WlrLayershell/MultiEffect нет.
      - `L28–L131`: `artFrame` (`Image` `SystemState.activeTrackArt` L50–L56, `eqRow` L73–L106); `L133–L327`: инфо-колонка (копирование заголовка L151–L160, переключатель плееров L163–L205 → `SystemState.prevPlayer()/nextPlayer()`, копирование исполнителя L208–L226, prev L244 / play-pause L248–L309 с `cc.triggerChromaHit()`+`triggerRightEdgePulse()`+`SystemState.togglePlayPause()` L303–L307 / next L323); `L330–L408`: прогресс → `SystemState.seekPlayerRatio` L398; `L411–L499`: громкость (`toggleMute` L427, `setVol` L482–L484); `L501–L580`: яркость (`setBri` L563–L565); `L594–L633`: «LYRICS // LIVE» (двойной клик → `cc.copyText(SystemState.lyricsText,"LYRICS","right")` L607–L611, `↻` → `SystemState._lastLyricsKey = ""; SystemState.checkLyrics()` L627–L630); `L635–L663`: `Flickable` лирики (двойной клик → копирование L652–L662).
      - `L482–L484` `setVol(mx)` → `SystemState.setVolumePercent`, `L563–L565` `setBri(mx)` → `SystemState.setBrightnessPercent`; прочее через `SystemState.*` и `cc.copyText`.
  - **`CcNetworkPopover_UX.qml` (537 строк, L1–L538)** — поповер Wi-Fi/Bluetooth: список сетей/устройств, ввод пароля, вставка из буфера, переход в полное окно сети.
    - **Построчная карта блоков:**
      - `L1–L7`: импорты (вкл. `Quickshell.Io`, `"../../theme"`, `"../../services"`); `L9`: `Rectangle popoverCard`; `L11–L33`: `required cc`, `isOpen`, `targetHeight: Math.min(285, ...)`, `anchors.leftMargin` L19, `width: 284`, `z: 50`. Локального `devx-ui.json` нет.
      - `L35–L47`: `Process pastePassProc` (`["wl-paste","-n"]` + `StdioCollector`, убирает `\r?\n` → `wifiPassInput.text`), запускается кнопкой PASTE L317–L320 (`running = false; running = true`), **при закрытии поповера явно не останавливается**. Таймеров/FileView/Connections/IpcHandler/WlrLayershell/Canvas/MultiEffect нет.
      - `L49–L537`: декор L49–L67; заголовок L75–L203 («FULL ↗» L90–L122 → `Quickshell.execDetached(["quickshell","ipc","call","network","open"])` L119, SCAN L124–L151 → `SystemState.scanBluetooth()` L149, `↻` L153–L175 → `refreshControlCenter()`, `✕` L177–L202); `wifiPassBox` L216–L358 (`TextInput wifiPassInput` L270–L289 `echoMode: Password`, `onAccepted` → `SystemState.connectWifi(cc.pendingWifiSsid,text)` L283, PASTE L292–L322, JOIN L324–L355); `Flickable popScroll` L360–L536 с `Repeater` Wi-Fi L384–L461 (`SystemState.wifiList`, клик L448–L458 → `connectWifi(ssid,"")` если active/открытая/сохранённая, иначе `pendingWifiSsid=ssid` + фокус) и BT L463–L534 (`SystemState.btDevices`, клик L528–L531 → `SystemState.handleBtDevice(...)`).
      - Локальных именованных функций нет; внешние команды/вызовы — `wl-paste -n` L37, `quickshell ipc call network open` L119, `SystemState.connectWifi/scanBluetooth/refreshControlCenter/handleBtDevice`.
  - **`CcNotifsTab_UI.qml` (220 строк, L1–L221)** — вкладка NOTIFS: история уведомлений `NotifService`, CLEAR, копирование уведомления.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `ColumnLayout notifsTabPage`; `L10–L22`: `required cc`, `active: cc.rightTab === "notifs"`. Локального `devx-ui.json` нет.
      - Таймеров/Process/FileView/Connections/IpcHandler/WlrLayershell/Canvas/MultiEffect **нет** (L1–L221).
      - `L24–L70`: шапка (CLEAR L39–L69 → `cc.triggerRightEdgePulse(); NotifService.clearHistory()` L65–L66); `L83–L108`: пустое состояние/DND (`NotifService.dndEnabled`); `L110–L220`: `ListView { model: NotifService.history }` L116, делегат `notifItemCard` L118–L219 с `notifCardMouse` L208–L218 → `cc.copyText("[appName] summary: body","NOTIF","right")` L214–L216.
      - Локальных функций нет; внешние — `NotifService.clearHistory()`, `NotifService.history`, `cc.copyText` → `wl-copy`.
  - **`CcSystemStrip_UI.qml` (291 строка, L1–L292)** — нижняя системная полоса: 4 кольцевых индикатора CPU/RAM/DISK/BAT на `Canvas`, копирование статистики, запуск `btop`.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `Rectangle sysStrip`; `L10–L27`: `required cc`, `t: cc.shardT(0.24)`, `Layout.preferredHeight: 56`, `fractureFlash`. Локального `devx-ui.json` нет.
      - `L29–L34`: `Connections { target: cc }` (`onClipboardResonance("strip")`), `L36–L40`: `fractureAnim`; `L123–L253`: `Canvas ringCanvas` с `SequentialAnimation on pulsePhase` L136–L141 `running: ringCanvas.isCritical && SystemState.controlCenterOpen && cc.openProg > 0.90 && ringCanvas.visible && !cc.perfMode` (останавливается при закрытии), `Connections { target: SystemState }` L143–L148, `onPaint` L158–L253 (7-сегментный critical ring L178–L209 / RGB-aura L210–L252). Таймеров/Process/FileView/IpcHandler/WlrLayershell/MultiEffect нет.
      - `L42–L74`: декор; `L76–L93`: `stripMouse` (Middle/`Ctrl` → `cc.copyText(stats,"STATS","strip")` L83–L88, клик → `SystemState.openTaskManager()` L90 → `kitty -e btop`); `L95–L291`: `Repeater model: ["CPU","RAM","DISK","BAT"]` L102–L283 (`Canvas` + `%` L123–L263, подпись L265–L281).
      - `L158–L253`: `onPaint` (отрисовка колец); внешние — `SystemState.openTaskManager()`, `cc.copyText`.
  - **`CcWeatherCard_UI.qml` (488 строк, L1–L489)** — карточка погоды: 5 погодных FX-сцен, температура/дождь/ветер, копирование сводки, обновление.
    - **Построчная карта блоков:**
      - `L1–L6`: те же импорты (`"../../theme"` не используется); `L8`: `Rectangle weatherCard`; `L10–L36`: `required cc`, `t: cc.shardT(0.11)`, `Layout.preferredHeight: 96`, `cond/isRain/isCloudy/isFog/isClear/isSnow`, `fxActive: SystemState.controlCenterOpen && cc.openProg > 0.90 && visible && !cc.perfMode`, `fractureFlash/sweepProgress`. Локального `devx-ui.json` нет.
      - `L38–L43`: `Connections { target: cc }` (`onClipboardResonance("weather")`), `L45–L60`: `fractureAnim`/`rerenderSweepAnim`; бесконечные анимации частиц с `running: … && weatherCard.fxActive` (останавливаются при закрытии): `isClear` L149–L154 + `RotationAnimator` L162–L166, `isCloudy` L206–L211/L223–L228, `isFog` L251–L256, `isRain` L283–L288, `isSnow` L309–L314, `weatherSpinAnim` L359–L366. Таймеров/Process/FileView/IpcHandler/WlrLayershell/MultiEffect нет.
      - `L62–L318`: декор, градиент и 5 FX-сцен (`Repeater model: 4` L168–L178, `model: 4` L240–L258, `model: 12` L265–L290, `model: 10` L297–L316); `L320–L488`: город (копирование L336–L345, `↻` L368–L381 → `weatherSpinAnim.restart()`+`rerenderSweepAnim.restart()`+`SystemState.refreshWeather()` L379), температура L385–L435 (копирование L422–L431), дождь/ветер L437–L487.
      - Локальных именованных функций нет; внешние — `SystemState.refreshWeather()` → `syncExternalData(true)` (`services/SystemState.qml:787–824`, Open-Meteo / open.er-api.com), `cc.copyText` → `wl-copy`.
- **Куда лезть под задачу (карта правок):**
  - Тема/анимации открытия/бента → `ControlCenter.qml:29–L281`, `L526–L983` (синхронно `Theme.qml`, `settings_manager.py:238`, `hyprland.lua:158`, `shell.qml:36–38`).
  - Часы/календарь/погода/системная полоса → `CcClockCard_UI.qml:97–L498`, `CcCalendarCard_UI.qml:117–L309`, `CcWeatherCard_UI.qml:126–L488`, `CcSystemStrip_UI.qml:102–L291`.
  - Wi-Fi/BT/поповер пароля → `CcConnectivityRow_UI.qml:19–L245`, `CcNetworkPopover_UX.qml:35–L534` (+ `services/SystemState.qml`, `components/Network/NetworkOverlay.qml` по IPC `network open`).
  - Медиа/лирика/громкость/яркость → `CcMediaTab_UI.qml:28–L663`; уведомления/DND → `CcNotifsTab_UI.qml:24–L220` (+ `services/NotifService.qml`, `services/AudioService.qml`, `services/PlayerService.qml`).
- **Связи и подводные камни (фактические):**
  1. MEDIA и NOTIFS — вкладки внутри одной правой карточки 227×366 (`ControlCenter.qml:767–973`; комментарий L766 «366px» расходится с `Layout.preferredWidth: 227` L770), а не отдельные карточки; календарь всегда строит 35 ячеек (L386).
  2. Полный локальный дубль движка `devx-ui.json` (`L29,196–L229`, 12 пресетов + 13 профилей, один из «16×»); `density/iconStyle/selStyle/switchStyle/animHover` читаются в `applyCfg`, но не влияют на рендер; `"../../theme"` не используется в 8 дочерних `Cc*` файлах.
  3. Нет `namespace` (нет блюра), нет `qmldir`; `pastePassProc` (`CcNetworkPopover_UX.qml:35–47`) и `copyProc` (`ControlCenter.qml:420`) не останавливаются явно; хардкод `wl-paste -n` и `quickshell ipc call network open` в поповере.

#### `Launcher/` (9 файлов, 4642 строки, `qmldir`: нет)
- **Назначение модуля и точка входа:** Standalone-лаунчер (`ShellRoot`) с 5 вкладками (`apps`, `cli`, `kaomoji`, `emoji`, `symbols`), 3 режимами списка приложений (`list`/`cards`/`flow`) и hero-карточкой. Не входит в `shell.qml`, `IpcHandler` нет: запускается отдельным процессом `quickshell -p .../components/Launcher/AppLauncher.qml` биндом `SUPER+R` (`hypr/.config/hypr/hyprland.lua:153`); `WlrLayershell.namespace: "quickshell-launcher"` (`AppLauncher.qml:827`, `layer: Overlay`, `keyboardFocus: Exclusive`, `exclusionMode: Ignore`) входит в `quickshell-blur` (`hyprland.lua:310`); выход — `Qt.quit()` / `warpCutExitAnim` (`ScriptAction` L240–L242).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`AppLauncher.qml` (1175 строк, L1–L1176)** — standalone-корень `ShellRoot`: движок стиля/анимаций, скан `.desktop`, состояние, 5 вкладок и `PanelWindow`.
    - **Построчная карта блоков:**
      - `L1–L9`: импорты `QtQuick`, `QtQuick.Layouts`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `"charms.js" as CharmsData` (L6); `ShellRoot { id: root }` L8–L9; `pragma` нет. `Theme` не используется.
      - `L11–L152`: legacy-движок стиля: `readonly uiCfgPath` **локальная копия чтения `devx-ui.json`** L14, `uiCfgKeys` L49–L54, `stylePresets` (12) L56–L69, `animProfiles` (12) L71–L84, `sys*` L86–L93, производные `sty/mot/isDark/cAccent/pal/rMul/durMul/fxHeavy` L95–L152; `L154–L168`: каналы «SHIBUYA CUT-IN // KINETIC DECK» (`slashProgress`, `iconPopScale`, `indexRollY`, `beatEnergy`, `beatSeed`, `keyPulseProgress`, `modeCascadeProgress`, `lastHotkey`, `exiting`, `exitProgress`); `L357–L379`: `allApps`, `searchQuery`, `activeTab`, `appSel`, `charmSel`, `appViewMode` (по умолчанию `"list"` L366), `tabNames = ["apps","cli","kaomoji","emoji","symbols"]` L368, `leftTabs`/`rightTabs` L369–L370, `charmLists = [CharmsData.KAOMOJI, CharmsData.EMOJI, CharmsData.SYMBOLS]` L371, `isCharmTab` L373, `charmCols` L374, `normQuery` (`ё→е`) L376, `editorRecentEntries` L378, `studioRecentMap` L379; `L403–L518`: `filteredApps` (вкл. быстрые префиксы `ed `/`e ` → `quickshell ipc call editor open` по L409–L454 и `st ` → `quickshell ipc call studio openWith` по L457–L500, `cli` L504–L508); `L520–L528`: `filteredCharms`; `L530–L539`: `curApp/curCharm/activeCount/activeIndex`. Сигналов и `IpcHandler` нет.
      - `L170–L243`: 6 `NumberAnimation` + `SequentialAnimation warpCutExitAnim` (`Qt.quit()` L240–L242); `L245–L249`: единственный `Timer hotkeyFlashTimer` (180 мс, без явного `stop()`); `L335–L343`: `viewRevealAnim`; `L345–L355` **FileView uiCfgFile** (`devx-ui.json`, `watchChanges: true` → `applyUiCfg`), `L381–L390` `editorStateFile` (`config/editor_state.json`), `L392–L401` `studioStateFile` (`config/studio_state.json`), `L709–L720` `stateFile` (`launcher_state.json`), `L722–L741` `colorsFile` (`config/colors.json`, `watchChanges: true`); `L743–L822`: `Process scanAppsProc` (`python3 -c` L746–L811: XDG applications + flatpak, `parse_exec` L764–L778, отбрасывает `NoDisplay/Hidden` L797, сортирует L810 → JSON → `allApps`), одноразовый, запускается в `Component.onCompleted` L587; `L824–L843`: `PanelWindow launcherWin` (`namespace` L827, `layer` L828, `keyboardFocus` L829, `exclusionMode` L830, фон L838, `MouseArea` → `Qt.quit()` L840–L843). `Connections`/`Canvas`/`MultiEffect` нет; таймеры/процессы не останавливаются явно, умирают с процессом при `Qt.quit()`.
      - `L541–L579`: обработчики `onSearchQueryChanged`/`onActiveTabChanged`/`onAppSelChanged`/`onCharmSelChanged` (синхронизация `currentIndex`/`positionViewAtIndex` Loaders); `L581–L593`: `Component.onCompleted` (`reload()` 5 `FileView`, `scanAppsProc.running = true`, стартовые анимации); `L845–L858`: `FocusScope mainScope` (`minW: 960`, `minH: 600`, `fitScale` L847–L849, `forceActiveFocus()` L856); `L860–L863`: `LauncherTopDock_UI`; `L865–L1062`: `RowLayout mainStage` (`leftWorkZone` L884–L1056, 4 `Loader`: `listLoader` L930–L936, `cardsLoader` L938–L944, `flowLoader` L946–L952, `charmLoader` L954–L960, пустые состояния L962–L978, подсказки L988–L1003, переключатель `["list","cards","flow"]` L1010–L1054, `LauncherHeroCard_UI` L1061); `L1069–L1093`: `Component listModeComp/cardsModeComp/flowModeComp`; `L1093–L1175`: `Component charmModeComp` (`GridView cGrid` L1095–L1104, `WheelHandler` L1106–L1112, делегат `cCell` L1114–L1173 с `cCellM` L1160–L1171 → `copyCharm`). `Keys.onPressed`/`DropArea` нет.
      - `L251–L287`: `triggerHotkeyFlash`/`triggerCutInSlash`/`triggerBeatPulse`/`triggerKeyPulse`; `L289–L333`: `pad2`/`pad3`/`findById`/`inRange`/`onColor`/`glass`/`r`/`fs`/`dur`/`applyUiCfg`/`triggerViewReveal`; `L595–L630`: `selectTab`/`setAppViewMode` (пишет `launcher_state.json` через `stateFile.setText` + `sh -c mkdir -p … && printf … >` L619–L623, неатомарно)/`cycleAppViewMode`; `L632–L662`: `resetScrolls`/`moveAppSelection`/`moveCharmSelection`; `L664–L690`: `launchApp(app)` (для `terminal` перебор `$TERMINAL kitty foot alacritty wezterm ghostty konsole gnome-terminal xfce4-terminal xterm` L669–L681, иначе `Quickshell.execDetached(argv)` L683); `L692–L707`: `copyCharm(item)` (`wl-copy` / `xclip -selection clipboard` / `xsel -bi` через `sh -c` L695–L701).
  - **`LauncherTopDock_UI.qml` (429 строк)** — верхний командный док: 5 табов, поиск, вся клавиатурная навигация.
    - **Построчная карта блоков:**
      - `L4–L12`: 9 импортов; `"../../theme"` L9, `"../../services"` L10, `"../Shared"` L11, `"charms.js" as Charms` L12 — **не используются**. `L14–L30`: `Rectangle topBar`, `required host`, `mainScopeRef`, `alias searchInput: searchInput` L18, `readonly targetItem` L69/L350. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**; `L32–L44`: анимации curtain slam/exit; `L47`: `MouseArea` поглощения кликов.
      - `L49–L427`: `RowLayout`: `L58–L167` левая группа (`leftSlidingPill` L67–L86 с `SpringAnimation` L78–L85, `Repeater leftTabRepeater` L91–L143 → `host.selectTab`, бейдж `[NNN]` L148–L166); `L172–L338` поиск (`TextInput searchInput` L195–L280, `onTextChanged` L204, **`Keys.onPressed` L216–L279**: `Escape` L217–225 → сброс либо `Qt.quit()`, `Alt+V` L226–229 → `cycleAppViewMode`, `Return/Enter` L230–237 → `copyCharm`/`launchApp`, `Tab`/`Backtab` L238–L245 → `selectTab`, `Up`/`Down` L246–L257 с шагом `±charmCols` / `±3` в cards / `±1`, `Left`/`Right` L258–L277), кнопка очистки L283–L311; `L343–L426` правая группа (`rightSlidingPill` L348–L367, `rightTabRepeater` L372–L424).
      - Локальных функций/внешних команд нет (только `host.*`, `Qt.quit()`).
  - **`LauncherHeroCard_UI.qml` (383 строки)** — правая hero-карточка превью выбранного приложения/чарма с индексом, beat-визуализатором и `$ exec`-строкой.
    - **Построчная карта блоков:**
      - `L4–L12`: те же 9 импортов (L9–L12 не используются); `L14–L25`: `Rectangle heroCutInCard`, `required host`, `mainScopeRef`, `mainStageRef`, `preferredWidth: Math.max(320, Math.min(480, Math.round(mainStageRef.width * 0.34)))`; `L284–L291`: `scrollX`, `overflowPx`, `fullCmd`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет**; `L27–L39`: curtain/exit-анимации; `L42`: `MouseArea`; `L304–L324`: **`SequentialAnimation execMqAnim` (`loops: Animation.Infinite`)** бегущей строки — работает пока открыт лаунчер, останавливается с закрытием окна.
      - `L44–L58`: гигантский индекс (`font.pixelSize: 144`); `L60–L96`: диагональный slash; `L98–L381`: `ColumnLayout` — шапка L106–L172 (`heroBadgeTxt` L118–L134, 6-полосный beat L144–L170), иконка/чарм L177–L228 (`Image heroAppIcon` L190–L202, фолбэк L204–L211, превью чарма L215–L227), имя/описание L231–L264, `$ exec` L269–L336 (`restartMq()` L296–L302), кнопка действия L338–L380 (`heroBtnM` L366–L379 → `host.copyCharm`/`host.launchApp`).
      - Локальных функций нет (`restartMq()` L296–L302 перезапускает бегущую строку).
  - **`LauncherCardsMode_UX.qml` (154 строки)** — режим `cards`: 3-колоночная `GridView` приложений.
    - **Построчная карта блоков:**
      - `L4–L12`: те же 9 импортов (L9–L12 не используются); `L14–L22`: `GridView appGrid`, `required host`, `cellWidth: Math.max(1, Math.floor(width / 3))`, `cellHeight: Math.round(118 * host.densK)`, `model: host.filteredApps`; в делегате `isSel` L36, `cascadeVal` L37–L39. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**; `L24–L30`: `WheelHandler` → `host.triggerBeatPulse()` (`event.accepted = false`).
      - `L32–L152`: делегат `appCardCell` (`Rectangle tacticalTile` L46–L151, акцентный уголок L71–L87, `Image gridIcon` L101–L113 / фолбэк L115–L122, имя L125–L136, `MouseArea cardCellM` L139–L150 → `host.appSel = index` и `host.launchApp`).
      - Локальных функций нет.
  - **`LauncherFlowMode_UX.qml` (216 строк)** — режим `flow`: дуговой cover flow на `PathView`.
    - **Построчная карта блоков:**
      - `L4–L12`: те же 9 импортов (L9–L12 не используются); `L14–L32`: `PathView coverFlow`, `required host`, `model`, `currentIndex: host.appSel` L18 + `onCurrentIndexChanged` L19–L23, `pathItemCount: 7`, `StrictlyEnforceRange`, `highlightMoveDuration: host.dur(240)`, `dragMargin: 120`, `arcPeakY/arcEdgeY`; в делегате L94–L100 `isCenter/vScale/vTilt/vOpacity/vZ/centerThrust`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**; `L34–L52`: `WheelHandler` с `accum` по ±100 → `increment/decrementCurrentIndex()` + `triggerBeatPulse()`.
      - `L54–L87`: `path: Path` (2 `PathQuad` + `PathAttribute itemScale/itemTilt/itemOpacity/itemZ`); `L89–L214`: делегат `flowCardWrap` (`Behavior on centerThrust` SpringAnimation L108–L111, `Rotation` L113–L118, `Rectangle` L120–L213 с бейджем L134–L152, `Image flowIcon` L161–L173 / фолбэк L175–L182, именем L187–L198, `MouseArea` L201–L212 → `host.launchApp` для центра либо `coverFlow.currentIndex = index`).
      - Локальных функций нет.
  - **`LauncherListMode_UX.qml` (269 строк)** — режим `list`: центрированный «velocity cut-in rail» на `PathView` (по умолчанию).
    - **Построчная карта блоков:**
      - `L4–L12`: те же 9 импортов (L9–L12 не используются); `L14–L21`: `Rectangle`, `required host`, `alias listRef: centeredList`; `L23–L50`: `PathView centeredList` (`currentIndex: host.appSel` L33, `rowPitch/targetSlots/visibleSlots/halfSpan` L40–L43, `highlightMoveDuration: host.dur(220)`, `dragMargin: 120`), в делегате `isSel` L99, `edgeFade` L100, `vZ` L101, `cutInShift` L108. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**; `L52–L68`: `WheelHandler` с `accum` по ±90 + `triggerBeatPulse()`.
      - `L70–L92`: `path: Path` (3 `PathLine`, `edgeFade` 0.72/1.0/0.72, `rowZ` 1/100/1); `L94–L266`: делегат `centerRow` (`Behavior on cutInShift` SpringAnimation L109–L112, `rowCard` L118–L250: левая полоса-лезвие L142–L151, индекс L159–L166, `Image cRowIcon` L182–L194 / фолбэк L196–L203, имя/комментарий L210–L228, бейдж `CLI`/`GUI` L231–L248, `MouseArea cRowMouse` L252–L265 → `host.launchApp` или выбор индекса).
      - Локальных функций нет.
  - **`charms.js` (1967 строк)** — статический JS-банк чармов (`.pragma library`), функций нет.
    - **Построчная карта блоков:**
      - `L1`: `.pragma library`; `L3`: комментарий `[что вставить, по чему искать]`.
      - `L4–L45`: `const KAOMOJI = [...]` — 40 записей `["глиф","ключевые слова"]` L5–L44, закрытие L45.
      - `L47`: `const SYMBOLS = [..."93 символа"].map(t => [t, ""]);` — 93 глифа без ключевых слов.
      - `L49–L51`: комментарии (эмодзи до E17.0 / Noto Color Emoji 2.051, без оттенков кожи, CLDR en/ru, генерирует `emoji.py`, слова строчные с «е» не «ё»); `L52–L1967`: `const EMOJI = [...]` — 1914 записей L53–L1966 (от `😀` L53 до `flag: wales` L1966), закрытие L1967.
      - Функций/классов/`import`/`export` нет; реально импортируется только `AppLauncher.qml:6` (`as CharmsData`) и используется в L371.
  - **`emoji.py` (49 строк) `[DEAD / не импортируется]`** — офлайн-генератор блока `EMOJI` в `charms.js` из Unicode `emoji-test.txt` + CLDR en/ru (`0644`, подтверждено мёртвым в `AGENTS.md:28`).
    - **Построчная карта блоков:**
      - `L1`: shebang; `L2–L4`: комментарий-инструкция (`python3 emoji.py [макс. версия Emoji, по умолчанию 17.0]`, упоминает устаревшее `Charms.qml`); `L5–L6`: `import json, re, sys, urllib.request`, `from pathlib import Path`; `L8`: позиционный аргумент `maxv = float(sys.argv[1]) if len(sys.argv) > 1 else 17.0` (CLI-флагов нет); `L9`: `js = Path(__file__).with_name("charms.js")`; `L10`: константа `CLDR` (URL CLDR на GitHub).
      - `L13–L14`: `def get(url)` → `urllib.request.urlopen(url).read().decode()` (**без `timeout=`**); `L17–L23`: `def ann(lang)` → загружает 2 JSON (`cldr-annotations-full` и `cldr-annotations-derived-full`), объединяет словари; `L26`: `EN, RU = ann("en"), ann("ru")`; `L27`: `look = lambda a, e` (fallback без `U+FE0F`); `L28`: `norm = lambda s` (lower, `ё→е`, `"`→`'`); `L30`: `src = js.read_text(...)`; `L31`: `block = re.search(r"const EMOJI = \[\n(.*?)\n\];\n", src, re.S)`; `L32`: `old = dict(re.findall(...))` (сохранение ручных слов).
      - `L34`: `rows = []`; `L35–L46`: цикл по `emoji-test.txt` (L35 URL, L36 regex `fully-qualified` + версия + имя, L37 фильтр `maxv` и оттенков кожи `0x1F3FB–0x1F3FF`, L39–L46 сбор `head`/`extra`, дедупликация, форматирование); `L48`: **неатомарная запись** `js.write_text(...)`; `L49`: `print(len(rows), "emoji", file=sys.stderr)`.
  - **`launcher_state.json` (0 строк, 22 байта без `\n`)** — runtime-JSON `{"appViewMode":"list"}`, tracked в git.
    - **Построчная карта блоков:** `L1` (единственная строка без `\n`): объект `{"appViewMode":"list"}`. Читает `AppLauncher.qml:709–L720` (`FileView stateFile` → `root.appViewMode`), пишет `AppLauncher.qml:602–L624` (`setAppViewMode`: `stateFile.setText` + `Quickshell.execDetached` с `sh -c mkdir -p … && printf '%s' "$2" > "$1"` — неатомарно).
- **Куда лезть под задачу (карта правок):**
  - Список приложений, быстрые префиксы (`ed `/`st `), запуск, копирование чармов → `AppLauncher.qml:403–L518`, `L664–L707` (синхронно `quickshell/.config/quickshell/scripts/settings_manager.py:228`, IPC `editor`/`studio`, `hyprland.lua:153`).
  - Режимы `list`/`cards`/`flow` и персист → `AppLauncher.qml:602–L630`, `L905–L979`, `L1010–L1093`, `LauncherListMode_UX.qml:14–L266`, `LauncherCardsMode_UX.qml:14–L152`, `LauncherFlowMode_UX.qml:14–L214`, `launcher_state.json`.
  - Клавиатура/табы/поиск → `LauncherTopDock_UI.qml:58–L426`; hero-превью → `LauncherHeroCard_UI.qml:98–L380`.
  - Банк каомодзи/эмодзи/символов → `charms.js:4–L1967` (перегенерация через `emoji.py:13–L49`, если снимут `[DEAD]`); тема/анимации → `AppLauncher.qml:11–L355`.
- **Связи и подводные камни (фактические):**
  1. Это 5 вкладок (включая копирование 1914 эмодзи / 40 каомодзи / 93 символов), а не только 3 режима приложений; режимы персистятся в `launcher_state.json`, вкладки чармов используют отдельный `charmModeComp` (`AppLauncher.qml:1093–L1175`).
  2. Собственный legacy-движок тем поверх локального `devx-ui.json` + `config/colors.json` (`AppLauncher.qml:14,345–L355,722–L741`) вместо живого `Theme`; неиспользуемые импорты L9–L12 во всех 5 UI/UX-файлах; `qmldir` отсутствует; в `hyprland.lua:29` есть мёртвый `local menu` с тем же путём.
  3. В 3 UX-файлах вызывается `searchInput.forceActiveFocus()` без квалификатора `topBar.` (`LauncherCardsMode_UX.qml:148`, `LauncherFlowMode_UX.qml:209`, `LauncherListMode_UX.qml:262`), хотя `searchInput` — алиас в `LauncherTopDock_UI.qml:18` (статикой не ловится, рантайм не проверялся); запись `launcher_state.json` неатомарна.

#### `Overview/` (4 файла, 3365 строки, `qmldir`: нет)
- **Назначение модуля и точка входа:** «Yamanote Transit Control» — обзор 3×3 воркспейсов-станций с живыми превью, метро-маршрутами на `Canvas`, ручным DnD с waypoint'ами, Quick Peek и табло отправления. Подключается в `shell.qml:18` через ленивый `overviewLoader` (`shell.qml:287–308`, `active: false`, `sourceComponent: WorkspaceOverview {}`, выгрузка через `ovUnloadTimer` 450 мс); `IpcHandler { target: "overview" }` (`WorkspaceOverview.qml:33–37`: `reloadStyle()`, `toggle()`) зарегистрирован **внутри ленивого `Loader`** (нарушение инварианта 3); `WlrLayershell.namespace: "devx-overview"` (`WorkspaceOverview.qml:20`, `layer: Overlay`) — осознанное исключение, не входит в `quickshell-blur` (`hyprland.lua:308–313`); хоткей `SUPER+W` → `devx toggleOverview` (`hyprland.lua:149`, `services/SystemState.qml:406–410`).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`WorkspaceOverview.qml` (2365 строк, L1–L2366)** — главный `PanelWindow`: движок стиля, 3×3 сетка станций, метро-трасса, DnD, IPC и управление окнами Hyprland.
    - **Построчная карта блоков:**
      - `L1–L11`: импорты `QtQuick`, `QtQuick.Layouts`, `QtQuick.Controls`, `QtQuick.Effects`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `Quickshell.Hyprland`, `"../../theme"` (`Theme` только L115, L133), `"../../services"`, `"../Shared"` (`MangaEditChrome_UI` L1168); `pragma` нет.
      - `L13–L37`: `PanelWindow ovWindow`, `instantHide` L16, `visible` L17, `WlrLayershell.namespace` L20, `layer` L21, `keyboardFocus` L22, `exclusionMode: Ignore` L23, anchors L25–L30, `IpcHandler overview` L33–L37. **Локальная копия чтения `devx-ui.json` (полный дубль движка):** `uiCfgPath` L42, 23 поля стиля L44–L72, `uiCfgKeys` L74–L79, 12 `stylePresets` L81–L94, 12 `animProfiles` L96–L109, производные `sty/mot/isDark/baseAccent/accent/pal/cBg/…/fontUi/fxHeavy/hoverFx` L111–L164, `applyUiCfg(d)` L313–L319, `FileView uiCfgFile` L908–L918. `L169–L244`: `metroLines` L169–L181, whitelist'ы `termBins/browserBins/filesBins` L184–L186, `appIconRules` (~40 regex) L188–L244. `L324–L368`: `clientsList/monitorsMap/wsWallMap/defaultWall/thumbRevision` L324–L328, фильтры/поиск/quickPeek L330–L335, DnD-состояние `draggedAddress/draggedClientData/dragSourceWsId/hoveredWsId/transitWaypoints/pinnedWaypoints/transitHoldMode/…` L338–L350, wobble L353–L358, `tileRegistry/filteredClients/clientsByWs/waylandByAddr/…` L360–L368. `signal` нет.
      - `L908–L1056`: `FileView uiCfgFile` L908–L918 (`watchChanges: true`), `FileView wsWallFile` L920–L933 (`~/.cache/devx-wall-ws.json`, `watchChanges: true`), `Timer openAnimTimer` L935–L945 (16 мс), `Timer refreshDelayTimer` L947–L951 (140 мс), `Timer postLaunchRefreshTimer` L953–L957 (700 мс), `FrameAnimation softBodyFrameAnim` L959–L970, `NumberAnimation bootScanAnim` L972–L980, `expressPulseAnim` L982–L993 (`infinite`, при `visible && fxHeavy && draggedAddress !== ""`), `Process thumbExtractProc` L997–L1000 (`ffmpeg -ss 00:00:00.1`, команда L882, без явного `kill`), `Process hyprQueryProc` L1002–L1056 (`sh -c` `hyprctl -j clients/monitors/activeworkspace`, `StdioCollector` → нормализация + `rebuildWaylandIndex()` + `rebuildFilteredState()`). `onVisibleChanged` L628–L643 **останавливает** 3 таймера и сбрасывает DnD/кэши; `Connections { target: SystemState }` L666–L678; таймеры выгрузки `ovUnloadTimer` в `shell.qml:303–307`; `FileView` умирают с `Loader`, `thumbExtractProc` не убивается явно.
      - `L1061–L2363`: `backdropDimmer` L1061–L1072; `FocusScope containerBox` L1074–L1147 (`designW:1320`, `designH:810`, `fitScale` L1076–L1083; `Keys.onReturn/EnterPressed` L1086–L1091, `Keys.onEscapePressed` L1092–L1096, **`Keys.onPressed` L1097–L1138**: Ctrl/Shift, `Space`/`T` → `pinCurrentWaypoint`, `Space` → Quick Peek, `F1–F9`/`Alt+1..9` → `switchWorkspace`, `Alt+F/P/M` → `togglefloating`/`pin`/`fullscreen 1`, `Ctrl+J/K`, `Ctrl+W`, `Ctrl+Shift+W` → `forceKillWindow`; `Keys.onReleased` L1139–L1147); контейнер L1149–L1201 с `MangaEditChrome_UI` L1168–L1184; `Canvas blueprintGridCanvas` L1206–L1267 + луч L1270–L1283 + подписи L1286–L1310; `OverviewTopBar_UI` L1322; `gridStage` + `ShaderEffectSource sharedCardMask` L1332–L1357 (`hideSource: true`, `live: false`); `Canvas transitCanvas` L1360–L1570 (ломаные (octilinear) линии, `stationCenter` L1370, `traceRoundRect` L1381, `drawOctilinear` L1392, `drawWaypointBadge` L1413, `onPaint` L1435–L1569); `GridLayout` + `Repeater { model: 9 }` станций `wsCard` L1579–L2241 (`Image wsBgImage` L1629–L1639 + `MultiEffect { maskSource: sharedCardMask }` L1641–L1650, Station Control Bar L1752–L1792, `stageCanvas` L1861–L2240, 3 кнопки запуска L1897–L1931, `Repeater` плиток `winTile` L1934–L2238 с `ScreencopyView liveWindowCapture` L2004–L2014 и `MouseArea winDragMa` L2128–L2186: Middle → `closeWindow`, Right → `pinCurrentWaypoint`, порог 6px → `beginDrag`/`updateDrag`/`finishDrag`, клик → `focusClient`, кнопки `F`/`P`/`✕` L2189–L2237); `OverviewDepartureBoard_UI` L2249; `OverviewDragGhost_UX` L2257; Quick Peek L2262–L2363 (`ScreencopyView` L2353–L2360 `live: ovWindow.visible && ovWindow.quickPeekActive`). `DropArea`/`Loader` внутри файла нет.
      - `L246–L903` (функции): `lineMeta` L246–L257, `matchAppRule` L259–L286, `findById/inRange/onColor/glass/r/fs/dur` L288–L305, `iconRadius` L306–L311, `applyUiCfg` L313–L319, `normalizeAddr/registerWinTile/unregisterWinTile/isWaypointPinned/pinCurrentWaypoint/recordTransitWaypoint` L370–L426, `resolveDropTargets` L428–L478 (**ручной hit-test 3×3 + `tileRegistry`**, не `DropArea`), `beginDrag/updateDrag/resetDragState/finishDrag` L480–L550 (Ctrl → split, иначе `moveWindowToWorkspace`, Shift → transit hold), `rebuildWaylandIndex/matchesSearchTokens/rebuildFilteredState` L552–L623, `onVisibleChanged` L628–L643, `initOverview` L645–L659, `closeOverview/refreshHyprState` L683–L690, `openAppearanceSettings` L692–L700 (основной путь `SystemState.openSettingsTab("appearance")` L696; **fallback L698 вызывает несуществующий `settings openTab appearance`**), `focusClient/closeWindow/forceKillWindow` L702–L737 (`kill -9`), `switchWorkspace/moveWindowToWorkspace/dropWindowOntoWindow/dispatchAppOnWorkspace/swapWorkspaces/clearWorkspace` L739–L836 (`hyprctl --batch`, whitelist'ы L184–L186), `applyWindowModifier/cycleOpacityPreset` L838–L853, `isVideoPath/videoThumbPath/extractMissingVideoThumbs` L855–L884 (`ffmpeg` → `$HOME/.cache/devx-wall-thumbs`), `wallForWorkspace/modelToArray` L886–L903.
  - **`OverviewDepartureBoard_UI.qml` (389 строк)** — правая панель «табло отправления Сибуя»: фильтр веток и `ListView` окон с кликом/закрытием/DnD.
    - **Построчная карта блоков:**
      - `L1–L12`: те же импорты (`Theme` не используется напрямую); `L14–L23`: `Rectangle`, `required host`, `containerBoxRef/containerRef`, ширина `Math.round(318 * host.densK)` L18. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`/`DropArea`/`Loader`/`Keys.onPressed`: **нет**.
      - `L25–L61`: заголовок `"DEPARTURES // SHIBUYA"` + бейдж `filteredClients.length`; `L63–L128`: фильтр `ALL` L68–L89 + `Repeater { model: host.activeLinePrios }` L91–L127 → `activeLineFilter`; `L130–L386`: `ListView windowListView` L137–L147, `trainPill` с `SpringAnimation` L157–L183, делегат `winRow` L185–L384 (бейдж L209–L233, бегущая строка L245–L265, `WS 0X` L278–L294, `closeWinMa` L296–L325 → `closeWindow`/`forceKillWindow`, `rowMa` L329–L383: `onEntered`, Middle → `closeWindow`, Right → `pinCurrentWaypoint`, порог 6px → `beginDrag(...,"sidebar",…)`/`updateDrag`/`finishDrag` либо `focusClient`).
      - Локальных именованных функций нет.
  - **`OverviewDragGhost_UX.qml` (162 строки)** — плавающая карточка перетаскиваемого окна с soft-body wobble, jelly-контуром и статичным превью.
    - **Построчная карта блоков:**
      - `L1–L12`: те же импорты; `L14–L27`: `Item dragGhost`, `required host`, `visible: host.visible && host.draggedAddress !== "" && host.draggedClientData !== null`, `ghostToplevel` из `host.waylandByAddr`, `hasPreview: !host.perfMode && ghostToplevel !== null`, `width: 232`, `height: hasPreview ? 128 : 66`, `z: 500`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`/`MouseArea`/`Keys.onPressed`/`DropArea`/`Loader`: **нет**; всё через `visible`-гарды + разгрузку `Loader`.
      - `L29–L62`: физика (`targetSkewX/Y` clamp ±0.22, `SpringAnimation {3.5; 0.26}`, `velMag/axisBias/stretchAmt/targetScaleX/Y`, `transform: [Matrix4x4, Scale]`); `L64–L84`: «Jelly Edge Frame» (отстающий `lagX/lagY` ±18); `L86–L160`: карточка (`#00F5D4` при `hoveredTargetAddr !== ""` L91, глиф L103–L113, заголовок L118–L126, статус `SPLIT WITH TARGET WINDOW`/`EXPAND OVER TARGET WINDOW`/`ROUTE -> JY-0X`/`DROP ON STATION OR WINDOW` L127–L139, `ScreencopyView` L143–L158 `live: false`).
      - Локальных функций нет.
  - **`OverviewTopBar_UI.qml` (449 строк)** — верхняя панель: штамп Yamanote, поиск, быстрый запуск, TRANSIT HOLD, слайдер прозрачности, Style, закрытие.
    - **Построчная карта блоков:**
      - `L1–L12`: те же импорты; `L14–L20`: `RowLayout`, `required host`, `alias searchInput: searchInput`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`/`DropArea`/`Loader`: **нет**.
      - `L22–L54`: штамп `JY / YAMANOTE // OVERVIEW`; `L56–L189`: `TextInput searchInput` (`onTextChanged` L78–L88, плейсхолдер L90–L98, **`Keys` L100–L166**: `Escape` L100–L104, `Return/Enter` L105–L112, навигация L113–L133, **`Keys.onPressed` L134–L162** (`Space`/`T`, `1..9`/`F1–F9` → `switchWorkspace`, `Ctrl+J/K`, `Ctrl+Shift+W`, `Ctrl+W`), `Keys.onReleased` L163–L166), кнопка очистки L169–L187; `L191–L242`: `Repeater` `[+ Term / + Zen / + Dolphin]` → `host.dispatchAppOnWorkspace` L205–L240; `L244–L282`: `TRANSIT HOLD`; `L284–L378`: слайдер прозрачности (`cycleOpacityPreset()` L300–L317, `updateFromX(mx)` L319–L357, `WheelHandler` ±0.05 L371–L377); `L380–L419`: `Style` → `host.openAppearanceSettings()` L412–L418; `L421–L447`: закрытие → `host.closeOverview()` L440–L446.
      - `L319–L357`: `updateFromX(mx)` (остальное через `host.*`).
- **Куда лезть под задачу (карта правок):**
  - Стили/пресеты/анимации/прозрачность → `WorkspaceOverview.qml:42–L164`, `L313–L319`, `L908–L918`, `OverviewTopBar_UI.qml:284–L378` (синхронно `Theme.qml`, `settings_manager.py:248`, `hyprland.lua:149`).
  - Сетка станций, превью, `MultiEffect`+маска, Quick Peek → `WorkspaceOverview.qml:1332–L1357`, `L1572–L2243`, `L2262–L2363`.
  - Метро-трасса, waypoint'ы, DnD → `WorkspaceOverview.qml:338–L358`, `L406–L550`, `L1360–L1570`, `OverviewDragGhost_UX.qml:29–L158`, `OverviewDepartureBoard_UI.qml:329–L383`.
  - Поиск, хоткеи, запуск приложений, команды Hyprland → `WorkspaceOverview.qml:169–L244`, `L688–L884`, `L1097–L1138`, `OverviewTopBar_UI.qml:56–L282` (+ `hypr/.config/hypr/hyprland.lua:149`, `services/SystemState.qml:406–410`, `settings_manager.py`).
- **Связи и подводные камни (фактические):**
  1. `IpcHandler target: "overview"` (`WorkspaceOverview.qml:33–37`) внутри ленивого `Loader` (`shell.qml:287–308`) — доступен только после первого открытия (нарушение инварианта 3); `SUPER+O` в `hyprland.lua:187` занят `devports toggle`, актуальный бинд — `SUPER+W` (`hyprland.lua:149`), расхождение с `ARCHITECTURE.md:301,437`.
  2. DnD реализован ручным `MouseArea` + hit-test (`resolveDropTargets` L428–L478), а не `DropArea`; `namespace: "devx-overview"` осознанно без блюра; `Screen.devicePixelRatio` не используется (`fitScale` L1076–L1083).
  3. Полный локальный дубль `devx-ui.json` (L42–L164, L313–L319, L908–L918); `openAppearanceSettings` fallback L698 вызывает несуществующий `settings openTab appearance`; `thumbExtractProc` (L997–L1000) не убивается явно при закрытии; мёртвых файлов в папке нет.

#### `Power/` (6 файлов, 3402 строки, `qmldir`: нет)
- **Назначение модуля и точка входа:** «Power Console» — меню питания с кинетическим барабаном, 3 вкладками автоматизации (Triggers/Display/Timer),_idle-политиками, таймером, watcher'ом, Caffeine и контрактом фоновых задач. Подключается в `shell.qml:16` через `powerLoader` (`shell.qml:356–383`, обычный `Loader`, `active: false`, `hasBackgroundJob: item !== null && (item.timerRunning || item.watcherArmed || item.isGraceActive)` L360, выгрузка через `powerUnloadTimer` 450 мс L378–L382); `IpcHandler` в папке нет (входы: `devx.togglePower` в `services/SystemState.qml:208,215,453–457`, `settings.power()` / `settings.powerAction()` в `shell.qml:204–212`, хоткей `SUPER+M` в `hypr/.config/hypr/hyprland.lua:198`, кнопки `BarUp_UI.qml:619,842`); `WlrLayershell.namespace: "devx-power-console"` (`PowerMenu.qml:23`) входит в `quickshell-blur` (`hyprland.lua:309–313`).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`PowerMenu.qml` (1186 строк)** — полноэкранный оверлей: барабан, автоматизация, idle-политики, телеметрия и контракт для `shell.qml`.
    - **Построчная карта блоков:**
      - `L1–L7`: импорты `QtQuick`, `QtQuick.Layouts`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `"../../theme"` (`Theme.uiAllowAnims` L47, `Theme.uiFontDisplay` L60, `Theme.uiFontMono` L61–62), `"../../services"` (`SystemState`).
      - `L12–L17`: контракт `shell.qml` — `timerRunning`, `watcherArmed`, `readonly isGraceActive`; `L19–L35`: `isOpen` (`SystemState.powerMenuOpen`), `WlrLayershell.*` L23–L26, anchors L28–L33; `L40–L62`: **собственные токены** `kSurface/kInk/kMuted/kOutline/kHairline/kPanelBg/kCrimson` L40–L46, `installedFonts` + `pickFont()` L51–L57, `fontDrum/fontSans/fontMono/fontIcon` L59–L62; `L65`: `isOnBattery`; `L70–L92`: `statusScript` (`power_status.py`), `powerCfgPath` (`devx-power.json`), **`legacyUiCfgPath` (`devx-ui.json`) L72**, `powerProfiles`, `actions` 01..06 L76–L83, `automationActions` L85–L90, `processPresets` L92; `L97–L123`: idle/расписание/caffeine; `L128–L149`: UI-состояние (`centerTab` 0/1/2, `requireConfirm`, `confirmActionId`, `statusFlashText`, `clock*`, `hyprEcoMode`); `L154–L160`: таймер; `L165–L221`: watcher/телеметрия/`grace*`; **локальная копия чтения `devx-ui.json` (fallback): да** — L72 + `loadCfgProc` L459–L473, `applyPowerCfg`/`powerCfgKeys` L403–L430.
      - `L437–L455`: `Timer saveCfgTimer` (250 мс) → `savePowerCfg()` L432–L435; `L457`: `Process saveCfgProc` (`python3 -c` с `pathlib.Path.write_text` L449 — **не атомарно**); `L459–L473`: `Process loadCfgProc` (`sh -c cat`, одноразовый); `L478–L511`: **4 `IdleMonitor`** (`effScreenOff` → `powerCmd("screenoff")`, `lockSec` → `powerCmd("lock")`, `suspendSec` → `executeAction("suspend")`, 1s-монитор `screenIsOff` → `screenOn()`); `L516–L534`: `Process statusProc` (`python3 power_status.py` → `SystemState.powerProfile/hasBattery/batteryPercent/batteryStatus`); `L536–L613`: `Process watcherProbeProc` (инлайн `python3 -c`: `/proc/net/dev`, `nmcli -t -f TYPE,STATE,CONNECTION dev`, `pgrep -x` по 15 именам, HTTP `127.0.0.1:8080/api/v2/torrents/info?filter=downloading`, `transmission-remote -l` → JSON; `onStreamFinished` L580–L611, при `watcherArmed && !isGraceActive` → `evaluateWatcher()` L607–L609). Таймеры: `L724–L730` часы/caffeine (1000 мс при `visible || keepAwakeUntil>0`, иначе 30000 мс), `L733–L738` статус 10000 мс (`running: visible`), `L741–L754` отсчёт 1000 мс (`running: timerRunning`), `L757–L763` probing 3000 мс (`running: watcherArmed || visible`), `L766–L781` grace 1000 мс (`running: isGraceActive`), `L783–L787` `statusFlashTimer`, `L795–L806` Click Guard 50 мс, `L855–L863` `tabRevealAnim`. `IpcHandler`/`Connections`/`FileView`/`Canvas`/`MultiEffect` нет; явного `running = false` нет — остановка через размонтирование `powerLoader`, а при `hasBackgroundJob` часы (30 s) и `watcherProbe` (3 s) продолжают работать.
      - `L929–L943`: `onIsOpenChanged`; `L948–L1000`: `FocusScope keyScope` (`Keys.onEscapePressed` L953, `Return`/`Enter` L954–955, `Up`/`Down` L956–957, `Tab`/`BackTab` L958–959, **`Keys.onPressed` L961–L994**: Space=peek, 1/2/3=вкладки, L/S/E/R/B/P=действие; `onReleased` L995–L1000); `L1002–L1184`: `overlayRoot` (матовый фон + `MouseArea` L1013–L1035, верхняя строка L1038–L1147: grace-баннер L1046–L1070, flash L1073–L1081, батарея+скорость L1084–L1096, Eye L1099–L1122, Close L1125–L1146, `PowerKineticDrum_UI` L1149–L1164, `PowerAutomationPanel_UI` L1166–L1183). `DropArea`/`Loader` нет.
      - `L226–L282`: `inRange/pad2/fmtDur/fmtClock/fmtLeft/formatDuration/formatSpeed/formatEta/actionLabel`; `L284–L319`: `isProcessWatched/isProcessRunning/toggleWatchedProcess/activeTriggerSummary`; `L321–L344`: `resetWatcherCounters/toggleTriggerArm`; `L346–L387`: `powerCmd` (`hyprctl dispatch dpms off/on`, `niri msg action power-off-monitors`, `swaymsg`, `wlopm`, `quickshell -p .../lock.qml` либо `cmd*` из конфига), `screenOn`, `setKeepAwake`; `L389–L435`: `startTimerAtTarget`, `applyPowerCfg`, `savePowerCfg`; `L615–L634`: `updateClock`/`refreshStatus`; `L636–L707`: `evaluateWatcher` (торрент ≥`torrentHoldSec`, Wi-Fi ≥`wifiStopMinutes`, процесс 9 s, батарея ≤`batteryThresholdPct` → `beginGraceCountdown`); `L709–L721`: `beginGraceCountdown`/`cancelGraceCountdown` (открывает меню на 15 s); `L789–L792`: `flashStatus`; `L808–L818`: `cancelConfirmation`/`cyclePowerProfile` → `SystemState.setPowerProfile` (`powerprofilesctl set`); `L820–L840`: `toggleHyprEcoMode` (`$HOME/.cache/devx-on-battery`, `hyprctl keyword decoration:blur/shadow:enabled`); `L842–L927`: `switchCenterTab`, `isAutomationAction`, `selectIndex`, `selectActionById`, `triggerAction` (Click Guard 4 s), `executeAction` → `SystemState.runPowerAction(actionId)` / `cmdLock`, `handleEscape`.
  - **`PowerKineticDrum_UI.qml` (344 строки)** — левая половина: круговой барабан 01..06 с ретиклом и дебаунсом колеса.
    - **Построчная карта блоков:**
      - `L1`: `import QtQuick`; `L5`: `required property var power`; `L7–L18`: `currentIndex/heroPx/halfH/cy/tickLen/bracketH/isShutdownActive/isConfirmingCurrent/bracketColor`; `L36`: `wheelLocked`. Локального `devx-ui.json` нет.
      - `L37–L42`: `Timer wheelLockTimer` (95 мс, одиночный, дебаунс колеса; умирает с `powerLoader`). `Process`/`IpcHandler`/`WlrLayershell`/`Canvas` нет.
      - `L44–L55`: `WheelHandler`; `L57–L171`: `PathView drumView` (`model: power.actions`, `pathItemCount: 6`, `StrictlyEnforceRange`, `SnapToItem`, `dragMargin: 40`, `onCurrentIndexChanged → power.selectIndex` L72, `Path` L74–L124, делегат L126–L170 с `MouseArea` L159–L169); `L173–L343`: `reticle` (счётчик `01 / 06` L182–L236, промпт L238–L342, `[↵] CONFIRM/GUARD/EXECUTE` L295–L315, полоса guard L318–L331, `promptMa` L334–L340 → `triggerAction`).
      - `L20–L31`: `moveToIndex`/`increment`/`decrement`.
  - **`PowerAutomationPanel_UI.qml` (441 строка)** — правая панель: 3 вкладки, выбор целевого действия, футер Caffeine/CPU/Eco/Guard.
    - **Построчная карта блоков:**
      - `L1–L3`: `QtQuick`, `QtQuick.Layouts`, `"../../services"` (`SystemState.powerProfile` L26, L309, L310); `L7`: `required power`; `L12`: `implicitHeight`; `L17`: `activeTargetAction`; `L19–L23`: `setTargetAction(id)`; `L25–L29`: `cpuProfileLabel()`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**; `L15`: `MouseArea` поглощения кликов.
      - `L31–L38`: `ColumnLayout contentCol`; `L40–L176`: топбар (`Repeater` 3 вкладок L55–L111 с `activeDot` и `switchCenterTab`, `Repeater automationActions` L121–L165 → `setTargetAction`); `L178–L203`: `tabHost` с **одновременно инстанцированными** `PowerWatcherView_UX` L186–L190, `PowerDisplayView_UX` L192–L196, `PowerTimerView_UX` L198–L202 (переключение через `visible`, без `Loader`); `L205–L439`: футер (Caffeine L225–L297, CPU/Eco/Guard L299–L371, `guardMa` L355–L369 инвертирует `requireConfirm`/`confirmSec` 4↔0 + `savePowerCfg`, сводка политик L373–L437).
      - `L19–L29`: `setTargetAction`/`cpuProfileLabel`; прочее через `power.*`, прямых команд нет.
  - **`PowerDisplayView_UX.qml` (530 строк)** — вкладка Display (1): `ext-idle-notify`, гашение, блокировка, сон, ингибиторы, ночное расписание.
    - **Построчная карта блоков:**
      - `L1–L2`: `QtQuick`, `QtQuick.Layouts`; `L6`: `required power`; `L5–L10`: `visible: power.centerTab === 1`, `contentHeight`, `boundsBehavior: StopAtBounds`, `clip`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет**.
      - `L18–L66`: Screen Blanking; `L69–L133`: Screen Off `Repeater` (0/30/…/3600); `L136–L198`: Auto-Lock; `L201–L262`: Auto-Sleep; `L265–L314`: Inhibitors; `L317–L365`: Night Schedule; `L368–L528`: `-/+` `nightFrom/nightTo` L374–L424, Night Screen L426–L474, 24-часовой таймлайн `Repeater { model: 24 }` L477–L521.
      - Локальных именованных функций нет; inline `onClicked` → `power.savePowerCfg()`, `power.pad2()`/`fmtDur()`/`inRange()`.
  - **`PowerTimerView_UX.qml` (411 строк)** — вкладка Timer (2): обратный отсчёт или точное время, пресеты, START/PAUSE.
    - **Построчная карта блоков:**
      - `L1–L2`: `QtQuick`, `QtQuick.Layouts`; `L6`: `required power`; `L5–L10`: `visible: power.centerTab === 2`, `readonly isTargetShutdown`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет** (отсчёт живёт в `PowerMenu.qml:741–L754`).
      - `L13–L67`: Schedule Mode; `L70–L132`: large-дисплей + полоса `1.0 - timerProgress` L122–L131; `L135–L195`: Presets 15m/30m/45m/1h/2h/3h; `L198–L256`: Adjust ±15m; `L259–L311`: Exact Time steppers; `L314–L410`: RESET L320–L351 и START/PAUSE L353–L409.
      - Локальных именованных функций нет; вызовы `power.startTimerAtTarget()`, `power.flashStatus()`, `power.pad2()`, `formatDuration()`, `formatEta()`, `actionLabel()`.
  - **`PowerWatcherView_UX.qml` (490 строк)** — вкладка Triggers (0): 4 триггера с мультивыбором + ARM/DISARM.
    - **Построчная карта блоков:**
      - `L1–L2`: `QtQuick`, `QtQuick.Layouts`; `L6`: `required power`; `L5–L10`: `visible: power.centerTab === 0`, `readonly isTargetShutdown`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`: **нет** (пробы и `evaluateWatcher` в `PowerMenu.qml:536–L613,636–L707`).
      - `L13–L51`: live-строка `↓/↑ formatSpeed`, Wi-Fi/SSID, `watcherStatusText` + полоса `watcherProgress` L41–L50; `L54–L143`: Torrent + 30s/1m/3m; `L146–L236`: Wi-Fi Drop + 5/10/15/30m; `L239–L341`: Process + `Repeater power.processPresets`; `L344–L432`: Battery + 10/15/20/30%; `L437–L489`: ARM/DISARM → `toggleTriggerArm()` L487.
      - Локальных именованных функций нет; вызовы `power.toggleWatchedProcess/toggleTriggerArm/savePowerCfg/activeTriggerSummary/actionLabel`.
- **Куда лезть под задачу (карта правок):**
  - Контракт выгрузки/фоновой задачи → `PowerMenu.qml:12–L17`, `shell.qml:356–L383`; команды питания (`systemctl`, `hyprctl`, `loginctl`) → `services/SystemState.qml:459–L479` + `settings.powerAction` (`shell.qml:204–L212`).
  - Idle-политики/гашение/ночное расписание → `PowerMenu.qml:97–L123`, `L478–L511`, `PowerDisplayView_UX.qml:18–L528` (+ `hypridle.conf`).
  - Таймер/watchers/grace → `PowerMenu.qml:154–L221`, `L536–L613`, `L636–L781`, `PowerTimerView_UX.qml:13–L410`, `PowerWatcherView_UX.qml:13–L489`.
  - Барабан, FX, вкладки, Caffeine, CPU/Eco → `PowerKineticDrum_UI.qml:44–L343`, `PowerAutomationPanel_UI.qml:40–L439` (+ `hyprland.lua:198`, `settings_manager.py:244`, `Theme.qml`).
- **Связи и подводные камни (фактические):**
  1. 3 вкладки в `PowerAutomationPanel_UI` инстанцированы одновременно (без `Loader`); `hasBackgroundJob` покрывает только `timerRunning || watcherArmed || isGraceActive`, **не** покрывая `keepAwake`, `confirmActionId`, `saveCfgTimer`/`statusProc`; 4 `IdleMonitor` живут только пока активен `powerLoader`.
  2. Отступления от инвариантов: собственные токены/автодетект шрифтов (`PowerMenu.qml:40–L62`), fallback-чтение `devx-ui.json` (L72, L459–L473), неатомарная запись JSON через `pathlib.Path.write_text` (L449), `Loader` вместо `LazyLoader`, нет `qmldir`.
  3. Старое описание не отражает 4 одновременно активных триггера, 15-секундный grace-откат, Click Guard 4 s, Caffeine и инлайн-телеметрию (`/proc/net/dev`, `nmcli`, `pgrep`, qBittorrent API, `transmission-remote`, `power_status.py`), персист `devx-power.json`; мёртвых файлов в папке нет.

#### `Shared/` (3 файла, 603 строки, `qmldir`: нет)
- **Назначение модуля и точка входа:** Библиотека переиспользуемых визуальных компонентов: декоративный слой «TikTok Edit × Manga», кнопки управления окном и трек «жидкой» пилюли. `IpcHandler`/`WlrLayershell` нет (не оверлей): подключается как импорт `"components/Shared"` в `shell.qml:19` и `"../Shared"` в ~30 модулях (`MangaEditChrome_UI` — `Dashboard.qml:1009`, `TelemetryArtbookShell_UI.qml:1062`, `WorkspaceOverview.qml:1168`, `FileManager.qml:3593`, `YouTubeOverlay.qml:1886`, `CodeEditorOverlay.qml:448`, `StudioShell.qml:225`, `NetworkOverlay.qml:454`, `AudioMixerOverlay.qml:262`, `ScreenToolsOverlay.qml:292`, `DevPortsOverlay.qml:216`, `HardwareLabOverlay.qml:199`, `AgentDrawerOverlay.qml:265`, `DeviceBridgeOverlay.qml:151`; `WindowControls_UI` — `FileManagerTopBar_UI.qml:43`, `Settings.qml:2191`, `EditorTopBar.qml:36`, `StudioShell.qml:293`, `Blueteeth.qml:1271`, `StudentCompanion.qml:599` и др.).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`LiquidPillTrack_UX.qml` (245 строк) `[DEAD / не импортируется]`** — переиспользуемый трек «жидкой» пилюли с замером слотов и упругим lead/trail-переходом; тип нигде не инстанцируется ( упоминается только в `AGENTS.md:31`, `ARCHITECTURE.md:66,184,307,387`).
    - **Построчная карта блоков:**
      - `L1–L2`: `import QtQuick`, `import "../../theme"` (живой `Theme`); `pragma` нет.
      - `L4–L60`: `property var items`, `currentId`, `defaultTint: Theme.accentPrimary`, `equalWidth`, `showTrackBorder`, `showSlotBorders`, `trackRadius`, `padding`, `spacing`, `fontSize: 8`, `pressedIndex`, `measuredX/measuredW`; `signal selected(string itemId)` L22; `readonly activeIndex` L24–L29, `activeTint` L31–L35, `innerW/innerH/cellW` L37–L41, `slotX(idx)` L43–L47, `slotW(idx)` L49–L53, `targetX/targetW` L55–L56, `leadX/trailX/animW` L58–L60. Локального чтения `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет**; 0% CPU в покое (анимации только по смене `activeIndex`/`pressedIndex`).
      - `L62–L85`: `Behavior on leadX` (240 мс, `OutBack` 1.12), `trailX` (310 мс, `OutCubic`), `animW` (240 мс, `OutBack` 1.08), `stretchDelta/pillX/pillW`; `L87–L97`: `implicitWidth/Height` + фон; `L99–L170`: `Row` + `Repeater` (`onXChanged/onWidthChanged` → `measuredX/measuredW` L121–L130, скрытый `measureRow` L144–L156, `MouseArea slotMouse` L158–L167 → `selected(modelData.id)`); `L172–L199`: активная пилюля `activePill`; `L201–L244`: `Repeater` подписей + `activeDot`. `MouseArea`/`Keys`/`DropArea`/`Loader` есть только локальные slotMouse L158–L167.
      - `L43–L53`: `slotX(idx)`/`slotW(idx)` — расчёт по `equalWidth` либо по замеренным `measuredX/measuredW` (фолбэк 54/52).
  - **`MangaEditChrome_UI.qml` (243 строки)** — единый декоративный оверлей «TikTok Edit × Manga» (ambient, полутон, лучи, RGB-split, брекеты, штамп, Katana-срез), встраивается в корневой `Rectangle` с `clip: true`.
    - **Построчная карта блоков:**
      - `L1`: только `import QtQuick`; **`import "../../theme"` отсутствует**; `pragma` нет. `L3–L5`: комментарий (0% CPU в покое, одноразовые анимации, `perfMode`).
      - `L6–L26`: `accent/editPink/editCyan` (**хардкод** `#cba6f7`/`#ff2a6d`/`#05d9e8`), `radius`, `isDark`, `perfMode`, `fxEnabled`, `durMul`, `tagText`, `showHalftone/showBrackets/showBeams/showAmbient`, выходные `chromaSplit/impactGlow/sweepProg`. Локального `devx-ui.json` нет, но и `Theme` не используется (расхождение с инвариантом №1: хардкод палитры L10–L12, L215, L229, L238).
      - `L28–L42`: `_d(ms)` (с `durMul`, минимум 1 мс), `triggerImpact()`, `triggerChromaOnly()` (gard `perfMode || !fxEnabled`); `L44–L48` `chromaAnim`, `L50–L54` `glowAnim`, `L56–L65` `sweepAnim` (`onStopped: sweepProg = -1`). `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`/`MouseArea`/`Keys`/`DropArea`/`Loader`: **нет**.
      - `L68–L80`: ambient-градиент (`showAmbient && !perfMode`); `L83–L109`: `Grid` + `Repeater model: 18` манга-полутон (без `Canvas`); `L112–L128`/`L130–L145`: верхний/нижний RGB-луч; `L148–L156`: внутренний контур; `L158–L170`/`L172–L184`: розовый/циан хроматический сплит; `L187–L205`: 8 угловых брекетов; `L208–L222`: штамп `tagText` (`font.pixelSize: 8`, `JetBrainsMono Nerd Font`); `L225–L242`: диагональный Katana-срез.
  - **`WindowControls_UI.qml` (115 строк)** — левоориентированный блок из трёх кнопок закрыть/свернуть/развернуть с глобальным исключением по классу/заголовку окна.
    - **Построчная карта блоков:**
      - `L1–L10`: комментарий (`"hiddenWindowControlsClasses"` в `devx-ui.json`), `import QtQuick`, `import "../../theme"`; `pragma` нет.
      - `L12–L31`: `showWindowControls`, `windowClass`, `windowTitle`, `isMaximized`, `buttonSize: 15`, `buttonSpacing: 7`, `readonly controlsVisible: showWindowControls && !Theme.isWindowControlsHidden(windowClass, windowTitle)` L22, `readonly groupHovered` L23, сигналы `closeRequested()`/`minimizeRequested()`/`maximizeToggled()` L25–L27. Локального чтения `devx-ui.json` нет — делегировано `Theme.qml:225–L235` (загрузка `Theme.qml:354`).
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет**.
      - `L33–L36`: `HoverHandler groupHover`; `L38–L66`: `Row` из 3 `WcDotBtn` (красный `×`, жёлтый `−`, зелёный `+`/`↙`); `L68–L114`: `component WcDotBtn` (radius по `Theme.uiIsManga` L78, `Behavior on scale` с `!Theme.uiPerfMode && !Theme.uiReduceMotion` и `Theme.uiDur(120)` L88–L91, `Behavior on color` L92, глиф L95–L104 с `Math.round`, `MouseArea` L106–L113 → `dotBtn.triggered()`).
- **Куда лезть под задачу (карта правок):**
  - Ambient/полутон/RGB-split/штамп и Katana-срез декора → `MangaEditChrome_UI.qml:6–L242` (все 14 хостовых QML; для темы нужна правка `Theme.qml` + передача `accent`/`isDark`/`perfMode` из хоста).
  - Кнопки окна и скрытие по классу → `WindowControls_UI.qml:12–L114` + `theme/Theme.qml:225–L235,354` + `devx-ui.json` (`hiddenWindowControlsClasses`).
  - Трек пилюль (если оживить мёртвый компонент) → `LiquidPillTrack_UX.qml:4–L244` + явная инстанциация в целевом модуле.
- **Связи и подводные камни (фактические):**
  1. `LiquidPillTrack_UX.qml` полностью мёртв (245 строк не инстанцируются), хотя перечислен в `AGENTS.md:31` и старом `§6.9`; остальные 2 файла активно используются (~30 модулей).
  2. `MangaEditChrome_UI` не импортирует `Theme` и хардкодит палитру/шрифт (`L10–L12,L215,L229,L238`) — расхождение с инвариантом №1 (в отличие от `WindowControls_UI`, работающего на живом `Theme`).
  3. Папка — библиотека: нет `qmldir`, `IpcHandler`, `WlrLayershell`, `Timer`/`Process`; 0% CPU в покое.

#### `shortcuts/` (4 файла, 2031 строка, `qmldir`: нет)
- **Назначение модуля и точка входа:** Док запуска и управления окнами (не хоткей-хелпер): закреплённые приложения (PIN) + live-окна текущего воркспейса, `special:minimized`, контекстное меню и 4 FX-режима запуска. Подключается eager в `shell.qml:20,35` (`ShortcutsDock {}`); `IpcHandler { target: "shortcuts" }` в корневом `Scope` (`ShortcutsDock.qml:505–519`, не в `Loader`): `reload()`, `toggleAutoHide()`, `setLaunchAnim(mode)`; `WlrLayershell.namespace: "devx-shortcuts-dock"` (`ShortcutsDock.qml:729`, `layer: Top`, `keyboardFocus: OnDemand` только при открытом меню) — осознанное исключение, не в `quickshell-blur` (`hyprland.lua:308–313`); хоткеев в `hyprland.lua` для дока нет (возврат из `special:minimized` через док, `SUPER+SHIFT+M`).
- **Разбор каждого файла (обязательно без пропусков):**
  - **`ShortcutsDock.qml` (1099 строк)** — корневой `Scope`: синхронизация `devx-ui.json`/`shortcuts.json`, индекс `.desktop`, трекинг клиентов/воркспейсов Hyprland, IPC и `PanelWindow` на каждый монитор.
    - **Построчная карта блоков:**
      - `L1–L10`: комментарий; `L11–L17`: `QtQuick`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `Quickshell.Hyprland`, `"../../theme"`, `"../../services"` (L17 **не используется**); `pragma` нет.
      - `L19–L35`: `Scope`, `uiCfgPath` L22, `shortcutsCfgPath` L23, настройки `dockLaunchAnim` (5 режимов incl. `dock_off`), `dockAnimStatic`, `dockHoverMode`, `dockIconSize`, `dockAutoHide`, `dockTransparency`, `readonly dockOff`, `effectiveDockTransparency`, `dockBgAlpha`; `L37–L44`: `ctxMenuOpen/ctxApp/ctxAnchorX/activePanelItem/panelPulse`; `L55–L63`: `pinnedList/hyprClients/activeWindowAddr/activeWorkspaceId/windowLastWsMap/minimizedOriginMap/desktopIndex/stateRevision`; `L45–L53`: `SequentialAnimation panelPulseAnim` + `triggerPanelPulse()`. **Локальная копия чтения `devx-ui.json`: да** — L22 + `FileView uiCfgFile` L528–L545 (`watchChanges: true`, 6 полей `dock*`, минуя `Theme`; расходится с `ARCHITECTURE.md:185`).
      - `L505–L519`: `IpcHandler shortcuts` (`reload()` L508–L512, `toggleAutoHide()` L513–L515, `setLaunchAnim(mode)` L516–L518) в корневом `Scope`; `L522–L526`: `Timer uiCfgReloadTimer` (40 мс); `L528–L545`: `FileView uiCfgFile`; `L548–L552`: `Timer shortcutsReloadTimer` (50 мс); `L554–L581`: `FileView shortcutsCfgFile` (`watchChanges: true`, `pinned` → `[]` на ошибке); `L583–L636`: `Process desktopIndexProc` (одноразовый `python3 -c` L586–L624 сканирует `*.desktop` по `XDG_DATA_HOME`/`XDG_DATA_DIRS`/flatpak → `{id,name,icon,exec,startupClass}` → `StdioCollector` L625–L635); `L647–L652`: `Timer refreshClientsDebounce` (35 мс); `L654–L669`: `Process clientsProc` (`sh -c "hyprctl clients -j 2>/dev/null || echo '[]'"` → `updateWorkspaceTracking`); `L671–L702`: `Connections { target: Hyprland; enabled: !dockOff }` (`onRawEvent` L674–L694 по 10 событиям, `onFocusedWorkspaceChanged` L695–L701); `L704–L711`: `onDockOffChanged` (при `dockOff` закрывает меню и **останавливает только `refreshClientsDebounce`** L707); `L713–L716`: `Component.onCompleted` (старт `desktopIndexProc`, `refreshClients()`). `clientsProc`, `desktopIndexProc`, оба `Timer` reload и оба `FileView` явно не останавливаются (`refreshClients` имеет gard `if (dockOff) return` L639–L645).
      - `L721–L771`: `Variants { model: dockOff ? [] : Quickshell.screens }` → `PanelWindow` (полностью размонтируется при `dock_off`): `namespace` L729, `layer` L730, `keyboardFocus` L731, `exclusionMode` L755, `exclusiveZone` L756, `mask: Region` L762–L771; `readonly hyprMonitor/currentWsId/dockItems/isEmptyDock/dockBodyH/dockBottomMargin/dockRevealed` L740–L752; `L773–L777`: `Timer hideGraceTimer` (420 мс); `L779–L781`: `onDockRevealedChanged`; `L784–L789`: click-away `MouseArea`; `L792–L807`: `edgeTrigger` (7px, `HoverHandler`); `L810–L835`: `dockHitBox`; `L838–L961`: `dockShell` (тень L853–L863, `dockPanelBg` L866–L881, RGB-полоска L884–L899, фаски L902–L923, скобки L926–L944, штамп L947–L960); `L964–L976`: `HoverHandler rowTracker`; `L979–L1037`: кнопка `+` при пустом доке (`MouseArea emptyAddM` L1030–L1036 → `quickshell ipc call settings tab appearance`); `L1040–L1084`: `Row iconsRow` + `Repeater model: dockWin.dockItems` + разделитель L1058–L1072 + `ShortcutsItem_UI` L1074–L1081; `L1089–L1096`: `ShortcutsContextMenu_UI`. `Keys.onPressed`/`DropArea`/`Loader`/`Canvas`/`MultiEffect` нет.
      - `L66–L216`: `normalizeKey`, `lookupDesktopMeta` (`DesktopEntries.byId`/`heuristicLookup`/`applications.values` + `desktopIndex` L71–L113), `clientMatchesPinned` L115–L135, `updateWorkspaceTracking` L138–L162, `effectiveClientsList` L165–L216; `L219–L354`: `buildItemsForWorkspace` (PIN-зона L228–L284, live-окна текущего WS L286–L352); `L357–L449`: `launchNewInstance` (`Quickshell.execDetached`, `sh -c` для `quickshell ...`, `DesktopEntry.execute()`, `app.command`, `kitty -e` L357–L392), `restoreMinimizedApp` L394–L406 (`hyprctl --batch movetoworkspace …; focuswindow …`), `minimizeApp` L408–L418 (`movetoworkspacesilent special:minimized,address:`), `closeApp` L420–L426 (`closewindow`), `activateApp` L428–L449; `L451–L503`: `openContextMenu`/`closeContextMenu`/`savePinnedList` (атомарно через `sh -c TMP="$1.tmp.$$" + mv -f` L462–L471)/`pinApp`/`unpinApp`; `L639–L645`: `refreshClients`.
  - **`ShortcutsItem_UI.qml` (421 строка)** — один тайл ярлыка с 4 режимами hover (`jump`/`magnify`/`hybrid`/`static`), тултипом, иконкой/фолбэком, бейджами и индикаторами состояния окна.
    - **Построчная карта блоков:**
      - `L1–L8`: комментарий, `import QtQuick`, `import Quickshell`, `import "../../theme"`; `pragma` нет.
      - `L10–L79`: `required dock`, `appData`, `itemIndex`, `hoverCursorX`, `slotCenterX`, `readonly baseSize`, `hoverMode`, `isHovered`, `magnifyBoost` (гаусс-волна L24–L33), `targetScale` L35–L41, `targetLiftY` L43–L49, `desiredSlotW` L52–L54, `Behavior on width` L59–L62, `isRunning/isMinimized/isFocused/winCount`, `iconSource` (`Quickshell.iconPath(ic, true)` L68–L78), `tileRadius`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет** (анимации через `Behavior`, отключаемые `Theme.uiPerfMode || Theme.uiReduceMotion`).
      - `L82–L136`: Manga HUD tooltip; `L139–L345`: `tileBody` (`Behavior on hoverScale/hoverY` L150–L165, `transform: [Scale, Translate]` от `itemFx` L167–L178, тень L181–L189, `tileCard` L192–L337: 45° срез L221–L230, static-кольцо L233–L241, hybrid-подчёркивание L244–L256, `Image appIconImg` L259–L273 / фолбэк L276–L298, бейдж окон L301–L322, бейдж `MIN` L325–L336, `ShortcutsFx_UX { id: itemFx }` L340–L344); `L348–L400`: индикаторы (штрихи для 2+ окон L357–L370, лезвийный штрих L373–L390, пунктир `MIN` L393–L399); `L403–L420`: `MouseArea itemMouse` (`LeftButton | RightButton`: ПКМ → `dock.openContextMenu`, ЛКМ → `closeContextMenu()`, `itemFx.trigger(dock.dockLaunchAnim)`, `triggerPanelPulse()`, `activateApp(appData)`).
      - Локальных именованных функций нет; расчёты `magnifyBoost`/`targetScale`/`targetLiftY`/`desiredSlotW`/`iconSource` L24–L78.
  - **`ShortcutsFx_UX.qml` (304 строки)** — слой 4 одноразовых FX-анимаций запуска (`kinetic_bounce`, `katana_slash`, `shatter_pulse`, `glitch_zoom`), 0% CPU в покое.
    - **Построчная карта блоков:**
      - `L1–L7`: комментарий, `import QtQuick`, `import "../../theme"`; `L9–L29`: `required dock`, `accent: Theme.uiAccent`, `editCyan`/`editPink`, `isDark: Theme.uiIsDark`, `tileRadius`, выходные `launchScaleX/Y`, `launchOffsetX/Y`, `slashProg`, `shatterProg`, `glitchProg`, `impactFlash`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет**.
      - `L31–L34`: `_d(ms)` (`Theme.uiDurMul`); `L36–L50`: `trigger(mode)` (gard `dock.dockAnimStatic || Theme.uiPerfMode || Theme.uiReduceMotion || Theme.uiDurMul <= 0.01`, `stopAll()` + рестарт); `L52–L65`: `stopAll()`; `L71–L90` `bounceAnim`, `L95–L117` `katanaAnim`, `L122–L144` `shatterAnim`, `L149–L171` `glitchAnim`; визуал `L174–L181` impact flash, `L184–L216` katana-луч, `L219–L259` shatter-кольцо + `Repeater` 4 осколка, `L262–L303` glitch RGB-сплит + 3 спидлайна.
  - **`ShortcutsContextMenu_UI.qml` (207 строк)** — контекстное RMB-меню над иконкой дока (новое окно / свернуть-развернуть / закрыть / открепить-закрепить).
    - **Построчная карта блоков:**
      - `L1–L7`: комментарий, `import QtQuick`, `import QtQuick.Layouts`, `import "../../theme"`; `L9–L24`: `visible: dock.ctxMenuOpen && dock.ctxApp !== null`, `required dock/anchorX/parentWidth`, `readonly app/hasRunning/hasMinimized/isPinned`, `width: 224`. Локального `devx-ui.json` нет.
      - `Timer`/`Process`/`FileView`/`Connections`/`IpcHandler`/`WlrLayershell`/`Canvas`/`MultiEffect`: **нет**.
      - `L27–L34`: тень; `L36–L157`: `menuCard` (шапка L74–L97, 4 действия: `launchNewInstance` L106–L113, `restoreMinimizedApp`/`minimizeApp` L116–L126, `closeApp` L129–L138, `unpinApp`/`pinApp` L147–L155; каждое вызывает `dock.closeContextMenu()`); `L159–L206`: `component MenuActionBtn` с `MouseArea` L199–L205.
      - Локальных функций нет.
- **Куда лезть под задачу (карта правок):**
  - Настройки дока (`dock_off`, анимация, автоскрытие, прозрачность, размер) → `ShortcutsDock.qml:19–L53`, `L522–L545`, `L704–L771` (+ `devx-ui.json`, `settings_manager.py`, `Settings.qml`).
  - PIN/закрепление и персист → `ShortcutsDock.qml:554–L581`, `L462–L503`; трекинг окон/воркспейсов и `special:minimized` → `ShortcutsDock.qml:138–L354`, `L654–L702`.
  - Запуск/сворачивание/закрытие → `ShortcutsDock.qml:357–L449` (+ `hyprctl`, `DesktopEntries`, `quickshell ipc call settings tab appearance` L1035).
  - Внешний вид тайла и FX → `ShortcutsItem_UI.qml:10–L420`, `ShortcutsFx_UX.qml:9–L303`, `ShortcutsContextMenu_UI.qml:9–L206` (+ `theme/Theme.qml`).
- **Связи и подводные камни (фактические):**
  1. Это панель запуска/окон, а не хоткей-хелпер; `IpcHandler shortcuts` зарегистрирован в корневом `Scope`, `namespace: "devx-shortcuts-dock"` осознанно без блюра (`hyprland.lua:308–313`).
  2. При `dock_off` размонтируются только `PanelWindow` и `hideGraceTimer`, а `clientsProc`, `desktopIndexProc`, оба reload-`Timer` и `watchChanges` обоих `FileView` продолжают работать; `"../../services"` (`L17`) не используется.
  3. Локальный `FileView`-дубль чтения `devx-ui.json` (`L22,528–L545`) противоречит `ARCHITECTURE.md:185`; запуск приложений использует `Quickshell.execDetached`/`sh -c`, запись `shortcuts.json` атомарна (`TMP + mv -f` L462–L471).


---

## 7. Сводная матрица хоткеев и раскладок

### Все 23 `IpcHandler`-таргета Quickshell

| Группа | Файл:строка | Target | Функции |
|---|---|---|---|
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:110` | `filemanager` | `toggle()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:155` | `player` | `toggle()`, `open()`, `playPause()`, `next()`, `prev()`, `playFile(path)` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:204` | `settings` | `toggle()`, `power()`, `powerAction(action)`, `setStyle(id)`, `tab(name)`, `perf(on)` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:214` | `youtube` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:251` | `blueteeth` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:413` | `network` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:446` | `audiomixer` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:479` | `screentools` | `toggle()`, `open()`, `close()`, `picker()`, `ruler()`, `ocr()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:523` | `devports` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:556` | `hardwarelab` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:589` | `agentdrawer` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:606` | `devicebridge` | `toggle()`, `open()`, `close()` |
| `shell.qml` | `quickshell/.config/quickshell/shell.qml:640` | `dropshelf` | `toggle()`, `open()`, `close()`, `addClipboard()`, `addPath(path)` |
| `services/` | `quickshell/.config/quickshell/services/EditorService.qml:81` | `editor` | `toggle()`, `open(path)`, `openAt(path, line)`, `cycleSize()`, `setMode(mode)`, `close()` |
| `services/` | `quickshell/.config/quickshell/services/StudentService.qml:153` | `student` | `toggle()`, `open()`, `openTab(tabIdx)`, `close()`, `status()`, `reload()` |
| `services/` | `quickshell/.config/quickshell/services/StudioRouter.qml:60` | `studio` | `open(path)`, `openWith(studioId, path)`, `toggle(studioId)`, `toggleDock()`, `cycleSize()`, `close()` |
| `services/` | `quickshell/.config/quickshell/services/SystemState.qml:208` | `devx` | `toggleOverview()`, `toggleWall()`, `toggleCc()`, `toggleDash()`, `togglePower()`, `toggleBar()`, `toggleRecord()`, `toggleDnd()`, `lock()` |
| `components/` | `quickshell/.config/quickshell/components/Bar/Bar.qml:200` | `bar` | `reloadStyle()` |
| `components/` | `quickshell/.config/quickshell/components/ControlCenter/ControlCenter.qml:215` | `cc` | `reloadStyle()` |
| `components/` | `quickshell/.config/quickshell/components/Overview/WorkspaceOverview.qml:33` | `overview` | `reloadStyle()`, `toggle()` *(доступен только после 1-го открытия)* |
| `components/` | `quickshell/.config/quickshell/components/Widgets/DesktopWidgets.qml:121` | `widgets` | `reload()`, `toggleEdit()` |
| `components/` | `quickshell/.config/quickshell/components/island/MainIsland.qml:31` | `island` | `toggle()`, `open(filterId)`, `wake()`, `setAutoHide(enabled)`, `next()`, `prev()`, `action()`, `close()` |
| `components/` | `quickshell/.config/quickshell/components/shortcuts/ShortcutsDock.qml:506` | `shortcuts` | `reload()`, `toggleAutoHide()`, `setLaunchAnim(mode)` |

### Карта биндов `hypr/.config/hypr/hyprland.lua` (`:142-235`)

| Категория | Хоткей | Действие |
|---|---|---|
| Базовые окна | `SUPER+Q` / `SUPER+Return` | `kitty` |
| Базовые окна | `SUPER+SHIFT+D` / `SUPER+SHIFT+E` | `kitty -e nvim` / `thunar` |
| Базовые окна | `SUPER+C` / `SUPER+H` / `SUPER+J` / `SUPER+SHIFT+V` / `SUPER+SHIFT+F` | close / pseudo / togglesplit / float toggle / fullscreen 1 |
| Сворачивание | `SUPER+SHIFT+M` | `movetoworkspacesilent special:minimized` (возврат через `ShortcutsDock`) |
| Оверлеи (IPC) | `SUPER+D` / `SUPER+E` / `SUPER+S` / `SUPER+P` / `SUPER+Y` / `SUPER+B` | `student` / `filemanager` / `settings` / `player` / `youtube` / `blueteeth` |
| Редактор / Студии | `SUPER+N` / `SUPER+SHIFT+N` / `SUPER+ALT+B` / `SUPER+SHIFT+B` | `editor toggle`/`cycleSize` / `studio toggleDock`/`cycleSize` |
| Системные (IPC `devx`) | `SUPER+W` / `SUPER+A` / `SUPER+F` / `SUPER+M` / `SUPER+L` / `SUPER+O` / `CTRL+SHIFT+grave` | `toggleWall` / `toggleCc` / `toggleBar` / `togglePower` / `lock` / `toggleOverview` / `toggleDash` |
| 7 новых утилит | `SUPER+X`, `SUPER+SHIFT+A`, `SUPER+SHIFT+C`, `SUPER+SHIFT+T`, `SUPER+SHIFT+H`, `SUPER+grave`, `SUPER+SHIFT+P` | `network`, `audiomixer`, `screentools`, `devports`, `hardwarelab`, `agentdrawer`, `devicebridge` |
| DropShelf | `SUPER+ALT+I`, `SUPER+ALT+SHIFT+I` | `dropshelf toggle`, `dropshelf addClipboard` |
| Standalone / скрипты | `SUPER+R` / `SUPER+V` / `SUPER+K` / `SUPER+SHIFT+S` / `Print` | `AppLauncher.qml` / `ClipboardHistory.qml` / `ffpick` / `devx-screenshot.sh` / `grim \| tee \| wl-copy` |
| Dynamic Island | `SUPER+I`, `SUPER+ALT+{M,P,N,D,F,W}`, `SUPER+ALT+{bracketright,bracketleft,Return}` | `toggle`, `open <tab>`, `next`/`prev`/`action` |
| Навигация / медиа | `SUPER+{left,right,up,down}`, `SUPER+{1..9,0}`, `SUPER+SHIFT+{1..9,0}`, `mouse_down/up`, `mouse:272/273`, `XF86*` | фокус, воркспейсы, drag/resize, громкость/яркость/плеер (`locked`, `repeating`) |

### Раскладка, конфликты и расхождения

- **Русская раскладка:** `kb_layout = "us,ru"`, `kb_options = "grp:win_space_toggle"`. Глобальные `hl.bind` резолвятся Hyprland по layout 0 и работают на русской раскладке. **Расхождение:** внутри QML `Settings.qml:1349-1387` (`mapKeyEventToHypr`) не маппит `Qt.Key_Cyrillic_*`, `grave`, `Print`; `CodeEditorOverlay.qml:474-494` пропускает кириллические `Ctrl+Shift+M` и `Ctrl+/`.
- **Конфликты биндов:** среди 7 новых утилит конфликтов **0** (`Overview` перенесён на `SUPER+O`, строка `hyprland.lua:163` закомментирована).
- **Устаревшие ссылки и нестыковки:** `shell.qml:154` и `install.sh:467` пишут `Super+H` для `Player` (актуально `SUPER+P`, `Super+H` занят `pseudo`); `StudioDock.qml:3` упоминает `SUPER+B` (актуально `SUPER+ALT+B`); `WorkspaceOverview.qml:698` вызывает несуществующий `settings openTab appearance` (правильно `settings tab appearance`); `settings_manager.py:212-282` (`humanize_action`) не знает новые 13 IPC-таргетов, а `:356,369,536-539` (`line.split("--", 1)`) ломает строки с `--` внутри аргументов; `hyprland.lua:29` оставляет неиспользуемую переменную `local menu`; `shortcuts.json` пропущен в OTA `PRESERVE` (`DevxFilter.qml:539`).

---

## 8. Скрипты, CLI-обёртки и JSON-контракты

### 8.1 Внешние скрипты и CLI-обёртки (`scripts/`, 8 файлов)

| Путь | Строк / права | CLI / вход-выход | Назначение и ключевые замечания |
|---|---:|---|---|
| `scripts/.local/bin/devx-wall` | 160L / `0o755` | env (`DEVX_MONITOR`, `DEVX_ACCENT_HEX`, ...) + путь | Переключение обоев (`mpvpaper`/`awww`/`swww`/`swaybg`/`hyprpaper`) + запуск `matugen` + reload. Неатомарные записи `~/.cache/devx-current-wall` и `hyprpaper.conf`. |
| `scripts/.local/bin/fflogo-apply` | 58L / `0o755` | `<img\|gif> [--no-fetch]` | Пишет `logo.{png,gif}`, `.mode`, переписывает `"source"` в `config.jsonc` неатомарно; падает при self-copy, игнорирует `XDG_CONFIG_HOME` на `:50`. |
| `scripts/.local/bin/ffpick` | 16L / `0o755` | без флагов | Toggle standalone `LogoPicker.qml` через широкий `pgrep -f`/`pkill -f`. |
| `scripts/.local/bin/qedit` | 46L / `0o755` | `[path[:line]]` | IPC-обёртка `editor toggle`/`open`/`openAt` (`realpath -m --`). Игнорирует `$2..$N`, `--help`, `:line:col`. |
| `scripts/.local/bin/qstudio` | 88L / `0o755` | `[-s id] [path]` | IPC-обёртка `studio`. Неизвестные флаги трактует как пути, нет `--`. |
| `scripts/.local/share/applications/qedit.desktop` | 0L / `0o644` | — | **Пустой 0-байтовый файл**, не деплоится в `install.sh`. |
| `scripts/.config/scripts/devx-screenshot.sh` | 108L / `0o755` | без флагов | Заморозка экрана `grim` в `/tmp/devx-shot-freeze.png`, 3× `python3`, `pkill -f`, запуск `screenshot.qml`. |
| `scripts/.config/scripts/screenshot_action.py` | 283L / `0o755` | `<action> ...` | Кроп `grim`/`PIL`, `wl-copy`, `tesseract`, `swappy`, `notify-send` (удаляет временную иконку сразу после отправки). |

### 8.2 Python-бэкенды Quickshell (`quickshell/.config/quickshell/scripts/`, 26 файлов, все `0o755` + 4 скрипта в `components/`)

| Скрипт | Строк | Вызывающие | CLI / режим | Ключевые контракты и риски |
|---|---:|---|---|---|
| `agent_helper.py` | 184 | `AgentDrawerOverlay.qml` | `load-config`, `save-config-stdin`, `git-info`, `run-preset`, `run-prompt-stdin`, `copy-stdin` | stdout JSON, stdin для секретов/промптов ✓; неатомарный `devx-agent.json`, мёртвый `disk_top`. |
| `archive_safety.py` | 322 | `studio_peek.py`, `studio_archive.py` | библиотека | Защита от path-traversal/FIFO; **HIGH:** `7z -p`/`unrar -p` в `argv`, нет `--force-local` у `tar`, `filter="data"`, hardlink `tar.zst` и symlink-проверки `unrar`. |
| `astro_fetch.py` | 152 | `WeatherPackWidget.qml` | без флагов | stdout JSON + `~/.cache/quickshell/astro/*`; неатомарные записи, `LAT`/`LON`/`TZ_OFFSET` не используются. |
| `audio_cards_helper.py` | 145 | `AudioMixerOverlay.qml` | `cards`, `set-profile`, `set-default` | stdout JSON, `shell=False` ✓; `set-default` не вызывается. |
| `blueteeth_helper.py` | 335 | `Blueteeth.qml` | `status` + подкоманды | N+1 `bluetoothctl info`, смесь RU/EN, потолок громкости `100` vs `150`. |
| `bridge.py` | 195 | **0 вызовов** | unittest | Dev-файл тестов `yt_helper` (требует `graphql`, не установлен). |
| `device_bridge_helper.py` | 212 | `DeviceBridgeOverlay.qml` | `status`, `ring`, `send-clipboard`, `share-file`, `share-text-stdin`, `launch-localsend`, `launch-scrcpy` | `shell=False` ✓; `argv` экспозиция для `--share-text`/`--share`, нет `--`, 5-й дубль батарей. |
| `devports_helper.py` | 197 | `DevPortsOverlay.qml` | `scan`, `logs`, `stop` | Безопасный `SIGTERM` без `SIGKILL` ✓; `sys_unit` stop без `pkexec`. |
| `dropshelf_helper.py` | 326 | `DropShelfOverlay.qml` | `load`, `save-stdin`, `inspect-stdin`, `add-clipboard`, `copy-uris-stdin`, `copy-text-stdin`, `pack-zip-stdin`, `open-item-stdin` | `shell=False`, `stdin`, атомарные JSON/ZIP (`0o600`), уважает `x-kde-passwordManagerHint`, дедупликация и очистка сиротских `clip_*.png` ✓. |
| `file_manager.py` | 179 | `FileManager.qml` | `--list`, `--preview`, `--trash`, `--hidden`, `--sort` | Нет лимита записей, `gio trash` без `timeout=`, `.resolve()` на симлинках и ранний `.trashinfo`. |
| `hardware_helper.py` | 273 | `HardwareLabOverlay.qml` | `status`, `serial`, `save-log-stdin` | `termios`/`tcsetattr`/`os.close` в `finally` ✓; **HIGH:** busy-spin на EOF stdin; неатомарный `save-log-stdin`. |
| `lyrics_reader.py` | 149 | `M3MusicPackWidget.qml` | `<url> <title> <artist>` | Неатомарный предсказуемый `/tmp/devx_lyrics_{md5}.txt`, двойной `rglob("~/Music")`. |
| `music_backend.py` | 1914 | `MusicPlayer.qml` | `--scan`, `--probe`, `--lyrics`, `--waveform`, `--export-lrc`, `--daemon` | JSONL + MPRIS2 (PyGObject); `/tmp/devx-music-mpv.sock`, `os.walk(followlinks=True)`, фикс. `.tmp`, `sys.exit(0)` в потоке, нет kill `ffmpeg` на timeout. |
| `network_helper.py` | 612 | `NetworkOverlay.qml` | `status`, `rescan`, `connect-stdin`, `disconnect`, `forget`, `reconnect`, `radio`, `vpn-toggle`, `usb-toggle`, `qr-stdin` | **Эталон:** stdin → `mkstemp` `0o600` → `unlink` ✓; миноры: `\n`/`\r`, stale PSK, `usbmuxd`. |
| `power_status.py` | 117 | `PowerMenu.qml` | без флагов | stdout JSON, `shell=False` ✓. |
| `screentools_helper.py` | 183 | `ScreenToolsOverlay.qml` | `caps`, `pick`, `ocr`, `copy-stdin`, `translate-stdin`, `save-config-stdin` | OCR через RAM (0 temp-файлов) ✓; `{target}` до `shlex.split`, неатомарный `devx-screentools.json`. |
| `settings_manager.py` | 612 | `Settings.qml` | `--state`, `--set-display`, `--set-cursor`, `--set-keybind` | `line.split("--", 1)` режет `--` в аргументах; неполный `humanize_action`. |
| `student_companion.py` | 2058 | `StudentService.qml` | `--load-state`, `--save-state`, `--push-obsidian`, `--paste-clipboard-image`, `--list-recent-notes`, `--read-note`, `--scan-flashcards`, `--import-flashcards`, `--export-semester-report`, `--scan-graph` | **HIGH:** JSON/md в `argv` (`E2BIG`), `--read-note` вне границ vault, 7 реальных ФИО в `DEFAULT_SCHEDULE`. |
| `studio_archive.py` | 472 | `EditorService`, `ArchiveStudioView` | `--list`, `--extract`, `--extract-temp`, `--pack`, `--save-copy`, `--update-entry` | **CRITICAL:** пароль в `argv`, потеря шифрования `.zip`; нет TTL `archive-tmp/`, `tar --dereference`. |
| `studio_data.py` | 1046 | `DataGridView`, `SchemaEditorView` | `--inspect`, `--query-page`, `--commit-sqlite`, `--save-flat`, `--run-sql`, `--export`, `--create-db`, `--schema-*` | **HIGH:** `E2BIG` по `argv`, экспорт clamped до 1 000 строк, `shutil.copy2` без `-wal`/`-shm`, сырой DDL, неротируемые `*.bak_db`. |
| `studio_peek.py` | 361 | `StudioRouter`, `FileManager` | `--peek`, `--extract-safe` | Использует `archive_safety` ✓; `tarfile.getmembers()` распаковывает весь `.tar.gz`/`.tar.xz`. |
| `studio_render.py` | 429 | `Diagram`, `Formula`, `Logic`, `Widget` | `--render-diagram`, `--render-formula`, `--convert-svg-png`, `--copy-png`, `--write-text` | **CRITICAL:** `latex` без `-no-shell-escape`; **HIGH:** PlantUML без `SANDBOX`, нет TTL `render-tmp/`, незавершённый `Popen(wl-copy)`. |
| `ui.py` | 158 | **0 вызовов** | запуск напрямую | Dev-прототип на `PySide6` в боевой папке. |
| `wall_analyzer.py` | 376 | `devx-wall`, `WallpaperPicker` | `<dir>` / `--crop ...` | Фикс. `index.json.tmp`; `magick` без `timeout=`. |
| `widgets_devices.py` | 278 | `DesktopWidgets`, `Settings`, `WidgetEditor` | `--get-config`, `--save-config`, `--add-widget`, `--get-reminders`, `--save-reminders`, `--list-images` | **CRITICAL:** неатомарный `write_text()`; нет `timeout=`; отсутствует `cpuPct`. |
| `yt_helper.py` | 1456 | `YouTubeOverlay`, `bridge.py` | 20+ команд | **HIGH:** `api_key` в URL/`argv`/`history.json`; `gql_upload` header-инъекция; нет `unlink` temp при ошибке. |

**Скрипты внутри `components/` (4 файла):**
- `quickshell/.config/quickshell/components/Clipboard/clip_daemon.py` (281L, `0o755`): демон `wl-paste --watch` → `history.json` (риски: `argv` до 256 КБ, фикс. `.tmp` без `flock`, нет `SIGTERM`).
- `quickshell/.config/quickshell/components/Clipboard/ocr_helper.py` (150L, `0o755`): OCR через `tesseract` (фикс. `history.tmp` без `flock`).
- `quickshell/.config/quickshell/components/Launcher/emoji.py` (49L, `0o644`): сетевой генератор `charms.js` без `timeout=`.
- `quickshell/.config/quickshell/components/LockScreen/lyrics_sync.py` (326L, `0o755`): демон лирики `playerctl` + LRCLIB (неатомарный `/tmp/devx-lyrics-cache/`, нет `SIGTERM`).

### 8.3 Корневые и `config/` JSON/TXT-файлы (`quickshell/.config/quickshell/`, 21 файл + runtime)

| Файл | Git | Читатели → Писатели | Схема (ключи + типы, без значений секретов) | Статус / риски |
|---|---|---|---|---|
| `config/colors.json` | tracked | `Theme` + standalone ← `matugen` | `bgBase`, `bgCard`, `bgElevated`, `borderDefault`, `borderActive`, `textPrimary`, `textSecondary`, `accentPrimary`, `matrixOff`: `str` | Автогенерация Matugen. |
| `config/settings.json` | tracked | `SystemState`, `astro_fetch`, `M3Weather` | `city`: `str`, `latitude`/`longitude`: `float`, `wallpaperDir`: `str`, `timeFormat24h`/`autoPowerSaveOnBattery`: `bool`, `nightLightTemp`: `int` | Пропущен в OTA `PRESERVE`. |
| `config/formula_library.json` | tracked | `FormulaEditorView` | `history`: `list`, `favorites`: `list` | Гонка `_libLoaded` может стереть избранное. |
| `config/editor_state.json` | ignored | `EditorService`, `AppLauncher` | `stylePreset`, `syntaxTheme`, `fontFamily`, `sizeMode`: `str`, `fontSize`/`tabWidth`: `int`, `wordWrap`: `bool`, `recentFiles`: `list` | `[FIXED 2026-12-26]` снят с git (`--cached`), добавлен в `.gitignore`. |
| `config/student_state.json` | ignored | `StudentService`, `student_companion.py` | `schemaVersion`: `int`, `config`, `draftsBySubject`, `flashcardStats`, `gradesData`, `graphSettings`: `dict`, `schedule`, `tasks`, `homeworkList`, `customFlashcards`: `list` | `[FIXED 2026-12-26]` снят с git (`--cached`), добавлен в `.gitignore`. |
| `config/studio_state.json` | ignored | `StudioRouter`, `AppLauncher` | `sizeMode`: `str`, `recentByStudio`: `dict` | `[FIXED 2026-12-26]` снят с git (`--cached`), добавлен в `.gitignore`. |
| `denpa-anime.example.json` | tracked | документация | `{"<anime_id>": [{"title": str, "sub": str, "dub": str}]}` | Эталон (`yt_helper.py` поддерживает `url`). |
| `denpa-anime.json` | ignored | `yt_helper.py`, `YouTubeOverlay` | словарь источников (без значений) | `[FIXED 2026-12-26]` снят с git (`--cached`), добавлен в `.gitignore`. |
| `denpa-jellyfin.json` | ignored | `yt_helper.py` | `url`: `str`, `apiKey`: `str` *(значения скрыты)* | `[FIXED 2026-12-26]` в `.gitignore`, untracked в git (перевыпустить `apiKey` при публикации). |
| `devx-power.json` | ignored | `PowerMenu` | `idleEnabled`, `respectInhibit`, `adaptiveIdle`, `keepAwake`, `trigger*Enabled`: `bool`, `*Sec`/`night*`/`confirmSec`/`wifiStopMinutes`/`torrentHoldSec`/`batteryThresholdPct`: `int`, `cmd*`: `str`, `watchedProcesses`: `list` | Сохраняется OTA `PRESERVE`. |
| `devx-dropshelf.json` | ignored | `DropShelf` ← `dropshelf_helper.py` | `version`: `int`, `ui`: `{"expanded": bool}`, `items`: `list` (обратная совместимость с `list`) | Атомарная запись `0o600`, сохраняется OTA `PRESERVE`. |
| `devx-ui.json` | tracked | `Theme` + 16 дублей ← `Settings.qml:1815` | 58 ключей (`stylePreset`, `lockStyle`, `colorMode`, `accentMode`, `animProfile`, `dock*`, legacy `idle*`/`sched*`, `hiddenWindowControlsClasses`) | Неатомарная запись через `>`. |
| `filemanager_state.json` | ignored | `FileManager` | `currentPath`, `sortBy`: `str`, `showHidden`, `gridView`: `bool`, `activeTabIndex`: `int`, `tabs`: `list` | Runtime state. |
| `github_user.txt` | ignored | `Settings`, `GitHubPackWidget` | однострочный handle *(значение скрыто)* | `[FIXED 2026-12-26]` снят с git (`--cached`), игнорируется `.gitignore`. |
| `island.json` | tracked | `Config.qml` | `devx`, `weather`, `network`, `system`: `dict` | `[FIXED 2026-12-26]` Убран хардкод пароля `"devx2026"` — `hotspotDefaultPass` читается из KeePassXC (`scripts/secret_helper`). |
| `music_state.json` | ignored | `MusicPlayer` | `musicDirs`, `recentPaths`: `list`, `cava*`, `lyric*`, `volume`, `playbackSpeed`, `favoritesMap`, `playlists`, `trackOffsets`, `trackSources`, `lastTrackPath` | `theaterMode` не сохраняется. |
| `reminders.json` | ignored | `widgets_devices.py` | `list` | `[FIXED 2026-12-26]` снят с git (`--cached`), игнорируется `.gitignore`. |
| `screenshot.json` | tracked | `devx-screenshot.sh`, `ScreenshotOverlay`, `SettingsScreenshot_UI` | `defaultMode`, `dockPosition`: `str`, `backdropDim`: `float`, 12 `bool` флагов | Неатомарная запись. |
| `screentime.json` | ignored | `widgets_devices.py` | `date`: `str`, `last_ts`: `float`, `apps`: `dict` | Переписывается 10 800 раз/сутки. |
| `shortcuts.json` | tracked | `ShortcutsDock`, `Settings` | `pinned`: `list[7]` | Пропущен в OTA `PRESERVE`. |
| `ui_style.json` | tracked | **0 ссылок** | 13 legacy-ключей | Мёртвый файл. |
| `widgets.json` | ignored | `widgets_devices.py`, `WidgetEditorView` | `editMode`: `bool`, `widgets`: `list[10]` | `[FIXED 2026-12-26]` снят с git (`--cached`), добавлен в `.gitignore`. |

---

## 9. Матрица системных зависимостей (Arch Linux)

### Обязательные и устанавливаемые `install.sh` пакеты (`pacman` / AUR)

| Группа / пакет | Канал | Потребители в DevX-Desk |
|---|---|---|
| `hyprland`, `hypridle`, `hyprsunset`, `hyprpicker`, `hyprpolkitagent`, `polkit-gnome`, `xdg-desktop-portal*`, `upower`, `xdg-user-dirs` | `pacman` | Сессия, `lock.qml`, `ScreenTools`, `PowerMenu`, `BatteryService`, `HardwareLab` |
| `quickshell` / `quickshell-git` (установлен `noctalia-qs`), `qt6-5compat`, `qt6-declarative`, `qt6-imageformats`, `qt6-multimedia*`, `qt6-svg`, `qt6-wayland` | `pacman`/AUR | Вся оболочка, `YouTube` `MediaPlayer`, `MultiEffect`, Wayland layer-shell |
| `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `power-profiles-daemon` | `pacman` | `AudioService`, `AudioMixer`, `Network`, `Blueteeth`, `BatteryService`, `ControlCenter` |
| `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`, `jq`, `socat`, `curl`, `git` | `pacman` | Все 26 `scripts/*.py` (включая `DropShelf` / stdlib `zipfile`), `music_backend.py` (MPRIS2), `wall_analyzer.py`, `DevxFilter` |
| `kitty`, `fastfetch`, `fuzzel`, `btop`, `cava`, `dolphin`, `yazi`, `mpv`, `yt-dlp`, `ffmpeg`, `playerctl`, `brightnessctl`, `libnotify`, `trash-cli` | `pacman` | Бинды, `Player`, `YouTube`, `LockScreen`, `island`, `FileManager`, `Fastfetch` |
| `grim`, `slurp`, `wl-clipboard`, `cliphist`, `swappy`, `imagemagick`, `tesseract`, `tesseract-data-eng`, `tesseract-data-rus`, `xdg-utils` | `pacman` | `Screenshot`, `ScreenTools`, `Clipboard`, `DropShelf` (новых обязательных пакетов нет: `python`, `wl-clipboard`, `xdg-utils`, `zipfile`), `Fastfetch`, `wall_analyzer.py` |
| `matugen`/`matugen-bin`, `awww`/`swww`, `mpvpaper`, `wf-recorder`, `gpu-screen-recorder`, `satty`, `bibata-cursor-theme-bin` | `pacman`/AUR | `devx-wall`, `Wallpaper`, `SystemState` запись экрана, курсор |
| `ttf-jetbrains-mono-nerd`, `noto-fonts*`, `papirus-icon-theme`, `adw-gtk-theme` | `pacman` | Шрифты, CJK/Katakana, иконки, GTK3/4 |

### Опциональные пакеты (отсутствуют в `install.sh`, поддерживается graceful fallback)

| Пакет | Где нужен |
|---|---|
| `zenity` *(критичный пропуск!)* | `StudentService.qml:1194` (выбор файла импорта карточек) |
| `thunar` | `hyprland.lua:155` (`SUPER+SHIFT+E`), `FileManagerTopBar_UI` |
| `syntax-highlighting` (KF6) | `CodeEditor` / `DiagramEditor` (`SyntaxHighlighterBridge_UX.qml`) |
| `qrencode` | `Network` (Wi-Fi QR) |
| `7zip`, `unrar`, `zstd` | `ArchiveStudio` (`studio_archive.py`) |
| `typst`, `graphviz`, `plantuml`, `mermaid-cli` (`mmdc`), `texlive-basic` + `dvisvgm` | `DiagramEditor`, `FormulaEditor` (`StudioDepsService`) |
| `translate-shell` (`trans`) | `ScreenTools` (перевод OCR) |
| `docker`, `lsof`, `iproute2` (`ss`) | `DevPorts`, `Network` |
| `kdeconnect`, `localsend-bin` (AUR), `scrcpy`, `android-tools` (`adb`) | `DeviceBridge` |
| `usbmuxd` | `Network` (USB-тетеринг iPhone `ipheth`) |
| `obsidian`, `nvidia-utils` (`nvidia-smi`) | `StudentCompanion`, `TelemetryPackWidget` |

### Системные группы и сервисы

- **Группы:** `input`, `video` (добавляет `install.sh:236`); `uucp` (опционально для UART `/dev/ttyUSB*`/`/dev/ttyACM*` в `HardwareLab`); `docker` (опционально для `DevPorts`).
- **Systemd (system):** `NetworkManager`, `bluetooth`, `power-profiles-daemon` (включаются `install.sh:229-231`), опционально `docker`, `usbmuxd`.
- **Systemd (user):** `pipewire-pulse.socket`, `wireplumber`, `hyprpolkitagent` (`install.sh:232-233`), `hypridle`.

---

## 10. Архитектура безопасности и производительности

### Безопасность

- **Эталонные практики в коде:**
  - `0` вхождений `shell=True`, `os.system`, `eval`, `exec` во всех **25** `quickshell/.config/quickshell/scripts/*.py`.
  - `network_helper.py:457-496`: пароль Wi-Fi передаётся через `stdin` → `mkstemp` (`0o600` в `$XDG_RUNTIME_DIR`) → `nmcli passwd-file` → `unlink` в `finally`.
  - `hardware_helper.py:151-212`: `SIGTERM`/`SIGINT` корректно восстанавливают `termios` (`tcsetattr`) и закрывают FD в `finally`.
  - `devports_helper.py:154-160`: только `SIGTERM` (без `SIGKILL`), read-only UI для `sys_unit`.
  - `StudentLatex.js` экранирует HTML (`_escapeHtml`) — нет XSS в `Text.RichText`; `CalculatorPackWidget.qml` использует shunting-yard без `eval()`.
- **Критические нарушения паттернов:**
  - **Секреты в git и `argv`:** `denpa-jellyfin.json` tracked; Jellyfin `api_key` в URL/`mpv` `argv`/`history.json`; пароли архивов в `argv` (`7z -p`/`unrar -p`); буфер обмена до 256 КБ в `argv` (`ClipboardHistory`); личный `student_state.json` + 7 ФИО преподавателей и пути `/home/noname` в git.
  - **Shell / Code / TeX / Archive инъекции:** `Settings.qml:1902` (`saveGithubUser`), `AppLauncher.qml:429-755`, `LogoPicker.qml:431,437`, `latex` без `-no-shell-escape`, `plantuml` без `SANDBOX`, `tar` без `--force-local`, автозапуск `.widget.json` `cmdArgs` и unsandboxed `custom_qml`, потеря шифрования `.zip` при `--update-entry`.
  - **128 KiB `MAX_ARG_STRLEN` (`E2BIG`):** `EditorService` (`pkexec`), `StudentService`, `FileManager`, `DataGrid`, `SchemaEditor`, `ArchiveStudio`, `DiagramEditor`, `FormulaEditor`, `LogicEditor`, `WidgetEditor`, `WallpaperPicker`, `MusicPlayer`.
  - **Временные файлы и атомарность:** утечка `/tmp/devx-lock-cava-*.conf` и `/tmp/devx-music-cava-*.conf` (8 файлов на диске!) из-за `exec cava`; предсказуемые `/tmp/devx-music-mpv.sock`, `/tmp/devx_gh_{u}.json`, `/tmp/devx_weather.json`, `/tmp/devx_lyrics_{md5}.txt`, `/tmp/fflogo_clip_preview{ext}`, `/tmp/devx-shot-*`; отсутствие TTL в `render-tmp/`, `archive-tmp/`, `*.bak_db`; неатомарный `write_text()` в `widgets_devices.py`, `Settings.qml:1815`, `fflogo-apply`, `devx-wall`.

### Производительность, жизненный цикл и HiDPI

- **Корректная остановка при закрытии:** `AudioMixer` (`PwObjectTracker`/`PwNodePeakMonitor` idle `0%`), `PowerMenu` (`hasBackgroundJob`), `ScreenTools` (`rulerOpen || busy`), `DevPorts` (`5s` таймер), `Network` (`1s` таймер), `ControlCenter` (`60s`/`1s`).
- **Главные утечки CPU/RAM/GPU:**
  - `Player`: `hasActiveAudio` вечно `true` (14 FBO + `mpvDaemon` не выгружаются) и бесконечный `cavaProc` при паузе в `perfMode`.
  - `StudentGraph_UI`: нет `onCanceled` → залипание `draggingNode` крутит **60 FPS O(N²) цикл при закрытом окне**; в `perfMode` гоняет 45 sync O(N²) шагов на mousemove.
  - `Widgets` + `SettingsWidgets_UI`: 8s `widgets_devices.py` (10 800 записей `screentime.json`/день), 1.5s/2s `sh -c playerctl`, 4s `nvidia-smi`, 2× дубли при `editMode`, в галерее Settings — **37× 1s + 23× 10s + 19× 30s таймеров**, **~950+ `Canvas`**, **~240+ `MultiEffect`**.
  - `Telemetry`: выгрузка `dashLoader` убивает `fanBoostSecondsLeft` (вентиляторы на 100% MAX); 1 607L мёртвых консольных панелей в RAM.
  - `Wallpaper`: выгрузка `wallpaperLoader` через `450ms` ломает per-workspace обои; 1 578L несмонтированного кода.
  - `YouTube`: `ytUnloadTimer` убивает активный плеер/загрузки; 1s поллинг `mpv-status` в простое; `DenpaReader` без `sourceSize` cap.
  - `HardwareLab`: 100% CPU busy-spin при EOF на `stdin`.
- **HiDPI и шрифты:** `ScreenshotOverlay` масштабирует корректно (`scaleRectToImage`), **`ScreenRulerOverlay_UI` измеряет логические DIP без `Screen.devicePixelRatio`**. Дробные `font.pixelSize` — **6** (все в `Telemetry/`).

### Итоговая матрица дублирования (30/30 папок `components/*`)

| Подсистема | Кол-во реализаций | Детали |
|---|---:|---|
| Движок `devx-ui.json` | **16×** | `Bar`, `ControlCenter`, `Settings`, `StudentCompanion`, `Overview`, `Clipboard`, `Launcher`, `LockScreen`, `Blueteeth`, `Screenshot`, `Telemetry`, `Wallpaper`, `FileManager`, `Player`, `YouTube`, `Fastfetch` |
| Опрос батарей периферии | **6×** | `BatteryService`+`SystemState`, `blueteeth_helper.py`, `widgets_devices.py`, `hardware_helper.py`, `device_bridge_helper.py`, `M3BatteryPackWidget` |
| Движки лирики | **5×** | `LockScreen/lyrics_sync.py`, `scripts/lyrics_reader.py`, `scripts/music_backend.py`, `island/Media/MediaFilter.qml`, встроенный кэш |
| Сетевой стек | **4×** | `NetworkService`, `CcNetworkPopover_UX`, `island/Network/NetworkFilter`, `NetworkOverlay`+`network_helper.py` |
| Погода (`open-meteo` / `ip-api`) | **4×** | `SystemState`, `island/Weather/WeatherFilter.qml`, `OneUI/WeatherPackWidget.qml`, `MaterialYou/M3WeatherPackWidget.qml` |
| Аудио-управление | **3×** | `AudioService`, `AudioMixer`+`audio_cards_helper.py`, `Blueteeth`+`blueteeth_helper.py` (`150%` vs `100%`) |
| `.bak`-файлы в репозитории | **0** | Не обнаружены. |

---

## 11. Полный отчёт аудита (Tech Debt, баги, дубли и расхождения)

### 11.1 `CRITICAL` (16 пунктов)

| # | Модуль / область | Файл:строка | Факт и влияние |
|---|---|---|---|
| 1 | `denpa-jellyfin.json` | `quickshell/.config/quickshell/denpa-jellyfin.json` | `[FIXED 2026-12-26]` Добавлен в `.gitignore`, снят с индекса git (вместе с `denpa-anime.json`, `config/{student,editor,studio}_state.json`, `widgets.json`, `github_user.txt`, `reminders.json`, `LiveWallpapers/*.mp4`). |
| 2 | `CodeEditor` | `quickshell/.config/quickshell/components/CodeEditor/CodeEditorOverlay.qml:53,508,534` | `archiveSyncTab: nuёll` (кириллическая `ё` `U+0451`) + обращение к `.archiveContext` без `archiveSyncPromptOpen` → `ReferenceError` + `TypeError` на старте. |
| 3 | `FileManager` | `quickshell/.config/quickshell/components/FileManager/FileManagerBottomBar_UI.qml:18,20,36-47` | `bottomBarRoot.visible: host.actionMode !== ""` навсегда скрывает все ошибки/тосты (`visible: host.actionMode === ""`). |
| 4 | `FileManager` | `quickshell/.config/quickshell/components/FileManager/FileManagerTopBar_UI.qml:831-835,869` | `Delete` в поле поиска запускает Trash, а `Enter` подтверждает — случайное удаление файла. |
| 5 | `ArchiveStudio` | `ArchiveStudioView.qml:223,234-236,244,261-263`, `EditorService.qml:542-550`, `studio_archive.py:143,191,299,421`, `archive_safety.py:226,255,277,293` | Пароли архивов передаются в plaintext `argv` (и `-p{pwd}` в `7z`/`unrar`) — утечка в `/proc/<pid>/cmdline`. |
| 6 | `ArchiveStudio` | `ArchiveStudioView.qml:348-354`, `EditorService.qml:539-553`, `studio_archive.py:263-282` | `--update-entry` на шифрованном `.zip` молча снимает шифрование и оставляет `flag_bits & 0x1` (порча архива). |
| 7 | `FormulaEditor` | `quickshell/.config/quickshell/scripts/studio_render.py:366-369` | `latex` запускается без `-no-shell-escape` и `openin_any=p`/`openout_any=p` (автозапуск через `350ms` на `.tex`). |
| 8 | `LogicEditor` | `quickshell/.config/quickshell/components/Studios/LogicEngine.js:155-195,261-317` | Переоценка edge-triggered FF на всех 64 итерациях — shoot-through регистров и ложная осцилляция `DFF QN→D`. |
| 9 | `WidgetEditor`/`Widgets` | `quickshell/.config/quickshell/components/Widgets/CustomWidgetRenderer.qml:19,227` | `[FIXED 2026-12-26]` `allowCommands: false` по умолчанию + blocklist небезопасных бинарников `isSafeCmdArgs()` — автозапуск `cmdArgs` в превью заблокирован. |
| 10 | `WidgetEditor`/`Widgets` | `WidgetQmlValidator.js:19-155`, `CustomWidgetRenderer.qml:373-407` | `[FIXED 2026-12-26]` Строгий security-фильтр в `WidgetQmlValidator.js` (запрет `Quickshell.Io`, `Process`, `FileView`, `execDetached`, `openUrlExternally`, `XMLHttpRequest`, `eval`, `Function(`, `../` в импортах) + обязательный вызов `Validator.validateQmlSource()` перед `qmlLoader`. |
| 11 | `WidgetEditor` | `quickshell/.config/quickshell/components/Studios/WidgetQmlValidator.js:131-132` | Экспорт в `Widgets/Custom/*.qml` (глубина 3) пишет `import "../../theme"` вместо `"../../../theme"` → 100% `Loader.Error`. |
| 12 | `WidgetEditor` | `quickshell/.config/quickshell/components/Studios/WidgetEditorView.qml:85-90,462-539` | Drag/resize зовёт `mutateSpec()`, пересоздавая делегаты `Repeater` и `cmdArgs` `Process` mid-drag. |
| 13 | `Fastfetch` | `LogoPicker.qml:805`, `LogoTopBar_UI.qml:213,218` | `keyScopeRef: keyScope` (реальный id `mainScope`) и `logoGrid.cols` вне скоупа → `ReferenceError` на старте и при Up/Down. |
| 14 | `Widgets` (`OneUI`) | `quickshell/.config/quickshell/components/Widgets/OneUI/BatteryCirclesWidget.qml:27` | `root.surfaceOpacity` (реальный id `card`) → `ReferenceError` на каждом создании. |
| 15 | `Widgets` (`M3`) | `quickshell/.config/quickshell/components/Widgets/MaterialYou/M3WeatherPackWidget.qml:482` | Необъявленный `root.astroData.moonrise24` → `TypeError` на `m3_w_moonrise`. |
| 16 | `Widgets` | `DesktopWidgets.qml:37-44,132`, `quickshell/.config/quickshell/scripts/widgets_devices.py:33,73,172` | Неатомарный `Path.write_text()` для `widgets`/`reminders`/`screentime.json` + force-kill `saveProc` → порча JSON. |

### 11.2 `HIGH` (ключевые пункты по подсистемам)

- **Безопасность / инъекции / секреты:**
  - `Settings.qml:1902-1905` — shell-инъекция в `saveGithubUser` (`sh -c`).
  - `AppLauncher.qml:429,444,473,487,676,755` — shell-инъекция `JSON.stringify(r.path)` в `sh -c` + поломка `%u`/`%%`.
  - `LogoPicker.qml:431,437` — shell-инъекция в `copyFastfetchCmd`/`copyApplyCmd` + `/tmp/fflogo_clip_preview{ext}` (CWE-377) без `cache: false`.
  - `yt_helper.py:318,1187,1227,1302-1312,1430-1436` — Jellyfin `api_key` в query URL/`argv` (`mpv`, `yt-dlp`) и plaintext `history.json`.
  - `ClipboardHistory.qml:811-815,837`, `clip_daemon.py:17,55,102` — буфер/OCR до 256 КБ в `argv` (утечка паролей + `E2BIG`), нет фильтра `x-kde-passwordManagerHint`.
  - `[FIXED 2026-12-26]` `BatteryService.qml:64,70,79-96` — убрана интерполяция `$BAT_F`/`$CONS_F` в `pkexec sh -c` (позиционные `"$1"`/`"$2"` + allowlist `/sys/...`), добавлен `mkdir -p "$HOME/.cache"`.
  - `studio_render.py:234-239` — PlantUML без `-DPLANTUML_SECURITY_PROFILE=SANDBOX`.
  - `[FIXED 2026-12-26 (archive_safety.py)]` `archive_safety.py:184-224,284-322` — `--force-local` на всех GNU `tar`, проверка `tar.zst` hardlinks/спецфайлов, проверка `unrar vt` на симлинки/path-traversal до распаковки; в `studio_archive.py:117,403` остаётся проверить `--dereference`.
  - `studio_data.py:405,696-728`, `DataGridView.qml:404,660` — сырая DDL-интерполяция и неэкранированный `"` в SQL.
  - `GitHubPackWidget.qml:55` — path traversal + URL injection в `/tmp/devx_gh_{u}.json` + 4× шторм на символ в Settings; `M3WeatherPackWidget.qml:70` & `OneUI/WeatherPackWidget.qml:80` — plaintext `http://ip-api.com`.
  - `[FIXED 2026-12-26 (git + StudentService.qml)]` Tracked PII/runtime сняты с git (`student_state.json`, `editor_state.json`, `studio_state.json`, `widgets.json`, `github_user.txt`, `reminders.json`, `denpa-*.json`, `LiveWallpapers/*.mp4`), 7 ФИО в `StudentService.qml:29-45` обезличены (`Prof. A..G`). Остаются `fastfetch/config.jsonc:5` и `student_companion.py:59-78`.
- **Потеря данных / `E2BIG` / логические сбои:**
  - Массовый `E2BIG` (payload >128 KiB в `argv`): `EditorService.qml:849-864` (`pkexec`), `StudentService.qml:679,1122,1187,1300,1338`, `FileManager.qml:1969-1977,2769-2771,2813-2821,2905`, `DataGridView.qml:204,330,348`, `SchemaEditorView.qml:320,333`, `ArchiveStudioView.qml:236,263`, `DiagramEditorView.qml:172-216`, `FormulaEditorView.qml:268-376`, `LogicEditorView.qml:322,343`, `WidgetEditorView.qml:138-182`.
  - `FileManager.qml:2673-2681,2845-2917,2719-2760,2481-2495`, `shell.qml:64-73,96-105` — убийство `opProc` mid-transfer, копирование папки в себя/симлинки, отсутствие фильтра `/`/`..`/`--`, залипающий `studioPeekData`, двойной `restoreFromEditor`.
  - `CodeEditorOverlay.qml:297-335,654-665,1037-1052`, `EditorCanvas.qml:443-460` — гонка multi-tab save/dirty-close, сломанный gutter при `wordWrap: true`, обрезанный на `46px` `EditorStylePicker`.
  - `studio_data.py:233,579,953`, `FormulaEditorView.qml:50,263-271` — усечение экспорта до 1 000 строк, `shutil.copy2` без `-wal`/`-shm`, скрытые `DROP TABLE` warnings, стирание `formula_library.json` до `_libLoaded`, рассинхрон `pdflatex`/`latex`.
  - `LogicEngine.js:62-90,332-338`, `LogicEditorView.qml:348-359` — некоммутативный `ERR`, мёртвая подсветка осцилляций, `copyCanvasPng` без `mkdir`.
  - `WidgetEditorView.qml:192-217`, `WidgetQmlValidator.js:118-244` — перезапись 0-байтового `.widget.json` шаблоном, `NaN`/`transparent`/потеря `cpu`/`ram`/`jsonField`.
  - `StudentCompanion`: `SettingsKit_UI.SField:923-925` (`accepted` на потерю фокуса), `StudentGradesMath.js:133-138` (unscoped What-If), `"60м"` → `00:59:00`, `StudentNotes_UI:154-167,339-340` (порча чужого черновика + вечный `overwrite`).
  - `ScreenTools`: `ScreenRulerOverlay_UI.qml:21-27` (DIP вместо px на HiDPI), `ScreenToolsOverlay.qml:508-509,548-549` (слом биндинга OCR).
  - `AudioMixerOverlay.qml:489-511,537,556` — нет null-guard `modelData !== null`.
  - `AgentDrawerOverlay.qml:45,124` — хардкод `Projects/DevX-Desk` блокирует загрузку сохранённого `repoPath`.
  - `BarUp_UI.qml:145-190` — Lua-строки в `Hyprland.dispatch(...)`; `MainIsland.qml:75-77,779,843`; `PomoModeBar.qml:70`; `FeedsFilter_UI.qml:916`; `NotifsFilter_UI.qml:157-178`; `WorkspaceOverview.qml:698` (`settings openTab`).
  - `Launcher{Cards,Flow,List}Mode_UX.qml` — `searchInput` не передан (`ReferenceError`); `lock.qml:82-90` (нет `capsLockOn`); `LockAetherLotus_UI`/`LockChronosAstrolabe_UI` (невидимый `lock.pm` Suspend); `MusicPlayer.qml:1055,1266-1275` (`DropArea` без `decodeURIComponent`, клик-сквозь в drawers, cold-start IPC race).
- **Утечки CPU / RAM / GPU / `/tmp` и хост-дрейф:**
  - `hardware_helper.py:173-196` — 100% CPU busy-spin при EOF `stdin`.
  - `StudentGraph_UI.qml:142-152,463-472,1232-1306` — залипающий `draggingNode` (нет `onCanceled`, бесконечный 60 FPS O(N²) цикл при закрытом окне) + 45 sync шагов/mousemove в `perfMode`.
  - `shell.qml:352` + `Dashboard.qml:594-605` — выгрузка `dashLoader` оставляет вентиляторы на 100% MAX; 6 дробных `font.pixelSize` (`TelemetryArtbookShell_UI:606,837,858,932,957`, `TelemetryPageFlip_UX:317`).
  - `shell.qml:329` + `WallpaperPicker.qml:834-846` — выгрузка ломает per-workspace обои.
  - `MusicPlayer.qml:181,428,432-435,468`, `LockSurface.qml:437-440` — вечный `hasActiveAudio`, бесконечный `cavaProc` в `perfMode`, утечка `/tmp/devx-{lock,music}-cava-*.conf` (`exec cava`), `/tmp/devx-music-mpv.sock` и сирота `mpv`.
  - `Blueteeth.qml:2181` — unthrottled `Slider.onMoved` (~50 процессов).
  - `YouTubeOverlay.qml:1498-1503`, `shell.qml:228-248`, `DenpaReader.qml:480-511` — 1s поллинг `mpv-status`, `ytUnloadTimer` убивает плеер/загрузку, страницы без `sourceSize` cap.
  - `Widgets`: fork-storm (`M3Music` 1.5s / `OneUI Music` 2s `playerctl`, `TelemetryPack` 4s `nvidia-smi`, `DesktopWidgets` 8s `widgets_devices.py`), 2× дубль при `editMode`, 37× 1s таймеров / ~950+ `Canvas` / ~240+ `MultiEffect` в `SettingsWidgets_UI`.
  - `archive-tmp/`, `render-tmp/`, `*.bak_db` без TTL/ротации; `Settings.qml:1815` (неатомарный `> devx-ui.json`); `fastfetch/.mode`/`logo.gif` не читаются в репо; копии вместо симлинков в `~/.config/hypr/` и `~/.local/bin/`; `Studio/Graph` (`studio_render.py:186-188` Graphviz чёрный-по-чёрному, `DenpaReader` Light+Zen, `DualAnalogWidget:113-114`, 6× OneUI `styleMode==="dark"`, `LogoPicker` `system` Light).

### 11.3 `MEDIUM` (сводка)

- **Темизация и UI:** `16×` дублей `devx-ui.json` (рассинхрон и отсутствие debounce); `devx-overview`, `devx-musicplayer`, `devx-shortcuts-dock` вне `quickshell-blur`; `ControlCenter.qml:354` (35 вместо 42 ячеек); `Dashboard.qml:116` (1 607L мёртвых панелей) + `600ms` поллинг; `WallpaperPicker.qml:848-869,1077` (1 578L мёртвого кода, сломан AUTO `matugen image` и `DEVX_MONOCHROME`, `~175 МБ` `.mp4` в git); `Blueteeth.qml:2673` (`forgetDevice` без подтверждения); `MusicPlayer` (`theaterMode` не сохраняется, 22Hz Waveform/Lyrics при `!open`, автозапросы `lrclib.net`/`lyrics.ovh`); `StudentCompanion` (`Ctrl+Shift+Tab` без `Key_Backtab`, fullscreen `dndWedges` Canvas, `StudentLatex.js` prototype lookup + depth cap, `graphCanvas` без перерисовки на смену темы).
- **Бэкенды и персистентность:** неатомарные записи (`Config.qml:137`, `SettingsScreenshot_UI.qml:115`, `astro_fetch.py`, `lyrics_reader.py`, `wall_analyzer.py`, `student_companion.py`, `music_backend.py`, `screentools_helper.py`, `agent_helper.py`, `hardware_helper.py`, `clip_daemon.py`, `ocr_helper.py`, `launcher_state.json`, `clipboard_state.json`, `denpa-state.json`, `devx-wall`); отсутствие `timeout=` (`file_manager.py`, `wall_analyzer.py`, `widgets_devices.py`, `studio_render.py`); `DevPortsOverlay.qml:89-97` (`readline()` копирует только 1-ю строку); `Network` (`\n`/`\r`, stale PSK, `busy`); `AudioMixer` (`cardsBusy`, мёртвый `set-default`); `AgentDrawer` (`stopJob()` пушит `"Parse error"`, мёртвый `disk_top`); `DeviceBridge` (`argv`, нет проверки `state === "device"`); `Screenshot` (удаление иконки `notify-send`, 3× `python3`, `pkill -f`); `FormulaEditor` (`^tack.b` вместо `^tack.t`); `NotifService` (DND + `history`); `DevxFilter.qml:539` (пропуск в OTA `PRESERVE`); `github_user.txt` и `reminders.json` tracked вопреки `.gitignore`; `zenity` отсутствует в `install.sh`.

### 11.4 `LOW` (сводка)

- Мёртвый код/файлы: `shell.qml:1` (`import "components/LockScreen"`), `ui_style.json`, `StudioPlaceholderView.qml`, `scripts/ui.py`, `scripts/bridge.py`, `components/Launcher/emoji.py`, `hyprland.lua:29` (`local menu`), `Settings.qml` (~300L Power), `DigitalClockPack`/`ClockPack` (~270L), `NasaMoonArt`/`NasaSunArt`, `speedlines`, `shakeEnabled`/`safeImpactFlash`/`carrierMode`, `addMangaToLibrary`, `LockBiosMatrix_UI` `F1–F3`.
- Отсутствуют `qmldir` в `FileManager/`, `Player/`, `YouTube/`, `Fastfetch/`, `Widgets/` (и legacy-папках).
- Прочее: `qedit.desktop` (0B), `qedit`/`qstudio` вне `chmod +x` в `install.sh:396`, `shell.qml:154` и `install.sh:467` (`Super+H`), `SystemState.qml:526` (`~/VIDEOS/RECORDINGS`), `LockSurface.qml:32` (`"phonk"` vs `"editorial"`), `LockPhonkTunnel_UI.qml:237,533`, `53%` пустых строк в 4 файлах `FileManager`, `ColorMath.js` неиспользуемые `clamp`/`isLightColor`, `usbmuxd` check, `DeviceBridge` COPY без `localsend-bin`, `51+26` шрифтов мимо `ui.fs()` в `StudentCompanion`, отсутствие `exclusionMode` в `Blueteeth`, Vim-навигация не везде.

### 11.5 Приоритетный план исправлений (P0–P3)

- **P0 (Безопасность и падения, немедленно):** `[FIXED 2026-12-26]` `denpa-jellyfin.json` + PII/runtime (`denpa-anime.json`, `{student,editor,studio}_state.json`, `widgets.json`, `github_user.txt`, `reminders.json`, `LiveWallpapers/*.mp4`) сняты с git и добавлены в `.gitignore`; `[FIXED 2026-12-26]` обезличены ФИО в `StudentService.qml`; `[FIXED 2026-12-26]` `BatteryService.qml` (`pkexec` позиционные аргументы + `mkdir -p "$HOME/.cache"`); `[FIXED 2026-12-26]` `.widget.json` `allowCommands: false`, `WidgetQmlValidator.js` security-фильтр (`Quickshell.Io`/`Process`/`FileView`/`execDetached`/`openUrlExternally`/`XMLHttpRequest`/`eval`/`Function(`/запрет `../` в импортах) + проверка перед `qmlLoader`; `[FIXED 2026-12-26]` `archive_safety.py` (`tar --force-local`, `tar.zst` hardlinks/спецфайлы, `unrar vt` проверка симлинков и path-traversal). **Остаётся проверить/закрыть:** `nuёll` в `CodeEditorOverlay.qml`, `FileManagerBottomBar_UI`/`TopBar`, `LogoPicker`/`BatteryCircles`/`M3WeatherPack`, shell-инъекции (`Settings`/`AppLauncher`/`LogoPicker`), `latex -no-shell-escape`, `plantuml SANDBOX`, пароли архивов/`api_key` из `argv`, `--update-entry` на шифрованных `.zip`.
- **P1 (Целостность данных, `E2BIG`, CPU/RAM утечки):** атомарные записи (`mkstemp` + `os.replace` + `flock`) в `widgets_devices.py`, `Settings.qml`, `fflogo-apply`, `devx-wall`, `studio_*`, `clip_daemon.py`; перевести все >128 KiB payload с `argv` на `stdin`; починить 2-фазный FF в `LogicEngine.js`, `WidgetEditor` drag/resize, `FileManager` `opProc`/`pyTransfer`/`studioPeekData`, `CodeEditor` multi-tab save/gutter, `DataGrid` экспорт >1 000, `SchemaEditor` `sqlite3.backup()`, `FormulaEditor` `_libLoaded`; устранить CPU-спин `hardware_helper.py`, `StudentGraph_UI` `onCanceled`, `Player` `hasActiveAudio` & `perfMode` `cava`, `Telemetry` `fanBoostSecondsLeft`, `Wallpaper` per-workspace listener, `YouTube` `ytUnloadTimer` & 1s поллинг, `exec cava` `/tmp` утечки, `M3Music`/`OneUI Music` fork-storm (перевести на `Quickshell.Services.Mpris`).
- **P2 (Темы, UX, блюр, git-гигиена):** вывести PII/runtime JSON из git (`student_state`, `editor_state`, `studio_state`, `github_user.txt`, `reminders.json`), починить симлинки `~/.config/hypr/` и `~/.local/bin/`; консолидировать 16 дублей `devx-ui.json` в `Theme.qml`; добавить `devx-overview`, `devx-musicplayer`, `devx-shortcuts-dock` в `quickshell-blur`; исправить `Telemetry` 6 дробных `font.pixelSize`, `ScreenRuler` HiDPI, `SettingsKit_UI.SField`, `StudentGradesMath` What-If, `StudentHourglass` `"60м"`, `AudioMixer` null-guards, `AgentDrawer` `repoPath`, `DevPorts` `copyText`, `BarUp_UI` `Hyprland.dispatch`, `MainIsland` focus/typos, `SettingsWidgets_UI` lazy `Loader`, `[FIXED 2026-12-26]` зависимость `zenity` удалена (заменена встроенным `FileManager.openPicker()`).
- **P3 (Чистка и полировка):** удалить мёртвый код/файлы (`ui_style.json`, `StudioPlaceholderView.qml`, `SessionLock_Core.qml`, `scripts/ui.py`, `scripts/bridge.py`, `emoji.py`), выровнять `qmldir`, восстановить `qedit.desktop`, добавить `qedit`/`qstudio` в `chmod +x` в `install.sh`, вынести `~175 МБ` `.mp4` из git (LFS/релиз), обновить комментарии `Super+H` и `humanize_action`.

---

## 12. Гайд для разработчика: добавление нового модуля и проверка изменений

1. **Папка и `qmldir`:** создай `quickshell/.config/quickshell/components/<Module>/`, добавь `<Module>Overlay.qml` и явный `qmldir` с регистрацией всех типов (`1.0`).
2. **Тема и типографика:** используй **только** живой синглтон `Theme` (`../../theme`) — **не копируй** движок `devx-ui.json`; все `font.pixelSize` строго целые (`Math.round(...)`); переиспользуй `Shared/MangaEditChrome_UI.qml`, `Shared/WindowControls_UI.qml`.
3. **Опциональный Python-хелпер:** положи в `quickshell/.config/quickshell/scripts/<module>_helper.py` (`chmod +x`), соблюдай `shell=False`, передавай пароли и JSON >64 КБ строго через `stdin`, пиши файлы атомарно (`mkstemp` + `os.replace`, `0o600` в `$XDG_RUNTIME_DIR` для секретов), ставь `timeout=` на внешние команды и восстанавливай ресурсы (FD/`termios`/дочерние процессы) по `SIGTERM`.
4. **Регистрация в `shell.qml`:** подключи через `LazyLoader` с таймером выгрузки (и гардом, если есть активная фоновая задача/окно) и зарегистрируй `IpcHandler` (`target: "<module>"`) на уровне `shell.qml` (не внутри ленивого `Loader`!).
5. **Hyprland и блюр:** проверь отсутствие конфликтов в `hypr/.config/hypr/hyprland.lua`, добавь `hl.bind`, задай `WlrLayershell.namespace: "devx-<module>"` и добавь его в `quickshell-blur` (либо документируй осознанное исключение); при необходимости добавь `window_rule`.
6. **Интеграции и деплой:** добавь человекочитаемое описание бинда в `quickshell/.config/quickshell/scripts/settings_manager.py` (`humanize_action`), при создании runtime-JSON добавь его в `.gitignore` и в `PRESERVE` (`DevxFilter.qml:539`), при новой зависимости — в `install.sh` (или в `StudioDepsService.qml` с graceful fallback).
7. **Статическая проверка:**
   - `qmllint quickshell/.config/quickshell/shell.qml quickshell/.config/quickshell/components/<Module>/*.qml`
   - `luac -p hypr/.config/hypr/hyprland.lua`
   - `python3 -m py_compile quickshell/.config/quickshell/scripts/*.py`
8. **Проверка в рантайме:** перезагрузи Quickshell, проверь `qs ipc show` (новый target зарегистрирован) и `qs log` (0 ошибок загрузки/`ReferenceError`), убедись, что при закрытом окне все `Timer`/`Process`/`Canvas`/`PwNodePeakMonitor` остановлены (`0%` CPU).
9. **Git-гигиена:** проверь `git status` и `git diff` — нет ли `/home/noname`, секретов, `.bak` или мусорных runtime-JSON.
10. **Обновление `ARCHITECTURE.md`:** допиши модуль в §3 (если задет блюр), §6 (таблица 30+ компонентов), §7 (IPC + бинды), §8 (скрипты/JSON) и §9 (зависимости).

> **Новый стиль (Style Pack):** для добавления темы со своей палитрой, раскладкой (`layout.bar.edge`), оверрайдами (`overrides/`) или эксклюзивным `LockScreen` код ядра менять не нужно — см. пошаговую инструкцию в **§3.1 «DevX Style Packs»**.

---

## 13. Оптимизация 60–144 FPS, нативные C++20 бэкенды, `History/` и дорожная карта

### 13.1 Цель и принципы архитектуры

1. **Стабильные 60–144 FPS на Wayland/Hyprland** (целевое железо: AMD Ryzen 7 8840HS / Radeon 780M): `pragma ComponentBehavior: Bound`, GPU-анимации через `Translate`/`Scale`/`Opacity` вместо пересчёта геометрии/layout, кэширование цветов/радиусов/шрифтов, `reuseItems: true` + `pixelAligned: true` на списках, отсутствие тяжёлых `Canvas`-перерисовок на каждом кадре.
2. **0% фонового CPU/VRAM при закрытых оверлеях:** ленивые `Loader`/`LazyLoader`, остановка всех `Timer`, `Process`, `Canvas`, `ScreencopyView` и `PwNodePeakMonitor` в простое, транзиентный `layer.enabled` строго на время коротких анимаций открытия/закрытия (никогда не оставлять на статических контейнерах с текстом).
3. **Мгновенный отклик бэкендов (< 1–5 мс):** отказ от спавна Python/Bash на частые действия в пользу автономных C++20 бинарников (`-O3 -march=native -flto -std=c++20 -s`, `pipe2(O_CLOEXEC)`, `setpgid` + `poll()` таймауты, `flock()` + атомарный `rename()`, прямые UNIX-сокеты Hyprland, POSIX `termios` и чтение `/sys`).
4. **Чистый `qs log`:** 0 ошибок загрузки QML, 0 binding loops, 0 `TypeError` на `Loader`/`Connections`, 0 ошибок отсутствующих бинарников (для standalone `quickshell -p` конфигов пути к хелперам строятся через `Quickshell.env("HOME")`, а не через `Qt.resolvedUrl("../../...")`, чтобы не попадать в `qrc:/qs-blackhole`).
5. **Единая чёткая и контрастная типографика:** стандартный `Text.QtRendering` (Distance Field) во всех масштабируемых окнах (отказ от `Text.NativeRendering`, дающего мыло при `fitScale` и дробном масштабировании Wayland); принудительное затемнение светлых акцентов (`l > 0.48` → `Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0)`) в светлой теме (включая `stylePreset === "system"`) и порог контраста `onColor(c)` на уровне `0.56`.

### 13.2 Уже оптимизированные модули (31 компонент + 32 C++20 бинарника)

| Модуль | Оптимизированные QML-файлы | Нативный C++20 бэкенд | Ключевые улучшения |
|---|---|---|---|
| **AgentDrawer** | `AgentDrawerOverlay.qml` | `scripts/agent_helper` | Параллельный `git-info` (`--no-optional-locks`, потоковая обрезка diff) и `sys_health`, нативное чтение конфига, 0% CPU при закрытии |
| **ActivityPulse** | `ActivityPulseOverlay.qml`, `ActivityOverviewTab_UI`, `ActivityBatteryTab_UI`, `ActivityTimelineTab_UI`, `ActivityWellbeingTab_UI` | `scripts/activity_helper` | Автономный C++20 демон `--daemon` (`flock` + Hyprland `.socket2.sock` + нативный `/sys/class/power_supply/BAT*` каждые 5с + SQLite WAL батч-коммит раз в 30с + 30d rollup + защита `lock.qml`/suspend `dt` clamp/DND/дневные лимиты): `--report today\|7d\|30d` (~3 мс), `--summary` (~4 мс), `--set-config-stdin`, `--log-mood-stdin`, `--privacy`, `--export-md` (Obsidian/clipboard); 4 ленивые вкладки (Overview + 24h `Canvas.Cooperative`, Battery Impact + Eco Console, 00:00–23:59 Timeline + годовая GitHub-теплокарта 12 мес. / 53 нед. с квадратными ячейками и шкалой `<30m / ~2h / 2.5h+ / 5.5h+ / 10h+`, Wellbeing 4-4-4-4 Box Breathing + 20-20-20/Wind-Down/лимиты/mood); race-proof `pendingAction` `LazyLoader`, `devx-activitypulse` в `quickshell-blur`, `SUPER+N` (DeviceBridge перенесён на `SUPER+SHIFT+N`) |
| **AudioMixer** | `AudioMixerOverlay.qml`, `AudioDspTab_UI.qml` | `scripts/audio_cards_helper` | Однопроходный парсинг `pactl -f json`, прямой `execvp`, остановка PipeWire-мониторов при закрытии; 3-вкладочный свитчер на GPU `Translate` iOS-капсуле + ленивая вкладка **`DSP / Mic FX`** (`--dsp-status`, `--dsp-preset`, `--dsp-rnnoise on\|off` через PipeWire RNNoise / EasyEffects + сетка Output EQ и Input Mic пресетов) |
| **Bar** | `Bar.qml`, `BarUp_UI.qml`, `BarDown_UI.qml` | `scripts/bar_clip_helper` | Замена 7 `sh`/`python3` конвейеров (probe с ранним стопом 256 Б, URL-encode, grim/slurp), однопроходный `wsSnapshot` без binding loops, GPU-лезвие OSD |
| **Blueteeth** | `Blueteeth.qml` | `scripts/blueteeth_helper` | Параллельный опрос BlueZ + аудио-синков (`std::async`), режим `--audio-only`, кэш стилей |
| **Clipboard** | `ClipboardHistory.qml`, `ClipboardTransportBar_UI`, `ClipboardMonitor_UI`, `ClipboardInspector_UI`, `ClipboardTimeline_UX`, `ClipboardDopesheet_UX` | `components/Clipboard/clip_daemon`, `components/Clipboard/ocr_helper` | Демон с `flock()`, ранним стопом 256 КБ, SHA-256 и атомарным `rename()`; C++ OCR с фолбэком на `ocr_helper.py` только для Python LaTeX ML-моделей |
| **CodeEditor** | `CodeEditorOverlay.qml`, `EditorCanvas.qml`, `EditorTopBar.qml`, `EditorStatusBar.qml`, `EditorStylePicker.qml`, `SyntaxHighlighterBridge_UX.qml` | — (QML + `EditorService.qml`) | `TextEdit.PlainText`, дебаунс синхронизации буфера, виртуальный гуттер, устранение O(N) цикла на ввод и binding loop `activeTab` |
| **ControlCenter** | `ControlCenter.qml` + 8 подкомпонентов (`Cc*`) | — (QML + `SystemState`) | Кэш времени/даты/цветов/радиусов, ленивые погода/часы/поповер, GPU-кольца телеметрии |
| **DeviceBridge** | `DeviceBridgeOverlay.qml` | `scripts/device_bridge_helper` | Параллельный `status` (`kdeconnect` + `adb` + нативный `/sys/class/power_supply`), быстрый `which` |
| **DevPorts** | `DevPortsOverlay.qml` | `scripts/devports_helper` | 4-поточный `scan` (`ss`, `docker`, `systemctl`, `systemctl --user`), нативный `kill(pid, SIGTERM)` |
| **DropShelf** | `DropShelfOverlay.qml` | `scripts/dropshelf_helper` | `flock()` + атомарный JSON v2, нативный `std::filesystem` `load`/`inspect`, O(1) дедупликация, `WlrKeyboardFocus.None` (OnDemand только при вводе кода `croc`), шифрованный P2P-обмен через `croc` (`--croc-send-stdin` со стримингом кода/прогресса, `--croc-recv`/`--croc-recv-stdin` с `CROC_SECRET` в env) |
| **Fastfetch** | `LogoPicker.qml`, `LogoSplitStage_UX.qml`, `LogoTopBar_UI.qml` | `scripts/fflogo_helper` | Нативные `sysinfo` (`/etc/os-release`, `/proc/cpuinfo`, `uname`) и `scan` без `fork`, встроенный Base64/URI-encode |
| **FileManager** | `FileManager.qml` + 7 подкомпонентов (`FileManager*`, включая ленивый `FileManagerDuplicates_UI`) | `scripts/file_manager` | Нативный листинг (`directory_iterator`), превью 32 КБ, батч-корзина, быстрая сортировка, `--find-dups` (`fclones` или 2-этапный C++20 скан), облака `rclone` (`--rclone-list`/`--rclone-mount`/`--rclone-unmount` в `~/Cloud/<remote>` через `/proc/mounts`), встроенный режим `openPicker(filters, callbackId)` (убрана внешняя зависимость `zenity` из `StudentService.qml`) |
| **HardwareLab** | `HardwareLabOverlay.qml` | `scripts/hardware_helper` | 0-spawn `status` (`/dev`, `getgroups`, `/sys/class/power_supply`) + нативный Serial Monitor на POSIX `termios` + `poll()` |
| **Launcher** | `AppLauncher.qml` + 5 подкомпонентов (`Launcher*`) | `scripts/launcher_helper` | Однопроходный парсер `.desktop` + дисковый кэш с валидацией `mtime` (< 1 мс), прямые пути без `qrc:/qs-blackhole` |
| **Network** | `NetworkOverlay.qml`, `NetworkQrCanvas_UI.qml`, `BluetoothTab_UX.qml`, `VpnHubTab_UI.qml` | `scripts/network_helper`, `scripts/secret_helper` | Объединённое 3-вкладочное окно `Network \| Bluetooth \| VPN Hub` с GPU `Translate` iOS-капсулой и ленивыми `Loader`; в `network_helper`: `--vpn-status` (параллельный опрос `tailscale status --json`, `warp-cli status`, `nmcli`), `--vpn-tailscale` (`up`/`down`/`exit-node`), `--vpn-warp` (`connect`/`disconnect`), **`--vpn-panic-kill`** (аварийный сброс WARP/Tailscale/NM/Proton/Mullvad + `resolvectl flush-caches`), `--hotspot-pass` через KeePassXC |
| **Secret Service (KeePassXC)** | `services/Config.qml`, `components/Studios/ArchiveStudioView.qml` | `scripts/secret_helper` (+ интеграция в `denpa_helper`, `studio_archive_helper`, `network_helper`) | Единая C++20 утилита для Freedesktop Secret Service (`secret-tool` через `fork()+execvp()`, `explicit_bzero`, 0 секретов в `argv`): `--get`, `--set-stdin`, `--delete`; хранение Jellyfin API-ключа (`devx-denpa`), паролей архивов (`devx-archive`) и Wi-Fi Hotspot (`devx-network`) |
| **Overview** | `WorkspaceOverview.qml`, `OverviewTopBar_UI`, `OverviewDepartureBoard_UI`, `OverviewDragGhost_UX` | `scripts/overview_helper` | Прямой Hyprland UNIX-сокет (`query` ~1.35 мс vs ~12.6 мс, ускорение >9×), разделённый `staticMetroCanvas`/`activeTransitCanvas`, параллельный `ffmpeg` для превью |
| **Player** | `MusicPlayer.qml`, `MusicBottomDock_UI`, `MusicCava_UI`, `MusicCdStage_UX`, `MusicLibraryDrawer_UI`, `MusicLibraryViews_UI`, `MusicLyrics_UI`, `MusicSettingsDrawer_UI`, `MusicWaveform_UX` | `scripts/music_fast_helper` (+ `music_backend.py` только для `--daemon` MPRIS2/mpv и онлайн-лирики) | Единый стиль через живой `Theme` + `WindowControls_UI` + `MangaEditChrome_UI` + `devx-musicplayer` в `quickshell-blur`; C++20 `--scan` (~2.7 мс, 33×), `--waveform` (~1.1 мс, 82×), `--save-state`/`--copy-text`/`--cava-run`; VSync `FrameAnimation` CD, общая FBO-маска мини-дисков, O(log N) лирика, 0-GC `Float32Array(48)` CAVA, батчинг `HALFTONE`, ленивые ящики и единый `Loader` List/Grid |
| **Power** | `PowerMenu.qml`, `PowerKineticDrum_UI`, `PowerAutomationPanel_UI`, `PowerDisplayView_UX`, `PowerTimerView_UX`, `PowerWatcherView_UX`, `PowerCoffeeView_UX` | `scripts/power_helper` | Рестайлинг под живой `Theme` (вместо хардкодной светлой палитры) с сохранением `Kinetic Drum`; 4-я вкладка `☕ Coffee` (`systemd-inhibit --what=idle:sleep:handle-lid-switch`, пресеты `15m..∞`, 3 политики, хоткей `C`, `hasBackgroundJob \|\| item.keepAwake` в `shell.qml`); C++20 `status` (~3 мс vs ~196 мс, 65×), `probe` (однопроходный `/proc/<pid>/comm` без 15 `pgrep`), `load-cfg`, `save-cfg-stdin` (атомарный), `eco` (прямой Hyprland UNIX-сокет); ленивые `Loader` вкладок и 0% CPU в покое |
| **Screenshot** | `ScreenshotOverlay.qml`, `ScreenshotDock_UI`, `ScreenshotLoupe_UX`, `ScreenshotSelection_UX`, `ScreenshotTopCard_UI` | `scripts/screenshot_helper` | GPU-лупа 9×9 через Qt 6 `sourceClipRect` + `Translate` (вместо 81 `Rectangle` на каждый пиксель); 2 GPU `Rectangle` прицела вместо полноэкранного `Canvas`; ленивый 1×1 `pixelProbe` с кэшем `(px,py)`; `FileView` вместо `cat`; статические 8 ручек и 5 тумблеров (0 пересозданий); C++20 `cleanup` (~3 мс), `--save-cfg-stdin` (~7 мс), `color`/`capture`/`edit`/`ocr` с detached `notify-send`/звуком/редактором; **Replay Buffer 60s** (`gpu-screen-recorder` VA-API: `--replay-status`/`--replay-start`/`--replay-save`/`--replay-stop`, `Replay 60s` + `Save Clip` в `ScreenshotTopCard_UI`, хоткей `SUPER+ALT+R`, PID в `/run/user/<uid>/devx-replay.pid`) |
| **ScreenTools** | `ScreenToolsOverlay.qml`, `ScreenRulerOverlay_UI.qml`, `ColorMath.js` | `scripts/screentools_helper` | C++20 `caps` (~3 мс vs ~57 мс, 19×, нативный скан `/usr/share/tessdata`), прямой пайп `grim \| tesseract` без temp-файлов, безопасный `shlex_split` для переводчика, `flock()` + атомарный JSON; ленивый `Loader` полноэкранной линейки (`0` Wayland surface в покое) и вкладок `Ruler`/`OCR`; GPU `Translate` прицел/HUD и ограниченный по выделению `diagCanvas` + `Shift`-снап; однопроходный `ColorMath.analyzeHex()`; починены двусторонние биндинги `ocrEdit`/`transCmdField` + `TextEdit.PlainText` + кнопка `COPY` перевода |
| **Settings** | `Settings.qml`, `SettingsKit_UI`, `SettingsAppearance_UI`, `SettingsMotion_UI`, `SettingsLockScreen_UI`, `SettingsScreenshot_UI`, `SettingsWidgets_UI`, `HalftonePattern`, `SScrollBar`, `WCard`, `WDock` | `scripts/settings_helper`, `scripts/widgets_helper` | C++20 `settings_helper --state` (~5 мс vs ~66 мс, 13×, Hyprland UNIX-сокет), `--hw` (~2 мс), `--scan-apps` (2 мс warm cache), `--save-file-stdin`/`--save-gh`; `widgets_helper` (~5 мс vs ~53 мс, 10.6×, нативный `/sys/class/power_supply` + `flock()`); ленивые `Loader` на оба пака виджетов и все 22 подкатегории (-90% RAM!), ленивый 3D/2D `Loader` и 1-из-10 мини-эмблем в `LockScreen`, release-only сохранение в `WDock`, статические модели `Preview`/`Screenshot` тумблеров, GPU `Translate` в `SettingsKit`/`Motion`/`Appearance`, контрастный акцент в светлой теме (`widgets_devices.py` сохранён до оптимизации `Widgets`) |
| **Shared** | `LiquidPillTrack_UX.qml`, `MangaEditChrome_UI.qml`, `WindowControls_UI.qml` | — (общие QML-примитивы) | `pragma ComponentBehavior: Bound` во всех 3 файлах; `LiquidPillTrack_UX`: ленивый `measureLoader` при `!equalWidth` (-50% `Text`), 0 клонирования `measuredX/W` в `equalWidth`, GPU `Translate` пилюли, `Theme.uiDur/animOk`; `MangaEditChrome_UI`: 9 предвычисленных точек halftone вместо 18 в ленивом `Loader`, единый `opacity` на `Crop-Brackets`, статичный цвет контура + GPU `opacity` (0 `Qt.alpha` на кадр), GPU `Translate` для `chromaSplit` и `sweepProg`, сброс анимаций в `perfMode`/скрытии; `WindowControls_UI`: ленивый `btnLoader` (0 узлов при скрытых кнопках), кэш цветов/радиусов/шрифта, `enabled: animOk` на всех `Behavior` |
| **Shortcuts** | `components/shortcuts/ShortcutsDock.qml`, `ShortcutsItem_UI.qml`, `ShortcutsFx_UX.qml`, `ShortcutsContextMenu_UI.qml` | `scripts/shortcuts_helper` | Прямой Hyprland UNIX-сокет (`clients` < 1 мс, `batch`), нативный `.desktop`-сканер с `mtime`-кэшем (< 1 мс warm, ~10 мс cold), атомарная запись `shortcuts.json` через `stdin`; нативный `Hyprland.dispatch` вместо `hyprctl`, отсутствие перезапуска `clients` на `activewindowv2`; O(1) кэш метаданных и иконок, ленивые `Loader` на тултип/фолбэк/контекстное меню/кнопку `+`/угловые скобки и все 4 FX-слоя (0 узлов в покое), GPU `Translate`/`Scale`/`Opacity` во всех 4 FX-анимациях |
| **StudentCompanion** | `services/StudentService.qml`, `StudentCompanion.qml` + 9 подкомпонентов (`Student*`) + 4 JS-библиотеки | `scripts/student_helper` | C++20 бэкенд: `--load-state` (3 мс vs 46 мс, 15×), `--scan-graph` (3–4 мс vs 50 мс, 12–16×), `--scan-flashcards-stdin` (3–4 мс vs 44 мс, 11–14×), `flock()` + атомарный JSON через `stdin` (устранены `E2BIG`), `(path, mtime, size)`-кэш Obsidian-заметок, встроенный SHA-1, прямой `wl-paste`; ленивые `Loader` на все 7 вкладок/формы/What-If-слайдеры/инспектор графа, VSync `FrameAnimation` + GPU-кэш сетки графа, 4 zero-VRAM уголка вместо полноэкранного `dndWedges` `Canvas`, 128-записный LRU-кэш LaTeX, 35 мс throttle What-If, контрастный акцент в светлой теме |
| **Studios** | `StudioShell.qml`, `StudioDock.qml`, `StudioDepCard.qml`, `StudioPlaceholderView.qml`, `DataGridView.qml`, `SchemaEditorView.qml`, `ArchiveStudioView.qml`, `DiagramEditorView.qml`, `FormulaEditorView.qml`, `LogicEditorView.qml`, `WidgetEditorView.qml`, `StudioButton_UX.qml`, `StudioSegmentedBar_UX.qml`, `StudioSlider_UX.qml`, `LogicEngine.js`, `WidgetQmlValidator.js`, `services/StudioRouter.qml` | `scripts/studio_data_helper`, `scripts/studio_render_helper`, `scripts/studio_archive_helper` | 3 нативных C++20 бэкенда (`--inspect` 1 мс, `--create-db-stdin` 4 мс, `--write-text-stdin` 4 мс, `--list-stdin` 5 мс, `--pack-stdin` 13 мс, `--add-entries-stdin`, `--preview-stdin`); починены иконки в `StudioRouter.qml`; iOS-пружинные UX-примитивы (`StudioButton_UX`, `StudioSegmentedBar_UX`, `StudioSlider_UX` строго в цветах `Theme`); `StudioShell` + `StudioRouter`: защита `activeDirty` (inline-бар), мульти-вкладки (`Ctrl+T/W/Tab`), глобальный Drag & Drop, командная палитра `Ctrl+K`, справка хоткеев `F1/?`; `LogicEditor`: переименование узлов, мини-осциллограф (Timing Diagram 32 такта), клик-удаление проводов, мультивыделение рамкой + `Ctrl+D`, `Fit`; `WidgetEditor`: Undo/Redo (`Ctrl+Z/Shift+Z`), порядок слоёв (`↑/↓`) + `Ctrl+D`, выравнивание (6 осей), 3 стартовых пресета, быстрый пикер 24 NerdFont-глифов; `SchemaEditor`: pan/zoom + FK авто-раскладка; `DataGrid`: `Ctrl+C` ячейки/строки (TSV), `Format JSON` + валидация, `Reset filters`; `FormulaEditor`: именованное избранное, поиск/фильтр и очистка истории; `DiagramEditor`: клик по ошибке → переход к строке, `Fit` по кнопке и дабл-клику; `ArchiveStudio`: добавление файлов в открытый `.zip`/`.7z` и Quick Look (`Space` / `\uf06e`) для текста/картинок |
| **Telemetry / Dashboard** | `Dashboard.qml`, `TelemetryArtbookShell_UI`, `TelemetryPageFlip_UX`, `TelemetryPolygonPanel_UI`, `TelemetryGraph_UI`, `TelemetryHeader_UI`, `TelemetryLeftWing_UI`, `TelemetryCenterWing_UI`, `TelemetryRightWing_UI` | `scripts/telemetry_helper` | Долгоживущий C++20 демон `--daemon` (0 спавнов на 1.5с тик, 2×`fast`+`quit` за ~19 мс; нативные `/proc/*`, `/sys/class/{hwmon,drm,power_supply}`, `statvfs`, `getifaddrs`, `std::partial_sort` top-3 RAM без `ps`/`df`/`ip`; прямая запись sysfs с `pkexec`-фолбэком для `set-profile`/`set-charge-limit`/`set-fan`); ленивые `Loader` на Artbook/Console/страницы/тень/уголки/штамп/пробник/хром; убран 600мс поллинг `devx-ui.json`, 19 дублирующих `Shortcut`, пересоздание делегатов в 5 сетках/top-3/16 полосах CPU; 0-GC кольцевые буферы графиков + `historyRev`; VSync `FrameAnimation` турбины и фикс радиан→градусы в `CYBER-IRIS`; единый `Shape` панели (убран двойной сдвиг тени); GPU `Canvas` сетки в `archive` и однопроходные сетки графиков; контрастный акцент в светлой теме |
| **VaultLab** | `VaultLabOverlay.qml`, `VaultForgeTab_UI`, `VaultEntriesTab_UI`, `VaultToolsTab_UI` | `scripts/vault_helper` | Криптостойкий C++20 генератор (`getrandom()` + OpenSSL `-lcrypto` + `explicit_bzero`, 0 секретов в `argv`): пароли/Diceware/слоги/hex/base64url/UUIDv4/v7/nanoid/API/PIN/×6 batch, SSH Ed25519/RSA в `0700` tmpdir со шреддингом, нативный WireGuard X25519 (`EVP_PKEY_X25519`), нативный RFC 6238 TOTP, `--copy-secret-stdin` (`wl-copy --sensitive` + TTL SHA-256 автоочистка), `--autotype-stdin` (`wtype -`), KeePassXC (`secret-tool` + `keepassxc-cli`), локальный аудит + HIBP k-Anonymity (5-char SHA-1), QR-матрица (`qrencode`); 3 ленивые вкладки с GPU `Translate` iOS-капсулой, race-proof `pendingAction` `LazyLoader` + `onStarted` stdin + `focusedInput` + послойный `Esc`, `devx-vaultlab` в `quickshell-blur`, `SUPER+I` |
| **Wallpaper** | `WallpaperPicker.qml`, `WallpaperCdDeck_UX`, `WallpaperHeader_UI`, `WallpaperCarousel_UX`, `WallpaperGridPane_UI`, `WallpaperHeroPane_UI` | `scripts/wall_helper` | C++20 `--scan` (обе папки за 1 вызов, MD5+`devx-wall-meta-v2.json` кэш с предвычисленным CIELAB — ~3 мс warm vs ~1.06 с Python, >350×), `--save-json-stdin` (`flock()` + атомарный `rename()`, < 1 мс), `--trash`, `--copy-text-stdin` (double-fork `wl-copy`), `--crop`; фикс `WlrKeyboardFocus.Exclusive : None` + `devx-wallpaper-picker`; ленивый `Loader` содержимого (0 FBO/GPU в простое); фикс `ShaderEffect: Texture t2` (`layer.enabled` на всех `source` и `maskSource`) + 1 общая FBO-маска `miniSharedMask` на 5 мини-дисков; GPU `Translate` на диске/обложке/блике/орбите; 1 `Canvas` на корешке вместо ~80 `Rectangle`; починен двусторонний биндинг поиска (`onTextEdited` + 60 мс debounce); O(1) `_wsByPath`, квадрат дистанции CIELAB без `Math.sqrt`, VSync `FrameAnimation` карусели, контрастный акцент в светлой теме |
| **Widgets** | `DesktopWidgets.qml`, `CustomWidgetRenderer.qml`, `MaterialYou/*` (6 файлов), `OneUI/*` (22 файла) | `scripts/widgets_helper` (расширен) | Расширен нативный C++20 `widgets_helper`: единый `sys` с батареей/RAM/диском/хостом, `--list-images` (~2 мс), `--weather` (общий 15-мин кэш, ~4 мс warm), `--music` (`playerctl` без `sh -c`, ~15 мс), `--lyrics` (нативный `.lrc` + FLAC VORBIS_COMMENT), `--github` (общий 15-мин кэш), `--cpu-gpu` (нативный `/proc/stat` + `/sys/class/drm`, ~126 мс с 120 мс дельтой); дедупликация 30 `Component` в единый реестр `DesktopWidgets`, ленивые `Loader` на `editWin`/`addRemWin`/`photoPickerWin` и на все варианты внутри Pack-виджетов (-85% QML-узлов); `GridView` (`reuseItems: true`, `sourceSize: 160x160`); замена 100/182/25 `Rectangle` на единые `Canvas.Cooperative` (`M3Battery`, `GitHub` heatmap, `BatteryPack`); 5-строчное окно лирики с O(log N) бинпоиском и GPU `Translate`; `Image` + `MultiEffect` вместо `Canvas.loadImage` в `PhotoWidget`; VSync `FrameAnimation` в `GamesPack` (Dino); 15с таймеры на всех минутных часах и 0 фоновых таймеров в `previewMode`; починены все `MultiEffect` `layer.enabled` и контраст акцента в светлой теме |
| **YouTube / DENPA** | `YouTubeOverlay.qml`, `DenpaCard.qml`, `DenpaChip.qml`, `DenpaExtensions.qml`, `DenpaKey.qml`, `DenpaReader.qml`, `DenpaTxt.qml`, `YouTubeKeybindsModal_UI.qml`, `YouTubePlayerCard_UX.qml`, `YouTubeSidebar_UI.qml` | `scripts/denpa_helper` | Нативный C++20 `denpa_helper` (`libcurl` HTTP/GraphQL/multipart APK + прямой POSIX `AF_UNIX` MPV IPC + долгоживущий `--mpv-daemon`, `pipe2(O_CLOEXEC)`/`setpgid`/`poll` для `yt-dlp`/`mpv`, `flock()` + атомарный `rename()`, дисковый TTL-кэш, `save-state-stdin`; `mpv-status` ~10 мс vs ~100 мс Python, 10×); 0 спавнов процессов на 1с опрос и скраббинг MPV (`mpvDaemonProc` + 50 мс throttle в `PlayerCard`); замена 5 одновременных `1280×770` `Canvas` на 1 `Rectangle` + GPU-градиенты (modes 0/2) + 1 ленивый `Canvas.Cooperative` (modes 1/3/4); 10 лёгких GPU-лепестков вместо 14 `Shape`; ленивые `Loader` на `MangaEditChrome_UI`, `Sidebar`, `Extensions`, `Reader`, `PlayerCard`, `KeybindsModal`, режимы чтения (`Single`/`Double`/`Strip`), `Info`/`ChapterMenu`, `APK Input`, chibi/Shape/`thumbAlt` в `DenpaCard`; устранено клонирование `ratioByUrl`/`wideByUrl`/`retryCountByUrl` в `DenpaReader`; статические подвкладки + 60 мс debounce поиска в `DenpaExtensions`; `reuseItems: true` + `pixelAligned: true` + `sourceSize` cap на всех списках; фикс `PanelWindow.visible` без binding loops и контрастный акцент в светлой теме |

### 13.3 Архив устаревших файлов (`quickshell/.config/quickshell/History/`)

Старые Python-скрипты, полностью заменённые нативными C++20 бинарниками и более не имеющие активных ссылок в QML/Hyprland, перенесены в `quickshell/.config/quickshell/History/` (сохраняются для справки контрактов):
- `History/scripts/`: `agent_helper.py`, `audio_cards_helper.py`, `blueteeth_helper.py`, `device_bridge_helper.py`, `devports_helper.py`, `dropshelf_helper.py`, `file_manager.py`, `hardware_helper.py`, `lyrics_reader.py`, `network_helper.py`, `power_status.py`, `screentools_helper.py`, `settings_manager.py`, `student_companion.py`, `studio_archive.py`, `studio_data.py`, `studio_render.py`, `wall_analyzer.py`, `widgets_devices.py`, `yt_helper.py`.
- `History/components/Clipboard/`: `clip_daemon.py` (автозапуск в `hypr/.config/hypr/hyprland.lua` переведён на нативный `clip_daemon --watch`).
- **Оставлен активным:** `components/Clipboard/ocr_helper.py` — используется бинарником `ocr_helper` как фолбэк для Python ML-библиотек LaTeX (`rapid_latex_ocr` / `pix2tex`).

### 13.4 Дорожная карта (Next Steps / Roadmap)

1. **Оставшиеся QML-компоненты на оптимизацию (60–144 FPS + при необходимости C++20):**
   `LockScreen` (13 активных файлов + `lyrics_sync.py`), а также фоновый аудит `services/*` (`SystemState`, `StatsService`, `Config`). (`island` — все 32 файла завершены в Фазе 1, полностью на `island_helper` + `telemetry_helper` + `music_fast_helper`, без `sh`/`python3`.)
2. **Оставшиеся активные Python-скрипты в `scripts/`:**
   `astro_fetch.py`, `studio_peek.py`, `archive_safety.py`, `music_backend.py` (разгружен до `--daemon`/LRCLIB/export). Мёртвые `ui.py`, `bridge.py`, `emoji.py`, `ui_style.json`, `LockScreen.qml`, `SessionLock_Core.qml` удалены; `studio_archive.py` перенесён в `History/scripts/` после перевода `EditorService.qml` на `studio_archive_helper`.
3. **Централизация Style Engine и Git-гигиена:** убрать оставшиеся дубли чтения `devx-ui.json` в единый синглтон `Theme`, вывести 6 tracked runtime/PII файлов (`config/{editor,student,studio}_state.json`, `github_user.txt`, `reminders.json`, `widgets.json`) и ~170 МБ `.mp4` из git.
4. **Обслуживание окружения:** пересборка `noctalia-qs` под текущую системную версию Qt `6.12.1` (устранит стартовое предупреждение о сборке против Qt `6.11.2`).

---

## 14. Design Language & Visual Style (DevX Aesthetic)

Единый визуальный стандарт для всех текущих и новых модулей DevX-Desk:

1. **Концепция стиля:** **Soft Editorial Manga × TikTok-Edit × Modern Arch / Neovim TUI** — тёмно-ориентированная палитра в духе **Catppuccin Mocha / Tokyo Night** с полной живой адаптацией к светлой теме и 12 OS-пресетам через `~/.config/quickshell/devx-ui.json`.
2. **Цветовая система и контраст (WCAG AA+):**
   - Единственный источник правды — синглтон `Theme` (`uiBg`, `uiCard`, `uiElevated`, `uiText`, `uiTextDim`, `uiAccent`, `uiOnAccent`, `uiBorder`, `uiBorderActive`, `uiDanger`, `uiSuccess`, `uiWarning`, `uiInfo`).
   - В светлой теме (`!isDark`) пастельные/светлые акценты (`hslLightness > 0.48`) **обязательно затемняются** до `l = 0.40` (включая пресет `system`), чтобы акцентный текст, иконки и бейджи оставались высококонтрастными.
   - Порог расчёта контрастного текста `onColor(c)` на цветных кнопках: `0.56`.
3. **Типографика и чёткость рендера:**
   - Заголовки и UI-текст: `Theme.uiFontDisplay` (адаптивный шрифт активного OS-пресета).
   - Телеметрия, бейджи, коды, хоткеи, журнальные штампы: `JetBrainsMono Nerd Font` (`Theme.uiFontMono`).
   - **Правило чёткости:** строго `Text.QtRendering` (Distance Field) и `textFormat: Text.PlainText`; **`Text.NativeRendering` запрещён** в масштабируемых (`fitScale`) и анимируемых окнах; `layer.enabled` на контейнерах с текстом включается только на время коротких анимаций открытия/закрытия и выключается в покое.
4. **Фирменные визуальные элементы (Manga × Edit DNA):**
   - Общий слой `Shared/MangaEditChrome_UI.qml`: верхний/нижний RGB-лучи (`#ff2a6d` / `uiAccent` / `#05d9e8`), угловые кроп-брекеты видоискателя, 9-точечный GPU halftone-уголок без `Canvas`, штамп `DEVX // <MODULE>`, одноразовый Katana-срез и RGB Chromatic Split на открытии/действии.
   - Тактильная геометрия: скругления через `Theme.uiRad(...)` / `Theme.uiRadOuter`, тонкие `1px` контуры `uiBorder`, деликатные бумажные тени `+2px` в Manga-стиле, мягкие тинт-подложки `Qt.alpha(accent, 0.14–0.20)` вместо тяжёлого блюра.
   - Единые кнопки управления окном `Shared/WindowControls_UI.qml` слева (красный / жёлтый / зелёный в манга-стиле с глобальным списком исключений `hiddenWindowControlsClasses`).
5. **Инженерные правила UI-производительности:**
   - **60–144 FPS** на Wayland/Hyprland и **0% idle CPU/VRAM** при закрытых оверлеях.
   - Ленивые `Loader` / `LazyLoader` для вкладок, попапов, 3D-сцен, полноэкранных оверлеев и декоративных эффектов.
   - GPU `transform: Translate` / `Scale` / `Opacity` вместо анимации `x` / `y` / `Layout.preferredWidth`.
   - Нативные C++20 хелперы (`~/.config/quickshell/scripts/`) вместо спавна Python/Bash на частые действия; устаревшие Python-скрипты без активных ссылок архивируются в `quickshell/.config/quickshell/History/`.
   - `perfMode` / `reduceMotion` мгновенно отключают все декоративные эффекты, бесконечные анимации и переводят поверхности в `solid`.
   - `MultiEffect` с `maskSource` всегда гардится по `maskEnabled: <mask>.layer.enabled` и `maskSource: <mask>.layer.enabled ? <mask> : null`, чтобы исключить `ShaderEffect: Texture t2 is not assigned a valid texture provider`.
