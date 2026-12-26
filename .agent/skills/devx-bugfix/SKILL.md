---
name: devx-bugfix
description: Разбирает логи `qs log` / ошибки запуска и вносит точечные быстрые фиксы в `DevX-Desk` (Quickshell / Qt 6) без полного рефакторинга. Активировать при вставке стектрейсов, warning/error из `qs log`, `segfault`, ошибок `qmllint` или сломанной перезагрузки конфига.
---

# DevX-Desk Fast Bugfix Skill (`qs log` Triage)

## 1. Границы и экономия токенов (СТРОГО)
- **Только хирургическая правка:** НЕ запускать оптимизацию, перенос на C++20 или рефакторинг соседнего кода — менять минимум строк для устранения конкретной ошибки.
- **Без сканирования репо:** НЕ вызывать `find`/`tree` по всему `~/Projects/DevX-Desk`. Читать только файл и диапазон ±30 строк вокруг указанной в логе строки; при `caused by` идти сразу в самый нижний файл цепочки.
- **Корень:** `~/Projects/DevX-Desk/quickshell/.config/quickshell/` (живые симлинки бинарников: `~/.config/quickshell/scripts/`).
- **Предохранители:** НЕ добавлять `Text.NativeRendering` (оставлять `Text.QtRendering`), НЕ оставлять `layer.enabled: true` на контейнерах с текстом в покое, НЕ создавать README/отчёты.

## 2. Фильтр шума (НЕ тратить токены на правки в QML)
- `qt.qml.propertyCache.append: Member implicitWidth/Height of WrapperRectangle/WrapperMouseArea` — внутреннее предупреждение Quickshell, пропускать.
- `was built against Qt X but the system has updated to Qt Y` / `segmentation fault` при несовпадении версий Qt — НЕ править QML; одной строкой подсказать пользователю пересборку пакета (`noctalia-qs` / `quickshell`).

## 3. Шпаргалка типовых фиксов `qs log`
- `Type X unavailable` → открыть самый нижний `caused by @файл[строка:колонка]` и чинить первопричину.
- `Cannot assign to non-existent property` → сверить имя свойства в целевом компоненте / `qmldir` (опечатка или устаревший контракт).
- `Binding loop detected for property "visible"` → отвязать `PanelWindow.visible` от геометрии детей (`height`, `Translate.y`); оставить `open || animRunning || opacity > 0.01`.
- `ReferenceError: X is not defined` → проверить `id`, квалификацию под `pragma ComponentBehavior: Bound` или обращение к незагруженному `Loader.item`.
- `Unable to assign [undefined] to double` → добавить числовой фолбэк (`Number(x) || 0` или `x ?? 0`).
- `Model size of -N is less than 0` → обернуть числовое выражение в `model:` через `Math.max(0, ...)`.
- `ShaderEffect: Texture t2 is not assigned a valid texture provider` → включить `layer.enabled: true` на `source` и `maskSource` у `MultiEffect` (`maskEnabled: visible && maskSource.layer.enabled`).
- Ошибка вызова `scripts/*_helper` → проверить симлинк в `~/.config/quickshell/scripts/`, `chmod +x` и сборку `g++ -Wall -Wextra`, не ломая QML-контракт.

## 4. Алгоритм и проверка
1. Разбить лог на 3 группы: `ERROR` (блокеры) → `WARN` (прицельные) → шум (пропустить).
2. Прочитать только нужные фрагменты (±30 строк) и внести минимальные патчи.
3. Прогнать `qmllint` только на изменённых QML-файлах (при правке `.cpp` — пересобрать с `-O3 -march=native -flto -std=c++20 -Wall -Wextra -s` и проверить симлинк).
4. Для регрессий проверять точечный `git diff -- <file>`, не перечитывая весь модуль.
5. Короткий отчёт: `файл:строка` → причина → фикс → результат `qmllint` / ручное действие (если нужен ребилд пакета).