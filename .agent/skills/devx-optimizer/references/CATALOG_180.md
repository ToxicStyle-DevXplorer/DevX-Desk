# DevX-Desk Optimization Catalog (180 Engineering Techniques)

Применять только блоки, релевантные текущему модулю.

---

## БЛОК A: Нативные C++20 бэкенды и POSIX (01–45)

### Компиляция, рантайм и I/O
1. Компилировать с `-O3 -march=native -flto -std=c++20 -Wall -Wextra -s` (минимальный размер, максимум инструкций Ryzen 7 8840HS).
2. В первой строке `main()` отключать синхронизацию потоков: `std::ios::sync_with_stdio(false); std::cin.tie(nullptr);`.
3. Игнорировать `SIGPIPE` (`signal(SIGPIPE, SIG_IGN)`), чтобы закрытый pipe не ронял хелпер.
4. Использовать `'\n'` вместо `std::endl` (без лишних `flush` в циклах).
5. Сериализовать ответы в компактный JSON (`j.dump()` без отступов) — меньше байт по pipe и быстрее парсинг в QML.
6. Предварительно резервировать буферы (`std::string::reserve`, `std::vector::reserve`) для исключения повторных реаллокаций.
7. Валидировать `argc` для каждой подкоманды и возвращать ненулевой код возврата + `{"ok":false,"error":"..."}` при ошибке.
8. Проверять входной JSON через небросающий `nlohmann::json::parse(..., nullptr, false)` (`!j.is_discarded()`).

### Безопасное управление процессами (0 shell-инъекций)
9. Никогда не использовать `std::system()` и `popen()` — только `fork()` + `execvp()` (0 спавнов `/bin/sh`).
10. Создавать пайпы с `pipe2(fds, O_CLOEXEC)`, чтобы дескрипторы не утекали в дочерние процессы.
11. Изолировать дочерние утилиты через `setpgid(0, 0)`, чтобы по таймауту убивать всю группу `kill(-pid, SIGKILL)`.
12. Всегда читать `stdout`/`stderr` через `poll()` с жёстким таймаутом (0.5–12 с в зависимости от задачи).
13. Всегда собирать всех дочерних процессов через `waitpid()` (исключить зомби-процессы).
14. Для фонового запуска (`wl-copy`, `mpv`, `satty`, `notify-send`, аудио) делать двойной `fork()` + `setsid()` + перенаправление `stdin/stdout/stderr` в `/dev/null` (мгновенный detach).
15. Реализовать быстрый `which_exists(std::string_view exe)` по `PATH` через `access(..., X_OK)` без `std::stringstream` и без спавна `which`/`command -v`.
16. Передавать `LC_ALL=C` в дочерние утилиты, где нужен предсказуемый нелокализованный вывод.
17. Ограничивать максимальный объём чтения из внешних процессов/буфера (напр. 512 КБ текст, 25 МБ изображения) от OOM.
18. Связывать конвейеры (напр. `grim - | tesseract stdin stdout`, `magick png:- | wl-copy`) напрямую через `pipe2` + `dup2` без временных файлов и `sh -c`.

### Демоны, `stdin`-контракт и кэширование
19. Для частых опросов (телеметрия каждые 1–2 с, статус `mpv`, `cava`) реализовать режим `--daemon`: 1 процесс на время открытого окна, команды по `stdin` (`fast\n`, `slow\n`, `status\n`, `quit\n`), ответы строками NDJSON + `fflush(stdout)` (**0 спавнов процессов**).
20. В `--daemon` кэшировать обнаруженные пути `/sys/class/hwmon/*`, `/sys/class/drm/card*`, `/sys/class/power_supply/BAT*` и `/proc/sys/kernel/osrelease` один раз при старте.
21. Все большие JSON и тексты (конфиги, схемы БД, код диаграмм/формул, списки закладок, OCR-текст, пароли) передавать строго через `--*-stdin`, а НЕ через `argv` (0 риска `ARG_MAX` и утечки паролей в `ps`).
22. Пароли (архивы и т.п.) очищать в памяти (`volatile` wipe / `explicit_bzero`) сразу после использования и никогда не писать на диск.
23. Для сканеров файловой системы (`.desktop`, обои, Obsidian Vault, флеш-карточки, граф) внедрять дисковый кэш по `(path, mtime, size)` или сумме `mtime` директорий в `~/.cache/devx-*.json` (< 1–3 мс на тёплом прогоне).
24. Для сетевых запросов (погода, GitHub, ленты) использовать дисковый TTL-кэш (150 с – 15 мин) с отдачей просроченного кэша при оффлайне.
25. Тяжёлые пакетные задачи (генерация миниатюр обоев, параллельный скан источников) распараллеливать ограниченным пулом `std::min(6u, std::max(2u, std::thread::hardware_concurrency()))`.

