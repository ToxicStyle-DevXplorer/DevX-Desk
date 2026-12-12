import "components/LockScreen"
import QtQuick
import Quickshell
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

// внутри ShellRoot { ... }
ShellRoot {
    FileManager {}
    Settings {}
    YouTubeOverlay {}
    DesktopWidgets {}
    Bar {}
    MainIsland {}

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
