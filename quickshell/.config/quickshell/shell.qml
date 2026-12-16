import "components/LockScreen"
import QtQuick
import Quickshell
import Quickshell.Io
import "components/FileManager"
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
import "./components/Widgets"

ShellRoot {
    DesktopWidgets {}
    Bar {}
    MainIsland {}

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
        sourceComponent: FileManager {}
        Connections {
            target: fileManagerLoader.item
            ignoreUnknownSignals: true
            function onOpenChanged() {
                if (fileManagerLoader.item && fileManagerLoader.item.open) {
                    fmUnloadTimer.stop();
                } else {
                    fmUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: fmUnloadTimer
            interval: 550
            onTriggered: if (!fileManagerLoader.item || !fileManagerLoader.item.open) fileManagerLoader.active = false
        }
    }

    IpcHandler {
        target: "settings"
        function _ensure(): var {
            if (!settingsLoader.active) {
                settingsUnloadTimer.stop();
                settingsLoader.active = true;
            }
            return settingsLoader.item;
        }
        function toggle(): void { let it = _ensure(); if (it) it.toggle(); }
        function power(): void { let it = _ensure(); if (it) it.openPowerMenu(); }
        function powerAction(action: string): void { let it = _ensure(); if (it) it.requestPower(action); }
        function setStyle(id: string): void { let it = _ensure(); if (it) it.applyPreset(id); }
        function tab(name: string): void { let it = _ensure(); if (it) it.openTab(name); }
        function perf(on: bool): void { let it = _ensure(); if (it) it.perfMode = on; }
    }

    Loader {
        id: settingsLoader
        active: false
        sourceComponent: Settings {}
        readonly property bool hasBackgroundJob: item !== null && (item.schedTarget > 0 || item.keepAwake || item.pendingAction !== "")
        onHasBackgroundJobChanged: {
            if (!hasBackgroundJob && (!item || !item.open)) settingsUnloadTimer.restart();
        }
        Connections {
            target: settingsLoader.item
            ignoreUnknownSignals: true
            function onOpenChanged() {
                if (settingsLoader.item && settingsLoader.item.open) {
                    settingsUnloadTimer.stop();
                } else if (!settingsLoader.hasBackgroundJob) {
                    settingsUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: settingsUnloadTimer
            interval: 550
            onTriggered: if ((!settingsLoader.item || !settingsLoader.item.open) && !settingsLoader.hasBackgroundJob) settingsLoader.active = false
        }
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
        id: ccLoader
        active: false
        sourceComponent: ControlCenter {}
        Component.onCompleted: if (SystemState.controlCenterOpen) active = true
        Connections {
            target: SystemState
            function onControlCenterOpenChanged() {
                if (SystemState.controlCenterOpen) {
                    ccUnloadTimer.stop();
                    ccLoader.active = true;
                } else {
                    ccUnloadTimer.start();
                }
            }
        }
        Timer {
            id: ccUnloadTimer
            interval: 450
            onTriggered: if (!SystemState.controlCenterOpen) ccLoader.active = false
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
}
