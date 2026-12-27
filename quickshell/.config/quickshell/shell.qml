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
    DesktopWidgets { id: desktopWidgets }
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
    MainIsland {}
    ShortcutsDock {}
    // ControlCenter держим предзагруженным (в закрытом состоянии visible=false, 0% CPU),
    // чтобы открывался из BarDown_UI моментально за 1 кадр без фриза на компиляции 9 QML-файлов
    ControlCenter {}
    // Встроенный микро-редактор кода (visible=false в покое, 0% CPU — 0мс для морф-перехода из FileManager)
    // Загружается через Qt.resolvedUrl для безопасного hot-reload без перезапуска Quickshell
    Loader {
        id: codeEditorLoader
        active: true
        source: Qt.resolvedUrl("components/CodeEditor/CodeEditorOverlay.qml")
    }
    // Встроенные студии DevX Studio Suite (StudioShell + правый StudioDock; hot-reload safe)
    Loader {
        id: studioShellLoader
        active: true
        source: Qt.resolvedUrl("components/Studios/StudioShell.qml")
    }
    Loader {
        id: studioDockLoader
        active: true
        source: Qt.resolvedUrl("components/Studios/StudioDock.qml")
    }

    Connections {
        target: StudioRouter
        function onReturnToFileManagerRequested(dirPath, filePath) {
            fmUnloadTimer.stop();
            fileManagerLoader.pendingRestoreDir = dirPath || "";
            fileManagerLoader.pendingRestoreFile = filePath || "";
            if (!fileManagerLoader.active) {
                fileManagerLoader.active = true;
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
            desktopWidgets.editMode = !desktopWidgets.editMode;
            desktopWidgets.persistWidgets();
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
            fmUnloadTimer.stop();
            fileManagerLoader.pendingRestoreDir = dirPath || "";
            fileManagerLoader.pendingRestoreFile = filePath || "";
            if (!fileManagerLoader.active) {
                fileManagerLoader.active = true;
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

    // --- Ленивые оверлеи с выгрузкой из RAM после закрытия ---
    IpcHandler {
        target: "filemanager"
        function _ensure(): var {
            if (!fileManagerLoader.active) {
                fmUnloadTimer.stop();
                fileManagerLoader.active = true;
            }
            return fileManagerLoader.item;
        }
        function toggle(): void {
            let it = _ensure();
            if (it) it.toggle();
        }
        function openPicker(filters: string, callbackId: string): void {
            fmUnloadTimer.stop();
            fileManagerLoader.pendingPickerFilters = filters || "";
            fileManagerLoader.pendingPickerCallbackId = callbackId || "ipc";
            if (!fileManagerLoader.active) {
                fileManagerLoader.active = true;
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
            fmUnloadTimer.stop();
            fileManagerLoader.pendingPickerFilters = filters || [];
            fileManagerLoader.pendingPickerCallbackId = callbackId || "student-flashcards";
            if (!fileManagerLoader.active) {
                fileManagerLoader.active = true;
            } else if (fileManagerLoader.item) {
                let fl = fileManagerLoader.pendingPickerFilters;
                let cb = fileManagerLoader.pendingPickerCallbackId;
                fileManagerLoader.pendingPickerFilters = "";
                fileManagerLoader.pendingPickerCallbackId = "";
                fileManagerLoader.item.openPicker(fl, cb);
            }
        }
    }

    Loader {
        id: fileManagerLoader
        active: false
        property string pendingRestoreDir: ""
        property string pendingRestoreFile: ""
        property var pendingPickerFilters: ""
        property string pendingPickerCallbackId: ""
        sourceComponent: FileManager {}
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
            onTriggered: if ((!fileManagerLoader.item || !fileManagerLoader.item.open) && !(EditorService.openedFromFileManager && EditorService.visible) && !(StudioRouter.visible && StudioRouter.navStack.length > 0)) fileManagerLoader.active = false
        }
    }

    // --- Локальный музыкальный плеер (Super + H), ленивая загрузка с сохранением фонового звука ---
    IpcHandler {
        target: "player"
        function _ensure(): var {
            if (!playerLoader.active) {
                playerUnloadTimer.stop();
                playerLoader.active = true;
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

    Loader {
        id: playerLoader
        active: false
        sourceComponent: MusicPlayer {}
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
            onTriggered: if (!playerLoader.item || (!playerLoader.item.open && !playerLoader.hasActiveAudio)) playerLoader.active = false
        }
    }

    // Предзагруженный Settings (в закрытом состоянии visible=false, 0% CPU),
    // чтобы открывался по Super+S моментально за 1 кадр без фриза на компиляции 8900 строк QML
    Settings { id: settingsWin }

    IpcHandler {
        target: "settings"
        function toggle(): void { settingsWin.toggle(); }
        function power(): void { settingsWin.openPowerMenu(); }
        function powerAction(action: string): void { settingsWin.requestPower(action); }
        function setStyle(id: string): void { settingsWin.applyPreset(id); }
        function tab(name: string): void { settingsWin.openTab(name); }
        function perf(on: bool): void { settingsWin.perfMode = on; }
    }

    IpcHandler {
        target: "youtube"
        function _ensure(): var {
            if (!youtubeLoader.active) {
                ytUnloadTimer.stop();
                youtubeLoader.active = true;
            }
            return youtubeLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (youtubeLoader.item) youtubeLoader.item.close(); }
    }

    Loader {
        id: youtubeLoader
        active: false
        sourceComponent: YouTubeOverlay {}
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
            onTriggered: if (!youtubeLoader.item || (!youtubeLoader.item.overlayVisible && !youtubeLoader.hasBackgroundJob)) youtubeLoader.active = false
        }
    }

    // --- Bluetooth (Super + B) -> открывает вкладку Bluetooth в объединённом NetworkOverlay ---
    IpcHandler {
        target: "blueteeth"
        function _ensure(): var {
            if (!networkLoader.active) {
                networkUnloadTimer.stop();
                networkLoader.active = true;
            }
            return networkLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggleTab(1); }
        function open(): void { let it = _ensure(); if (it) it.openTab(1); }
        function close(): void { if (networkLoader.item) networkLoader.item.close(); }
    }

    Loader {
        id: overviewLoader
        active: false
        sourceComponent: WorkspaceOverview {}
        Component.onCompleted: if (SystemState.overviewOpen) active = true
        Connections {
            target: SystemState
            function onOverviewOpenChanged() {
                if (SystemState.overviewOpen) {
                    ovUnloadTimer.stop();
                    overviewLoader.active = true;
                } else {
                    ovUnloadTimer.start();
                }
            }
        }
        Timer {
            id: ovUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.overviewOpen) overviewLoader.active = false
        }
    }

    Loader {
        id: wallpaperLoader
        active: false
        sourceComponent: WallpaperPicker {}
        readonly property bool hasWsBindings: item !== null && item.wsWallpaperMap !== undefined && Object.keys(item.wsWallpaperMap || {}).length > 0
        Component.onCompleted: if (SystemState.wallpaperPickerOpen) active = true
        onHasWsBindingsChanged: {
            if (!hasWsBindings && !SystemState.wallpaperPickerOpen)
                wallUnloadTimer.start();
        }
        Connections {
            target: SystemState
            function onWallpaperPickerOpenChanged() {
                if (SystemState.wallpaperPickerOpen) {
                    wallUnloadTimer.stop();
                    wallpaperLoader.active = true;
                } else if (!wallpaperLoader.hasWsBindings) {
                    wallUnloadTimer.start();
                }
            }
        }
        Timer {
            id: wallUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.wallpaperPickerOpen && !wallpaperLoader.hasWsBindings) wallpaperLoader.active = false
        }
    }

    Loader {
        id: dashLoader
        active: false
        sourceComponent: Dashboard {}
        readonly property bool hasBackgroundJob: item !== null && Boolean(item.fanBoostActive)
        Component.onCompleted: if (SystemState.dashboardOpen) active = true
        onHasBackgroundJobChanged: {
            if (!hasBackgroundJob && !SystemState.dashboardOpen)
                dashUnloadTimer.start();
        }
        Connections {
            target: SystemState
            function onDashboardOpenChanged() {
                if (SystemState.dashboardOpen) {
                    dashUnloadTimer.stop();
                    dashLoader.active = true;
                } else if (!dashLoader.hasBackgroundJob) {
                    dashUnloadTimer.start();
                }
            }
        }
        Timer {
            id: dashUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.dashboardOpen && !dashLoader.hasBackgroundJob) dashLoader.active = false
        }
    }

    Loader {
        id: powerLoader
        active: false
        sourceComponent: PowerMenu {}
        readonly property bool hasBackgroundJob: item !== null && (item.timerRunning || item.watcherArmed || item.isGraceActive || item.keepAwake)
        Component.onCompleted: if (SystemState.powerMenuOpen) active = true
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
                    powerLoader.active = true;
                } else if (!powerLoader.hasBackgroundJob) {
                    powerUnloadTimer.start();
                }
            }
        }
        Timer {
            id: powerUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.powerMenuOpen && !powerLoader.hasBackgroundJob) powerLoader.active = false
        }
    }

    // --- Помощник студента (Super + D): StudentService живёт постоянно в фоне (таймер, алерты, авто-DND),
    //     а тяжёлый UI грузится лениво и выгружается через 550ms после закрытия ---
    Loader {
        id: studentLoader
        active: false
        sourceComponent: Component {
            StudentCompanion {}
        }
        Component.onCompleted: if (StudentService.visible) active = true
        Connections {
            target: StudentService
            function onVisibleChanged() {
                if (StudentService.visible) {
                    studentUnloadTimer.stop();
                    studentLoader.active = true;
                } else {
                    studentUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: studentUnloadTimer
            interval: 550
            onTriggered: if (!StudentService.visible) studentLoader.active = false
        }
    }

    // --- 1. Network & Bluetooth (Super + X / Super + B): Wi-Fi, VPN, QR, Bluetooth & Audio ---
    IpcHandler {
        target: "network"
        function _ensure(): var {
            if (!networkLoader.active) {
                networkUnloadTimer.stop();
                networkLoader.active = true;
            }
            return networkLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggleTab(0); }
        function open(): void { let it = _ensure(); if (it) it.openTab(0); }
        function close(): void { if (networkLoader.item) networkLoader.item.close(); }
    }
    LazyLoader {
        id: networkLoader
        active: false
        component: Component { NetworkOverlay {} }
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
        onTriggered: if (!networkLoader.item || !networkLoader.item.overlayVisible) networkLoader.active = false
    }

    // --- 2. AudioMixer (Super + Shift + A): PipeWire per-app mixer, mic peak, card profiles ---
    IpcHandler {
        target: "audiomixer"
        function _ensure(): var {
            if (!audioMixerLoader.active) {
                audioMixerUnloadTimer.stop();
                audioMixerLoader.active = true;
            }
            return audioMixerLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (audioMixerLoader.item) audioMixerLoader.item.close(); }
    }
    LazyLoader {
        id: audioMixerLoader
        active: false
        component: Component { AudioMixerOverlay {} }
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
        onTriggered: if (!audioMixerLoader.item || !audioMixerLoader.item.overlayVisible) audioMixerLoader.active = false
    }

    // --- 3. ScreenTools (Super + Shift + C): color picker, pixel ruler, OCR & translate ---
    IpcHandler {
        target: "screentools"
        function _ensure(): var {
            if (!screenToolsLoader.active) {
                screenToolsUnloadTimer.stop();
                screenToolsLoader.active = true;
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
    LazyLoader {
        id: screenToolsLoader
        active: false
        component: Component { ScreenToolsOverlay {} }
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
        onTriggered: if (!screenToolsLoader.item || (!screenToolsLoader.item.overlayVisible && !screenToolsLoader.item.rulerOpen && !screenToolsLoader.item.busy)) screenToolsLoader.active = false
    }

    // --- 4. DevPorts (Super + Shift + T): local ports, docker, systemd, logs, safe stop ---
    IpcHandler {
        target: "devports"
        function _ensure(): var {
            if (!devPortsLoader.active) {
                devPortsUnloadTimer.stop();
                devPortsLoader.active = true;
            }
            return devPortsLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (devPortsLoader.item) devPortsLoader.item.close(); }
    }
    LazyLoader {
        id: devPortsLoader
        active: false
        component: Component { DevPortsOverlay {} }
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
        onTriggered: if (!devPortsLoader.item || !devPortsLoader.item.overlayVisible) devPortsLoader.active = false
    }

    // --- 5. HardwareLab (Super + Shift + H): serial monitor, peripheral batteries, kb layer ---
    IpcHandler {
        target: "hardwarelab"
        function _ensure(): var {
            if (!hardwareLabLoader.active) {
                hardwareLabUnloadTimer.stop();
                hardwareLabLoader.active = true;
            }
            return hardwareLabLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (hardwareLabLoader.item) hardwareLabLoader.item.close(); }
    }
    LazyLoader {
        id: hardwareLabLoader
        active: false
        component: Component { HardwareLabOverlay {} }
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
        onTriggered: if (!hardwareLabLoader.item || !hardwareLabLoader.item.overlayVisible) hardwareLabLoader.active = false
    }

    // --- 6. AgentDrawer (Super + grave): Quake top console (stays loaded after 1st open for session history) ---
    IpcHandler {
        target: "agentdrawer"
        function _ensure(): var {
            if (!agentDrawerLoader.active) agentDrawerLoader.active = true;
            return agentDrawerLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (agentDrawerLoader.item) agentDrawerLoader.item.close(); }
    }
    LazyLoader {
        id: agentDrawerLoader
        active: false
        component: Component { AgentDrawerOverlay {} }
    }

    // --- 7. DeviceBridge (Super + Shift + P): KDE Connect, LocalSend, scrcpy, ADB ---
    IpcHandler {
        target: "devicebridge"
        function _ensure(): var {
            if (!deviceBridgeLoader.active) {
                deviceBridgeUnloadTimer.stop();
                deviceBridgeLoader.active = true;
            }
            return deviceBridgeLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (deviceBridgeLoader.item) deviceBridgeLoader.item.close(); }
    }
    LazyLoader {
        id: deviceBridgeLoader
        active: false
        component: Component { DeviceBridgeOverlay {} }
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
        onTriggered: if (!deviceBridgeLoader.item || !deviceBridgeLoader.item.overlayVisible) deviceBridgeLoader.active = false
    }

    // --- 8. DropShelf (Super + Alt + I): floating shelf for files, images, text, URLs ---
    IpcHandler {
        target: "dropshelf"
        function _dispatch(action: string, argPath: string): void {
            dropShelfUnloadTimer.stop();
            if (dropShelfLoader.active && dropShelfLoader.item) {
                dropShelfLoader.runAction(action, argPath);
            } else {
                dropShelfLoader.pendingAction = action;
                dropShelfLoader.pendingPath = argPath || "";
                dropShelfLoader.active = true;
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
    LazyLoader {
        id: dropShelfLoader
        active: false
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
        component: Component { DropShelfOverlay {} }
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
        onTriggered: if (!dropShelfLoader.item || (!dropShelfLoader.item.overlayVisible && !dropShelfLoader.item.busy)) dropShelfLoader.active = false
    }

    // --- 8b. MediaLab (Super + X): FFmpeg VA-API Compress / Trim / GIF / Audio ---
    IpcHandler {
        target: "medialab"
        function _ensure(): var {
            if (!medialabLoader.active) {
                medialabUnloadTimer.stop();
                medialabLoader.active = true;
            }
            return medialabLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function openFile(path: string): void { let it = _ensure(); if (it) it.openFile(path); }
        function openUrl(url: string): void { let it = _ensure(); if (it) it.openUrl(url); }
        function close(): void { if (medialabLoader.item) medialabLoader.item.close(); }
    }
    LazyLoader {
        id: medialabLoader
        active: false
        component: Component { MediaLabOverlay {} }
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
        onTriggered: if (!medialabLoader.item || (!medialabLoader.item.overlayVisible && !medialabLoader.item.hasBackgroundJob)) medialabLoader.active = false
    }

    // --- 8c. VaultLab (Super + I): Crypto Key Forge, KeePassXC, TOTP & Audit ---
    IpcHandler {
        target: "vaultlab"
        function _dispatch(action: string): void {
            vaultlabUnloadTimer.stop();
            if (vaultlabLoader.active && vaultlabLoader.item) {
                vaultlabLoader.runAction(action);
                return;
            }
            vaultlabLoader.pendingAction = action;
            vaultlabLoader.active = true;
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
    LazyLoader {
        id: vaultlabLoader
        active: false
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
        component: Component { VaultLabOverlay {} }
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
        onTriggered: if (!vaultlabLoader.item || (!vaultlabLoader.item.overlayVisible && !vaultlabLoader.item.hasBackgroundJob)) vaultlabLoader.active = false
    }

    // --- 8d. ActivityPulse (Super + N): Activity, Battery Impact & Wellbeing ---
    IpcHandler {
        target: "activitypulse"
        function _dispatch(action: string, argInt: int): void {
            activityPulseUnloadTimer.stop();
            if (activityPulseLoader.active && activityPulseLoader.item) {
                activityPulseLoader.runAction(action, argInt);
                return;
            }
            activityPulseLoader.pendingAction = action;
            activityPulseLoader.pendingArg = argInt;
            activityPulseLoader.active = true;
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
    LazyLoader {
        id: activityPulseLoader
        active: false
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
        component: Component { ActivityPulseOverlay {} }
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
        onTriggered: if (!activityPulseLoader.item || (!activityPulseLoader.item.overlayVisible && !activityPulseLoader.item.hasBackgroundJob)) activityPulseLoader.active = false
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