### Нативные Linux/POSIX API вместо Python/Bash/AWK
26. Читать `/proc/stat`, `/proc/loadavg`, `/proc/uptime`, `/proc/diskstats`, `/proc/net/dev`, `/proc/net/wireless` напрямую через `open`/`read` и `std::from_chars` (в 30–50 раз быстрее `awk`).
27. В `/proc/meminfo` выходить из цикла сразу после нахождения `MemTotal`, `MemAvailable`, `SwapTotal`, `SwapFree` (читать ~15 строк вместо всего файла).
28. Частоту CPU читать из `/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq` (в 10 раз быстрее парсинга `/proc/cpuinfo`).
29. Топ-N процессов по RAM считать нативно через `opendir("/proc")` + `/proc/<pid>/statm` + `/proc/<pid>/comm` + `std::partial_sort` (0 спавнов `ps`).
30. Свободное место диска получать через `statvfs()` (0 спавнов `df`).
31. Локальный IPv4 получать через `getifaddrs()` + `inet_ntop(AF_INET, ...)` (0 спавнов `ip`).
32. Имя хоста, ядро и число потоков получать через `gethostname()`, `uname()`, `std::thread::hardware_concurrency()` (0 спавнов `uname`/`nproc`).
33. Вычисления дельт (CPU per-core, Disk MB/s, Net KB/s) держать внутри C++20 демона, отдавая в QML готовые значения.
34. Общаться с Hyprland напрямую через UNIX-сокет `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock` (`j/clients`, `j/monitors`, `[[BATCH]]...`) — < 0.4 мс вместо спавна `hyprctl`.
35. Общаться с `mpv` напрямую через его UNIX IPC-сокет (`get_property`, `set_property`, `seek`) — < 0.3 мс.
36. Использовать прямой `libsqlite3` (`-lsqlite3`, `sqlite3_prepare_v2`, параметризованные биндинги, `BEGIN IMMEDIATE`/`COMMIT`/`ROLLBACK`, `PRAGMA integrity_check`) вместо Python `sqlite3`.

### Файловая система, атомарность и парсинг
37. Все операции `std::filesystem` вызывать с `std::error_code` (битые симлинки и права доступа не бросают исключений).
38. Атомарная запись любых конфигов: разрешить симлинк через `fs::weakly_canonical`, создать родителя `fs::create_directories`, писать в `<path>.tmp.<pid>` и атомарно заменять через `fs::rename` под `flock()`.
39. При удалении в корзину (`fs::rename` в `~/.local/share/Trash/files`) обрабатывать `EXDEV` (разные разделы) фолбэком `copy_file` + `remove`.
40. Исключить `std::regex` и `std::stringstream` из горячих путей — использовать `std::string_view`, `find`, `std::from_chars` и `constexpr`-таблицы (Base64, URL percent-encode/decode, HEX, `shlex_split`).
41. Предвычислять тяжёлую математику в C++20 до отправки в QML (например, CIELAB-координаты палитр обоев, степени узлов графа, короткие имена файлов).
42. Фильтровать скрытые файлы (`.`-префикс) и временные (`*.tmp.*`) при обходе папок.
43. В распаковке архивов строго проверять path traversal (`..`), абсолютные пути и выход симлинков за целевую директорию.
44. Перед записью системных файлов (`scaling_governor`, `charge_control_end_threshold`, `pwm1_enable`) пробовать прямую запись и вызывать `pkexec` только при `EACCES`/`EPERM`.
45. Проверять `fs::equivalent` перед копированием файла поверх самого себя и очищать временные файлы `/tmp/devx-*` нативно через `fs::remove`.

---

## БЛОК B: Архитектура QML, память, процессы и Wayland (46–85)

