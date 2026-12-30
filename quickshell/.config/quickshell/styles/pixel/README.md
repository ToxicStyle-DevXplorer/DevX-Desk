# Pixel OS — Concept & Visual Design Guide (`styles/pixel/`)

> **Hi-Bit Medieval RPG × Autumn Wood & Brass × Tarot Grimoire × Cozy CRT Terminal**  
> Полностью изолированный Concept Pack (`"id": "pixel"`, `"order": 13`, `"isolation": "strict"`, `"extends": "nothing"`).

---

## 1. Визуальная концепция

**Pixel OS** объединяет три тактильные эстетики в единый резкий, «дорогой» hi-bit / 16–128-bit интерфейс без мыла и дешёвого неона:

1. **Тёплое дерево, латунь и пергамент** (`Bar`, `LockScreen`, `Network Windmill`) — резные балки, золотые фаски, осенние лианы, ягоды, мох и мягкий пергаментный фон.
2. **Tarot Grimoire / Dark Art Nouveau** (`Wallpaper`) — обсидиан, глубокий бордовый бархат, тонкая латунная астролябия, веер карт Таро и чистое HD-окно обоев без визуального шума.
3. **Уютный CRT / Terminal акцент** (`style.json`, `addons/`) — строгая пиксельная сетка, острые углы (`r: 0.12`, `border: 2`), зелёный терминальный акцент `#22c55e`.

### Ключевые принципы
- **Резкость пикселя без мыла:** пиксель-арт и рамки рисуются на `Canvas` с `imageSmoothingEnabled = false` и привязкой к целому шагу `px`.
- **Чистый центр контента:** декоративные рамки и виньетки держатся строго по периметру и у нижнего края, не создавая полос или шума поверх обоев и текста.
- **Плавность 144 FPS:** непрерывные анимации (`dividerBeamCanvas`, костёр и искры в `PixelLock_UI`, астролябия, вращение лопастей мельницы) работают на GPU-трансформациях и VSync `FrameAnimation`, а статичные графические слои кэшируются через `layer.enabled: true`.

---

## 2. Мастер-палитры

### A. Базовые токены манифеста (`style.json`)
| Токен | Dark Mode | Light Mode |
|---|---|---|
| `bg` | `#080b09` | `#eff5f0` |
| `surface` | `#101712` | `#fbfdfb` |
| `text` | `#ecfdf3` | `#0d1a12` |
| `dim` | `#7da38a` | `#44634e` |
| `accent` | `#22c55e` | `#22c55e` |
| Геометрия | `r: 0.12`, `op: 0.98`, `border: 2`, `card: 1.1` | `anim: "minimal"`, `icon: "square"`, `sel: "outline"`, `sw: "fluent"` |

### B. Осеннее дерево и золото (`Bar`, `LockScreen`, `Network`)
| Роль | HEX |
|---|---|
| Обводка (Obsidian Outline) | `#1e1009` |
| Дерево (Dark / Mid / Light) | `#361d11` / `#5a341e` / `#825230` |
| Латунь и золото (Shadow / Mid / Bg / Rim) | `#87571c` / `#b8873d` / `#e8b64d` / `#fff0ba` |
| Пергамент (Base / Light) | `#f2e0ba` / `#fbf0d7` |
| Акценты (Crimson / Emerald / Lantern) | `#c82d3f` / `#1cc472` / `#ffd878` |

### C. Tarot Grimoire (`Wallpaper`)
| Роль | HEX |
|---|---|
| Обсидиан (Base / Deep / Panel / Slate) | `#0d0c12` / `#08070d` / `#14111b` / `#221d2b` |
| Бордовый бархат (Deep / Base / Wax) | `#3b0f18` / `#5c1a28` / `#7d1c2e` |
| Латунное золото (Dim / Base / Bright / Spec) | `#8f7222` / `#d4af37` / `#f4dc86` / `#f6df8f` |
| Слоновая кость и пергамент | `#f5ebd6` / `#efe2c6` / `#e0d2b6` |

---

## 3. Типографика и правила рендера

