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
    visible: power.automationTab === 0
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
        currentId: power.timerTargetAction
        items: power.automationActions
        onSelected: (itemId) => power.timerTargetAction = itemId
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 13
        color: Theme.bgElevated
        border.width: 1
        border.color: power.timerRunning ? Theme.accentPrimary : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: 200 } }

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 5

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: power.timerRunning
                      ? ("RUNNING · " + power.timerTargetAction.toUpperCase() + " AT " + power.formatEta(power.timerRemainingSec))
                      : ("READY · " + power.timerTargetAction.toUpperCase() + " AT " + power.formatEta(power.timerRemainingSec))
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: power.timerRunning ? Theme.accentPrimary : Theme.textSecondary
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: power.formatDuration(power.timerRemainingSec)
                font.family: Theme.fontMono
                font.pixelSize: 34
                font.bold: true
                color: Theme.textPrimary
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                radius: 2
                color: Theme.bgCard

                Rectangle {
                    width: parent.width * power.timerProgress
                    height: parent.height
                    radius: 2
                    color: Theme.accentPrimary
                    Behavior on width { NumberAnimation { duration: 240 } }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                Layout.maximumHeight: 22
                spacing: 5

                Repeater {
                    model: [
                        { "label": "-5M", "delta": -300 },
                        { "label": "-1M", "delta": -60 },
                        { "label": "+1M", "delta": 60 },
                        { "label": "+5M", "delta": 300 }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: stepMouse.containsMouse ? Theme.bgCard : Theme.bgBase
                        border.width: 1
                        border.color: stepMouse.containsMouse ? Theme.borderActive : Theme.borderDefault
                        scale: stepMouse.pressed ? 0.93 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        MouseArea {
                            id: stepMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let next = Math.max(60, power.timerRemainingSec + modelData.delta);
                                power.timerRemainingSec = next;
                                if (!power.timerRunning) power.timerDurationSec = next;
                            }
                        }
                    }
                }
            }
        }
    }

    LiquidPillTrack {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 24
        Layout.maximumHeight: 24
        equalWidth: true
        showTrackBorder: false
        showSlotBorders: true
        trackRadius: 6
        padding: 0
        spacing: 4
        fontSize: 8
        defaultTint: Theme.accentPrimary
        currentId: !power.timerRunning ? String(power.timerDurationSec) : ""
        items: [
            { "id": "900",   "label": "15M", "tint": Theme.accentPrimary },
            { "id": "1800",  "label": "30M", "tint": Theme.accentPrimary },
            { "id": "2700",  "label": "45M", "tint": Theme.accentPrimary },
            { "id": "3600",  "label": "1H",  "tint": Theme.accentPrimary },
            { "id": "7200",  "label": "2H",  "tint": Theme.accentPrimary },
            { "id": "10800", "label": "3H",  "tint": Theme.accentPrimary }
        ]
        onSelected: (itemId) => {
            let sec = parseInt(itemId);
            power.timerRunning = false;
            power.timerDurationSec = sec;
            power.timerRemainingSec = sec;
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 34
        Layout.maximumHeight: 34
        spacing: 6

        Rectangle {
            Layout.preferredWidth: 74
            Layout.fillHeight: true
            radius: 10
            color: resetMouse.containsMouse ? Theme.bgElevated : Theme.bgBase
            border.width: 1
            border.color: resetMouse.containsMouse ? Theme.borderActive : Theme.borderDefault
            scale: resetMouse.pressed ? 0.95 : 1.0
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: "RESET"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.textSecondary
            }

            MouseArea {
                id: resetMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    power.timerRunning = false;
                    power.timerRemainingSec = power.timerDurationSec;
                    power.flashStatus("TIMER RESET");
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: power.timerRunning ? "#FACC15" : Theme.accentPrimary
            scale: startTmrMouse.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
            Behavior on color { ColorAnimation { duration: 200 } }

            Text {
                anchors.centerIn: parent
                text: power.timerRunning ? "PAUSE TIMER" : "START TIMER"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: "#090D16"
            }

            MouseArea {
                id: startTmrMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (power.timerRemainingSec <= 0)
                        power.timerRemainingSec = power.timerDurationSec;
                    power.timerRunning = !power.timerRunning;
                    power.flashStatus(power.timerRunning ? "TIMER ARMED" : "TIMER PAUSED");
                }
            }
        }
    }
}