### Компиляция, строгие типы и чистка
46. Ставить `pragma ComponentBehavior: Bound` в 1-ю строку каждого QML-файла + использовать явные квалифицированные `id` в делегатах.
47. Добавлять аннотации типов Qt 6 ко всем JS-функциям (`function dur(ms: int): int`) для AOT-компиляции `qmlcachegen`.
48. Удалять неиспользуемые `import` (`Quickshell`, `Quickshell.Io`, `QtQuick.Controls`, `QtQuick.Effects`, `QtMultimedia`, `../../services`) — ускоряет загрузку QML-модулей.
49. Удалять мёртвые свойства, пустые обработчики (`onMaximizeToggled: {}`) и дублированные кнопки/элементы.
50. Убирать дублирование однотипных кнопок/чипов внутри модуля в лёгкий `component LocalBtn` или общий `*_UX.qml`.

### Ленивая загрузка (`Loader`) — главный рычаг экономии RAM/VRAM
51. Оборачивать ВСЕ вкладки многовкладочных окон в ленивые `Loader` (`active: root.open && (currentTab === i || (visited[i] && !perfMode))`).
52. При переходе на ещё не загруженную вкладку с параметрами сохранять `_pendingAction` и применять его в `Loader.onLoaded`.
53. Оборачивать ВСЕ варианты внутри многовариантных виджетов (`*PackWidget.qml`) в `Component` + один `Loader { sourceComponent: activeVariantComp }` вместо `visible: variant === ...` (экономия 85–95% RAM/VRAM).
54. Оборачивать ВСЕ модальные окна, контекстные меню ПКМ, боковые ящики (`settingsDrawer`, `libraryDrawer`, `truthTable`), попапы (`quickPrefs`, `cellPopover`, `sqlHistory`, `creatorCard`), формы добавления/редактирования и пустые состояния в ленивые `Loader`.
55. Оборачивать вторичные `PanelWindow` (режим редактирования, выбор фото, модалки, пиксельная линейка) в `Loader { active: ... }`, чтобы не держать лишние Wayland-поверхности.
56. Оборачивать тяжёлые 3D-вьюпорты (`AetherLotus_UX`, `ChronosAstrolabe_UX`), `MangaEditChrome_UI`, `StudentInkFx_UI`, падающие лепестки и визуальные FX-оверлеи (`Impact Flash`, `Katana Slash`, `Shatter`, `Glitch`) в `Loader`, активные строго на время показа/анимации.
57. Оборачивать всплывающие тултипы и fallback-эмблемы иконок в `Loader { active: hovered }` / `Loader { active: img.status !== Image.Ready }`.
58. В конструкторах элементов (`CustomWidgetRenderer`) вместо одновременного создания 6 типов элементов на делегат использовать один `Loader` по `el.type`.
59. Выносить общий реестр `Component` на уровень корня (`Scope`), никогда не дублируя 20–30 `Component` внутри каждого элемента `Variants` и `editWin`.
60. В многостраничных книгах (`TelemetryPageFlip_UX`) загружать страницы лениво по мере открытия/перелистывания.

### Нулевой простой (0% Idle CPU/VRAM) и жизненный цикл
61. При закрытом окне (`!visible` / `!open`) гарантировать: 0 запущенных `Timer`, 0 `FrameAnimation`, 0 бесконечных `NumberAnimation`, 0 активных `--daemon` процессов.
62. Останавливать `clockTimer` и `nowMs`-таймеры, когда окно закрыто и нет активных расписаний/будильников.
63. В `CustomWidgetRenderer` запускать 1-сек таймер часов ТОЛЬКО если в спецификации реально есть элемент `type === "clock"`.
64. В `previewMode: true` останавливать все фоновые таймеры и сетевые процессы виджетов.
65. В часах без секунд (`HH:mm`) ставить интервал `Timer` 10–15 секунд вместо 1000 мс.
66. В `Component.onDestruction` останавливать все активные `Process`, `Timer`, `Animation`, сбрасывать захваченные системные состояния (например, Auto-DND) и сбрасывать несохранённые буферы (`flushProgress`, `flushDraftNow`).

