---
name: devx-optimizer
description: Оптимизирует QML/JS-модули и переписывает Python/Bash-скрипты на нативный C++20 строго в проекте DevX-Desk (Quickshell / Qt 6 / Wayland / Hyprland). Активировать при запросах на оптимизацию FPS/RAM/VRAM, устранение лагов/warning-ов qs log, рефакторинг UI-компонентов или перенос бэкендов на C++20 в DevX-Desk.
---

# DevX-Desk Performance & C++20 Optimization Skill

## 1. Контекст проекта (НЕ тратить токены на повторную разведку)
- **Корень оболочки:** `~/Projects/DevX-Desk/quickshell/.config/quickshell/`
- **Скрипты и симлинки:** исходники `.cpp` и бинарники в `quickshell/.config/quickshell/scripts/`, обязательный симлинк в `~/.config/quickshell/scripts/<name>` + `chmod +x`.
- **Архив устаревших `.py`/`.sh`:** `quickshell/.config/quickshell/History/scripts/` (переносить ТОЛЬКО после точечного `grep`, что ссылок не осталось, и удалять битый симлинк из `~/.config/quickshell/scripts/`).
- **Документация:** `~/Projects/DevX-Desk/ARCHITECTURE.md` (обновлять кратко 1–2 строками).
- **Целевая платформа:** Arch Linux / CachyOS, Hyprland (Wayland), Quickshell (Qt 6), цель — стабильные **60–144 FPS** и **0% idle CPU/VRAM** при закрытых оверлеях.
- **Стиль DevX:** Soft Editorial Manga × TikTok-Edit × Modern Arch/Neovim TUI, 12 OS-пресетов (`~/.config/quickshell/devx-ui.json`), синглтон `Theme`, тактильная iOS-физика кнопок/ползунков/пилюль (БЕЗ Liquid Glass / размытия).

## 2. Протокол экономии токенов (СТРОГО СОБЛЮДАТЬ)
1. **Запрет полного скана:** НЕ запускай `find`, `tree` или широкий `grep` по всему репозиторию. Работай ТОЛЬКО с файлами, указанными пользователем (и их прямыми `scripts/*.py` зависимостями).
2. **Один проход чтения:** Прочитай целевые файлы целиком один раз -> составь краткий внутренний план -> примени изменения **атомарными цельными патчами** (без 10 мелких итераций правки одного файла).
3. **Умное чтение каталога:** Прочитай `references/CATALOG_180.md` и применяй ТОЛЬКО те блоки (A–E), которые реально есть в текущем модуле.
4. **Ноль мусорных артефактов:** НЕ создавай `README.md`, `CHANGELOG.md`, отчёты или тестовые файлы в репозитории. Временные тесты клади в `/tmp/devx_*` и удаляй сразу после замера.
5. **Краткий финальный ответ:** В конце выдай ТОЛЬКО: список изменённых/созданных/архивированных файлов, таблицу `time` до/после, результат `qmllint`/`g++` и подтверждение сохранения функционала 1-в-1.

## 3. Железные предохранители (НАРУШАТЬ ЗАПРЕЩЕНО)
- **Шрифты:** ВСЕГДА оставлять стандартный `Text.QtRendering` (Distance Field). **ЗАПРЕЩЕНО добавлять `renderType: Text.NativeRendering`** (ломает чёткость при `scale` / `fitScale`).
- **Слои (`layer.enabled`):** **ЗАПРЕЩЕНО оставлять `layer.enabled: true` в покое** на контейнерах с текстом. Включать строго на время полёта/морфинга окна (`windowAnimating`), либо на чисто графических `Canvas` / `source` / `maskSource` для `MultiEffect`.
- **Контраст светлой темы (`!isDark`):** при `accent.hslLightness > 0.48` принудительно затемнять акцент до `Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0)` — **даже в пресете `system`**! В `onColor(c)` НЕ вызывать `Qt.lighter(c, 1.0)`, порог яркости — `0.56`.
- **Чистота `qs log`:**
  - Все числовые `model:` оборачивать в `Math.max(0, ...)` (защита от `Model size < 0`).
  - У каждого `MultiEffect` и `source`, и `maskSource` обязаны иметь `layer.enabled: true` пока эффект активен (защита от `ShaderEffect: Texture t2`).
  - `PanelWindow.visible` не должен зависеть от геометрии дочерних элементов (защита от `Binding loop detected for property "visible"`).
  - `WlrLayershell.keyboardFocus` обязан сбрасываться в `WlrKeyboardFocus.None`, когда окно скрыто.
- **100% обратная совместимость:** Сохранить 1-в-1 все IPC-методы, горячие клавиши, JSON-контракты конфигов, визуальную иерархию и бизнес-логику.

## 4. Пайплайн выполнения
1. **Инвентаризация:** Прочитать целевые QML/JS-файлы и связанные `.py`/`.sh` скрипты. Зафиксировать все публичные свойства, сигналы, IPC, хоткеи и JSON-контракты.
2. **Аудит по `references/CATALOG_180.md`:** Выбрать применимые пункты из блоков A (C++20), B (Архитектура QML), C (GPU/Анимации), D (Списки/Canvas/Медиа), E (JS/Баги).
3. **C++20 бэкенд (если есть Python/Bash/поллинг):**
   - Написать один автономный `scripts/<module>_helper.cpp` (C++20 + POSIX + `nlohmann/json` при необходимости).
   - Скомпилировать: `g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s <src> -o <bin>` (добавлять `-pthread`, `-lsqlite3`, `-lcurl` только если реально используются).
   - Пробросить симлинк `~/.config/quickshell/scripts/<module>_helper` и сделать `chmod +x`.
4. **Оптимизация QML/JS:** Внести все правки по чеклисту в целевые файлы, соблюдая все предохранители из раздела 3.
5. **Архивация и документация:** Через точечный `grep` проверить отсутствие ссылок на заменённые `.py` -> перенести в `History/scripts/` -> обновить `ARCHITECTURE.md`.

## 5. Обязательная верификация (Verification Gate)
Перед ответом пользователю ОБЯЗАТЕЛЬНО выполнить:
1. **Сборка C++20:** 0 ошибок и 0 предупреждений от `g++ -Wall -Wextra`.
2. **Замеры `time`:** Прогнать smoke-тесты всех ключевых команд хелпера (до/после и холодный/кэш прогон).
3. **Проверка симлинка:** `ls -l ~/.config/quickshell/scripts/<helper>` (валидный и исполняемый).
4. **Линтер QML:** Прогнать `qmllint` на всех изменённых QML-файлах (0 ошибок).
5. **Греп-контроль предохранителей:** Убедиться, что в изменённых файлах нет `Text.NativeRendering`, нет новых `system()`/`popen()`, и нет битых ссылок на архивированный `.py`.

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