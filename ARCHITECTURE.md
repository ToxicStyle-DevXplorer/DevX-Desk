# DevX-Desk — Архитектура системы

> **Дата среза:** `2026-12-24` | **Ветка / HEAD:** `main` / `988d72a` | **Покрытие:** 30/30 папок `components/`, 11/11 `services/`, 25/25 `quickshell/.config/quickshell/scripts/*.py`, 8/8 `scripts/`, `theme/`, `pam/`, `hypr/`, `install.sh`, `.gitignore`, `kitty/`.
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
| Бэкенды | `Python 3.14.10` (stdlib + `pillow`, `mutagen`, `PyGObject`/`dbus`) |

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

### Синглтон `quickshell/.config/quickshell/theme/Theme.qml` (360L + `theme/qmldir`)

- **Слой 1 (Matugen, `config/colors.json`):** 9 цветовых свойств (`bgBase`, `bgCard`, `bgElevated`, `borderDefault`, `borderActive`, `textPrimary`, `textSecondary`, `accentPrimary`, `matrixOff`) с `ColorAnimation { duration: 260 }` и `FileView` (`watchChanges: true`, `reloadDebounce` `60ms`).
- **Слой 2 (`devx-ui.json`):** 26 `ui*` свойств настройки стиля и анимаций (`watchChanges: true`, `uiCfgDebounce` `40ms`).
- **12 пресетов `_stylePresets` (`:71-108`):** `system`, `oneui`, `material`, `coloros`, `hyperos`, `ios`, `nothing`, `fluent`, `macos`, `gnome`, `kde`, `lite`. *(13-й пресет `tui` существует только локально в `StudentCompanion.qml:117-120`.)*
- **13 профилей анимации `_animProfiles` (`:110-124`):** `manga`, `oneui`, `m3`, `coloros`, `hyperos`, `ios`, `fluent`, `macos`, `gnome`, `kde`, `playful`, `minimal`, `off`.
- **Light/Dark/Auto и контраст:** `hourSyncTimer` (`60000ms`, активен только при `uiColorMode === "auto"`). Светлота `uiAccent` (`:160-170`) зажимается в Light Mode (`l > 0.68 → 0.50` для `system`, `l > 0.62 → 0.46` для остальных) и Dark Mode (`l < 0.35 → 0.58`); при `uiDynamicColor` строятся HSL-поверхности от `_uiBaseAccent`.
- **Семантика и хелперы:** `uiDanger`, `uiDangerSolid`, `uiSuccess`, `uiSuccessSolid`, `uiWarning`, `uiWarningSolid`, `uiInfo`, `uiRad(base)`, `uiDur(ms)`, `isWindowControlsHidden(winClass, winTitle)`.
- **Шрифты и общие примитивы:** `JetBrainsMono Nerd Font` (основной/моно), бандл `Doto` / `SpaceGrotesk` / `SpaceMono` (`font/`), `Shared/` (`MangaEditChrome_UI.qml`, `WindowControls_UI.qml`, `LiquidPillTrack_UX.qml`), `Settings/SettingsKit_UI.qml`, `Settings/HalftonePattern.qml`, `Settings/SScrollBar.qml`.
- **Архитектурный долг темизации:** поверх `Theme.qml` обнаружено **16 локальных дубликатов** движка `devx-ui.json` (разошлись пороги Light Mode, отсутствуют `manga`/`tui`, нет debounce на `FileView`). Без дубля живут: `CodeEditor`, `Studios`, `Widgets`, `Shared`, `shortcuts` и все 7 новых утилит.

### Покрытие Hyprland `quickshell-blur` (`hypr/.config/hypr/hyprland.lua:295-300`)

```lua
match = { namespace = "^(quickshell-launcher|quickshell-clipboard|devx-filemanager|devx-codeeditor|devx-studio|devx-studio-dock|devx-settings|devx-youtube|devx-blueteeth|devx-student-companion|devx-power-console|devx-network|devx-audiomixer|devx-screentools|devx-devports|devx-hardwarelab|devx-agentdrawer|devx-devicebridge)$" }
```

