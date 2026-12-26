---
name: devx-hypr-wire
description: Подключает новые оверлеи, IPC-команды, горячие клавиши и правила слоёв/размытия Hyprland в DevX-Desk. Активировать при запросах привязать хоткей, зарегистрировать IPC в `shell.qml`, настроить `layerrule`/`windowrule` в `hyprland.lua` или синхронизировать отображение биндов в Settings.
---

# DevX-Desk Hyprland, Keybinds & IPC Wiring Skill

## 1. Точки входа (НЕ сканировать остальной репо)
Работай строго с этими 3 точками:
1. `quickshell/.config/quickshell/shell.qml` — ленивый `Loader` компонента и `IpcHandler` (`target` + типизированные методы `function toggle(): void` и т.д.).
2. `hypr/.config/hypr/hyprland.lua` — горячие клавиши (`SUPER + ...`) и правила `layerrule` / `windowrule`.
3. `quickshell/.config/quickshell/components/Settings/` — только если бинды отображаются/редактируются во вкладке Keybindings и требуют синхронизации парсера (`scripts/settings_helper.cpp`).

## 2. Правила подключения
- **Ленивая загрузка:** новые оверлеи в `shell.qml` подключать через `Loader` (не грузить тяжёлые панели при холодном старте, если они не висят постоянно как Bar/Island/Dock).
- **Проверка конфликтов хоткеев:** перед добавлением бинда выполнить точечный `grep` по `hypr/.config/hypr/hyprland.lua`, чтобы не пересечься с существующими сочетаниями.
- **Исключения blur / анимаций:** оверлеи с пиксельной графикой или чёткими краями (`devx-screen-ruler`, `devx-screenshot`, и аналоги) НЕ добавлять в `quickshell-blur`. Проверять точное совпадение `WlrLayershell.namespace` с `layerrule`.
- **Единый вызов IPC:** использовать `quickshell ipc call <target> <method>` (не нестандартные алиасы), сохранять существующий стиль конфига `hyprland.lua`.
- **Чистота:** не трогать логику самих QML-модулей, кроме минимального `IpcHandler` / `namespace`.

## 3. Проверка
1. Прогнать `qmllint` на `shell.qml` (если менялся).
2. Проверить синтаксис Lua: `luac -p hypr/.config/hypr/hyprland.lua` (если установлен `luac`).
3. Выдать краткий отчёт: добавленный бинд, IPC-команда для ручной проверки (`quickshell ipc call ...`), `namespace` и отсутствие конфликтов.
