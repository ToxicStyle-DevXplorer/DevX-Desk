import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import "../theme"
import "../services"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: barWindow
        required property var modelData
        screen: modelData

        property bool isCompact: width < 1000

        anchors {
            top: true
            left: true
            right: true
        }

        margins {
            top: 10
            left: 14
            right: 14
        }

        implicitHeight: 38
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusInner
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderDefault

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6

                    Repeater {
                        model: 9
                        delegate: Rectangle {
                            property int wsId: index + 1
                            property var wsObj: Hyprland.workspaces.values.find(w => w.id === wsId)
                            property bool isActive: Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === wsId
                            property bool isOccupied: wsObj !== undefined

                            width: isActive ? 26 : 18
                            height: 18
                            radius: 9
                            color: isActive ? Theme.accentPrimary : (isOccupied ? Theme.bgElevated : Theme.matrixOff)
                            border.width: isOccupied && !isActive ? 1 : 0
                            border.color: Theme.borderActive

                            Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            Text {
                                anchors.centerIn: parent
                                text: wsId
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: isActive
                                color: isActive ? Theme.bgBase : (isOccupied ? Theme.textPrimary : Theme.textSecondary)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch("workspace " + wsId)
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    id: clockText
                    Layout.alignment: Qt.AlignVCenter
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.textPrimary

                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: {
                            clockText.text = Qt.formatDateTime(
                                new Date(),
                                barWindow.isCompact ? "dd.MM  HH:mm" : "ddd dd MMM  •  HH:mm"
                            );
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.toggleDashboard()
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 22
                        radius: 6
                        color: SystemState.wallpaperPickerOpen ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: "󰸉"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: SystemState.wallpaperPickerOpen ? Theme.bgBase : Theme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleWallpaperPicker()
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        visible: SystemTray.items.values.length > 0

                        Repeater {
                            model: SystemTray.items
                            delegate: Item {
                                id: trayItem
                                required property var modelData
                                width: 18
                                height: 18

                                Image {
                                    anchors.fill: parent
                                    source: trayItem.modelData.icon
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.LeftButton) {
                                            trayItem.modelData.activate();
                                        } else if (trayItem.modelData.hasMenu) {
                                            trayItem.modelData.display(barWindow, mouse.x, height + 6);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 14
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.borderDefault
                        visible: SystemTray.items.values.length > 0
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 22
                        radius: 6
                        color: SystemState.controlCenterOpen ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: SystemState.controlCenterOpen ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: SystemState.layout
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accentPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleControlCenter()
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        width: batRow.implicitWidth + 14
                        radius: 6
                        color: SystemState.controlCenterOpen ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: SystemState.controlCenterOpen || SystemState.batteryStatus === "Charging"
                                      ? Theme.accentPrimary : Theme.borderDefault

                        Row {
                            id: batRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: SystemState.hasBattery
                                      ? (SystemState.batteryStatus === "Charging" ? "⚡" : "BAT")
                                      : "SYS"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: SystemState.batteryStatus === "Charging" ? Theme.accentPrimary : Theme.textSecondary
                            }

                            Text {
                                visible: SystemState.hasBattery
                                text: SystemState.batteryPercent + "%"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: SystemState.batteryPercent <= 20 && SystemState.batteryStatus !== "Charging"
                                       ? "#EF4444" : Theme.textPrimary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleControlCenter()
                        }
                    }
                }
            }
        }
    }
}
