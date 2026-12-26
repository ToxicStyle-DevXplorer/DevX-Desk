---
name: devx-ui-sync
description: Быстро и экономно вносит общие визуальные правки, модификаторы стилей и UI-апдейты по всему DevX-Desk (Quickshell / QML) без сканирования репозитория. Активировать, когда нужно поменять дизайн, скругления, отступы, кнопки, цвета, анимации или добавить единую визуальную фичу сразу для всех или группы компонентов.
---

# DevX-Desk Global UI & Style Propagator (Low-Token)

## 1. Правило 3 уровней (ВСЕГДА идти сверху вниз)
НЕ сканируй репозиторий (`find`/`tree` запрещены). Выбери минимальный уровень, который закрывает задачу:

- **Уровень 1 — Глобальные токены (1 файл, влияет на всё):**
  - `quickshell/.config/quickshell/theme/Theme.qml` (цвета, `uiRad`, `uiDur`, `uiFont*`, контраст, `devx-ui.json`).
- **Уровень 2 — Общие UI-примитивы (править здесь вместо копипасты по модулям):**
  - `components/Shared/`: `WindowControls_UI.qml`, `MangaEditChrome_UI.qml`, `LiquidPillTrack_UX.qml`.
  - `components/Settings/SettingsKit_UI.qml` (`SCard`, `SRow`, `SToggle`, `SSlider`, `SChip`, `SButton`, `SStepper`, `SField`) и `SScrollBar.qml`.
  - `components/Studios/`: `StudioButton_UX.qml`, `StudioSegmentedBar_UX.qml`, `StudioSlider_UX.qml`.
  - `components/StudentCompanion/`: `StudentIosButton_UX.qml`, `StudentSegmentedBar_UX.qml`.
- **Уровень 3 — Модули со своим локальным style-engine (трогать ТОЛЬКО если Уровень 1–2 не покрывает):**
  - `Settings/Settings.qml`, `Telemetry/Dashboard.qml`, `Wallpaper/WallpaperPicker.qml`, `YouTube/YouTubeOverlay.qml`, `StudentCompanion/StudentCompanion.qml`, `Screenshot/ScreenshotOverlay.qml`.
  - Остальные папки в `components/`: `AgentDrawer`, `AudioMixer`, `Bar`, `Bluetooth`, `Clipboard`, `CodeEditor`, `ControlCenter`, `DeviceBridge`, `DevPorts`, `DropShelf`, `Fastfetch`, `FileManager`, `HardwareLab`, `island`, `Launcher`, `LockScreen`, `Network`, `Overview`, `Player`, `Power`, `ScreenTools`, `Shortcuts`, `Widgets`.

## 2. Протокол экономии токенов
1. **Централизация вместо дублирования:** если пользователь просит новый общий модификатор (напр. отдельный стиль кнопок/карточек/анимаций), сначала добавь токен/свойство в `Theme.qml` (и `devx-ui.json`, если настраивается), затем подключи в Уровне 2, и только потом (если нужно) — в Уровне 3.
2. **Точечный поиск:** вместо чтения всех файлов используй 1 узкий `grep` по конкретному свойству внутри `components/` (исключая `History/`).
3. **Пакетные правки:** если правка затрагивает >6 файлов, сначала выдай пользователю список из 3–5 строк (какие уровни/файлы меняются) или сразу примени цельными патчами, если пользователь попросил «сделай везде».
4. **Предохранители DevX:**
   - Только `Text.QtRendering` (**запрещён `Text.NativeRendering`**).
   - Не оставлять `layer.enabled: true` на контейнерах с текстом в покое.
   - В светлой теме (`!isDark`) сохранять контраст акцентов (`l <= 0.40` при `l > 0.48`).
   - Уважать `Theme.uiPerfMode` и `Theme.uiReduceMotion`.
   - Никаких README/отчётов.

## 3. Проверка и отчёт
1. Прогнать `qmllint` только на изменённых файлах.
2. Выдать короткий отчёт: какой уровень обновлён → список файлов → что поменялось.