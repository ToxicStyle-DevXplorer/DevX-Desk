# DevX-Desk — Architecture & File Map (Core / UI / UX)

Quick reference map for the entire project so you can immediately tell in VS Code Explorer **which folder owns what**, **which file is visual (`UI`)**, **which file is interactive/motion (`UX`)**, and **which file is state/backend (`Core` / `scripts` / `services`)**.

---

## 1. File Naming Convention

Inside `quickshell/.config/quickshell/components/<Module>/`:

| Suffix / Type | Responsibility | Examples |
| :--- | :--- | :--- |
| **`<Module>.qml`** (entry file) | **Core + Shell**: `PanelWindow`, `devx-ui.json` sync, state, IPC handlers, hotkeys, backend processes | `MusicPlayer.qml`, `Settings.qml`, `FileManager.qml`, `ClipboardHistory.qml`, `WorkspaceOverview.qml` |
| **`*_UI.qml`** | **Visuals (UI)**: panels, cards, tabs, toolbars, visualizers, drawers — pure presentation | `SettingsAppearance_UI.qml`, `MusicBottomDock_UI.qml`, `FileManagerPreview_UI.qml`, `ClipboardMonitor_UI.qml` |
| **`*_UX.qml`** | **Interaction & Motion (UX)**: physics, animations, drag/scratch, timelines, keyboard-reactive views | `MusicCdStage_UX.qml`, `MusicWaveform_UX.qml`, `FileManagerGridView_UX.qml`, `ClipboardTimeline_UX.qml`, `OverviewDragGhost_UX.qml` |
| **`scripts/*.py`** | **Python Backend**: filesystem ops, `mpv`+`MPRIS2`+lyrics, Hyprland/monitors, YouTube, weather, OCR | `music_backend.py`, `file_manager.py`, `settings_manager.py`, `yt_helper.py` |
| **`services/*.qml`** | **Global Singletons**: battery, network, audio, notifications, CPU/RAM stats (`SystemState.qml`) | `SystemState.qml`, `AudioService.qml`, `NetworkService.qml` |
| **`theme/Theme.qml`** | **Unified Theme Engine**: 12 OS styles, Light/Dark mode, Matugen dynamic colors, radii & typography | `theme/Theme.qml` |

---

## 2. Quickshell Entry Points (`quickshell/.config/quickshell/`)

- **`shell.qml`** — main shell root: mounts `Bar`, `MainIsland`, `DesktopWidgets`, `ControlCenter`, `Settings`, and lazy `Loader`s + `IpcHandler`s for all overlays (`Super+E`, `Super+H`, `Super+S`, `Super+V`, `Super+Tab`, `Super+Y`, etc.).
- **`lock.qml`** — standalone session lock process (`wl-session-lock`).
- **`screenshot.qml`** — standalone screenshot overlay process.
- **`*.json` in `quickshell/` root** — persisted user state:
  - `devx-ui.json` — global OS style, motion profile, transparency, `perfMode`, lock screen style (managed by `Settings`).
  - `music_state.json`, `filemanager_state.json`, `devx-power.json`, `island.json`, `widgets.json`, `screenshot.json`, `reminders.json`, `screentime.json` — per-module persisted state.

---

## 3. Component Folders (`components/`)

### `Player/` — Fullscreen Minimalist Music Player (`Super + H`)
- `MusicPlayer.qml` — **[Core]** `PanelWindow`, `mpv` + `MPRIS2` bridge, CAVA, library state, hotkeys, `devx-ui.json`.
- **UX:** `MusicCdStage_UX.qml` (spinning holographic CD, 3-phase disc insert ritual, 180° scratch kick, orbital mini-disc carousel), `MusicWaveform_UX.qml` (160-bar scrubber + hover lyric preview).
- **UI:** `MusicCava_UI.qml` (5-mode visualizer), `MusicLyrics_UI.qml` (6-mode synced lyrics + karaoke), `MusicBottomDock_UI.qml`, `MusicLibraryDrawer_UI.qml`, `MusicLibraryViews_UI.qml`, `MusicSettingsDrawer_UI.qml`.

