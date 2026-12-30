# DevX Concept Pack Template (`styles/<id>/`)

Создай полностью изолированный стиль-концепт за 1 минуту — без правки `shell.qml`, `Theme.qml` или `Settings.qml`.

## 1. Структура папки

```text
styles/<your_id>/
├── style.json                  # Манифест (extends, палитра, layout, isolation, enabledSlots, disabledSlots, addons, lockscreen, overrides)
├── overrides/<Slot>.qml        # Опционально: полная замена любого встроенного слота
├── addons/<Addon>.qml          # Опционально: совершенно новые компоненты, которых нет в ядре
├── lockscreen/<Lock>.qml       # Опционально: эксклюзивные LockScreen UI
└── assets/                     # Опционально: локальные иконки/шрифты/SVG (Theme.activeStyleAssetsUrl)
```

> Папки, начинающиеся с `_` (например `_template`) или `.`, игнорируются сканером.

## 2. Изоляция и поля манифеста `style.json`

- `"isolation": "inherit"` *(по умолчанию)* — активны все встроенные слоты DevX-Desk, кроме перечисленных в `"disabledSlots"` *(legacy-ключ `"disabled"` тоже поддерживается и сливается)*.
- `"isolation": "strict"` — монтируются **только** слоты из `"overrides"`, белого списка `"enabledSlots"`, `"addons"` и защищённые слоты (`Settings`, `LockScreen`, `Power`). Остальные слоты выгружаются (`0%` RAM/CPU), а IPC-вызовы к ним блокируются как в `shell.qml`, так и в синглтонах (`SystemState`, `StudentService`, `EditorService`, `StudioRouter`).
- **Единственный источник правды для `overrides`:** если в `style.json` явно задан объект `"overrides": { ... }` **или** включён режим `"isolation": "strict"`, сканер `settings_helper --scan-styles` **не** делает автообнаружение файлов на диске — активны строго те слоты, которые явно перечислены в `"overrides"`. Автообнаружение `overrides/<Slot>.qml` и `overrides/<Slot>/<Slot>.qml` работает только для `inherit`/неуказанных паков без поля `"overrides"`.

## 3. Все поддерживаемые имена слотов (`overrides` и `disabledSlots[]`)

| Категория | Имена слотов | Примечание |
|---|---|---|
| **Eager (постоянные)** | `Bar`, `MainIsland`, `ShortcutsDock`, `ControlCenter`, `DesktopWidgets`, `CodeEditor`, `StudioShell`, `StudioDock`, `Settings` | `"Settings"`, `"LockScreen"`, `"Power"` — **защищённые слоты**, их нельзя отключить через `disabledSlots[]` или `isolation: "strict"` (anti-lockout). `"Settings"` можно переопределить через `overrides`. |
| **Lazy (по запросу)** | `FileManager`, `Player`, `YouTube`, `Overview`, `Wallpaper`, `Dashboard`, `Power`, `StudentCompanion`, `Network`, `AudioMixer`, `ScreenTools`, `DevPorts`, `HardwareLab`, `AgentDrawer`, `DeviceBridge`, `DropShelf`, `MediaLab`, `VaultLab`, `ActivityPulse` | Сохраняют ленивую выгрузку (`0%` RAM/CPU в покое) и все внешние `IpcHandler` в `shell.qml`. |
| **Standalone** | `Screenshot` (`screenshot.qml`) | `AppLauncher`, `ClipboardHistory`, `LogoPicker` запускаются как отдельные процессы `quickshell -p ...` и пока не управляются `StyleSlot_UX` (этап 2). |

## 4. Добавление нового Addon (`addons/`)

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

## 5. Хоткеи и вызов компонентов (`overrides/` и `addons/`)

### А. Переопределённые слоты (`overrides/`) — работают на **существующих** хоткеях автоматически

Если ты создал свою версию встроенного компонента (например, `Network` или `ControlCenter`), **новые бинды в Hyprland добавлять не нужно** — все глобальные хоткеи `hypr/.config/hypr/hyprland.lua` и внешние `IpcHandler` в `shell.qml` автоматически открывают именно твой компонент, пока активен твой Style Pack:

