import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

ColumnLayout {
    required property var power
    visible: power.automationTab === 1
    opacity: visible ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 180 } }
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: 7

    LiquidPillTrack {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 26
        Layout.maximumHeight: 26
        equalWidth: true
        showTrackBorder: false
        showSlotBorders: true
        trackRadius: 7
        padding: 0
        spacing: 4
        fontSize: 8
        defaultTint: Theme.accentPrimary
        currentId: power.watcherTargetAction
        items: power.automationActions
        onSelected: (itemId) => power.watcherTargetAction = itemId
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 54
        Layout.maximumHeight: 54
        radius: 11
        color: Theme.bgElevated
        border.width: 1
        border.color: power.watcherArmed ? "#38BDF8" : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: 200 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "↓" + power.formatSpeed(power.currentRxKBs) + "  ↑" + power.formatSpeed(power.currentTxKBs)
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: "#38BDF8"
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.torrentClientBusy ? "TORRENT BUSY" : "TORRENT IDLE"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: power.torrentClientBusy ? "#FACC15" : "#22C55E"
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: power.watcherArmed
                      ? power.watcherStatusText
                      : ("PROCS: " + (power.activeDownloadsList !== "" ? power.activeDownloadsList : "NONE"))
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: power.watcherArmed
                color: power.watcherArmed ? Theme.accentPrimary : Theme.textSecondary
            }
        }
    }

    Rectangle {
        readonly property bool sel: power.watcherMode === "download"
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 11
        color: Theme.bgElevated
        border.width: 1
        border.color: sel ? "#38BDF8" : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: 200 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "DOWNLOADS & TORRENTS IDLE"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: power.watcherMode === "download" ? "#38BDF8" : Theme.textPrimary
                    Behavior on color { ColorAnimation { duration: 180 } }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.idleHoldRequiredSec + "S HOLD"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: Theme.textSecondary
                }
            }

            LiquidPillTrack {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                Layout.maximumHeight: 22
                equalWidth: true
                showTrackBorder: false
                showSlotBorders: true
                trackRadius: 7
                padding: 0
                spacing: 4
                fontSize: 8
                defaultTint: "#38BDF8"
                currentId: String(power.rxThresholdKBs)
                items: [
                    { "id": "100",  "label": "100K", "tint": "#38BDF8" },
                    { "id": "250",  "label": "250K", "tint": "#38BDF8" },
                    { "id": "500",  "label": "500K", "tint": "#38BDF8" },
                    { "id": "1024", "label": "1M/s", "tint": "#38BDF8" }
                ]
                onSelected: (itemId) => {
                    power.watcherMode = "download";
                    power.rxThresholdKBs = parseInt(itemId);
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onClicked: power.watcherMode = "download"
        }
    }

    Rectangle {
        readonly property bool sel: power.watcherMode === "process"
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 11
        color: Theme.bgElevated
        border.width: 1
        border.color: sel ? "#FACC15" : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: 200 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Text {
                text: "ON PROCESS EXIT"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: power.watcherMode === "process" ? "#FACC15" : Theme.textPrimary
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            LiquidPillTrack {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                Layout.maximumHeight: 22
                equalWidth: true
                showTrackBorder: false
                showSlotBorders: true
                trackRadius: 7
                padding: 0
                spacing: 4
                fontSize: 7
                defaultTint: "#FACC15"
                currentId: power.watchedProcessName
                items: [
                    { "id": "pacman", "label": "PACMAN", "tint": "#FACC15" },
                    { "id": "yay",    "label": "YAY",    "tint": "#FACC15" },
                    { "id": "ffmpeg", "label": "FFMPEG", "tint": "#FACC15" },
                    { "id": "steam",  "label": "STEAM",  "tint": "#FACC15" },
                    { "id": "rsync",  "label": "RSYNC",  "tint": "#FACC15" }
                ]
                onSelected: (itemId) => {
                    power.watcherMode = "process";
                    power.watchedProcessName = itemId;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onClicked: power.watcherMode = "process"
        }
    }

    Rectangle {
        readonly property bool sel: power.watcherMode === "battery"
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 36
        Layout.maximumHeight: 36
        radius: 11
        color: Theme.bgElevated
        border.width: 1
        border.color: sel ? "#22C55E" : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: 200 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6

            Text {
                text: "BATTERY <="
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: power.watcherMode === "battery" ? "#22C55E" : Theme.textPrimary
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            Item { Layout.fillWidth: true }

            LiquidPillTrack {
                Layout.preferredWidth: 116
                Layout.preferredHeight: 22
                equalWidth: true
                showTrackBorder: false
                showSlotBorders: true
                trackRadius: 7
                padding: 0
                spacing: 3
                fontSize: 8
                defaultTint: "#22C55E"
                currentId: String(power.batteryThresholdPct)
                items: [
                    { "id": "10", "label": "10%", "tint": "#22C55E" },
                    { "id": "15", "label": "15%", "tint": "#22C55E" },
                    { "id": "20", "label": "20%", "tint": "#22C55E" }
                ]
                onSelected: (itemId) => {
                    power.watcherMode = "battery";
                    power.batteryThresholdPct = parseInt(itemId);
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onClicked: power.watcherMode = "battery"
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 34
        Layout.maximumHeight: 34
        radius: 10
        color: power.watcherArmed ? "#F43F5E" : Theme.accentPrimary
        scale: armMouse.pressed ? 0.96 : 1.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Text {
            anchors.centerIn: parent
            text: power.watcherArmed ? "DISARM WATCHER" : ("ARM WATCHER → " + power.watcherTargetAction.toUpperCase())
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.bold: true
            color: "#090D16"
        }

        MouseArea {
            id: armMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                power.idleHoldElapsedSec = 0;
                power.watcherArmed = !power.watcherArmed;
                power.flashStatus(power.watcherArmed ? "WATCHER ARMED" : "WATCHER DISARMED");
            }
        }
    }
}
