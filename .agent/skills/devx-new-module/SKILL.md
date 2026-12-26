---
name: devx-new-module
description: Создаёт новый QML-компонент/оверлей в DevX-Desk (Quickshell / Qt 6 / Wayland) с нуля по эталонному каркасу без типовых багов и утечек. Активировать при запросах создать новое окно, меню, панель, оверлей или виджет-модуль в `components/`.
---

# DevX-Desk New Module Blueprint

## 1. Структура и экономия токенов
- НЕ сканируй весь репозиторий. Работай только в новой папке `quickshell/.config/quickshell/components/<ModuleName>/` (+ точечное подключение в `shell.qml`, если запрошено).
- Создай минимум нужных файлов:
  - `<ModuleName>Overlay.qml` (или `<ModuleName>.qml`) — корень `PanelWindow` / `Item`.
  - Дочерние `*_UI.qml` (визуал) и `*_UX.qml` (интерактив/анимации) — только при реальной сложности.
  - `qmldir` — зарегистрируй все публичные компоненты (`<Name> 1.0 <Name>.qml`).
- НЕ создавай README, changelog или тестовые файлы в репо.

## 2. Обязательный каркас оверлея
- 1-я строка каждого QML-файла: `pragma ComponentBehavior: Bound`.
- Окно: `PanelWindow` + `WlrLayershell`:
  - `WlrLayershell.namespace: "devx-<slug>"`
  - `WlrLayershell.layer: WlrLayer.Overlay` (или `Top` для доков)
  - `WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None`
  - `visible: open || animRunning || panel.opacity > 0.01` (никогда не привязывать `visible` к геометрии детей!).
- Стилизация: использовать **напрямую синглтон `Theme`** (`uiBg`, `uiCard`, `uiElevated`, `uiText`, `uiTextDim`, `uiAccent`, `uiOnAccent`, `uiBorder`, `uiRad()`, `uiDur()`, `uiPerfMode`, `uiReduceMotion`) — НЕ копировать локальный `stylePresets` движок!
- Стандартный хром:
  - Кнопки окна слева: `WindowControls_UI` из `../Shared`.
  - Декоративный слой: `MangaEditChrome_UI` строго внутри `Loader { active: visible && Theme.uiIsManga && !Theme.uiPerfMode }`.
  - Тактильные кнопки/сегменты/ползунки: iOS-пружина (`scale`, GPU `Translate`), БЕЗ Liquid Glass / размытия.

## 3. Железные предохранители
- Только `Text.QtRendering` (**запрещён `Text.NativeRendering`**) + `textFormat: Text.PlainText` (и `TextEdit.PlainText` на полях ввода).
- `layer.enabled: true` включать строго на время анимации полёта окна (`windowAnimating`) или на графических `Canvas`/`source`/`maskSource` у `MultiEffect` (выключать в покое на тексте!).
- В светлой теме (`!Theme.uiIsDark`) обеспечивать высокий контраст акцентов и подписей.
- Вкладки, попапы, модалки и тяжёлые FX — сразу через ленивые `Loader`.
- Все числовые `model:` оборачивать в `Math.max(0, ...)`.
- `ListView`/`GridView`: `reuseItems: true`, `pixelAligned: true`, `boundsBehavior: Flickable.StopAtBounds`.
- 0% idle CPU/VRAM при `!visible` (все `Timer`/`FrameAnimation`/процессы остановлены, очистка в `Component.onDestruction`).
- Тяжёлые системные вызовы НЕ писать на `sh -c`/`python3 -c` — переиспользовать готовый C++20 `scripts/*_helper` или создать новый.

## 4. Проверка
1. Прогнать `qmllint` на всех созданных QML-файлах (0 ошибок).
2. Проверить валидность `qmldir` и отсутствие `Text.NativeRendering`.
3. Краткий отчёт: созданные файлы, IPC/точка входа и результат `qmllint`.