### `Settings/` — System Settings (`Super + S`)
- `Settings.qml` — **[Core]** 12 OS styles & 12 motion profiles engine, `devx-ui.json` persistence, sidebar, and Tabs 0–2 (`Display`, `Cursor`, `Keybindings`).
- **UI:** `SettingsKit_UI.qml` (shared adaptive UI-kit), `SettingsWidgets_UI.qml`, `SettingsAppearance_UI.qml`, `SettingsMotion_UI.qml`, `SettingsScreenshot_UI.qml`, `SettingsLockScreen_UI.qml` (Tab 7: Lock Screen Studio with 10 styles & interactive live previews), plus `SScrollBar.qml`, `HalftonePattern.qml`, `WCard.qml`, `WDock.qml`.

### `FileManager/` — File Manager (`Super + E`)
- `FileManager.qml` — **[Core]** directory state, file clipboard, remembered path/hidden state, Manga FX engine, IPC.
- **UI:** `FileManagerTopBar_UI.qml`, `FileManagerSidebar_UI.qml`, `FileManagerPreview_UI.qml`, `FileManagerBottomBar_UI.qml`.
- **UX:** `FileManagerListView_UX.qml` (list + Clone Afterimage), `FileManagerGridView_UX.qml` (grid + directional kick physics).

### `Clipboard/` — NLE Clipboard Manager (`Super + V`)
- `ClipboardHistory.qml` — **[Core]** NLE Motion Engine, clipboard history, filters, OCR processes.
- **UI:** `ClipboardTransportBar_UI.qml`, `ClipboardMonitor_UI.qml`, `ClipboardInspector_UI.qml`.
- **UX:** `ClipboardTimeline_UX.qml` (multi-track magnetic timeline), `ClipboardDopesheet_UX.qml`.
- `clip_daemon.py`, `ocr_helper.py` — local clipboard daemon & OCR helpers.

### `Overview/` — Workspace Overview (`Super + Tab`)
- `WorkspaceOverview.qml` — **[Core]** Hyprland state, Tokyo Metro lines, workspace grid & Quick Peek.
- **UI:** `OverviewTopBar_UI.qml`, `OverviewDepartureBoard_UI.qml`.
- **UX:** `OverviewDragGhost_UX.qml` (soft-body wobble drag card).

### `YouTube/` — YouTube / Anime / Manga Overlay (`Super + Y`)
- `YouTubeOverlay.qml` — **[Core]** `PanelWindow`, inline `MediaPlayer`, `yt-dlp`/`mpv` jobs, subscriptions, hotkeys.
- **UI:** `YouTubeSidebar_UI.qml`, `YouTubeKeybindsModal_UI.qml`, `DenpaCard.qml`, `DenpaChip.qml`, `DenpaKey.qml`, `DenpaReader.qml`, `DenpaTxt.qml`.
- **UX:** `YouTubePlayerCard_UX.qml` (inline video player & scrubber).

### `Launcher/` — Fullscreen App Launcher (`Super + Space`)
- `AppLauncher.qml` — **[Core]** search engine, calculator/commands, `Shibuya Cut-In` animations & state.
- **UI:** `LauncherTopDock_UI.qml`, `LauncherHeroCard_UI.qml`.
- **UX:** `LauncherListMode_UX.qml`, `LauncherCardsMode_UX.qml`, `LauncherFlowMode_UX.qml`.
- `charms.js`, `emoji.py` — utility helpers & emoji database.

### `Fastfetch/` — Fastfetch Logo Picker
- `LogoPicker.qml` — **[Core]** picker state, 10 clipboard operations, logo directory scanner.
- **UI:** `LogoTopBar_UI.qml`.
- **UX:** `LogoSplitStage_UX.qml` (split terminal preview & interactive grid).

### `Screenshot/` — Screenshot Overlay
- `ScreenshotOverlay.qml` — **[Core]** capture modes (`region`/`window`/`screen`), save/copy, shutter flash.
- **UI:** `ScreenshotTopCard_UI.qml`, `ScreenshotDock_UI.qml`.
- **UX:** `ScreenshotSelection_UX.qml`, `ScreenshotLoupe_UX.qml` (9×9 pixel magnifier).