### Файлы, процессы и Wayland/Hyprland
67. Заменять `Process { command: ["cat", path] }` и `sh -c cat` на нативный `FileView { blockLoading: false }`.
68. Всегда ставить `blockLoading: false` на `FileView`, чтобы чтение конфигов не фризило UI-поток.
69. Дебаунсить `FileView.onFileChanged` через 40–50 мс `Timer` (защита от двойного события записи), никогда не поллить конфиги таймером (600 мс) и не дёргать `watchChanges = false; watchChanges = true;`.
70. Убирать повторные `.reload()` в `Component.onCompleted`, если `FileView` уже автоматически загружает заданный `path`.
71. Заменять динамический `procFactory.createObject()` + `SplitParser { buf += chunk }` (O(N²) конкатенация) на статические переиспользуемые `Process` + `StdioCollector`.
72. Добавлять `onRunningChanged: if (!running) busy = false` как предохранитель от вечного зависания флагов `busy`/`loading` при сбое процесса.
73. Вводить счётчик поколений `renderGen` / `scanGen` / `feedToken` для асинхронных процессов — отбрасывать устаревшие ответы.
74. Использовать нативный `Hyprland.dispatch(...)` вместо `Quickshell.execDetached(["hyprctl", ...])` для частых кликов (фокус, закрытие, сворачивание).
75. В обработчике `Hyprland.onRawEvent` не перезапускать полный опрос клиентов на `activewindowv2` — достаточно обновить `activeWindowAddr` и `stateRevision++`.
76. Загружать одноразовые `caps` / метаданные один раз за сессию (`property bool capsLoaded: false`), а не при каждом открытии окна.
77. При закрытом окне откладывать сканирование тяжёлых каталогов (флеш-карточки, граф, установленные приложения) до первого открытия соответствующей вкладки.
78. Пробрасывать общие данные (`devices`, `sysStats`, `screenData`) сверху из сервиса/хоста в виджеты, чтобы 5 виджетов не дублировали одинаковый поллинг.
79. На `PanelWindow` всегда выставлять `WlrLayershell.keyboardFocus: visible ? ... : WlrKeyboardFocus.None` (иначе скрытое окно может перехватывать клавиатуру!).
80. На `PanelWindow` задавать осмысленный `WlrLayershell.namespace: "devx-..."` для правил Hyprland.
81. На неполноэкранных плавающих оверлеях/доках настраивать точный `mask: Region`, чтобы клики мимо проходили на рабочий стол.
82. Никогда не привязывать `PanelWindow.visible` к геометрическим свойствам дочерних элементов (`height`, `Translate.y`) — только к `open || animRunning || opacity > 0.01`.
83. Не анимировать `color` у самого `PanelWindow` (прозрачного Wayland-окна) — держать `PanelWindow.color: "transparent"` и анимировать `opacity` у дочернего `Rectangle` backdrop.
84. Заменять `Process { command: ["wl-copy", ...] }` для простого текста на `Quickshell.execDetached(["wl-copy", "--", text])` или `stdinEnabled: true` в хелпер.
85. Для авто-сброса временных статус-сообщений использовать один переиспользуемый `Timer` (2.5–3.5 с).

---

## БЛОК C: GPU SceneGraph, 60–144 FPS анимации, `MultiEffect` и шрифты (86–120)

### GPU-трансформации вместо перерасчёта верстки
86. Анимировать и сдвигать элементы строго через GPU `transform: Translate { x: ...; y: ... }` вместо изменения `x`, `y`, `anchors.*Margin` или `anchors.*Offset` (курсоры, лупы, прицелы, бегунки, слайдеры, пилюли вкладок, лучи, блики, сдвиг диска).
87. Анимировать масштабирование через GPU `scale` / `transform: Scale`, а не через `width`/`height` (кольца ударных волн, кнопки, карточки).
88. Никогда не вешать `Behavior on Layout.preferredWidth` / `Layout.preferredHeight` — это заставляет `RowLayout`/`ColumnLayout` пересчитывать весь лэйаут на каждом кадре.
89. Для непрерывных покадровых анимаций (физика графа, вращение турбины/ириса, затухание скорости карусели, мини-игры) использовать VSync `FrameAnimation` с `frameTime` вместо `Timer { interval: 16/33 }`.
90. Выносить `opacity` анимации на родительский контейнер `Item`, вместо того чтобы обновлять `opacity` на 8–10 дочерних `Rectangle` на каждом кадре (угловые скобки, линии скорости).
91. Никогда не вызывать `Qt.alpha(color, animProp)` на каждом кадре анимации — задавать статичный `color` и анимировать `opacity` (чистый GPU uniform, 0 аллокаций цвета).

