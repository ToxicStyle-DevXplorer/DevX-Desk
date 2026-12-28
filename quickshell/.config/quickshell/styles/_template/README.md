# DevX Concept Pack Template (`styles/<id>/`)

Создай полностью изолированный стиль-концепт за 1 минуту — без правки `shell.qml`, `Theme.qml` или `Settings.qml`.

## 1. Структура папки

```text
styles/<your_id>/
├── style.json                  # Манифест (extends, палитра, layout, disabled, addons, lockscreen, overrides)
├── overrides/<Slot>.qml        # Опционально: полная замена любого встроенного слота
├── addons/<Addon>.qml          # Опционально: совершенно новые компоненты, которых нет в ядре
├── lockscreen/<Lock>.qml       # Опционально: эксклюзивные LockScreen UI
└── assets/                     # Опционально: локальные иконки/шрифты/SVG (Theme.activeStyleAssetsUrl)
```

> Папки, начинающиеся с `_` (например `_template`) или `.`, игнорируются сканером.

## 2. Все поддерживаемые имена слотов (`overrides/` и `disabled[]`)

| Категория | Имена слотов | Примечание |
|---|---|---|
| **Eager (постоянные)** | `Bar`, `MainIsland`, `ShortcutsDock`, `ControlCenter`, `DesktopWidgets`, `CodeEditor`, `StudioShell`, `StudioDock`, `Settings` | `"Settings"` **нельзя** отключить через `disabled[]` (защита от блокировки настроек), но можно переопределить через `overrides/Settings.qml`. |
| **Lazy (по запросу)** | `FileManager`, `Player`, `YouTube`, `Overview`, `Wallpaper`, `Dashboard`, `Power`, `StudentCompanion`, `Network`, `AudioMixer`, `ScreenTools`, `DevPorts`, `HardwareLab`, `AgentDrawer`, `DeviceBridge`, `DropShelf`, `MediaLab`, `VaultLab`, `ActivityPulse` | Сохраняют ленивую выгрузку (`0%` RAM/CPU в покое) и все внешние `IpcHandler` в `shell.qml`. |
| **Standalone** | `Screenshot` (`screenshot.qml`) | `AppLauncher`, `ClipboardHistory`, `LogoPicker` — этап 2 (отдельные `ShellRoot`). |

## 3. Добавление нового Addon (`addons/`)

В `style.json`:
```json
"addons": [
  {
    "id": "my-hud",
    "name": "My HUD",
    "sub": "Persistent corner widget",
    "file": "addons/MyHud.qml",
    "mode": "persistent",
    "defaultOpen": true,
    "enabled": true
  },
  {
    "id": "my-drawer",
    "name": "My Quick Drawer",
    "sub": "Lazy on-demand overlay",
    "file": "addons/MyDrawer.qml",
    "mode": "onDemand",
    "defaultOpen": false,
    "enabled": true
  }
]
```

- `mode: "persistent"` — монтируется сразу при активации стиля и уничтожается при уходе на другой стиль.
- `mode: "onDemand"` — лениво грузится при вызове `open`/`toggle` и выгружается после `close`.
- Контракт QML-компонента аддона (опциональный): `property string addonId`, `property bool open`, `function toggle()`, `function open()`, `function close()`, `function handleAction(actionName, payload)`.
- Никогда не объявляй `IpcHandler` внутри `overrides/` или `addons/`!

## 4. Хоткеи и вызов компонентов (`overrides/` и `addons/`)

### А. Переопределённые слоты (`overrides/`) — работают на **существующих** хоткеях автоматически

Если ты создал свою версию встроенного компонента (например, `Network` или `ControlCenter`), **новые бинды в Hyprland добавлять не нужно** — все глобальные хоткеи `hypr/.config/hypr/hyprland.lua` и внешние `IpcHandler` в `shell.qml` автоматически открывают именно твой компонент, пока активен твой Style Pack:

1. **Зарегистрируй точку входа в `style.json`** (обязательно, если компонент лежит в подпапке `overrides/<Slot>/<File>.qml`, а не плоским файлом `overrides/<Slot>.qml`):
   ```json
   "overrides": {
     "Bar": "overrides/Bar/Bar.qml",
     "ControlCenter": "overrides/ControlCenter/ControlCenter.qml",
     "Network": "overrides/Network/NetworkOverlay.qml",
     "FileManager": "overrides/FileManager/FileManager.qml",
     "Wallpaper": "overrides/Wallpaper/WallpaperPicker.qml",
     "Overview": "overrides/Overview/WorkspaceOverview.qml"
   }
   ```
   > В режиме `"isolation": "strict"` любой слот, указанный в `"overrides"`, автоматически считается включённым (`isSlotEnabled === true`).

