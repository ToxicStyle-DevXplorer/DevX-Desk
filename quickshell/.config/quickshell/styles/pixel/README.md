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
        └── PixelLock_UI.qml         # Эксклюзивный 8-bit CRT LockScreen (onlyForStyle: true)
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
