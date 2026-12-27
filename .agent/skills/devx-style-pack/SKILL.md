---
name: devx-style-pack
description: Создаёт, настраивает и отлаживает модульные Style Packs в `quickshell/.config/quickshell/styles/<id>/` для DevX-Desk (Quickshell / Qt 6 / Wayland). Активировать при запросах создать новый стиль-пак, перенести Bar/Dock/элементы раскладки для конкретного стиля, добавить drop-in `overrides/*.qml` или эксклюзивный LockScreen в `lockscreen/`.
---

# DevX-Desk Style Packs Skill (`styles/<id>/`)

## 1. Структура Style Pack
```text
quickshell/.config/quickshell/styles/<id>/
├── style.json                  # Обязательный манифест (extends, палитра, layout, lockscreen, overrides)
├── overrides/                  # Опционально: полная подмена QML-слота (<Slot>.qml, напр. Bar.qml)
└── lockscreen/                 # Опционально: эксклюзивные LockScreen UI (*.qml)
```
- Папки, начинающиеся с `_` (например `_template`), игнорируются сканером `settings_helper --scan-styles`.
- Имя `id`: строго `^[a-z0-9][a-z0-9_-]{0,47}$`.

## 2. Манифест `style.json`
- `"extends"`: наследование от любого из 12 встроенных пресетов (`system`, `oneui`, `material`, `coloros`, `hyperos`, `ios`, `nothing`, `fluent`, `macos`, `gnome`, `kde`, `lite`) — указывай только переопределяемые поля.
- Визуальные токены: `name`, `sub`, `accent`, `r`, `op`, `card`, `title`, `font`, `icon`, `sel`, `sw`, `anim`, `border`, `dyn`, `dark: { bg, surface, text, dim }`, `light: { bg, surface, text, dim }`.
- `layout`: декларативная геометрия только для этого стиля (читается через `Theme.styleProp("bar.edge", "left")` или `Theme.stylePropFor("bar", "bar.edge", "left")`):
  - `bar`: `{ edge: "left"|"right", width: 28, margin: 10, autoHide: false }`
  - `dock`: `{ edge: "bottom" }`
  - `controlCenter`: `{ anchor: "left"|"right" }`
  - `windowControls`: `{ side: "left"|"right" }`
- `lockscreen`:
  - `defaultLockStyle`: id локскрина, автоматически включаемый при выборе стиля.
  - `exclusive`: массив `{ id, name, sub, file, onlyForStyle, badge }` (относительный путь внутри пака, без `..` и `/`).
- `overrides`: автообнаружение `overrides/<Slot>.qml` + опциональные явные маппинги `"Slot": "overrides/File.qml"`.

## 3. Жёсткие инварианты QML для оверрайдов и локскринов
1. **Изоляция IPC:** никогда не объявляй `IpcHandler` внутри `overrides/*.qml` — все IPC живут на уровне `shell.qml`.
2. **Безопасный fallback:** слоты подключаются через `StyleSlot_UX { slotName: "..."; defaultComponent: ... }`, который автоматически откатывается на стандартный компонент при `Loader.Error`.
3. **Производительность и контраст:**
   - `pragma ComponentBehavior: Bound` в каждом новом QML-файле.
   - Целые `font.pixelSize` (`Math.round(...)` / `lock.fs(...)`), только `Text.QtRendering` (**запрещён `Text.NativeRendering`**).
   - `0%` CPU в простое (все `Timer`/`Animation` остановлены при скрытом окне или `perfMode`/`reduceMotion`).
   - В Light Mode поддерживать высокий контраст текста и акцентов.
   - Никаких `..` или абсолютных путей в `style.json` (отклоняются C++20 сканером `settings_helper --scan-styles`).

## 4. Чеклист проверки
1. `~/.config/quickshell/scripts/settings_helper --scan-styles` — валидный JSON с новым паком и `file:///...` URL (< 5 мс).
2. `qmllint quickshell/.config/quickshell/styles/<id>/**/*.qml` — 0 ошибок.
3. В **Settings → Appearance** нажать **↻ Rescan styles**, выбрать пак и проверить переключение назад на `system`.
