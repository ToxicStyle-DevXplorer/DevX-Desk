import "components/LockScreen"
import QtQuick
import Quickshell
import Quickshell.Io
import "components/FileManager"
import "components/Player"
import "components/Settings"
import "components/YouTube"
import "components/Blueteeth"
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

ShellRoot {
    DesktopWidgets { id: desktopWidgets }
    Bar {}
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
        function toggle(): void {
            if (!fileManagerLoader.active) {
                fmUnloadTimer.stop();
                fileManagerLoader.active = true;
            }
            if (fileManagerLoader.item) fileManagerLoader.item.toggle();
        }
    }

    Loader {
        id: fileManagerLoader
        active: false
        property string pendingRestoreDir: ""
        property string pendingRestoreFile: ""
        sourceComponent: FileManager {}
        onLoaded: {
            if (pendingRestoreDir !== "" || pendingRestoreFile !== "") {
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
        Connections {
            target: youtubeLoader.item
            ignoreUnknownSignals: true
            function onOverlayVisibleChanged() {
                if (youtubeLoader.item && youtubeLoader.item.overlayVisible) {
                    ytUnloadTimer.stop();
                } else {
                    ytUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: ytUnloadTimer
            interval: 550
            onTriggered: if (!youtubeLoader.item || !youtubeLoader.item.overlayVisible) youtubeLoader.active = false
        }
    }

    // --- Меню Bluetooth + переключение вывода звука (Super + B) ---
    IpcHandler {
        target: "blueteeth"
        function _ensure(): var {
            if (!blueteethLoader.active) {
                btUnloadTimer.stop();
                blueteethLoader.active = true;
            }
            return blueteethLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function open(): void { let it = _ensure(); if (it) it.open(); }
        function close(): void { if (blueteethLoader.item) blueteethLoader.item.close(); }
    }

    Loader {
        id: blueteethLoader
        active: false
        sourceComponent: Blueteeth {}
        Connections {
            target: blueteethLoader.item
            ignoreUnknownSignals: true
            function onOverlayVisibleChanged() {
                if (blueteethLoader.item && blueteethLoader.item.overlayVisible) {
                    btUnloadTimer.stop();
                } else {
                    btUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: btUnloadTimer
            interval: 550
            onTriggered: if (!blueteethLoader.item || !blueteethLoader.item.overlayVisible) blueteethLoader.active = false
        }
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
        Component.onCompleted: if (SystemState.wallpaperPickerOpen) active = true
        Connections {
            target: SystemState
            function onWallpaperPickerOpenChanged() {
                if (SystemState.wallpaperPickerOpen) {
                    wallUnloadTimer.stop();
                    wallpaperLoader.active = true;
                } else {
                    wallUnloadTimer.start();
                }
            }
        }
        Timer {
            id: wallUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.wallpaperPickerOpen) wallpaperLoader.active = false
        }
    }

    Loader {
        id: dashLoader
        active: false
        sourceComponent: Dashboard {}
        Component.onCompleted: if (SystemState.dashboardOpen) active = true
        Connections {
            target: SystemState
            function onDashboardOpenChanged() {
                if (SystemState.dashboardOpen) {
                    dashUnloadTimer.stop();
                    dashLoader.active = true;
                } else {
                    dashUnloadTimer.start();
                }
            }
        }
        Timer {
            id: dashUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.dashboardOpen) dashLoader.active = false
        }
    }

    Loader {
        id: powerLoader
        active: false
        sourceComponent: PowerMenu {}
        readonly property bool hasBackgroundJob: item !== null && (item.timerRunning || item.watcherArmed || item.isGraceActive)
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
}
