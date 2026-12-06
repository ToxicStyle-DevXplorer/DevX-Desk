import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

Rectangle {
    required property var power
    Layout.preferredWidth: 296
    Layout.minimumWidth: 280
    Layout.fillHeight: true
    radius: 18
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false

            Text {
                text: "SESSION CONTROL"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.7
                color: Theme.textSecondary
            }

            Item { Layout.fillWidth: true }

            Text {
                text: power.requireConfirm ? "SAFE 3.5S" : "INSTANT"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: power.requireConfirm ? Theme.accentPrimary : "#FACC15"
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 2
            rowSpacing: 7
            columnSpacing: 7

            Repeater {
                model: power.actions

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: power.currentIndex === index
                    readonly property bool isCardConfirming: power.confirmActionId === modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 13
                    color: isCardConfirming
                           ? Qt.rgba(0.96, 0.25, 0.37, 0.16)
                           : (isSelected ? Qt.rgba(1, 1, 1, 0.04) : Theme.bgElevated)
                    border.width: 1
                    border.color: isCardConfirming
                                  ? "#F43F5E"
                                  : (isSelected ? modelData.tint : (cardMouse.containsMouse ? Theme.borderActive : Theme.borderDefault))

                    scale: cardMouse.pressed ? 0.95 : 1.0
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }
                    Behavior on color { ColorAnimation { duration: 160 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false

                            Text {
                                text: modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: 16
                                color: isCardConfirming ? "#F43F5E" : (isSelected ? modelData.tint : Theme.textPrimary)
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredWidth: hkTxt.implicitWidth + 8
                                Layout.preferredHeight: 16
                                radius: 5
                                color: isSelected ? modelData.tint : Theme.bgCard
                                border.width: 1
                                border.color: isSelected ? modelData.tint : Theme.borderDefault
                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on border.color { ColorAnimation { duration: 160 } }

                                Text {
                                    id: hkTxt
                                    anchors.centerIn: parent
                                    text: modelData.hotkey
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: isSelected ? "#090D16" : Theme.textSecondary
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            text: isCardConfirming ? "CONFIRM?" : modelData.title
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: isCardConfirming ? "#F43F5E" : Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.desc
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            color: isCardConfirming ? "#F43F5E" : Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: power.triggerAction(modelData)
                    }
                }
            }
        }

        Rectangle {
            readonly property bool confirmingCurrent: power.isConfirming && power.confirmActionId === power.selectedAction.id
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            Layout.maximumHeight: 34
            radius: 11
            color: confirmingCurrent ? "#F43F5E" : power.selectedAction.tint
            scale: execMouse.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
            Behavior on color { ColorAnimation { duration: 200 } }

            Text {
                anchors.centerIn: parent
                text: parent.confirmingCurrent
                      ? ("CONFIRM " + power.selectedAction.title + " [↵]")
                      : ("EXECUTE " + power.selectedAction.title + " [↵]")
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: "#090D16"
            }

            MouseArea {
                id: execMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: power.triggerAction(power.selectedAction)
            }
        }
    }
}
