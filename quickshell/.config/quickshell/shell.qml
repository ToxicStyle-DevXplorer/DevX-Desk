import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "theme"
import "services"
import "components"

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            required property var modelData

            PanelWindow {
                screen: modelData
                anchors { top: true; left: true; right: true }
                implicitHeight: LayoutManager.editMode ? 96 : 44
                color: "transparent"

                Column {
                    anchors.fill: parent
                    anchors.topMargin: 8
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Rectangle {
                        width: parent.width; height: 36; radius: Theme.radiusInner
                        color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                            Text {
                                text: "DEVX-DESK"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 14; font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 110; height: 22; radius: 6
                                color: LayoutManager.editMode ? Theme.accentPrimary : Theme.bgElevated
                                Text {
                                    anchors.centerIn: parent
                                    text: LayoutManager.editMode ? "DONE" : "CUSTOMIZE"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: LayoutManager.editMode = !LayoutManager.editMode
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: LayoutManager.editMode
                        width: parent.width; height: 40; radius: Theme.radiusInner
                        color: Theme.bgElevated; border.width: 1; border.color: Theme.borderActive

                        Row {
                            anchors.centerIn: parent; spacing: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+ ADD WIDGET:"
                                color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10
                            }
                            Repeater {
                                model: LayoutManager.templates
                                Rectangle {
                                    required property var modelData
                                    width: 128; height: 24; radius: 6
                                    color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.name
                                        color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: LayoutManager.addWidget(modelData.type)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PanelWindow {
                screen: modelData
                anchors { top: true; bottom: true; left: true; right: true }
                WlrLayershell.layer: WlrLayer.Background
                color: "transparent"

                Repeater {
                    model: LayoutManager.widgets
                    DraggableWidget {
                        required property var modelData
                        instanceId: modelData.instanceId
                        widgetType: modelData.type
                        posX: modelData.x; posY: modelData.y
                        cardW: modelData.w; cardH: modelData.h
                    }
                }
            }
        }
    }
}