### Шрифты, слои и GPU-батчинг
92. Использовать **только `Text.QtRendering`** (никогда не добавлять `Text.NativeRendering`).
93. Ставить `textFormat: Text.PlainText` на КАЖДОМ `Text` без HTML (и `textFormat: TextEdit.PlainText` на `TextEdit`/`TextArea` для кода, Markdown, JSON, OCR) — отключает парсер RichText и защищает от XSS/тормозов.
94. Включать `layer.enabled: true; layer.smooth: true` на корневой карточке окна **строго на время анимации полёта/морфинга** (`windowAnimating`), чтобы GPU двигал готовую текстуру без перерастеризации 200+ элементов, и выключать сразу после остановки.
95. Никогда не оставлять `layer.enabled: true` на контейнерах с текстом в покое.
96. Убирать `clip: true` с корневых карточек, делегатов таблиц/сеток (напр., 2000 ячеек DataGrid!), навигационных кнопок и контейнеров, где контент уже ограничен `elide` или `PreserveAspectFit` — каждый `clip: true` ломает GPU batching (Scissor Test).
97. Оставлять `clip: true` строго на `Flickable`/`ListView`/`GridView`, `TextInput` и контейнерах с реальной обрезкой (`crop`, диагональные срезы).
98. Убирать `antialiasing: true` с неповёрнутых `Rectangle` (в Qt 6 скруглённые прямоугольники сглажены нативно).
99. Округлять вычисляемые размеры контейнеров и окон через `Math.round(...)` (субпиксельные координаты мылят границы).
100. В фиксированных кнопках/бейджах заменять `anchors.centerIn: parent` у `Text` на `anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter`.

### `MultiEffect`, `Shape` и аппаратные трюки
101. У КАЖДОГО `MultiEffect` обеспечивать `layer.enabled: true; layer.smooth: true` на обоих `source` и `maskSource` пока эффект активен (`maskEnabled: visible && maskSource.layer.enabled`).
102. Не использовать `layer.samples: 4` на FBO-масках под Wayland (может давать пустой FBO) — при необходимости суперсэмплинга использовать `layer.textureSize: Qt.size(w*2, h*2)` на маске.
103. Переиспользовать **одну общую FBO-маску** для группы одинаковых элементов (например, 1 круглая маска на 5 мини-дисков револьвера вместо 5 FBO).
104. Выгружать `MultiEffect` (блюр, маски) в `perfMode` или когда окно закрыто (`visible: false`).
105. Заменять 81 `Rectangle` пиксельной лупы + `getImageData(9×9)` на ОДИН `Image` с `sourceClipRect: Qt.rect(px-4, py-4, 9, 9)` и `smooth: false` (чистый GPU-зум на 144 FPS).
106. Заменять полноэкранные `Canvas` прицелов и угловых клиньев (9 МБ VRAM!) на 2–4 чистых GPU `Rectangle` с `Translate` / `rotation: 45`.
107. Объединять несколько `Shape` на одной панели (тень + контур) в ОДИН `Shape` с несколькими `ShapePath`.
108. Заменять `Text.WrapAnywhere` на `Text.Wrap` (намного быстрее перенос строк в Qt).

### События мыши, `perfMode` и тактильная iOS-физика
109. Ставить `hoverEnabled: false` на всех `MouseArea`, которые не читают `containsMouse`.
110. Отключать `HoverHandler` (`enabled: motion && visible`) в `perfMode`, `reduceMotion` и во время перелистывания/анимаций.
111. Во ВСЕХ `Behavior` (`scale`, `color`, `border.color`, `opacity`, `x`, `y`, `width`, `rotation`) ставить `enabled: !perfMode && !reduceMotion && durMul > 0`.
112. Уменьшать число сегментов 3D-сеток (например, page-flip с 24 до 20) при сохранении плавности и кэшировать единичную `Qt.matrix4x4`.
113. Избегать вложенных `MouseArea` поверх тяжёлых эффектов; использовать `TapHandler` / `WheelHandler` / `DragHandler` там, где не нужен захват кликов.
114. Не держать одновременно две тяжёлые ветки UI (`perfMode` vs full) через `visible:` — переключать свойства или использовать `Loader`.
115. Для тактильных кнопок в стиле DevX (без стекла) использовать лёгкую iOS-пружину: `scale: pressed ? 0.94 : (hovered ? 1.025 : 1.0)`, `duration: pressed ? 90 : 220`, `Easing.OutBack (1.18)`.
116. Для сегментированных переключателей использовать одну скользящую капсулу на GPU `Translate` (`OutBack`, `overshoot: 0.72`).
117. Для слайдеров использовать GPU `Translate` на бегунке + утолщение/рост бегунка при `pressed` + поддержку колеса мыши `onWheel`.
118. Отключать декоративные halftone-точки, сканлайны, радужные блики, частицы и тени при `perfMode || solidSurfaces`.
119. При `isEmpty` / `dockOff` полностью размонтировать `PanelWindow` (`Variants { model: dockOff ? [] : Quickshell.screens }`) и обнулять `exclusiveZone: 0`.
120. Сбрасывать состояние `pressedIndex = -1` / `hoveredIndex = -1` при `onVisibleChanged: if (!visible)`.

