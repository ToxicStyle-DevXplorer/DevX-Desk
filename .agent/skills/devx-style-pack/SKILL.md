---
name: devx-style-pack
description: Создаёт, настраивает и отлаживает модульные Concept / Style Packs в `quickshell/.config/quickshell/styles/<id>/` для DevX-Desk (Quickshell / Qt 6 / Wayland). Активировать при запросах создать новый стиль-концепт, перенести Bar/Dock/элементы раскладки, отключить встроенные модули через `disabled`, добавить drop-in `overrides/*.qml`, новый `addons/*.qml` или эксклюзивный LockScreen в `lockscreen/`.
---

# DevX-Desk Concept / Style Packs Skill (`styles/<id>/`)

## 1. Структура Concept Pack (песочница стиля)
```text
quickshell/.config/quickshell/styles/<id>/
├── style.json                  # Манифест (order, extends, палитра, layout, disabled, addons, lockscreen, overrides)
├── overrides/<Slot>.qml        # Опционально: полная замена любого слота из shell.qml / screenshot.qml
├── addons/<Addon>.qml          # Опционально: совершенно новые QML-модули (persistent | onDemand)
├── lockscreen/<Lock>.qml       # Опционально: эксклюзивные LockScreen UI
└── assets/                     # Опционально: локальные иконки/шрифты/SVG (Theme.activeStyleAssetsUrl)
```
- Папки с префиксом `_` (например `_template`) или `.` игнорируются сканером `settings_helper --scan-styles`.
- Все 13 базовых стилей (`system..lite` + `pixel`) живут прямо в `styles/<id>/`; `_stylePresets` в `Theme.qml` — только аварийный fallback (`system`).
- Имена `id` (стиля, аддона, локскрина): строго `^[a-z0-9][a-z0-9_-]{0,47}$`.

## 2. Манифест `style.json`
- `"order"`: числовой порядок в галерее Settings (`1..13` заняты базовыми стилями).
- `"extends"`: наследование от **любого другого Style Pack** в `styles/` (глубина до 8, защита от циклов, глубокое слияние `layout`).
- `"layout"`: декларативная геометрия (`bar.{edge,width,margin,autoHide}`, `dock.edge`, `controlCenter.anchor`, `windowControls.side`), читается через `Theme.styleProp()` / `Theme.stylePropFor()`.
- `"disabled"`: массив имён слотов для полного отключения (`0%` RAM/CPU). **Слот `"Settings"` защищён и никогда не может быть отключён.**
- `"addons"`: массив `{ id, name, sub, file, mode: "persistent"|"onDemand", defaultOpen, enabled }`. Управляется через `StyleAddonsHost_UX` и IPC `quickshell ipc call style toggle|open|close|call <id>`.
- `"lockscreen"`: `{ defaultLockStyle, exclusive: [{ id, name, sub, file, onlyForStyle, badge }] }`.
- `"overrides"`: автообнаружение `overrides/<Slot>.qml` + опциональные явные маппинги.

## 3. Поддерживаемые слоты (`overrides/` и `disabled[]`)
- **Eager:** `Bar`, `MainIsland`, `ShortcutsDock`, `ControlCenter`, `DesktopWidgets`, `CodeEditor`, `StudioShell`, `StudioDock`, `Settings` *(только override, нельзя disable)*.
- **Lazy:** `FileManager`, `Player`, `YouTube`, `Overview`, `Wallpaper`, `Dashboard`, `Power`, `StudentCompanion`, `Network`, `AudioMixer`, `ScreenTools`, `DevPorts`, `HardwareLab`, `AgentDrawer`, `DeviceBridge`, `DropShelf`, `MediaLab`, `VaultLab`, `ActivityPulse`.
- **Standalone:** `Screenshot` (`screenshot.qml`). *(`AppLauncher`, `ClipboardHistory`, `LogoPicker` — этап 2.)*

## 4. Жёсткие инварианты QML для `overrides/`, `addons/` и `lockscreen/`
1. **Изоляция IPC:** никогда не объявляй `IpcHandler` внутри `overrides/*.qml` или `addons/*.qml` — все IPC живут на уровне `shell.qml` (для аддонов используй `quickshell ipc call style toggle|open|close|call <addonId>`).
2. **Безопасный fallback и видимость ошибок:** `StyleSlot_UX` при `Loader.Error` откатывается на стандартный компонент, а ошибки обоих (`StyleSlot_UX` и `StyleAddonsHost_UX`) пишутся в `Theme.styleSlotErrors` и видны в **Settings → Appearance → Active Concept**.
3. **Производительность и контраст:**
   - `pragma ComponentBehavior: Bound` в каждом новом QML-файле.
   - Целые `font.pixelSize`, только `Text.QtRendering` (**запрещён `Text.NativeRendering`**).
   - `0%` CPU при скрытом окне (`Timer` привязаны к `open`/`visible`); при смене стиля все `addons/` уничтожаются.
   - Контраст в Light & Dark Mode через `Theme.resolveStyle(...)`.
   - Никаких `..`, `\` или абсолютных путей в `style.json` (отклоняются C++20 `fs::canonical`).

## 5. Чеклист проверки
1. `~/.config/quickshell/scripts/settings_helper --scan-styles` — `< 5 мс`, валидный JSON с `overrides`, `disabled`, `addons`, `assetsUrl`, `file:///...`.
2. `/usr/lib/qt6/bin/qmllint quickshell/.config/quickshell/styles/<id>/**/*.qml` — `0` ошибок.
3. `quickshell ipc call style rescan` (или кнопка `↻ Rescan styles` в Settings → Appearance), проверить переключение туда/обратно и карточку **Active Concept**.