| Категория | Namespace / окна |
|---|---|
| **С блюром (18)** | `quickshell-launcher`, `quickshell-clipboard`, `devx-filemanager`, `devx-codeeditor`, `devx-studio`, `devx-studio-dock`, `devx-settings`, `devx-youtube`, `devx-blueteeth`, `devx-student-companion`, `devx-power-console`, `devx-network`, `devx-audiomixer`, `devx-screentools`, `devx-devports`, `devx-hardwarelab`, `devx-agentdrawer`, `devx-devicebridge` |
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
| `BatteryService.qml` | 192 | 19 | `hwOsdRequested(...)` | — | `400ms`, `1500ms`, `batPollTimer` (`5s` при `hasBattery`) | 2 `FileView` (`capacity`, `status`), 2 `Process` | Батарея, профили, порог заряда. **HIGH:** `$BAT_F`/`$CONS_F` в `pkexec sh -c`, нет `mkdir -p "$HOME/.cache"`. |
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

## 6. Полный реестр всех 30 компонентов (`components/*`)

| Компонент | Папка / главные файлы (кол-во, `qmldir`) | Загрузка | IPC target & функции | Хоткей / триггер | Внешние зависимости | Персистентность |
|---|---|---|---|---|---|---|
| **AgentDrawer** | `components/AgentDrawer/` (`AgentDrawerOverlay.qml`, 2, `qmldir`) | `LazyLoader` (без unload) | `agentdrawer`: `toggle`, `open`, `close` | `SUPER+grave` | `agent_helper.py`, `git`, `wl-copy`, CLI (`DEVX_AGENT_CMD`) | `~/.config/quickshell/devx-agent.json` |
| **AudioMixer** | `components/AudioMixer/` (`AudioMixerOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `audiomixer`: `toggle`, `open`, `close` | `SUPER+SHIFT+A` | `Pipewire`, `audio_cards_helper.py`, `pactl`, `wpctl` | — |
| **Bar** | `components/Bar/` (`Bar.qml`, `BarUp_UI.qml`, `BarDown_UI.qml`, 3) | Eager | `bar`: `reloadStyle` | `SUPER+F` (`devx toggleBar`) | `Hyprland`, `wl-paste`/`wl-copy`, история клипборда | читает `devx-ui.json`, `history.json` |
| **Blueteeth** | `components/Blueteeth/` (`Blueteeth.qml`, 1) | `LazyLoader` (`550ms`) | `blueteeth`: `toggle`, `open`, `close` | `SUPER+B` | `blueteeth_helper.py`, `bluetoothctl`, `pactl`, `wpctl`, `rfkill` | читает `devx-ui.json` |
| **Clipboard** | `components/Clipboard/` (`ClipboardHistory.qml`, `clip_daemon.py`, `ocr_helper.py`, 9) | Standalone (`Qt.quit()`) | — | `SUPER+V` | `wl-paste`, `wl-copy`, `tesseract` | `clipboard_state.json`, `~/.local/share/quickshell/clipboard/history.json` |
| **CodeEditor** | `components/CodeEditor/` (`CodeEditorOverlay.qml`, `EditorCanvas.qml`, `SyntaxHighlighterBridge_UX.qml`, 7, `qmldir`) | Eager `Loader` | `editor` (`EditorService`): `toggle`, `open`, `openAt`, `cycleSize`, `setMode`, `close` | `SUPER+N`, `SUPER+SHIFT+N`, `qedit` | `org.kde.syntaxhighlighting`, `pkexec`, `studio_archive.py` | `config/editor_state.json` |
| **ControlCenter** | `components/ControlCenter/` (`ControlCenter.qml`, 8 `Cc*_UI/_UX.qml`, 9) | Eager | `cc`: `reloadStyle` | `SUPER+A` (`devx toggleCc`) | `Audio`/`Battery`/`Network`/`Notif`/`Stats` сервисы, `wl-paste` | читает `devx-ui.json` |
| **DevPorts** | `components/DevPorts/` (`DevPortsOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `devports`: `toggle`, `open`, `close` | `SUPER+SHIFT+T` | `devports_helper.py`, `ss`, `docker`, `systemctl`, `journalctl`, `xdg-open` | — |
| **DeviceBridge** | `components/DeviceBridge/` (`DeviceBridgeOverlay.qml`, 2, `qmldir`) | `LazyLoader` (`550ms`) | `devicebridge`: `toggle`, `open`, `close` | `SUPER+SHIFT+P` | `device_bridge_helper.py`, `kdeconnect-cli`, `localsend`, `scrcpy`, `adb`, `upower`, `bluetoothctl` | — |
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
| **Screenshot** | `components/Screenshot/` (`ScreenshotOverlay.qml`, 4 `Screenshot*_UI/_UX.qml`, 5) | Standalone (`screenshot.qml`) | — | `SUPER+SHIFT+S` (`devx-screenshot.sh`) | `grim`, `slurp`, `wl-copy`, `tesseract`, `swappy`, `notify-send`, `screenshot_action.py` | `screenshot.json`, `/tmp/devx-shot-*` |
| **Settings** | `components/Settings/` (`Settings.qml`, 5 вкладок, `SettingsKit_UI.qml`, 11) | Eager | `settings` (`shell.qml:204`): `toggle`, `power`, `powerAction`, `setStyle`, `tab`, `perf` | `SUPER+S` | `settings_manager.py`, `widgets_devices.py`, `hyprctl`, `lock.qml` | `devx-ui.json`, `screenshot.json`, `github_user.txt`, `shortcuts.json` |
| **Shared** | `components/Shared/` (`MangaEditChrome_UI.qml`, `WindowControls_UI.qml`, `LiquidPillTrack_UX.qml`, 3) | Библиотека | — | импорт | `Theme` | — |
| **StudentCompanion** | `components/StudentCompanion/` (`StudentCompanion.qml`, 6 вкладок + 4 `.js`, 15, `qmldir`) | Lazy `Loader` (`550ms`) | `student` (`StudentService`): `toggle`, `open`, `openTab`, `close`, `status`, `reload` | `SUPER+D` | `student_companion.py`, `wl-paste`, `zenity`, `Obsidian`, `NotifService` | `config/student_state.json`, Obsidian Vault |
| **Studios** | `components/Studios/` (`StudioShell.qml`, `StudioDock.qml`, 7 студий, 2 `.js`, 14, `qmldir`) | Eager frame + lazy body | `studio` (`StudioRouter`): `open`, `openWith`, `toggle`, `toggleDock`, `cycleSize`, `close` | `SUPER+ALT+B`, `SUPER+SHIFT+B`, `qstudio` | `studio_data.py`, `studio_archive.py`, `archive_safety.py`, `studio_render.py`, `studio_peek.py`, `typst`/`mmdc`/`dot`/`plantuml`/`latex`/`7z`/`unrar`/`zstd` | `config/studio_state.json`, `config/formula_library.json`, `widgets.json`, `~/.cache/devx-studio/` |
| **Telemetry** | `components/Telemetry/` (`Dashboard.qml`, 8 `Telemetry*_UI/_UX.qml`, 9) | Lazy `Loader` (`450ms`) | — (через `devx toggleDash`) | `CTRL+SHIFT+grave` | `StatsService`, `BatteryService`, `SystemState` | читает `devx-ui.json` |
| **Wallpaper** | `components/Wallpaper/` (`WallpaperPicker.qml`, 5 `Wallpaper*_UI/_UX.qml`, 6) | Lazy `Loader` (`450ms`) | — (через `devx toggleWall`) | `SUPER+W` | `devx-wall`, `wall_analyzer.py`, `matugen`, `mpvpaper`/`awww`/`swww`/`swaybg`/`hyprpaper` | `~/.cache/devx-current-wall`, `~/.cache/devx-wall-{index,ws}.json` |
| **Widgets** | `components/Widgets/` (`DesktopWidgets.qml`, `CustomWidgetRenderer.qml`, 6 `MaterialYou/`, 22 `OneUI/`, 31) | Eager (`WlrLayer.Bottom`) | `widgets`: `reload`, `toggleEdit` | `StudioDock`, `Settings` | `widgets_devices.py`, `lyrics_reader.py`, `astro_fetch.py`, `playerctl`, `nvidia-smi`, Open-Meteo, GitHub API, NASA | `widgets.json`, `reminders.json`, `screentime.json`, `/tmp/devx_{gh,weather}*` |
| **YouTube** | `components/YouTube/` (`YouTubeOverlay.qml`, `DenpaReader.qml`, `DenpaExtensions.qml`, 10) | Lazy `Loader` (`550ms`) | `youtube`: `toggle`, `open`, `close` | `SUPER+Y` | `yt_helper.py`, `yt-dlp`, `mpv`, `QtMultimedia`, Suwayomi, Jellyfin | `denpa-state.json`, `denpa-anime.json`, `denpa-jellyfin.json`, `~/.local/state/devx-denpa/` |
| **island** | `components/island/` (`MainIsland.qml`, 6 подпапок `Devx`/`Media`/`Network`/`Pomo`/`System`/`Weather`, 32) | Eager | `island`: `toggle`, `open`, `wake`, `setAutoHide`, `next`, `prev`, `action`, `close` | `SUPER+I`, `SUPER+ALT+*` | `playerctl`, `cava`, `wpctl`, `nmcli`, `ip`, `git`, `gh`, `checkupdates`, `/proc/*` | `island.json`, `~/.cache/devx-{clock,pomo,weather}.json` |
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

---

## 7. Сводная матрица хоткеев и раскладок

### Все 22 `IpcHandler`-таргета Quickshell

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

### 8.2 Python-бэкенды Quickshell (`quickshell/.config/quickshell/scripts/`, 25 файлов, все `0o755` + 4 скрипта в `components/`)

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
| `config/editor_state.json` | tracked | `EditorService`, `AppLauncher` | `stylePreset`, `syntaxTheme`, `fontFamily`, `sizeMode`: `str`, `fontSize`/`tabWidth`: `int`, `wordWrap`: `bool`, `recentFiles`: `list` | **HIGH:** 16 личных путей `/home/noname`. |
| `config/student_state.json` | tracked | `StudentService`, `student_companion.py` | `schemaVersion`: `int`, `config`, `draftsBySubject`, `flashcardStats`, `gradesData`, `graphSettings`: `dict`, `schedule`, `tasks`, `homeworkList`, `customFlashcards`: `list` | **HIGH:** личное расписание/ФИО/оценки. |
| `config/studio_state.json` | tracked | `StudioRouter`, `AppLauncher` | `sizeMode`: `str`, `recentByStudio`: `dict` | **HIGH:** личные пути `/home/noname`. |
| `denpa-anime.example.json` | tracked | документация | `{"<anime_id>": [{"title": str, "sub": str, "dub": str}]}` | Эталон (`yt_helper.py` поддерживает `url`). |
| `denpa-anime.json` | tracked | `yt_helper.py`, `YouTubeOverlay` | словарь источников (без значений) | Нет в `.gitignore`. |
| `denpa-jellyfin.json` | tracked | `yt_helper.py` | `url`: `str`, `apiKey`: `str` *(значения скрыты)* | **CRITICAL:** секреты tracked в git! |
| `devx-power.json` | ignored | `PowerMenu` | `idleEnabled`, `respectInhibit`, `adaptiveIdle`, `keepAwake`, `trigger*Enabled`: `bool`, `*Sec`/`night*`/`confirmSec`/`wifiStopMinutes`/`torrentHoldSec`/`batteryThresholdPct`: `int`, `cmd*`: `str`, `watchedProcesses`: `list` | Сохраняется OTA `PRESERVE`. |
| `devx-ui.json` | tracked | `Theme` + 16 дублей ← `Settings.qml:1815` | 58 ключей (`stylePreset`, `lockStyle`, `colorMode`, `accentMode`, `animProfile`, `dock*`, legacy `idle*`/`sched*`, `hiddenWindowControlsClasses`) | Неатомарная запись через `>`. |
| `filemanager_state.json` | ignored | `FileManager` | `currentPath`, `sortBy`: `str`, `showHidden`, `gridView`: `bool`, `activeTabIndex`: `int`, `tabs`: `list` | Runtime state. |
| `github_user.txt` | tracked | `Settings`, `GitHubPackWidget` | однострочный handle *(значение скрыто)* | **MEDIUM:** указан в `.gitignore`, но `tracked`! |
| `island.json` | tracked | `Config.qml` | `devx`, `weather`, `network`, `system`: `dict` | Слабый дефолтный пароль hotspot. |
| `music_state.json` | ignored | `MusicPlayer` | `musicDirs`, `recentPaths`: `list`, `cava*`, `lyric*`, `volume`, `playbackSpeed`, `favoritesMap`, `playlists`, `trackOffsets`, `trackSources`, `lastTrackPath` | `theaterMode` не сохраняется. |
| `reminders.json` | tracked | `widgets_devices.py` | `list` | **MEDIUM:** указан в `.gitignore`, но `tracked`! |
| `screenshot.json` | tracked | `devx-screenshot.sh`, `ScreenshotOverlay`, `SettingsScreenshot_UI` | `defaultMode`, `dockPosition`: `str`, `backdropDim`: `float`, 12 `bool` флагов | Неатомарная запись. |
| `screentime.json` | ignored | `widgets_devices.py` | `date`: `str`, `last_ts`: `float`, `apps`: `dict` | Переписывается 10 800 раз/сутки. |
| `shortcuts.json` | tracked | `ShortcutsDock`, `Settings` | `pinned`: `list[7]` | Пропущен в OTA `PRESERVE`. |
| `ui_style.json` | tracked | **0 ссылок** | 13 legacy-ключей | Мёртвый файл. |
| `widgets.json` | tracked | `widgets_devices.py`, `WidgetEditorView` | `editMode`: `bool`, `widgets`: `list[10]` | Неатомарная запись, личная раскладка. |

---

## 9. Матрица системных зависимостей (Arch Linux)

### Обязательные и устанавливаемые `install.sh` пакеты (`pacman` / AUR)

| Группа / пакет | Канал | Потребители в DevX-Desk |
|---|---|---|
| `hyprland`, `hypridle`, `hyprsunset`, `hyprpicker`, `hyprpolkitagent`, `polkit-gnome`, `xdg-desktop-portal*`, `upower`, `xdg-user-dirs` | `pacman` | Сессия, `lock.qml`, `ScreenTools`, `PowerMenu`, `BatteryService`, `HardwareLab` |
| `quickshell` / `quickshell-git` (установлен `noctalia-qs`), `qt6-5compat`, `qt6-declarative`, `qt6-imageformats`, `qt6-multimedia*`, `qt6-svg`, `qt6-wayland` | `pacman`/AUR | Вся оболочка, `YouTube` `MediaPlayer`, `MultiEffect`, Wayland layer-shell |
| `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `power-profiles-daemon` | `pacman` | `AudioService`, `AudioMixer`, `Network`, `Blueteeth`, `BatteryService`, `ControlCenter` |
| `python`, `python-pillow`, `python-mutagen`, `python-gobject`, `python-dbus`, `jq`, `socat`, `curl`, `git` | `pacman` | Все 25 `scripts/*.py`, `music_backend.py` (MPRIS2), `wall_analyzer.py`, `DevxFilter` |
| `kitty`, `fastfetch`, `fuzzel`, `btop`, `cava`, `dolphin`, `yazi`, `mpv`, `yt-dlp`, `ffmpeg`, `playerctl`, `brightnessctl`, `libnotify`, `trash-cli` | `pacman` | Бинды, `Player`, `YouTube`, `LockScreen`, `island`, `FileManager`, `Fastfetch` |
| `grim`, `slurp`, `wl-clipboard`, `cliphist`, `swappy`, `imagemagick`, `tesseract`, `tesseract-data-eng`, `tesseract-data-rus` | `pacman` | `Screenshot`, `ScreenTools`, `Clipboard`, `Fastfetch`, `wall_analyzer.py` |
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
| 1 | `denpa-jellyfin.json` | `quickshell/.config/quickshell/denpa-jellyfin.json:1-4` | Tracked в git с непустыми `url` и `apiKey` (нет в `.gitignore`) — компрометация ключа. |
| 2 | `CodeEditor` | `quickshell/.config/quickshell/components/CodeEditor/CodeEditorOverlay.qml:53,508,534` | `archiveSyncTab: nuёll` (кириллическая `ё` `U+0451`) + обращение к `.archiveContext` без `archiveSyncPromptOpen` → `ReferenceError` + `TypeError` на старте. |
| 3 | `FileManager` | `quickshell/.config/quickshell/components/FileManager/FileManagerBottomBar_UI.qml:18,20,36-47` | `bottomBarRoot.visible: host.actionMode !== ""` навсегда скрывает все ошибки/тосты (`visible: host.actionMode === ""`). |
| 4 | `FileManager` | `quickshell/.config/quickshell/components/FileManager/FileManagerTopBar_UI.qml:831-835,869` | `Delete` в поле поиска запускает Trash, а `Enter` подтверждает — случайное удаление файла. |
| 5 | `ArchiveStudio` | `ArchiveStudioView.qml:223,234-236,244,261-263`, `EditorService.qml:542-550`, `studio_archive.py:143,191,299,421`, `archive_safety.py:226,255,277,293` | Пароли архивов передаются в plaintext `argv` (и `-p{pwd}` в `7z`/`unrar`) — утечка в `/proc/<pid>/cmdline`. |
| 6 | `ArchiveStudio` | `ArchiveStudioView.qml:348-354`, `EditorService.qml:539-553`, `studio_archive.py:263-282` | `--update-entry` на шифрованном `.zip` молча снимает шифрование и оставляет `flag_bits & 0x1` (порча архива). |
| 7 | `FormulaEditor` | `quickshell/.config/quickshell/scripts/studio_render.py:366-369` | `latex` запускается без `-no-shell-escape` и `openin_any=p`/`openout_any=p` (автозапуск через `350ms` на `.tex`). |
| 8 | `LogicEditor` | `quickshell/.config/quickshell/components/Studios/LogicEngine.js:155-195,261-317` | Переоценка edge-triggered FF на всех 64 итерациях — shoot-through регистров и ложная осцилляция `DFF QN→D`. |
| 9 | `WidgetEditor`/`Widgets` | `quickshell/.config/quickshell/components/Widgets/CustomWidgetRenderer.qml:191-219` | Открытие `.widget.json` в превью немедленно запускает произвольные `el.cmdArgs` (`triggeredOnStart: true`) — RCE. |
| 10 | `WidgetEditor`/`Widgets` | `WidgetQmlValidator.js:12-89`, `CustomWidgetRenderer.qml:281-286` | Нет security allowlist в валидаторе (разрешает `Process`/`FileView`/`execDetached`) и валидатор не вызывается при загрузке `custom_qml`. |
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
  - `BatteryService.qml:64,70,87-88` — интерполяция `$BAT_F`/`$CONS_F` в `pkexec sh -c`, нет `mkdir -p "$HOME/.cache"`.
  - `studio_render.py:234-239` — PlantUML без `-DPLANTUML_SECURITY_PROFILE=SANDBOX`.
  - `studio_archive.py:117,403`, `archive_safety.py:179-210,274-302` — GNU `tar` без `--force-local`, `--dereference`, `filter="data"`, `tar.zst` hardlinks, `unrar` без проверки симлинков.
  - `studio_data.py:405,696-728`, `DataGridView.qml:404,660` — сырая DDL-интерполяция и неэкранированный `"` в SQL.
  - `GitHubPackWidget.qml:55` — path traversal + URL injection в `/tmp/devx_gh_{u}.json` + 4× шторм на символ в Settings; `M3WeatherPackWidget.qml:70` & `OneUI/WeatherPackWidget.qml:80` — plaintext `http://ip-api.com`.
  - Tracked PII / личные пути: `config/student_state.json`, `config/editor_state.json`, `config/studio_state.json`, `fastfetch/.config/fastfetch/config.jsonc:5`, 7 ФИО преподавателей в `StudentService.qml:24-43` и `student_companion.py:59-78`.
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

- **P0 (Безопасность и падения, немедленно):** убрать `denpa-jellyfin.json` из git + перевыпустить ключ; исправить `nuёll` в `CodeEditorOverlay.qml:53,534`; исправить `FileManagerBottomBar_UI.qml:18` и `Delete` в `FileManagerTopBar_UI.qml:831`; исправить `LogoPicker.qml:805`/`LogoTopBar_UI.qml:213`; исправить `BatteryCirclesWidget.qml:27` и `M3WeatherPackWidget.qml:482`; закрыть shell-инъекции (`Settings.qml:1902`, `AppLauncher.qml`, `LogoPicker.qml`), `latex -no-shell-escape`, `plantuml SANDBOX`, `tar --force-local`, `.widget.json` автозапуск `cmdArgs`, `WidgetQmlValidator` allowlist и `../../../theme`; убрать пароли архивов и `api_key` из `argv`; запретить `--update-entry` на шифрованных `.zip`.
- **P1 (Целостность данных, `E2BIG`, CPU/RAM утечки):** атомарные записи (`mkstemp` + `os.replace` + `flock`) в `widgets_devices.py`, `Settings.qml`, `fflogo-apply`, `devx-wall`, `studio_*`, `clip_daemon.py`; перевести все >128 KiB payload с `argv` на `stdin`; починить 2-фазный FF в `LogicEngine.js`, `WidgetEditor` drag/resize, `FileManager` `opProc`/`pyTransfer`/`studioPeekData`, `CodeEditor` multi-tab save/gutter, `DataGrid` экспорт >1 000, `SchemaEditor` `sqlite3.backup()`, `FormulaEditor` `_libLoaded`; устранить CPU-спин `hardware_helper.py`, `StudentGraph_UI` `onCanceled`, `Player` `hasActiveAudio` & `perfMode` `cava`, `Telemetry` `fanBoostSecondsLeft`, `Wallpaper` per-workspace listener, `YouTube` `ytUnloadTimer` & 1s поллинг, `exec cava` `/tmp` утечки, `M3Music`/`OneUI Music` fork-storm (перевести на `Quickshell.Services.Mpris`).
- **P2 (Темы, UX, блюр, git-гигиена):** вывести PII/runtime JSON из git (`student_state`, `editor_state`, `studio_state`, `github_user.txt`, `reminders.json`), починить симлинки `~/.config/hypr/` и `~/.local/bin/`; консолидировать 16 дублей `devx-ui.json` в `Theme.qml`; добавить `devx-overview`, `devx-musicplayer`, `devx-shortcuts-dock` в `quickshell-blur`; исправить `Telemetry` 6 дробных `font.pixelSize`, `ScreenRuler` HiDPI, `SettingsKit_UI.SField`, `StudentGradesMath` What-If, `StudentHourglass` `"60м"`, `AudioMixer` null-guards, `AgentDrawer` `repoPath`, `DevPorts` `copyText`, `BarUp_UI` `Hyprland.dispatch`, `MainIsland` focus/typos, `SettingsWidgets_UI` lazy `Loader`, добавить `zenity` в `install.sh`.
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