---

## БЛОК D: Списки, `Repeater`, `Canvas` и медиа (121–150)

### Списки и `Repeater` без пересоздания делегатов
121. **НИКОГДА не передавать в `Repeater.model` inline-массив с реактивными свойствами** (`[{ label: "X", val: root.flag }]`) — при каждом клике/тике Qt уничтожает и пересоздаёт все делегаты и убивает `Behavior`! Модель должна быть статичной (`readonly property var`), а реактивные поля читаются внутри делегата.
122. Все статические массивы (вкладки, пресеты скоростей, режимы, кнопки действий, координаты ручек) выносить в `readonly property var` на уровне корня.
123. Для обновляемых числовых массивов фиксированной длины (16 ядер CPU, 5–6 цветов палитры, 3 топ-процесса) использовать **числовую модель** `model: Math.max(0, arr.length)` или `model: 5`, читая `arr[index]` внутри делегата — **0 пересозданий узлов на тиках**!
124. Оборачивать ВСЕ динамические числовые `model:` в `Math.max(0, ...)` (гарантированная защита от `WARN: Model size of -N is less than 0`).
125. На всех `ListView` и `GridView` включать: `reuseItems: true`, `pixelAligned: true`, `boundsBehavior: Flickable.StopAtBounds`, `interactive: contentHeight > height` и адекватный `cacheBuffer` (240–480).
126. В `Flickable` ставить `pixelAligned: true`, `boundsBehavior: Flickable.StopAtBounds`, `interactive: contentHeight > height`.
127. Кэшировать отфильтрованные массивы (`filteredModes`, `filteredCursors`, `filteredKeybinds`) в `readonly property var` вместо вызова JS-функции прямо в `ListView.model`.
128. Для длинных синхронизированных списков (текст песен 100+ строк) рендерить скользящее окно (`Repeater { model: 5 }` вокруг `activeIndex`) вместо всех строк сразу.
129. Сокращать мёртвые элементы в сетках: например, не создавать 18 точек halftone, если 9 из них имеют `width: 0` — передавать массив только из 9 видимых точек.
130. Не создавать 10 скрытых мини-эмблем в каждой из 10 карточек галереи (100 лишних деревьев!) — грузить ровно 1 эмблему через `Loader` по `id`.

### `Canvas` оптимизация
131. На каждом `Canvas` задавать `renderStrategy: Canvas.Cooperative` (избегает конкуренции с потоком рендера SceneGraph).
132. В начале каждого `onPaint` ставить защитный выход: `if (!visible || width <= 0 || height <= 0) return;`.
133. **Разделять статичный фон и динамику:** точечные сетки (4000–6600 точек!), шахматки, циферблаты, скринтоны, сканлайны выносить в отдельный `Canvas` с `layer.enabled: true` — рисуется 1 раз при ресайзе и кэшируется на GPU!
134. На динамическом `Canvas` (провода схем, FK-связи, графики, граф) рисовать ТОЛЬКО меняющуюся геометрию.
135. Внутри `onPaint` выносить все преобразования цветов (`String(col)`, `rgba(...)`, градиенты) ЗА пределы циклов `for`.
136. Батчить линии сетки: один `ctx.beginPath()`, цикл `moveTo`/`lineTo`, и ОДИН `ctx.stroke()` вместо десятков отдельных `stroke()`.
137. В halftone-точках группировать рисование по 3–4 уровням `globalAlpha` и отсекать дальние точки по квадрату расстояния (`dx*dx + dy*dy >= maxDSq`) без `Math.sqrt`.
138. При перетаскивании полосатого слайдера фиксировать ширину `Canvas` по ширине всего трека (`layer.enabled: true`) и обрезать его контейнером `slFill { clip: true }` — 0 вызовов `requestPaint()` при движении слайдера!
139. Заменять гигантские `Grid + Repeater(100)` (матрицы точек, 80-прямоугольниковые корешки) на один кэшированный `Canvas` с `layer.enabled: true`.
140. При чтении цвета пикселя с `Canvas` (`pixelProbe`) читать строго `1×1` (`getImageData(px, py, 1, 1)`), кэшировать последние целочисленные `(px, py)` и грузить `pixelProbe` лениво только при активной лупе/пипетке.

