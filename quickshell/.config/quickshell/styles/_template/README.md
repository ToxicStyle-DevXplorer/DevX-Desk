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

## 4. Хоткеи и IPC `style`

Повесить любой аддон на хоткей в `hypr/.config/hypr/hyprland.lua`:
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
