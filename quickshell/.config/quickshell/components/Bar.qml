import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: barWindow
        required property var modelData
        screen: modelData

        anchors {
            left: true
            top: true
            bottom: true
        }

        implicitWidth: 48
        exclusiveZone: SystemState.barVisible ? 37 : 0
        color: "transparent"

        property bool appeared: false
        Component.onCompleted: appearTimer.start()

        Timer {
            id: appearTimer
            interval: 60
            onTriggered: barWindow.appeared = true
        }

        readonly property bool shown: barWindow.appeared && SystemState.barVisible

        property int _cachedWsId: 1
        readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                       ? Hyprland.focusedWorkspace.id
                                       : -1
        onRawWsIdChanged: {
            if (rawWsId > 0) _cachedWsId = rawWsId;
        }
        readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

        readonly property int maxVisibleWs: {
            let maxId = 4;
            if (Hyprland.workspaces && Hyprland.workspaces.values) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    const ws = list[i];
                    if (ws && ws.id > maxId && ws.id <= 9) {
                        maxId = ws.id;
                    }
                }
            }
            return Math.min(9, Math.max(maxId, activeWsId));
        }

        function wsHasWindows(wsId) {
            if (Hyprland.toplevels && Hyprland.toplevels.values) {
                const wins = Hyprland.toplevels.values;
                for (let i = 0; i < wins.length; i++) {
                    const w = wins[i];
                    if (w && w.workspace && w.workspace.id === wsId) {
                        return true;
                    }
                }
                return false;
            }
            if (Hyprland.workspaces && Hyprland.workspaces.values) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    const ws = list[i];
                    if (ws && ws.id === wsId && ws.toplevels && ws.toplevels.values) {
                        return ws.toplevels.values.length > 0;
                    }
                }
            }
            return false;
        }

        // =====================================================================
        // 1. ВЕРХНЯЯ МИНИ-КАПСУЛА: ВОРКСПЕЙСЫ + ПЕРЕКЛЮЧЕНИЕ ОКОН
        // =====================================================================
        Rectangle {
            id: topIsland
            readonly property int slotStep: 17
            readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))

            x: barWindow.shown ? 11 : -42
            y: 10
            width: 26
            height: (barWindow.maxVisibleWs * slotStep) + 34
            radius: 13
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.bgElevated
            antialiasing: true

            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on height {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            WheelHandler {
                onWheel: (event) => {
                    if (event.angleDelta.y > 0) {
                        Hyprland.dispatch("workspace e-1");
                    } else if (event.angleDelta.y < 0) {
                        Hyprland.dispatch("workspace e+1");
                    }
                }
            }

            Item {
                id: wsTrack
                anchors.top: parent.top
                anchors.topMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
                width: 18
                height: barWindow.maxVisibleWs * topIsland.slotStep

                Rectangle {
                    id: liquidPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: topIsland.activeIndex * topIsland.slotStep + 1
                    width: 14
                    height: 15
                    radius: 7.5
                    color: Theme.accentPrimary
                    antialiasing: true

                    Behavior on y {
                        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰮯"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.bgBase
                    }
                }

                Repeater {
                    model: barWindow.maxVisibleWs

                    delegate: Item {
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property bool isCurrent: barWindow.activeWsId === wsId
                        readonly property bool occupied: barWindow.wsHasWindows(wsId)

                        y: index * topIsland.slotStep
                        width: 18
                        height: topIsland.slotStep

                        Rectangle {
                            anchors.centerIn: parent
                            width: occupied ? 4 : 3
                            height: occupied ? 4 : 3
                            radius: width / 2
                            color: occupied ? Theme.textPrimary : Theme.textSecondary
                            opacity: isCurrent ? 0.0 : (occupied ? 0.85 : 0.45)
                            antialiasing: true

                            Behavior on opacity {
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + wsId)
                        }
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: winCycleBtn.top
                anchors.bottomMargin: 4
                width: 10
                height: 1
                color: Theme.bgElevated
            }

            Item {
                id: winCycleBtn
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                width: 18
                height: 16

                Text {
                    anchors.centerIn: parent
                    text: "󰖯"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textPrimary
                    opacity: 0.75
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) {
                            Hyprland.dispatch("cyclenext prev");
                        } else {
                            Hyprland.dispatch("cyclenext");
                        }
                    }
                }
            }
        }

        // =====================================================================
        // 2. ИНДИКАТОР ЗАПИСИ ЭКРАНА НАД НИЖНЕЙ КАПСУЛОЙ
        // =====================================================================
        Rectangle {
            id: recBadge
            visible: SystemState.isRecording
            x: (barWindow.shown || SystemState.isRecording) ? 11 : -44
            anchors.bottom: bottomIsland.top
            anchors.bottomMargin: 6
            width: 28
            height: 36
            radius: 14
            color: Theme.bgBase
            border.width: 1
            border.color: "#ff5555"
            antialiasing: true

            Column {
                anchors.centerIn: parent
                spacing: 2

                Rectangle {
                    id: recDot
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: "#ff5555"

                    SequentialAnimation on opacity {
                        running: SystemState.isRecording
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 650 }
                        NumberAnimation { to: 1.0; duration: 650 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "REC"
                    font.family: Theme.fontMono
                    font.pixelSize: 7
                    font.bold: true
                    color: "#ff5555"
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.toggleScreenRecord()
            }
        }

        // =====================================================================
        // 3. НИЖНЯЯ МИНИ-КАПСУЛА: СТАТУСЫ + БАТАРЕЯ + OSD
        // =====================================================================
        Rectangle {
            id: bottomIsland
            readonly property bool osdMode: SystemState.osdVisible
            readonly property bool layoutOsd: osdMode && SystemState.osdType === "layout"

            x: (barWindow.shown || osdMode) ? 11 : -44
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            width: 28
            height: statusCol.implicitHeight + 20
            radius: 14
            color: Theme.bgBase
            border.width: 1
            border.color: (osdMode || SystemState.controlCenterOpen)
                          ? Theme.accentPrimary
                          : Theme.bgElevated
            clip: true
            antialiasing: true

            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on border.color {
                ColorAnimation { duration: 160 }
            }

            MouseArea {
                anchors.fill: parent
                z: 10
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.toggleControlCenter()
            }

            // --- СЛОЙ 1: OSD РАСКЛАДКИ (EN / RU) ---
            Column {
                id: layoutCol
                anchors.centerIn: parent
                spacing: 5
                opacity: bottomIsland.layoutOsd ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 130 }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰌌"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: Theme.accentPrimary
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.layout
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.textPrimary
                }
            }

            // --- СЛОЙ 2: OSD ГРОМКОСТИ И ЯРКОСТИ ---
            Column {
                id: osdCol
                anchors.centerIn: parent
                spacing: 5
                opacity: (bottomIsland.osdMode && !bottomIsland.layoutOsd) ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 140 }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.osdType === "volume"
                          ? (SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾")
                          : "󰃠"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.accentPrimary
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 4
                    height: 36
                    radius: 2
                    color: Theme.bgElevated

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        radius: 2
                        readonly property int pct: SystemState.osdType === "volume"
                                                 ? (SystemState.muted ? 0 : SystemState.volume)
                                                 : SystemState.brightness
                        height: Math.max(4, parent.height * Math.min(100, Math.max(0, pct)) / 100)
                        color: Theme.accentPrimary

                        Behavior on height {
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.osdType === "volume"
                          ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                          : (SystemState.brightness + "%")
                    font.family: Theme.fontMono
                    font.pixelSize: 7
                    font.bold: true
                    color: Theme.textPrimary
                }
            }

            // --- СЛОЙ 3: СТАТУСЫ + БАТАРЕЯ ---
            Column {
                id: statusCol
                anchors.centerIn: parent
                spacing: 7
                opacity: bottomIsland.osdMode ? 0.0 : 1.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 140 }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.wifiEnabled ? "󰤨" : "󰤭"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: SystemState.wifiEnabled ? Theme.textPrimary : Theme.textSecondary
                    opacity: SystemState.wifiEnabled ? 1.0 : 0.55
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.btEnabled ? "󰂯" : "󰂲"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: SystemState.btEnabled ? Theme.textPrimary : Theme.textSecondary
                    opacity: SystemState.btEnabled ? 1.0 : 0.55
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.powerProfile === "performance" ? "󱐋"
                        : (SystemState.powerProfile === "power-saver" ? "󰌪" : "󰓅")
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: SystemState.powerProfile === "performance" ? Theme.accentPrimary : Theme.textPrimary
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: SystemState.hasBattery
                    width: 10
                    height: 1
                    color: Theme.bgElevated
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: SystemState.hasBattery
                    text: SystemState.batteryStatus === "Charging" ? "󰂄" : "󰁹"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: (SystemState.batteryPercent <= 20 && SystemState.batteryStatus !== "Charging")
                           ? "#ff5555"
                           : Theme.accentPrimary
                }
            }
        }
    }
}