- **Шрифты:** `Silkscreen` (основной пиксельный UI / заголовки), `Pixelify Sans` (альтернативный display), `JetBrainsMono Nerd Font` (моно/код/иконки). Все шрифты поставляются в `font/.local/share/fonts/DevX-Desk/` (симлинк `~/.local/share/fonts/DevX-Desk`).
- **Рендер текста:** строго `Text.QtRendering` (Distance Field) и `textFormat: Text.PlainText`; **`Text.NativeRendering` запрещён**, `font.pixelSize` — только целые значения.
- **Слои и производительность:**
  - `layer.enabled: true` ставится только на чисто графические `Canvas` (без QML `Text`) либо временно на время анимации (например, `cardPopAnim.running` / `astrolabeSpinAnim.running`).
  - Все `Canvas` используют `renderStrategy: Canvas.Cooperative`.
  - В `perfMode` тяжёлые декорации (астролябия, созвездия, live-видеопревью) автоматически отключаются.

---

## 4. Состав Concept Pack (`styles/pixel/`)

Активные слоты определяются **строго** по `style.json` → `"overrides"` (режим `"isolation": "strict"`).

| Модуль / Слот | Точка входа | Визуальные особенности |
|---|---|---|
| **Bar** | `overrides/Bar/Bar.qml` | Верхняя деревянно-латунная панель (`edge: "top"`, `height: 46`, `margin: 10`), пергаментные элементы (`parchmentAlways: true`), осенние лианы (`vines: true`), пиксельный попап погоды (`PixelWeatherPopup_UI.qml`). |
| **ControlCenter** | `overrides/ControlCenter/ControlCenter.qml` | Правый центр управления (`anchor: "right"`) в единой RPG-рамке с общими синглтонами `SystemState` и `NotifService`. |
| **Network** | `overrides/Network/NetworkOverlay.qml` | Осенняя шапка с тремя вращающимися мельницами (`WindmillBanner_UI.qml`, скорость зависит от трафика), телеметрия RX/TX, вкладки Wi-Fi / Bluetooth / VPN Hub и оптимизированный пиксельный QR-код. |
| **Wallpaper** | `overrides/Wallpaper/WallpaperPicker.qml` | Полноэкранный hi-bit пикер **Tarot Grimoire**: живой предпросмотр HD-видео (`QtMultimedia` в ленивом `Loader`), `1920px` Lanczos-превью без мыла, чистая одинарная hairline-рамка и лёгкие GPU-градиенты без полос, детальная астролябия (`wheelPx: 2`), **128-bit Wall Shatter** (`WallpaperShatterFX_UX.qml` — старые обои трескаются и разлетаются на `6×4` блоков, открывая новые сзади), **Brawl Stars Case Reveal** (`WallpaperCaseReveal_UX.qml` — вылет карты в центр, импульсы с трещинами, разлёт 8 осколков, вспышка света на весь экран и смена обоев), веер из 7 карт Таро и панель **Grimoire**. Мгновенное переключение системных обоев через `devx-wall` (UNIX-сокет `mpvpaper` + фоновый `matugen`). |
| **Dashboard** | `overrides/Telemetry/Dashboard.qml` | Панель телеметрии / артбук (`Ctrl + Shift + \``). |
| **FileManager** | `overrides/FileManager/FileManager.qml` | Файловый менеджер (`Super + E`). |
| **LockScreen** | `lockscreen/PixelLock_UI.qml` | Эксклюзивный экран блокировки (`onlyForStyle: true`, `defaultLockStyle: "pixel_lock"`): 144 FPS GPU-вращающийся разделитель дня и ночи, непрерывные C¹-сплайн горы и холмы (`evalSpline` + `smin`), монолитный каменный утёс слева, рыцарь у костра с VSync `FrameAnimation` и 6 GPU-искрами. |
| **Addon** | `addons/PixelStatusRibbon.qml` | Опциональная 8-bit CRT-лента в углу (в `style.json` сейчас `"enabled": false`). |

> Защищённые слоты (`Settings`, `LockScreen`, `Power`) всегда остаются доступными в `strict`-режиме. Неперечисленные в `style.json` папки внутри `overrides/` не подхватываются сканером автоматически.

---

## 5. Проверка и применение

```bash
# Проверить манифест и активные оверрайды
~/.config/quickshell/scripts/settings_helper --scan-styles

# Пересканировать стили без перезапуска Quickshell
quickshell ipc call style rescan

# Проверить QML-файлы пакета
/usr/lib/qt6/bin/qmllint quickshell/.config/quickshell/styles/pixel/lockscreen/PixelLock_UI.qml
```