1. **Зарегистрируй точку входа в `style.json`** (обязательно, если задано поле `"overrides"`, включён `"isolation": "strict"` или компонент лежит в подпапке `overrides/<Slot>/<File>.qml`):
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
   > В режиме `"isolation": "strict"` слот считается включённым (`isSlotEnabled === true`), только если он явно указан в `"overrides"` (и файл существует) или в `"enabledSlots"`.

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
| `ActivityPulse` | `Super + N` | `quickshell ipc call activitypulse toggle` | `property bool overlayVisible`, `function toggle()`, `function close()` |
| `StudentCompanion` | `Super + D` | `quickshell ipc call student toggle` | `visible: StudentService.visible` |

3. Нажми **`↻ Rescan styles`** в **Settings → Appearance** (или выполни `quickshell ipc call style rescan`).

## 6. Чеклист переноса (копипаста) компонента из глобального `components/` в `styles/<id>/overrides/<Slot>/`

Если ты скопировал модуль из `quickshell/.config/quickshell/components/<Slot>/` в `styles/<id>/overrides/<Slot>/`, **обязательно** пройди по этим пунктам — иначе `Loader` упадёт с `Loader.Error` и `StyleSlot_UX` молча откатится на стандартный системный компонент:

1. **Поправь глубину всех относительных `import`:**
   - Для **подпапки** `overrides/<Slot>/<File>.qml` (4 уровня вглубь от `quickshell/`):
     - `import "../../theme"` → `import "../../../../theme"`
     - `import "../../services"` → `import "../../../../services"`
     - `import "../Shared"` → `import "../../../../components/Shared"`
     - `import "../Settings"` → `import "../../../../components/Settings"`
   - Для **плоского файла** `overrides/<Slot>.qml` (3 уровня вглубь от `quickshell/`):
     - `import "../../../theme"`, `import "../../../services"`, `import "../../../components/Shared"`, `import "../../../components/Settings"`.
   - `StyleSlot_UX` грузит оверрайд через ту же URL-схему `Qt.resolvedUrl(...)`, что и `shell.qml`, поэтому синглтоны `Theme`, `SystemState`, `StudentService`, `NotifService` остаются общими с ядром.
2. **Поправь все относительные `Qt.resolvedUrl(...)` на хелперы и соседние компоненты:**
   - `Qt.resolvedUrl("../../scripts/<helper>")` → `Qt.resolvedUrl("../../../../scripts/<helper>")` (ещё надёжнее: `(Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/<helper>"`).
   - `Qt.resolvedUrl("../Settings/<File>.qml")` → `Qt.resolvedUrl("../../../../components/Settings/<File>.qml")`.
3. **Удали все скопированные блоки `IpcHandler { ... }`:**
   - IPC-хендлеры обязаны жить только в `shell.qml` или синглтонах (`services/*.qml`), иначе будет конфликт дублирующихся таргетов.
4. **Добавь `qmldir` для многофайловой подпапки** (если в `overrides/<Slot>/` есть дочерние QML-файлы вроде `BarUp_UI.qml`, `BarCenter_UI.qml` — перечисли их в `overrides/<Slot>/qmldir` в формате `BarUp_UI 1.0 BarUp_UI.qml`).
5. **Явно зарегистрируй точку входа в `style.json` → `"overrides"`** и убедись, что сохранил контракт открытия/закрытия слота из таблицы выше (`visible`, `overlayVisible`, `toggle()`, `open()`, `close()`).
6. **Прогони проверки перед тестированием:**
   - `~/.config/quickshell/scripts/settings_helper --scan-styles` — нужный слот присутствует в `"overrides"` и указывает на `file:///...`.
   - `/usr/lib/qt6/bin/qmllint quickshell/.config/quickshell/styles/<id>/overrides/<Slot>/*.qml` — нет ошибок `File or directory ... does not exist` или `was not found`.
   - Ошибки загрузки `StyleSlot_UX` при переключении стиля также отображаются в **Settings → Appearance → Active Concept**.
7. **Учти standalone-окна:** `AppLauncher.qml`, `ClipboardHistory.qml` и `LogoPicker.qml` запускаются напрямую через `quickshell -p ...` в `hyprland.lua` и пока не перехватываются через `StyleSlot_UX` (этап 2).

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

## 7. Как поделиться стилем одной папкой

1. Запакуй `styles/<your_id>/` в архив (все ассеты держи внутри `assets/`).
2. Получатель распаковывает папку в `~/.config/quickshell/styles/<your_id>/`.
3. Нажимает **`↻ Rescan styles`** в **Settings → Appearance** (или `quickshell ipc call style rescan`) и выбирает карточку.
4. Переключение на другой стиль мгновенно выгружает все `overrides/` и `addons/` (`0%` RAM/CPU).
