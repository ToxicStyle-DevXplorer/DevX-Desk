import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "components/FileManager"
import "components/Player"
import "components/Settings"
import "components/YouTube"
import "theme"
import "services"
import "components/Bar"
import "components/island"
import "components/Telemetry"
import "components/ControlCenter"
import "components/Power"
import "components/Wallpaper"
import "components/Overview"
import "components/Shared"
import "components/shortcuts"
import "./components/Widgets"
import "components/StudentCompanion"
import "components/Network"
import "components/AudioMixer"
import "components/ScreenTools"
import "components/DevPorts"
import "components/HardwareLab"
import "components/AgentDrawer"
import "components/DeviceBridge"
import "components/DropShelf"
import "components/MediaLab"
import "components/VaultLab"
import "components/ActivityPulse"

ShellRoot {
    // --- Eager Style Slots (поддерживают overrides/<Slot>.qml и disabled[] в style.json) ---
    StyleSlot_UX {
        id: desktopWidgetsSlot
        slotName: "DesktopWidgets"
        defaultComponent: Component { DesktopWidgets {} }
    }
    StyleSlot_UX {
        id: barSlot
        slotName: "Bar"
        defaultComponent: Component { Bar {} }
    }
    IpcHandler {
        target: "bar"
        function reloadStyle(): void {
            Theme.reloadStylePacks();
            if (barSlot.item && typeof barSlot.item.reloadStyleConfig === "function") {
                barSlot.item.reloadStyleConfig();
            }
        }
    }

    // --- Универсальный хост кастомных аддонов активного Concept Pack + IPC `style` ---
    StyleAddonsHost_UX {
        id: styleAddonsHost
    }
    IpcHandler {
        target: "style"
        function rescan(): void {
            Theme.reloadStylePacks();
        }
        function use(styleId: string): void {
            if (!styleId || styleId === "") return;
            if (settingsSlot.item && typeof settingsSlot.item.applyPreset === "function") {
                settingsSlot.item.applyPreset(styleId);
            } else {
                Theme.applyStylePresetDirect(styleId);
            }
        }
        function list(): string {
            const packs = [];
            const all = Theme.allStylePresets;
            for (let i = 0; i < all.length; i++) {
                const p = all[i];
                packs.push({
                    id: p.id,
                    name: p.name,
                    sub: p.sub,
                    order: p.order,
                    isPack: Boolean(p.isPack),
                    overrides: Object.keys(p.overrides || {}),
                    disabled: p.disabled || [],
                    addons: (p.addons || []).map(function(a) { return a.id; })
                });
            }
            return JSON.stringify({
                activeStyle: Theme.uiStyleId,
                isolation: Theme.activeStyleIsolation,
                enabledSlots: Theme.activeStyleEnabledSlots,
                disabledSlots: Theme.activeStyleDisabledSlots,
                stylePacksLoaded: Theme.stylePacksLoaded,
                packs: packs,
                addons: styleAddonsHost.addonList(),
                disabled: Theme.activeStyleDisabledSlots,
                overrides: Object.keys(Theme.activeStyleOverrides || {}),
                errors: Theme.styleSlotErrors
            });
        }
        function toggle(addonId: string): void { styleAddonsHost.toggleAddon(addonId); }
        function open(addonId: string): void { styleAddonsHost.openAddon(addonId); }
        function close(addonId: string): void { styleAddonsHost.closeAddon(addonId); }
        function call(addonId: string, method: string, arg: string): void { styleAddonsHost.callAddon(addonId, method, arg || ""); }
    }

    StyleSlot_UX {
        id: mainIslandSlot
        slotName: "MainIsland"
        defaultComponent: Component { MainIsland {} }
    }
    StyleSlot_UX {
        id: shortcutsDockSlot
        slotName: "ShortcutsDock"
        defaultComponent: Component { ShortcutsDock {} }
    }
    // ControlCenter держим предзагруженным (в закрытом состоянии visible=false, 0% CPU),
    // чтобы открывался из BarDown_UI моментально за 1 кадр без фриза на компиляции 9 QML-файлов
    StyleSlot_UX {
        id: controlCenterSlot
        slotName: "ControlCenter"
        defaultComponent: Component { ControlCenter {} }
    }
    // Встроенный микро-редактор кода (visible=false в покое, 0% CPU — 0мс для морф-перехода из FileManager)
    StyleSlot_UX {
        id: codeEditorLoader
        slotName: "CodeEditor"
        defaultSource: Qt.resolvedUrl("components/CodeEditor/CodeEditorOverlay.qml")
    }
    // Встроенные студии DevX Studio Suite (StudioShell + правый StudioDock; hot-reload safe)
    StyleSlot_UX {
        id: studioShellLoader
        slotName: "StudioShell"
        defaultSource: Qt.resolvedUrl("components/Studios/StudioShell.qml")
    }
    StyleSlot_UX {
        id: studioDockLoader
        slotName: "StudioDock"
        defaultSource: Qt.resolvedUrl("components/Studios/StudioDock.qml")
    }

    Connections {
        target: StudioRouter
        function onReturnToFileManagerRequested(dirPath, filePath) {
            if (!Theme.isSlotEnabled("FileManager")) {
                console.info("[StylePack] Slot disabled in active style:", "FileManager");
                return;
            }
            fmUnloadTimer.stop();
            fileManagerLoader.pendingRestoreDir = dirPath || "";
            fileManagerLoader.pendingRestoreFile = filePath || "";
            if (!fileManagerLoader.when) {
                fileManagerLoader.when = true;
            }
            if (fileManagerLoader.item) {
                let d = fileManagerLoader.pendingRestoreDir;
                let f = fileManagerLoader.pendingRestoreFile;
                fileManagerLoader.pendingRestoreDir = "";
                fileManagerLoader.pendingRestoreFile = "";
                fileManagerLoader.item.restoreFromEditor(d, f);
            }
        }
        function onToggleWidgetsEditModeRequested() {
            if (!desktopWidgetsSlot.item) return;
            desktopWidgetsSlot.item.editMode = !desktopWidgetsSlot.item.editMode;
            desktopWidgetsSlot.item.persistWidgets();
        }
    }

    Connections {
        target: EditorService
        function onRequestFileManagerCheckForToggle() {
            if (fileManagerLoader.active && fileManagerLoader.item && fileManagerLoader.item.open) {
                let sel = fileManagerLoader.item.selectedItem;
                if (sel && !sel.isDir && fileManagerLoader.item.morphIntoEditor(sel)) {
                    return;
                }
            }
            EditorService.finishSmartToggleNoFm();
        }
        function onReturnToFileManagerRequested(dirPath, filePath) {
            if (!Theme.isSlotEnabled("FileManager")) {
                console.info("[StylePack] Slot disabled in active style:", "FileManager");
                return;
            }
            fmUnloadTimer.stop();
            fileManagerLoader.pendingRestoreDir = dirPath || "";
            fileManagerLoader.pendingRestoreFile = filePath || "";
            if (!fileManagerLoader.when) {
                fileManagerLoader.when = true;
            }
            if (fileManagerLoader.item) {
                let d = fileManagerLoader.pendingRestoreDir;
                let f = fileManagerLoader.pendingRestoreFile;
                fileManagerLoader.pendingRestoreDir = "";
                fileManagerLoader.pendingRestoreFile = "";
                fileManagerLoader.item.restoreFromEditor(d, f);
            }
        }
    }

    // --- Ленивые оверлеи с выгрузкой из RAM после закрытия (StyleSlot_UX: when=false -> 0% RAM) ---
    IpcHandler {
        target: "filemanager"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("FileManager")) {
                console.info("[StylePack] Slot disabled in active style:", "FileManager");
                return null;
            }
            if (!fileManagerLoader.when) {
                fmUnloadTimer.stop();
                fileManagerLoader.when = true;
            }
            return fileManagerLoader.item;
        }
        function toggle(): void {
            let it = _ensure();
            if (it) it.toggle();
        }
        function openPicker(filters: string, callbackId: string): void {
            if (!Theme.isSlotEnabled("FileManager")) {
                console.info("[StylePack] Slot disabled in active style:", "FileManager");
                return;
            }
            fmUnloadTimer.stop();
            fileManagerLoader.pendingPickerFilters = filters || "";
            fileManagerLoader.pendingPickerCallbackId = callbackId || "ipc";
            if (!fileManagerLoader.when) {
                fileManagerLoader.when = true;
            } else if (fileManagerLoader.item) {
                let fl = fileManagerLoader.pendingPickerFilters;
                let cb = fileManagerLoader.pendingPickerCallbackId;
                fileManagerLoader.pendingPickerFilters = "";
                fileManagerLoader.pendingPickerCallbackId = "";
                fileManagerLoader.item.openPicker(fl, cb);
            }
        }
    }

    Connections {
        target: StudentService
        function onFilePickerRequested(filters, callbackId) {
            if (!Theme.isSlotEnabled("FileManager")) {
                console.info("[StylePack] Slot disabled in active style:", "FileManager");
                return;
            }
            fmUnloadTimer.stop();
            fileManagerLoader.pendingPickerFilters = filters || [];
            fileManagerLoader.pendingPickerCallbackId = callbackId || "student-flashcards";
            if (!fileManagerLoader.when) {
                fileManagerLoader.when = true;
            } else if (fileManagerLoader.item) {
                let fl = fileManagerLoader.pendingPickerFilters;
                let cb = fileManagerLoader.pendingPickerCallbackId;
                fileManagerLoader.pendingPickerFilters = "";
                fileManagerLoader.pendingPickerCallbackId = "";
                fileManagerLoader.item.openPicker(fl, cb);
            }
        }
    }

    StyleSlot_UX {
        id: fileManagerLoader
        slotName: "FileManager"
        when: false
        property string pendingRestoreDir: ""
        property string pendingRestoreFile: ""
        property var pendingPickerFilters: ""
        property string pendingPickerCallbackId: ""
        defaultComponent: Component { FileManager {} }
        onLoaded: {
            if (pendingPickerCallbackId !== "") {
                let fl = pendingPickerFilters;
                let cb = pendingPickerCallbackId;
                pendingPickerFilters = "";
                pendingPickerCallbackId = "";
                if (item) item.openPicker(fl, cb);
            } else if (pendingRestoreDir !== "" || pendingRestoreFile !== "") {
                let d = pendingRestoreDir;
                let f = pendingRestoreFile;
                pendingRestoreDir = "";
                pendingRestoreFile = "";
                if (item) item.restoreFromEditor(d, f);
            }
        }
        Connections {
            target: fileManagerLoader.item
            ignoreUnknownSignals: true
            function onFilePicked(callbackId, path) {
                if (callbackId === "student-flashcards") {
                    StudentService.deliverPickedFile(callbackId, path);
                }
            }
            function onOpenChanged() {
                if (fileManagerLoader.item && fileManagerLoader.item.open) {
                    fmUnloadTimer.stop();
                } else if (!(EditorService.openedFromFileManager && EditorService.visible) && !(StudioRouter.visible && StudioRouter.navStack.length > 0)) {
                    fmUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: fmUnloadTimer
            interval: 550
            onTriggered: if ((!fileManagerLoader.item || !fileManagerLoader.item.open) && !(EditorService.openedFromFileManager && EditorService.visible) && !(StudioRouter.visible && StudioRouter.navStack.length > 0)) fileManagerLoader.when = false
        }
    }

    // --- Локальный музыкальный плеер (Super + H), ленивая загрузка с сохранением фонового звука ---
    IpcHandler {
        target: "player"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("Player")) {
                console.info("[StylePack] Slot disabled in active style:", "Player");
                return null;
            }
            if (!playerLoader.when) {
                playerUnloadTimer.stop();
                playerLoader.when = true;
            }
            return playerLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.openPlayer(); }
        function playPause(): void { let it = _ensure(); if (it) it.playPause(); }
        function next(): void { let it = _ensure(); if (it) it.nextTrack(); }
        function prev(): void { let it = _ensure(); if (it) it.prevTrack(); }
        function playFile(path: string): void { let it = _ensure(); if (it) { it.openPlayer(); it.playFile(path); } }
    }

    StyleSlot_UX {
        id: playerLoader
        slotName: "Player"
        when: false
        defaultComponent: Component { MusicPlayer {} }
        readonly property bool hasActiveAudio: item !== null && item.hasActiveAudio
        Connections {
            target: playerLoader.item
            ignoreUnknownSignals: true
            function onOpenChanged() {
                if (playerLoader.item && playerLoader.item.open) {
                    playerUnloadTimer.stop();
                } else if (!playerLoader.hasActiveAudio) {
                    playerUnloadTimer.restart();
                }
            }
            function onHasActiveAudioChanged() {
                if (!playerLoader.hasActiveAudio && (!playerLoader.item || !playerLoader.item.open)) {
                    playerUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: playerUnloadTimer
            interval: 600
            onTriggered: if (!playerLoader.item || (!playerLoader.item.open && !playerLoader.hasActiveAudio)) playerLoader.when = false
        }
    }

    // Предзагруженный Settings (в закрытом состоянии visible=false, 0% CPU).
    // allowDisable: false — защитный инвариант, Settings нельзя выключить через style.json disabled[].
    StyleSlot_UX {
        id: settingsSlot
        slotName: "Settings"
        allowDisable: false
        defaultComponent: Component { Settings {} }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { if (settingsSlot.item) settingsSlot.item.toggle(); }
        function power(): void { if (settingsSlot.item) settingsSlot.item.openPowerMenu(); }
        function powerAction(action: string): void { if (settingsSlot.item) settingsSlot.item.requestPower(action); }
        function setStyle(id: string): void {
            if (settingsSlot.item) settingsSlot.item.applyPreset(id);
            else Theme.applyStylePresetDirect(id);
        }
        function tab(name: string): void { if (settingsSlot.item) settingsSlot.item.openTab(name); }
        function perf(on: bool): void { if (settingsSlot.item) settingsSlot.item.perfMode = on; }
    }

    IpcHandler {
        target: "youtube"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("YouTube")) {
                console.info("[StylePack] Slot disabled in active style:", "YouTube");
                return null;
            }
            if (!youtubeLoader.when) {
                ytUnloadTimer.stop();
                youtubeLoader.when = true;
            }
            return youtubeLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (youtubeLoader.item) youtubeLoader.item.close(); }
    }

    StyleSlot_UX {
        id: youtubeLoader
        slotName: "YouTube"
        when: false
        defaultComponent: Component { YouTubeOverlay {} }
        readonly property bool hasBackgroundJob: item !== null && (item.inlineHasMedia || item.isDownloading || Boolean(item.mpvState && item.mpvState.running))
        onHasBackgroundJobChanged: {
            if (!hasBackgroundJob && (!item || !item.overlayVisible))
                ytUnloadTimer.restart();
        }
        Connections {
            target: youtubeLoader.item
            ignoreUnknownSignals: true
            function onOverlayVisibleChanged() {
                if (youtubeLoader.item && youtubeLoader.item.overlayVisible) {
                    ytUnloadTimer.stop();
                } else if (!youtubeLoader.hasBackgroundJob) {
                    ytUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: ytUnloadTimer
            interval: 550
            onTriggered: if (!youtubeLoader.item || (!youtubeLoader.item.overlayVisible && !youtubeLoader.hasBackgroundJob)) youtubeLoader.when = false
        }
    }

    // --- Bluetooth (Super + B) -> открывает вкладку Bluetooth в объединённом NetworkOverlay ---
    IpcHandler {
        target: "blueteeth"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("Network")) {
                console.info("[StylePack] Slot disabled in active style:", "Network");
                return null;
            }
            if (!networkLoader.when) {
                networkUnloadTimer.stop();
                networkLoader.when = true;
            }
            return networkLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggleTab(1); }
        function open(): void { let it = _ensure(); if (it) it.openTab(1); }
        function close(): void { if (networkLoader.item) networkLoader.item.close(); }
    }

    StyleSlot_UX {
        id: overviewLoader
        slotName: "Overview"
        when: false
        defaultComponent: Component { WorkspaceOverview {} }
        Component.onCompleted: if (SystemState.overviewOpen && Theme.isSlotEnabled("Overview")) when = true
        Connections {
            target: SystemState
            function onOverviewOpenChanged() {
                if (SystemState.overviewOpen && Theme.isSlotEnabled("Overview")) {
                    ovUnloadTimer.stop();
                    overviewLoader.when = true;
                } else {
                    ovUnloadTimer.start();
                }
            }
        }
        Timer {
            id: ovUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.overviewOpen) overviewLoader.when = false
        }
    }

    StyleSlot_UX {
        id: wallpaperLoader
        slotName: "Wallpaper"
        when: false
        defaultComponent: Component { WallpaperPicker {} }
        readonly property bool hasWsBindings: item !== null && item.wsWallpaperMap !== undefined && Object.keys(item.wsWallpaperMap || {}).length > 0
        Component.onCompleted: if (SystemState.wallpaperPickerOpen && Theme.isSlotEnabled("Wallpaper")) when = true
        onHasWsBindingsChanged: {
            if (!hasWsBindings && !SystemState.wallpaperPickerOpen)
                wallUnloadTimer.start();
        }
        Connections {
            target: SystemState
            function onWallpaperPickerOpenChanged() {
                if (SystemState.wallpaperPickerOpen && Theme.isSlotEnabled("Wallpaper")) {
                    wallUnloadTimer.stop();
                    wallpaperLoader.when = true;
                } else if (!wallpaperLoader.hasWsBindings) {
                    wallUnloadTimer.start();
                }
            }
        }
        Timer {
            id: wallUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.wallpaperPickerOpen && !wallpaperLoader.hasWsBindings) wallpaperLoader.when = false
        }
    }

    StyleSlot_UX {
        id: dashLoader
        slotName: "Dashboard"
        when: false
        defaultComponent: Component { Dashboard {} }
        readonly property bool hasBackgroundJob: item !== null && Boolean(item.fanBoostActive)
        Component.onCompleted: if (SystemState.dashboardOpen && Theme.isSlotEnabled("Dashboard")) when = true
        onHasBackgroundJobChanged: {
            if (!hasBackgroundJob && !SystemState.dashboardOpen)
                dashUnloadTimer.start();
        }
        Connections {
            target: SystemState
            function onDashboardOpenChanged() {
                if (SystemState.dashboardOpen && Theme.isSlotEnabled("Dashboard")) {
                    dashUnloadTimer.stop();
                    dashLoader.when = true;
                } else if (!dashLoader.hasBackgroundJob) {
                    dashUnloadTimer.start();
                }
            }
        }
        Timer {
            id: dashUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.dashboardOpen && !dashLoader.hasBackgroundJob) dashLoader.when = false
        }
    }

    StyleSlot_UX {
        id: powerLoader
        slotName: "Power"
        allowDisable: false
        when: false
        defaultComponent: Component { PowerMenu {} }
        readonly property bool hasBackgroundJob: item !== null && (item.timerRunning || item.watcherArmed || item.isGraceActive || item.keepAwake)
        Component.onCompleted: if (SystemState.powerMenuOpen) when = true
        onHasBackgroundJobChanged: {
            if (!hasBackgroundJob && !SystemState.powerMenuOpen) {
                powerUnloadTimer.start();
            }
        }
        Connections {
            target: SystemState
            function onPowerMenuOpenChanged() {
                if (SystemState.powerMenuOpen) {
                    powerUnloadTimer.stop();
                    powerLoader.when = true;
                } else if (!powerLoader.hasBackgroundJob) {
                    powerUnloadTimer.start();
                }
            }
        }
        Timer {
            id: powerUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.powerMenuOpen && !powerLoader.hasBackgroundJob) powerLoader.when = false
        }
    }

    // --- Помощник студента (Super + D): StudentService живёт постоянно в фоне (таймер, алерты, авто-DND),
    //     а тяжёлый UI грузится лениво и выгружается через 550ms после закрытия ---
    StyleSlot_UX {
        id: studentLoader
        slotName: "StudentCompanion"
        when: false
        defaultComponent: Component { StudentCompanion {} }
        Component.onCompleted: if (StudentService.visible && Theme.isSlotEnabled("StudentCompanion")) when = true
        Connections {
            target: StudentService
            function onVisibleChanged() {
                if (StudentService.visible && Theme.isSlotEnabled("StudentCompanion")) {
                    studentUnloadTimer.stop();
                    studentLoader.when = true;
                } else {
                    studentUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: studentUnloadTimer
            interval: 550
            onTriggered: if (!StudentService.visible) studentLoader.when = false
        }
    }

    // --- 1. Network & Bluetooth (Super + X / Super + B): Wi-Fi, VPN, QR, Bluetooth & Audio ---
    IpcHandler {
        target: "network"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("Network")) {
                console.info("[StylePack] Slot disabled in active style:", "Network");
                return null;
            }
            if (!networkLoader.when) {
                networkUnloadTimer.stop();
                networkLoader.when = true;
            }
            return networkLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggleTab(0); }
        function open(): void { let it = _ensure(); if (it) it.openTab(0); }
        function close(): void { if (networkLoader.item) networkLoader.item.close(); }
    }
    StyleSlot_UX {
        id: networkLoader
        slotName: "Network"
        when: false
        defaultComponent: Component { NetworkOverlay {} }
    }
    Connections {
        target: networkLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (networkLoader.item && networkLoader.item.overlayVisible) networkUnloadTimer.stop();
            else networkUnloadTimer.restart();
        }
    }
    Timer {
        id: networkUnloadTimer
        interval: 550
        onTriggered: if (!networkLoader.item || !networkLoader.item.overlayVisible) networkLoader.when = false
    }

    // --- 2. AudioMixer (Super + Shift + A): PipeWire per-app mixer, mic peak, card profiles ---
    IpcHandler {
        target: "audiomixer"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("AudioMixer")) {
                console.info("[StylePack] Slot disabled in active style:", "AudioMixer");
                return null;
            }
            if (!audioMixerLoader.when) {
                audioMixerUnloadTimer.stop();
                audioMixerLoader.when = true;
            }
            return audioMixerLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (audioMixerLoader.item) audioMixerLoader.item.close(); }
    }
    StyleSlot_UX {
        id: audioMixerLoader
        slotName: "AudioMixer"
        when: false
        defaultComponent: Component { AudioMixerOverlay {} }
    }
    Connections {
        target: audioMixerLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (audioMixerLoader.item && audioMixerLoader.item.overlayVisible) audioMixerUnloadTimer.stop();
            else audioMixerUnloadTimer.restart();
        }
    }
    Timer {
        id: audioMixerUnloadTimer
        interval: 550
        onTriggered: if (!audioMixerLoader.item || !audioMixerLoader.item.overlayVisible) audioMixerLoader.when = false
    }

    // --- 3. ScreenTools (Super + Shift + C): color picker, pixel ruler, OCR & translate ---
    IpcHandler {
        target: "screentools"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("ScreenTools")) {
                console.info("[StylePack] Slot disabled in active style:", "ScreenTools");
                return null;
            }
            if (!screenToolsLoader.when) {
                screenToolsUnloadTimer.stop();
                screenToolsLoader.when = true;
            }
            return screenToolsLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (screenToolsLoader.item) screenToolsLoader.item.close(); }
        function picker(): void { let it = _ensure(); if (it) it.pickColor(); }
        function ruler(): void { let it = _ensure(); if (it) it.openRuler(); }
        function ocr(): void { let it = _ensure(); if (it) it.runOcr(); }
    }
    StyleSlot_UX {
        id: screenToolsLoader
        slotName: "ScreenTools"
        when: false
        defaultComponent: Component { ScreenToolsOverlay {} }
    }
    Connections {
        target: screenToolsLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (screenToolsLoader.item && (screenToolsLoader.item.overlayVisible || screenToolsLoader.item.rulerOpen || screenToolsLoader.item.busy)) screenToolsUnloadTimer.stop();
            else screenToolsUnloadTimer.restart();
        }
        function onRulerOpenChanged() {
            if (screenToolsLoader.item && (screenToolsLoader.item.overlayVisible || screenToolsLoader.item.rulerOpen || screenToolsLoader.item.busy)) screenToolsUnloadTimer.stop();
            else screenToolsUnloadTimer.restart();
        }
        function onBusyChanged() {
            if (screenToolsLoader.item && (screenToolsLoader.item.overlayVisible || screenToolsLoader.item.rulerOpen || screenToolsLoader.item.busy)) screenToolsUnloadTimer.stop();
            else screenToolsUnloadTimer.restart();
        }
    }
    Timer {
        id: screenToolsUnloadTimer
        interval: 750
        onTriggered: if (!screenToolsLoader.item || (!screenToolsLoader.item.overlayVisible && !screenToolsLoader.item.rulerOpen && !screenToolsLoader.item.busy)) screenToolsLoader.when = false
    }

    // --- 4. DevPorts (Super + Shift + T): local ports, docker, systemd, logs, safe stop ---
    IpcHandler {
        target: "devports"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("DevPorts")) {
                console.info("[StylePack] Slot disabled in active style:", "DevPorts");
                return null;
            }
            if (!devPortsLoader.when) {
                devPortsUnloadTimer.stop();
                devPortsLoader.when = true;
            }
            return devPortsLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (devPortsLoader.item) devPortsLoader.item.close(); }
    }
    StyleSlot_UX {
        id: devPortsLoader
        slotName: "DevPorts"
        when: false
        defaultComponent: Component { DevPortsOverlay {} }
    }
    Connections {
        target: devPortsLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (devPortsLoader.item && devPortsLoader.item.overlayVisible) devPortsUnloadTimer.stop();
            else devPortsUnloadTimer.restart();
        }
    }
    Timer {
        id: devPortsUnloadTimer
        interval: 550
        onTriggered: if (!devPortsLoader.item || !devPortsLoader.item.overlayVisible) devPortsLoader.when = false
    }

    // --- 5. HardwareLab (Super + Shift + H): serial monitor, peripheral batteries, kb layer ---
    IpcHandler {
        target: "hardwarelab"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("HardwareLab")) {
                console.info("[StylePack] Slot disabled in active style:", "HardwareLab");
                return null;
            }
            if (!hardwareLabLoader.when) {
                hardwareLabUnloadTimer.stop();
                hardwareLabLoader.when = true;
            }
            return hardwareLabLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (hardwareLabLoader.item) hardwareLabLoader.item.close(); }
    }
    StyleSlot_UX {
        id: hardwareLabLoader
        slotName: "HardwareLab"
        when: false
        defaultComponent: Component { HardwareLabOverlay {} }
    }
    Connections {
        target: hardwareLabLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (hardwareLabLoader.item && hardwareLabLoader.item.overlayVisible) hardwareLabUnloadTimer.stop();
            else hardwareLabUnloadTimer.restart();
        }
    }
    Timer {
        id: hardwareLabUnloadTimer
        interval: 550
        onTriggered: if (!hardwareLabLoader.item || !hardwareLabLoader.item.overlayVisible) hardwareLabLoader.when = false
    }

    // --- 6. AgentDrawer (Super + grave): Quake top console (stays loaded after 1st open for session history) ---
    IpcHandler {
        target: "agentdrawer"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("AgentDrawer")) {
                console.info("[StylePack] Slot disabled in active style:", "AgentDrawer");
                return null;
            }
            if (!agentDrawerLoader.when) agentDrawerLoader.when = true;
            return agentDrawerLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (agentDrawerLoader.item) agentDrawerLoader.item.close(); }
    }
    StyleSlot_UX {
        id: agentDrawerLoader
        slotName: "AgentDrawer"
        when: false
        defaultComponent: Component { AgentDrawerOverlay {} }
    }

    // --- 7. DeviceBridge (Super + Shift + P): KDE Connect, LocalSend, scrcpy, ADB ---
    IpcHandler {
        target: "devicebridge"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("DeviceBridge")) {
                console.info("[StylePack] Slot disabled in active style:", "DeviceBridge");
                return null;
            }
            if (!deviceBridgeLoader.when) {
                deviceBridgeUnloadTimer.stop();
                deviceBridgeLoader.when = true;
            }
            return deviceBridgeLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (deviceBridgeLoader.item) deviceBridgeLoader.item.close(); }
    }
    StyleSlot_UX {
        id: deviceBridgeLoader
        slotName: "DeviceBridge"
        when: false
        defaultComponent: Component { DeviceBridgeOverlay {} }
    }
    Connections {
        target: deviceBridgeLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (deviceBridgeLoader.item && deviceBridgeLoader.item.overlayVisible) deviceBridgeUnloadTimer.stop();
            else deviceBridgeUnloadTimer.restart();
        }
    }
    Timer {
        id: deviceBridgeUnloadTimer
        interval: 550
        onTriggered: if (!deviceBridgeLoader.item || !deviceBridgeLoader.item.overlayVisible) deviceBridgeLoader.when = false
    }

    // --- 8. DropShelf (Super + Alt + I): floating shelf for files, images, text, URLs ---
    IpcHandler {
        target: "dropshelf"
        function _dispatch(action: string, argPath: string): void {
            if (!Theme.isSlotEnabled("DropShelf")) {
                console.info("[StylePack] Slot disabled in active style:", "DropShelf");
                return;
            }
            dropShelfUnloadTimer.stop();
            if (dropShelfLoader.active && dropShelfLoader.item) {
                dropShelfLoader.runAction(action, argPath);
            } else {
                dropShelfLoader.pendingAction = action;
                dropShelfLoader.pendingPath = argPath || "";
                dropShelfLoader.when = true;
                if (dropShelfLoader.item) dropShelfLoader.flushPending();
            }
        }
        function toggle(): void { _dispatch("toggle", ""); }
        function open(): void { _dispatch("open", ""); }
        function close(): void {
            dropShelfLoader.pendingAction = "";
            dropShelfLoader.pendingPath = "";
            if (dropShelfLoader.item) dropShelfLoader.item.close();
        }
        function addClipboard(): void { _dispatch("addClipboard", ""); }
        function addPath(path: string): void { _dispatch("addPath", path); }
    }
    StyleSlot_UX {
        id: dropShelfLoader
        slotName: "DropShelf"
        when: false
        property string pendingAction: ""
        property string pendingPath: ""
        function runAction(action, argPath) {
            if (!item) return;
            if (action === "toggle") item.toggle();
            else if (action === "open") item.open();
            else if (action === "addClipboard") item.addClipboard();
            else if (action === "addPath") item.addPath(argPath);
        }
        function flushPending() {
            if (!item || !pendingAction) return;
            let act = pendingAction;
            let p = pendingPath;
            pendingAction = "";
            pendingPath = "";
            runAction(act, p);
        }
        onItemChanged: if (item) flushPending()
        defaultComponent: Component { DropShelfOverlay {} }
    }
    Connections {
        target: dropShelfLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (dropShelfLoader.item && (dropShelfLoader.item.overlayVisible || dropShelfLoader.item.busy)) dropShelfUnloadTimer.stop();
            else dropShelfUnloadTimer.restart();
        }
        function onBusyChanged() {
            if (dropShelfLoader.item && (dropShelfLoader.item.overlayVisible || dropShelfLoader.item.busy)) dropShelfUnloadTimer.stop();
            else dropShelfUnloadTimer.restart();
        }
    }
    Timer {
        id: dropShelfUnloadTimer
        interval: 550
        onTriggered: if (!dropShelfLoader.item || (!dropShelfLoader.item.overlayVisible && !dropShelfLoader.item.busy)) dropShelfLoader.when = false
    }

    // --- 8b. MediaLab (Super + X): FFmpeg VA-API Compress / Trim / GIF / Audio ---
    IpcHandler {
        target: "medialab"
        function _ensure(): var {
            if (!Theme.isSlotEnabled("MediaLab")) {
                console.info("[StylePack] Slot disabled in active style:", "MediaLab");
                return null;
            }
            if (!medialabLoader.when) {
                medialabUnloadTimer.stop();
                medialabLoader.when = true;
            }
            return medialabLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function openFile(path: string): void { let it = _ensure(); if (it) it.openFile(path); }
        function openUrl(url: string): void { let it = _ensure(); if (it) it.openUrl(url); }
        function close(): void { if (medialabLoader.item) medialabLoader.item.close(); }
    }
    StyleSlot_UX {
        id: medialabLoader
        slotName: "MediaLab"
        when: false
        defaultComponent: Component { MediaLabOverlay {} }
    }
    Connections {
        target: medialabLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (medialabLoader.item && (medialabLoader.item.overlayVisible || medialabLoader.item.hasBackgroundJob)) medialabUnloadTimer.stop();
            else medialabUnloadTimer.restart();
        }
        function onRunningJobChanged() {
            if (medialabLoader.item && (medialabLoader.item.overlayVisible || medialabLoader.item.hasBackgroundJob)) medialabUnloadTimer.stop();
            else medialabUnloadTimer.restart();
        }
    }
    Timer {
        id: medialabUnloadTimer
        interval: 550
        onTriggered: if (!medialabLoader.item || (!medialabLoader.item.overlayVisible && !medialabLoader.item.hasBackgroundJob)) medialabLoader.when = false
    }

    // --- 8c. VaultLab (Super + I): Crypto Key Forge, KeePassXC, TOTP & Audit ---
    IpcHandler {
        target: "vaultlab"
        function _dispatch(action: string): void {
            if (!Theme.isSlotEnabled("VaultLab")) {
                console.info("[StylePack] Slot disabled in active style:", "VaultLab");
                return;
            }
            vaultlabUnloadTimer.stop();
            if (vaultlabLoader.active && vaultlabLoader.item) {
                vaultlabLoader.runAction(action);
                return;
            }
            vaultlabLoader.pendingAction = action;
            vaultlabLoader.when = true;
            if (vaultlabLoader.item) vaultlabLoader.flushPending();
        }
        function toggle(): void { _dispatch("toggle"); }
        function open(): void { _dispatch("open"); }
        function openGenerator(): void { _dispatch("openGenerator"); }
        function close(): void {
            vaultlabLoader.pendingAction = "";
            if (vaultlabLoader.item) vaultlabLoader.item.close();
        }
        function lock(): void {
            if (vaultlabLoader.item) vaultlabLoader.item.lock();
            else _dispatch("lock");
        }
    }
    StyleSlot_UX {
        id: vaultlabLoader
        slotName: "VaultLab"
        when: false
        property string pendingAction: ""
        function runAction(action: string): void {
            if (!item) return;
            if (action === "toggle") item.toggle();
            else if (action === "open") item.open();
            else if (action === "openGenerator") item.openGenerator();
            else if (action === "lock") item.lock();
        }
        function flushPending(): void {
            if (!item || !pendingAction) return;
            const act = pendingAction;
            pendingAction = "";
            runAction(act);
        }
        onItemChanged: if (item) flushPending()
        defaultComponent: Component { VaultLabOverlay {} }
    }
    Connections {
        target: vaultlabLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (vaultlabLoader.item && (vaultlabLoader.item.overlayVisible || vaultlabLoader.item.hasBackgroundJob)) vaultlabUnloadTimer.stop();
            else vaultlabUnloadTimer.restart();
        }
        function onHasBackgroundJobChanged() {
            if (vaultlabLoader.item && (vaultlabLoader.item.overlayVisible || vaultlabLoader.item.hasBackgroundJob)) vaultlabUnloadTimer.stop();
            else vaultlabUnloadTimer.restart();
        }
    }
    Timer {
        id: vaultlabUnloadTimer
        interval: 550
        onTriggered: if (!vaultlabLoader.item || (!vaultlabLoader.item.overlayVisible && !vaultlabLoader.item.hasBackgroundJob)) vaultlabLoader.when = false
    }

    // --- 8d. ActivityPulse (Super + N): Activity, Battery Impact & Wellbeing ---
    IpcHandler {
        target: "activitypulse"
        function _dispatch(action: string, argInt: int): void {
            if (!Theme.isSlotEnabled("ActivityPulse")) {
                console.info("[StylePack] Slot disabled in active style:", "ActivityPulse");
                return;
            }
            activityPulseUnloadTimer.stop();
            if (activityPulseLoader.active && activityPulseLoader.item) {
                activityPulseLoader.runAction(action, argInt);
                return;
            }
            activityPulseLoader.pendingAction = action;
            activityPulseLoader.pendingArg = argInt;
            activityPulseLoader.when = true;
            if (activityPulseLoader.item) activityPulseLoader.flushPending();
        }
        function toggle(): void { _dispatch("toggle", 0); }
        function open(): void { _dispatch("open", 0); }
        function openTab(idx: int): void { _dispatch("openTab", idx); }
        function close(): void {
            activityPulseLoader.pendingAction = "";
            if (activityPulseLoader.item) activityPulseLoader.item.close();
        }
        function togglePrivacy(): void { _dispatch("togglePrivacy", 0); }
    }
    StyleSlot_UX {
        id: activityPulseLoader
        slotName: "ActivityPulse"
        when: false
        property string pendingAction: ""
        property int pendingArg: 0
        function runAction(action: string, argInt: int): void {
            if (!item) return;
            if (action === "toggle") item.toggle();
            else if (action === "open") item.open();
            else if (action === "openTab") item.openTab(argInt);
            else if (action === "togglePrivacy") item.togglePrivacy();
        }
        function flushPending(): void {
            if (!item || !pendingAction) return;
            const act = pendingAction;
            const arg = pendingArg;
            pendingAction = "";
            runAction(act, arg);
        }
        onItemChanged: if (item) flushPending()
        defaultComponent: Component { ActivityPulseOverlay {} }
    }
    Connections {
        target: activityPulseLoader.item
        ignoreUnknownSignals: true
        function onOverlayVisibleChanged() {
            if (activityPulseLoader.item && (activityPulseLoader.item.overlayVisible || activityPulseLoader.item.hasBackgroundJob)) activityPulseUnloadTimer.stop();
            else activityPulseUnloadTimer.restart();
        }
    }
    Timer {
        id: activityPulseUnloadTimer
        interval: 550
        onTriggered: if (!activityPulseLoader.item || (!activityPulseLoader.item.overlayVisible && !activityPulseLoader.item.hasBackgroundJob)) activityPulseLoader.when = false
    }

    // --- 9. Per-Component Visual Style Overlay (ленивая загрузка, 0% CPU/VRAM в покое) ---
    Loader {
        id: componentStyleOverlayLoader
        property bool keepAlive: false
        active: Theme.styleEditorOpen || keepAlive
        sourceComponent: ComponentStyleOverlay_UI {}
    }
    Connections {
        target: Theme
        function onStyleEditorOpenChanged() {
            if (Theme.styleEditorOpen) {
                componentStyleUnloadTimer.stop();
                componentStyleOverlayLoader.keepAlive = true;
            } else {
                componentStyleUnloadTimer.interval = 450;
                componentStyleUnloadTimer.restart();
            }
        }
    }
    Timer {
        id: componentStyleUnloadTimer
        interval: 450
        onTriggered: {
            if (Theme.styleEditorOpen) return;
            if (componentStyleOverlayLoader.item && componentStyleOverlayLoader.item.windowOpacity > 0.01) {
                interval = 100;
                restart();
            } else {
                interval = 450;
                componentStyleOverlayLoader.keepAlive = false;
            }
        }
    }

    // --- 10. Auto-pause 4K video wallpapers (mpvpaper) when desktop is occluded (0% idle CPU) ---
    QtObject {
        id: mpvAutoPause
        readonly property string helperBin: decodeURIComponent(
            Qt.resolvedUrl("scripts/island_helper").toString().replace(/^file:\/\//, "")
        )
        function scheduleCheck(): void {
            mpvPauseDebounce.restart();
        }
        function applyNow(): void {
            const mode = SystemState.wallpaperPickerOpen ? "0" : "auto";
            Quickshell.execDetached([helperBin, "--mpvpaper-pause", mode]);
        }
    }

    Timer {
        id: mpvPauseDebounce
        interval: 140
        repeat: false
        onTriggered: mpvAutoPause.applyNow()
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged(): void { mpvAutoPause.scheduleCheck(); }
        function onRawEvent(event): void {
            const n = event ? String(event.name || "") : "";
            if (n === "workspace" || n === "workspacev2"
                || n === "openwindow" || n === "closewindow"
                || n === "movewindow" || n === "movewindowv2"
                || n === "fullscreen" || n === "changefloatingmode"
                || n === "minimize" || n === "activespecial"
                || n === "focusedmon" || n === "focusedmonv2") {
                mpvAutoPause.scheduleCheck();
            }
        }
    }

    Connections {
        target: SystemState
        function onWallpaperPickerOpenChanged(): void { mpvAutoPause.scheduleCheck(); }
    }

    Component.onCompleted: mpvAutoPause.scheduleCheck()
}