### `Bar/`, `ControlCenter/`, `Power/`, `Wallpaper/`, `Telemetry/`, `LockScreen/`, `island/`, `Widgets/`, `Shared/`
- **`Bar/`** — `Bar.qml` (Core), `BarUp_UI.qml`, `BarDown_UI.qml`.
- **`ControlCenter/`** — `ControlCenter.qml` (Core), `CcClockCard_UI.qml`, `CcWeatherCard_UI.qml`, `CcCalendarCard_UI.qml`, `CcConnectivityRow_UI.qml`, `CcMediaTab_UI.qml`, `CcNotifsTab_UI.qml`, `CcSystemStrip_UI.qml`, `CcNetworkPopover_UX.qml`.
- **`Power/`** — `PowerMenu.qml` (Core), `PowerHeader_UI.qml`, `PowerActionsWing_UI.qml`, `PowerTelemetryWing_UI.qml`, `PowerWatcherView_UX.qml`, `PowerTimerView_UX.qml`, `PowerSegmentedTrack_UX.qml`, `PowerToggle_UX.qml`.
- **`Wallpaper/`** — `WallpaperPicker.qml` (Core), `WallpaperHeader_UI.qml`, `WallpaperHeroPane_UI.qml`, `WallpaperGridPane_UI.qml`, `WallpaperCdDeck_UX.qml`, `WallpaperCarousel_UX.qml`.
- **`Telemetry/`** — `Dashboard.qml` (Core), `TelemetryArtbookShell_UI.qml`, `TelemetryHeader_UI.qml`, `TelemetryLeftWing_UI.qml`, `TelemetryCenterWing_UI.qml`, `TelemetryRightWing_UI.qml`, `TelemetryGraph_UI.qml`, `TelemetryPolygonPanel_UI.qml`, `TelemetryPageFlip_UX.qml`.
- **`LockScreen/`** — `LockScreen.qml`, `LockSurface.qml`, `SessionLock_Core.qml` (Core), `AetherLotus_UX.qml` (standalone 360° 3D glass lotus), `ChronosAstrolabe_UX.qml` (standalone 360° 3D crystal gyroscopic armillary) + 10 theme views (`LockAetherLotus_UI.qml`, `LockChronosAstrolabe_UI.qml`, `LockEditorialPoster_UI.qml`, `LockVinylDeck_UI.qml`, `LockPrismHud_UI.qml`, `LockPhonkTunnel_UI.qml`, `LockBiosMatrix_UI.qml`, `LockFighterHud_UI.qml`, `LockSynthHorizon_UI.qml`, `LockCyberVault_UI.qml`) + `lyrics_sync.py`.
- **`island/`** — `MainIsland.qml` (Core), `IslandExpandedView_UI.qml`, `IslandNotificationToast_UI.qml`, `ClockFilter_UI.qml`, `FeedsFilter_UI.qml`, `NotifsFilter_UI.qml`, `DetachedPill_UX.qml`, plus domain subfolders (`Devx/`, `Media/`, `Network/`, `Pomo/`, `System/`, `Weather/`).
- **`Widgets/`** — `DesktopWidgets.qml` + `OneUI/` and `MaterialYou/` desktop widgets.
- **`Shared/`** — `MangaEditChrome_UI.qml`, `LiquidPillTrack_UX.qml`, and `WindowControls_UI.qml` (reusable left-side Red/Yellow/Green window controls with `showWindowControls` & `hiddenWindowControlsClasses` exclusion support).
- **`CodeEditor/`** — Built-in surgical micro-editor (`Super + N`, seamless morph from `FileManager`): `CodeEditorOverlay.qml` (Core + morph engine), `EditorCanvas.qml` (TextEdit + virtualized gutter + optional `SyntaxHighlighterBridge_UX.qml`), `EditorTopBar.qml`, `EditorStatusBar.qml`, `EditorStylePicker.qml`, powered by `services/EditorService.qml` and CLI `~/.local/bin/qedit`.
- **`shortcuts/`** — Bottom manga-edit app dock («Ярлыки приложений»): `ShortcutsDock.qml` (Core + Hyprland running/`special:minimized` tracker + `shortcuts.json`), `ShortcutsItem_UI.qml` (4 hover modes & state slashes), `ShortcutsFx_UX.qml` (4 launch animations + Static filter), `ShortcutsContextMenu_UI.qml` (RMB context menu).

---

## 4. System Configs Outside Quickshell

- `hypr/.config/hypr/` — Hyprland config (`hyprland.lua`, `colors.lua`, `hypridle.conf`).
- `matugen/.config/matugen/` — dynamic palette templates (`config.toml`, `templates/`).
- `kitty/`, `btop/`, `cava/`, `fastfetch/`, `fuzzel/`, `gtk/`, `font/` — terminal, utility, GTK & font configs.
- `install.sh` — portable Stow-based installer.