### Медиа (`Image`, `AnimatedImage`, иконки)
141. Всегда указывать `sourceSize` на `Image`, соразмерный слоту (напр. `Qt.size(160, 160)` для плиток, `Qt.size(480, 300)` для карточек, `Qt.size(768, 768)` для превью) — предотвращает аллокацию 32 МБ текстуры для 4K-картинки в слоте 100px!
142. Всегда ставить `asynchronous: true` и `cache: true` на `Image` превью и иконок (кроме одноразового замороженного скриншота, где нужен `cache: false`).
143. Никогда не создавать одновременно `Image` и `AnimatedImage` в каждом делегате сетки/карусели — использовать `Loader` с двумя `Component`.
144. Ставить `playing: isAnim && visible && !perfMode && (isSelected || isHovered)` на `AnimatedImage` в сетках (не крутить 20 GIF одновременно!).
145. Сбрасывать `source: ""` у скрытых/неактивных медиа-слотов, чтобы Qt освобождал текстуру.
146. Кэшировать результаты `Quickshell.iconPath(name, true)` в O(1) словарь `_iconPathCache` (`Object.create(null)`) на уровне сервиса/хоста.
147. В `DenpaReader` не клонировать словари `ratioByUrl`/`wideByUrl` при загрузке каждой страницы — мутировать `Object.create(null)` + `rev++`.
148. Предзагружать соседние 2–3 страницы в читалке строго когда читалка видима и готова (`shown && ready`).
149. На `Image` с `PreserveAspectCrop` избегать повторного масштабирования поверх `MultiEffect`, когда можно использовать `sourceSize`.
150. Не вызывать `loadImage()` на `Canvas` при выключенной функции, которой это изображение нужно.

---

## БЛОК E: JavaScript, структуры данных, привязки и анти-баг паттерны (151–180)

### Структуры данных и алгоритмическая сложность
151. Заменять линейные `findById(list, id)` по пресетам/профилям/действиям на O(1) словари (`Object.create(null)` или `readonly property var map`).
152. Строить O(1) обратные индексы (`_wsByPath`, `_pendingEditMap`, `_pendingDeleteSet`, `_desktopMetaCache`) вместо O(N) циклов внутри каждого делегата!
153. Использовать бинарный поиск O(log N) для поиска активной строки в отсортированных таймлайнах (лирика, события).
154. Предвычислять поисковые и отображаемые поля ОДИН раз при загрузке данных (`_lowName`, `_hay`, `_fileUrl`, `_sizeStr`, `_startMin`, `_endMin`) — 0 `.toLowerCase()`, `.split()`, `RegExp` в делегатах и циклах рендера!
155. Считать агрегаты за один проход (напр., количество пар на все 7 дней недели за 1 цикл вместо 7 проходов; разбор HEX за 1 вызов `analyzeHex` вместо 3).
156. Для графиков и историй использовать кольцевой буфер / мутацию массива на месте + `property int historyRev` вместо `.slice().concat()` каждую секунду (0 GC-спама).
157. При пустом фильтре и дефолтной сортировке возвращать исходный массив напрямую без копирования и `localeCompare`; для сортировки строк использовать быстрое `< / >` по `_lowName`.
158. В симуляторах (`LogicEngine`) и физике (`StudentGraphLayout`) кэшировать метаданные (`nodeMetas[i]`) до внутреннего цикла и не вызывать `_calcBounds()` на каждом тике физики (считать только по завершении).
159. Выносить все `RegExp` и таблицы констант в область видимости модуля `.pragma library` (0 перекомпиляций регулярок на вызов).
160. Добавлять ограниченный LRU-кэш (напр. 128 записей) для дорогих чистых преобразований (`StudentLatex.toRichHtml`).

