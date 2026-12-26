---
name: devx-widget-factory
description: Создаёт и регистрирует новые десктопные виджеты для DevX-Desk (`OneUI` и `MaterialYou`) по высокопроизводительному стандарту с ленивым `Loader` и общим бэкендом. Активировать при запросах добавить новый виджет или вариант виджета на рабочий стол и в галерею `Settings -> Widgets`.
---

# DevX-Desk Widget Factory Skill (OneUI & MaterialYou)

## 1. Точки входа (НЕ сканировать весь репо)
1. Целевой файл виджета в `quickshell/.config/quickshell/components/Widgets/OneUI/` или `MaterialYou/`.
2. `quickshell/.config/quickshell/components/Widgets/DesktopWidgets.qml` (регистрация нового типа в общем реестре `Component` и `widgetPathMap`, если это новый файл, а не вариант существующего `*PackWidget.qml`).
3. `quickshell/.config/quickshell/components/Settings/SettingsWidgets_UI.qml` (добавление превью в нужную ленивую подкатегорию `Component`).

## 2. Стандарт производительности виджета
- 1-я строка: `pragma ComponentBehavior: Bound`.
- **Варианты внутри `*PackWidget.qml`:** добавлять строго как новый `Component` внутри существующего `variantLoader` (**ЗАПРЕЩЕНО** добавлять параллельный блок с `visible: root.variant === "..."`!).
- **Ноль дублирующего поллинга:** принимать `devices`, `sysStats`, `screenData`, `reminders` от `DesktopWidgets` или вызывать единый C++20 `scripts/widgets_helper` (**ЗАПРЕЩЕНЫ** встроенные `python3 -c` и `sh -c`).
- **Режим превью:** при `previewMode: true` останавливать все таймеры и показывать чистые демо-данные.
- **Таймеры:** для часов без секунд использовать интервал `10000–15000` мс (не `1000` мс).
- **Шрифты и контраст:** только `Text.QtRendering` (**без `Text.NativeRendering`**), `textFormat: Text.PlainText`, поддержка `styleMode` (`auto`/`dark`/`light`) и `surfaceOpacity`, порог яркости `onColor` = `0.56`.
- **Медиа и графика:**
  - `Image`: всегда задавать `sourceSize` (по размеру слота), `asynchronous: true`, `cache: true`.
  - `MultiEffect`: `layer.enabled: true` на обоих `source` и `maskSource` (0 `ShaderEffect: Texture t2` warnings).
  - `Canvas`: `renderStrategy: Canvas.Cooperative`, `layer.enabled: true` для статических фигур/фонов, выход при `!visible || width <= 0 || height <= 0`.
  - В `Repeater.model` не использовать реактивные inline-массивы; числовые модели оборачивать в `Math.max(0, ...)`.

## 3. Проверка
1. Прогнать `qmllint` на всех изменённых QML-файлах (0 ошибок).
2. Краткий отчёт: имя/вариант виджета, размер (`1x1`/`2x1`/`2x2`/`4x2`), обновлённые файлы и статус `qmllint`.
