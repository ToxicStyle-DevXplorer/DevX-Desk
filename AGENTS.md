# DevX-Desk — инструкции для агента

Десктопная оболочка для Arch Linux / CachyOS: **Hyprland** (Lua-конфиг `hypr/.config/hypr/hyprland.lua`) + **Quickshell** (`noctalia-qs`, QtQuick 6) + **Matugen** + Python-хелперы (`python3`, `shell=False`).
Подробная архитектура — в `ARCHITECTURE.md` (номера строк могут смещаться — перепроверяй файлы перед правкой; не читай весь документ целиком без необходимости).

## Не трогать вручную
- **Автогенерация Matugen** (правь только шаблоны в `matugen/.config/matugen/templates/` и `matugen/.config/matugen/config.toml`):
  - `quickshell/.config/quickshell/config/colors.json`
  - `hypr/.config/hypr/colors.lua`
  - `kitty/.config/kitty/colors-matugen.conf`
  - `fuzzel/.config/fuzzel/fuzzel.ini`
  - `btop/.config/btop/themes/devx.theme`
  - `cava/.config/cava/themes/devx`
  - `gtk/.config/gtk-3.0/colors.css`
  - `gtk/.config/gtk-4.0/colors.css`
  - `fastfetch/.config/fastfetch/config.jsonc`
  - `~/.cache/wal/devx-browser.css`
- **Секреты и личное состояние** (секреты не читай и не правь; runtime/PII не трогай без явной просьбы и не выводи значения):
  - Секреты: `quickshell/.config/quickshell/denpa-jellyfin.json`, `quickshell/.config/quickshell/denpa-anime.json`.
  - Tracked runtime/PII: `quickshell/.config/quickshell/config/student_state.json`, `quickshell/.config/quickshell/config/editor_state.json`, `quickshell/.config/quickshell/config/studio_state.json`, `quickshell/.config/quickshell/github_user.txt`, `quickshell/.config/quickshell/reminders.json`, `quickshell/.config/quickshell/widgets.json`.
- **Мёртвый код** (не подключай и не развивай, если не просят удалить):
  - `quickshell/.config/quickshell/components/LockScreen/LockScreen.qml`
  - `quickshell/.config/quickshell/components/LockScreen/SessionLock_Core.qml`
  - `quickshell/.config/quickshell/ui_style.json`
  - `quickshell/.config/quickshell/components/Studios/StudioPlaceholderView.qml`
  - `quickshell/.config/quickshell/scripts/ui.py`
  - `quickshell/.config/quickshell/scripts/bridge.py`
  - `quickshell/.config/quickshell/components/Launcher/emoji.py`

## Жёсткие инварианты
1. **Тема и типографика:** используй **только** живой синглтон `Theme` (`../../theme` из `components/<Module>/`, `../../../theme` из вложенных папок вроде `components/Widgets/Custom/`). **Не копируй** чтение `devx-ui.json` (существующие legacy-дубли не трогай без задачи). Все `font.pixelSize` строго целые или через `Math.round(...)`. Переиспользуй `quickshell/.config/quickshell/components/Shared/{MangaEditChrome_UI,WindowControls_UI,LiquidPillTrack_UX}.qml`.
2. **Конвенции имён и QML:** `*_UI.qml` — представление, `*_UX.qml` — интерактив/анимации; для новых папок в `quickshell/.config/quickshell/components/` создавай явный `qmldir` (`1.0`).
3. **Жизненный цикл Quickshell:** подключай новые оверлеи в `quickshell/.config/quickshell/shell.qml` через `LazyLoader` с таймером выгрузки и гардом для фоновых задач (`hasBackgroundJob`, `rulerOpen || busy` и т. д.). `IpcHandler` регистрируй на уровне `shell.qml` или синглтона, **не** внутри ленивого `Loader`. При закрытом окне все `Timer`, `Process`, `Canvas`, `PwNodePeakMonitor` должны быть остановлены (`0%` CPU в покое; эталоны — `AudioMixer`, `DevPorts`, `Network`).
4. **Python-хелперы (`quickshell/.config/quickshell/scripts/<module>_helper.py`, `chmod +x`):**
   - Только `shell=False` (запрещены `shell=True`, `os.system`, `eval`, `exec`).
   - Секреты и payload >64 КБ — строго через `stdin` (лимит `argv` `MAX_ARG_STRLEN` = 128 KiB -> `E2BIG`). Эталон: `quickshell/.config/quickshell/scripts/network_helper.py` (`stdin` -> `mkstemp` `0o600` в `$XDG_RUNTIME_DIR` -> `unlink` в `finally`).
   - Атомарная запись JSON/конфигов: `mkstemp` + `os.replace` (не голый `write_text()`, фиксированный `.tmp` или `>`).
   - `timeout=` на все внешние команды и сетевые запросы.
   - По `SIGTERM`/`SIGINT` освобождай FD, восстанавливай `termios` и завершай дочерние процессы (эталон: `quickshell/.config/quickshell/scripts/hardware_helper.py`). Не оставляй `/tmp/devx-*` (осторожно с `exec cava`).
