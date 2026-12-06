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
    Layout.preferredWidth: 256
    Layout.minimumWidth: 244
    Layout.fillHeight: true
    spacing: 8

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 92
        Layout.maximumHeight: 92
        radius: 16
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderDefault

        readonly property bool onBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "POWER STATE"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.textSecondary
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: SystemState.hasBattery ? (SystemState.batteryPercent + "%") : "AC"
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    font.bold: true
                    color: parent.parent.parent.onBattery ? "#FACC15" : "#22C55E"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 5
                radius: 2.5
                color: Theme.bgElevated

                Rectangle {
                    width: Math.max(5, parent.width * Math.min(1.0, Math.max(0.0, (SystemState.hasBattery ? SystemState.batteryPercent : 100) / 100.0)))
                    height: parent.height
                    radius: 2.5
                    color: parent.parent.parent.onBattery ? "#FACC15" : "#22C55E"
                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: SystemState.hasBattery ? SystemState.batteryStatus.toUpperCase() : "EXTERNAL POWER"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.kernelLabel
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: Theme.accentPrimary
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderDefault

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 7

            Text {
                text: "SYSTEM TUNING"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.7
                color: Theme.textSecondary
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                rowSpacing: 6
                columnSpacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 11
                    color: profToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                    border.width: 1
                    border.color: SystemState.powerProfile === "performance" ? Theme.accentPrimary : Theme.borderDefault
                    scale: profToggleMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: 3
                        Text {
                            text: "PROFILE"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: SystemState.powerProfile === "power-saver" ? "LOW" : SystemState.powerProfile.toUpperCase()
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: SystemState.powerProfile === "performance"
                                   ? Theme.accentPrimary
                                   : (SystemState.powerProfile === "power-saver" ? "#22C55E" : Theme.textPrimary)
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                    }

                    MouseArea {
                        id: profToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: power.cyclePowerProfile()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 11
                    color: ecoToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                    border.width: 1
                    border.color: power.hyprEcoMode ? "#22C55E" : Theme.borderDefault
                    scale: ecoToggleMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: 3
                        Text {
                            text: "HYPR ECO"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Text {
                            text: power.hyprEcoMode ? "ON" : "OFF"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: power.hyprEcoMode ? "#22C55E" : Theme.textPrimary
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                    }

                    MouseArea {
                        id: ecoToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: power.toggleHyprEcoMode()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 11
                    color: guardToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                    border.width: 1
                    border.color: !power.requireConfirm ? "#FACC15" : Theme.borderDefault
                    scale: guardToggleMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: 3
                        Text {
                            text: "GUARD"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Text {
                            text: power.requireConfirm ? "3.5S" : "INSTANT"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: power.requireConfirm ? Theme.textPrimary : "#FACC15"
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                    }

                    MouseArea {
                        id: guardToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            power.requireConfirm = !power.requireConfirm;
                            power.cancelConfirmation();
                            power.flashStatus(power.requireConfirm ? "GUARD // 3.5S" : "GUARD // INSTANT");
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 11
                    color: lockSuspMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                    border.width: 1
                    border.color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.borderDefault
                    scale: lockSuspMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: 3
                        Text {
                            text: "SLEEP LOCK"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Text {
                            text: SystemState.lockOnSuspend ? "ON" : "OFF"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.textSecondary
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                    }

                    MouseArea {
                        id: lockSuspMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SystemState.lockOnSuspend = !SystemState.lockOnSuspend;
                            power.flashStatus("SUSPEND LOCK // " + (SystemState.lockOnSuspend ? "ON" : "OFF"));
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 68
        Layout.maximumHeight: 68
        radius: 16
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderDefault

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            Text {
                text: "AUTO-ACTION GRACE"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                font.letterSpacing: 0.6
                color: Theme.textSecondary
            }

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
                spacing: 5
                fontSize: 8
                defaultTint: Theme.accentPrimary
                currentId: String(power.graceDurationSec)
                items: [
                    { "id": "15", "label": "15S", "tint": Theme.accentPrimary },
                    { "id": "30", "label": "30S", "tint": Theme.accentPrimary },
                    { "id": "60", "label": "60S", "tint": Theme.accentPrimary }
                ]
                onSelected: (itemId) => power.graceDurationSec = parseInt(itemId)
            }
        }
    }
}