### Борьба с GC, дебаунс и троттлинг
161. Убрать `JSON.parse(JSON.stringify(...))` из горячих путей (`stepClock`, `toggleInputNode`, перетаскивание элементов виджета, `What-If` слайдеры) — использовать поверхностное обновление или быструю структурную копию.
162. При перетаскивании элементов/слайдеров обновлять визуал локально в `onPositionChanged`, а тяжёлую запись/мутацию модели/сохранение вызывать строго в `onReleased` (или с троттлингом 30–60 мс).
163. Дебаунсить живой поиск (50–80 мс), live-превью LaTeX/рендера (120–400 мс) и запись конфигов (120–180 мс).
164. В `LiquidPillTrack_UX` и подобных измерителях не клонировать `Object.assign({}, measuredX)` в режиме `equalWidth: true` и выходить рано, если метрики не изменились.
165. В `applyCfg(d)` присваивать `root[k] = d[k]` только при `root[k] !== d[k]`, чтобы не триггерить лишние каскады биндингов.
166. Очищать устаревшие ключи дедупликации (`_sentAlerts`) при смене даты (защита от утечки памяти при многодневном аптайме).

### Кэширование токенов и математика
167. Кэшировать частые `Qt.alpha(...)`, `Qt.rgba(...)`, `glass(...)`, `Qt.lighter/darker(...)`, `r(...)`, `fs(...)` и `scaleX`/`scaleY` в `readonly property` на уровне корня модуля (убирает 30–60 повторных вычислений в делегатах).
168. Заменять `Math.sqrt(dx*dx + dy*dy) <= r` на `dx*dx + dy*dy <= r*r` (CIELAB-фильтр, halftone, коллизии).
169. Заменять `Math.pow(x, 10)` в 60–144 FPS циклах на явные умножения (`s2=x*x; s4=s2*s2; s4*s4*s2`).
170. Не вызывать `new Date()` в ежесекундных циклах по списку объектов и в текстовых биндингах — сравнивать целочисленные секунды дня (`h*3600 + m*60 + s`) и хранить готовую строку `clockStr`.
171. Всегда соблюдать единицы углов: `Item.rotation` в QML — в **градусах**, тригонометрия `Math.sin/cos` и `Canvas.arc` — в **радианах** (`deg = rad * 57.2957795`).
172. Защищать динамические длительности анимаций снизу (`Math.max(120, ...)`), чтобы при 100% нагрузке `duration` не уходил в `<= 0`.

### Типичные QML-баги, которые нужно вычищать при каждом аудите
173. **Цикл двустороннего биндинга `TextInput`/`TextArea`:** НИКОГДА не писать одновременно `text: model.val` и `onTextChanged: model.val = text` — использовать `onTextEdited` + `Connections` с проверкой `if (ed.text !== val) ed.text = val`.
174. **Гонка `onEditingFinished` в инспекторах:** при переключении выбранного элемента/таблицы `onEditingFinished` срабатывает уже для нового индекса — фиксировать `targetId` или коммитить до смены выделения.
175. **Потеря инлайн-правки ячейки:** коммитить инлайн-`TextInput` не только по `onAccepted`, но и по `onActiveFocusChanged: if (!activeFocus)`.
176. **Двойное срабатывание хоткеев:** не вешать одну и ту же клавишу одновременно в `Shortcut` и `Keys.onPressed` (держать единый центр в `FocusScope.Keys.onPressed`).
177. **Контраст светлой темы:** проверять `accent` при `!isDark` (`l > 0.48` -> `0.40`, без исключения для `sty.id === "system"`), убирать `Qt.lighter(c, 1.0)` в `onColor`, использовать порог `0.56`.
178. **Недостающие значения `undefined` -> `double`:** защищать все числовые биндинги фолбэками (`Number(x) || 0`, `x ?? 0`), чтобы в `qs log` не было `Unable to assign [undefined] to double`.
179. **Undo при перетаскивании:** снимать снимок `undoStack` ровно один раз при начале реального сдвига (`!_dragSnapTaken && moved`), а не на каждый пиксель и не забывать вообще.
180. **Отсутствие `ReferenceError` при пустых данных:** проверять `arr.length === 0`, `activeItem === null`, `loader.item !== null` на всех граничных ветках и проверять `activeDirty` перед закрытием редакторов.