5. **Hyprland и блюр:** раскладка `us,ru` (`grp:win_space_toggle`). Новым `PanelWindow` задавай `WlrLayershell.namespace: "devx-<module>"` и добавляй в regex `quickshell-blur` в `hypr/.config/hypr/hyprland.lua` либо документируй осознанное исключение (`devx-screen-ruler`, `devx-screenshot`, `devx-widget-*`, `devx-add-reminder`, `devx-photo-picker`).
6. **Безопасность рендера и оверлеев:** `latex` только с `-no-shell-escape`, `plantuml` с `SANDBOX`, `tar` с `--force-local`, не запускай `cmdArgs` из недоверенных `.widget.json`. В экранных измерениях учитывай `Screen.devicePixelRatio`.

## Карта «задача → файлы»
- **Новый модуль/оверлей:** `quickshell/.config/quickshell/components/<Module>/` (+ `qmldir`), `quickshell/.config/quickshell/shell.qml`, `hypr/.config/hypr/hyprland.lua`, `quickshell/.config/quickshell/scripts/settings_manager.py` (`humanize_action`), `.gitignore` + `PRESERVE` в `DevxFilter.qml` (в `quickshell/.config/quickshell/components/island/`), `install.sh` (или `quickshell/.config/quickshell/services/StudioDepsService.qml`), `ARCHITECTURE.md`.
- **Хоткей / окно / блюр:** `hypr/.config/hypr/hyprland.lua`, `quickshell/.config/quickshell/scripts/settings_manager.py`, `quickshell/.config/quickshell/components/Settings/Settings.qml` (`mapKeyEventToHypr`).
- **Палитра / пресеты / анимации:** `matugen/.config/matugen/{config.toml,templates/*}`, `scripts/.local/bin/devx-wall`, `quickshell/.config/quickshell/theme/Theme.qml`.
- **LockScreen / PAM:** `quickshell/.config/quickshell/lock.qml`, `quickshell/.config/quickshell/pam/lock`, `quickshell/.config/quickshell/components/LockScreen/LockSurface.qml`, `hypr/.config/hypr/hypridle.conf`.
- **Студии (7 шт.):** `quickshell/.config/quickshell/services/StudioRouter.qml`, `quickshell/.config/quickshell/services/StudioDepsService.qml`, `quickshell/.config/quickshell/components/Studios/`, `quickshell/.config/quickshell/scripts/studio_{data,archive,render,peek}.py`, `quickshell/.config/quickshell/scripts/archive_safety.py`.
- **Dynamic Island / OTA:** `quickshell/.config/quickshell/components/island/MainIsland.qml`, `quickshell/.config/quickshell/services/Config.qml`, `quickshell/.config/quickshell/island.json`, `DevxFilter.qml` (`PRESERVE` в `components/island/`).
- **Виджеты рабочего стола:** `quickshell/.config/quickshell/components/Widgets/`, `quickshell/.config/quickshell/scripts/widgets_devices.py`, `quickshell/.config/quickshell/widgets.json`, `quickshell/.config/quickshell/reminders.json`.
- **Деплой / зависимости:** `install.sh` (не запускай от `root`; поддерживай `--links` и `--dry-run`), `scripts/.local/bin/*`.

## Проверки после изменений
1. Статика:
   - `qmllint quickshell/.config/quickshell/shell.qml quickshell/.config/quickshell/components/<Module>/*.qml`
   - `luac -p hypr/.config/hypr/hyprland.lua`
   - `python3 -m py_compile quickshell/.config/quickshell/scripts/*.py`
   - при правке bash-скриптов: `bash -n <file>` (и `shellcheck`, если установлен)
   - учти: `qmllint` не всегда ловит Quickshell-ошибки регистрации типов (`is not a type` из-за `qmldir`/импортов).
2. Рантайм: **не перезапускай и не перезагружай живой Quickshell без явного разрешения пользователя** — сначала спроси, затем после перезагрузки проверь `qs ipc show`, `qs log` (0 ошибок загрузки / `ReferenceError`) и `0%` CPU при закрытом окне.
3. Git-гигиена: `git status` и `git diff` — нет `/home/noname`, секретов, `.bak` и мусорных runtime-JSON.

## Как работать
- Для правок в нескольких файлах сначала сформулируй план, затем применяй изменения.
- Не делай попутный рефакторинг соседних модулей и legacy-дублей `devx-ui.json`, если это не запрошено.
- Если меняется структура, IPC, бинды, блюр, JSON-схемы или зависимости — обнови `ARCHITECTURE.md`.
- Для проверки своего `git diff` вызывай сабагент `reviewer`.