2. **Соблюдай минимальный контракт открытия слота**, чтобы глобальные хоткеи и IPC могли им управлять:

| Слот | Глобальный хоткей | IPC-команда | Контракт в твоём QML |
|---|---|---|---|
| `ControlCenter` | `Super + A` | `quickshell ipc call devx toggleCc` | `visible: SystemState.controlCenterOpen` |
| `Network` | `Super + Shift + X` / `Super + B` | `network toggle` / `blueteeth toggle` | `property bool overlayVisible`, `function toggleTab(idx)`, `function openTab(idx)`, `function close()` |
| `FileManager` | `Super + E` | `quickshell ipc call filemanager toggle` | `property bool open`, `function toggle()`, `function openFm()`, `function close()` |
| `Overview` | `Super + W` | `quickshell ipc call devx toggleOverview` | `visible: SystemState.overviewOpen` |
| `Wallpaper` | `Super + Shift + W` | `quickshell ipc call devx toggleWall` | `visible: SystemState.wallpaperPickerOpen` |
| `Dashboard` | `Ctrl + Shift + \`` | `quickshell ipc call devx toggleDash` | `visible: SystemState.dashboardOpen` |
| `Power` | `Super + M` | `quickshell ipc call devx togglePower` | `visible: SystemState.powerMenuOpen` |
| `AudioMixer` | `Super + Shift + A` | `quickshell ipc call audiomixer toggle` | `property bool overlayVisible`, `function toggle()`, `function close()` |
| `ActivityPulse` | `Super + ...` | `quickshell ipc call activitypulse toggle` | `property bool overlayVisible`, `function toggle()`, `function close()` |
| `StudentCompanion` | — | `quickshell ipc call student toggle` | `visible: StudentService.visible` |

3. Нажми **`↻ Rescan styles`** в **Settings → Appearance** (или выполни `quickshell ipc call style rescan`).
   > **Важно про импорты синглтонов и подпапки:**
   > - Внутри `overrides/<Slot>/<File>.qml` импортируй `import "../../../../theme"` и `import "../../../../services"` (для плоского `overrides/<Slot>.qml` — `import "../../../theme"` и `import "../../../services"`). `StyleSlot_UX` загружает оверрайд в той же URL-схеме, что и `shell.qml`, поэтому `SystemState`, `Theme`, `NotifService` и `StudentService` общие с ядром — и `Super + A` (`devx toggleCc`) открывает именно твой `ControlCenter`.
   > - Если в подпапке `overrides/<Slot>/` несколько вспомогательных `.qml`-файлов (например, `Bar.qml` + `BarUp_UI.qml` + `BarCenter_UI.qml` + `BarDown_UI.qml`), положи рядом файл `qmldir` со списком типов (`BarUp_UI 1.0 BarUp_UI.qml` и т.д.).

### Б. Новые компоненты (`addons/`) — через IPC `style`

Повесить любой кастомный аддон на хоткей в `hypr/.config/hypr/hyprland.lua`:
```lua
hl.bind(mainMod .. " + Alt + P", hl.dsp.exec_cmd("quickshell ipc call style toggle my-hud"))
```

Все команды IPC `style`:
- `quickshell ipc call style rescan` — пересканировать `styles/` без перезапуска Quickshell
- `quickshell ipc call style use <id>` — переключить стиль
- `quickshell ipc call style list` — JSON со всеми паками, аддонами, `disabled`, `overrides` и ошибками
- `quickshell ipc call style toggle <addonId>` / `open <addonId>` / `close <addonId>`
- `quickshell ipc call style call <addonId> <method> <arg>` — вызвать `handleAction(method, arg)`

## 5. Как поделиться стилем одной папкой

1. Запакуй `styles/<your_id>/` в архив (все ассеты держи внутри `assets/`).
2. Получатель распаковывает папку в `~/.config/quickshell/styles/<your_id>/`.
3. Нажимает **`↻ Rescan styles`** в **Settings → Appearance** (или `quickshell ipc call style rescan`) и выбирает карточку.
4. Переключение на другой стиль мгновенно выгружает все `overrides/` и `addons/` (`0%` RAM/CPU).
