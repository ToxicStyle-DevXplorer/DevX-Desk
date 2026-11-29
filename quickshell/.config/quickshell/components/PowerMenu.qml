import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: powerWindow

    visible: SystemState.powerMenuOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#99000000"

    property int currentIndex: 0
    readonly property var actions: [
        { "id": "lock",     "icon": "\uDB80\uDF3E", "label": "LOCK" },
        { "id": "suspend",  "icon": "\uDB81\uDD94", "label": "SUSPEND" },
        { "id": "reboot",   "icon": "\uDB81\uDF09", "label": "REBOOT" },
        { "id": "poweroff", "icon": "\uDB81\uDC25", "label": "POWEROFF" },
        { "id": "logout",   "icon": "\uDB80\uDF43", "label": "LOGOUT" }
    ]

    onVisibleChanged: {
        if (visible) {
            currentIndex = 0;
            powerScope.forceActiveFocus();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.powerMenuOpen = false
    }

    FocusScope {
        id: powerScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: SystemState.powerMenuOpen = false
        Keys.onLeftPressed: powerWindow.currentIndex = (powerWindow.currentIndex - 1 + powerWindow.actions.length) % powerWindow.actions.length
        Keys.onRightPressed: powerWindow.currentIndex = (powerWindow.currentIndex + 1) % powerWindow.actions.length
        Keys.onReturnPressed: SystemState.runPowerAction(powerWindow.actions[powerWindow.currentIndex].id)

        Rectangle {
            anchors.centerIn: parent
            width: powerCol.implicitWidth + 36
            height: powerCol.implicitHeight + 36
            radius: Theme.radiusOuter
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: powerCol
                anchors.centerIn: parent
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "DEVX // POWER SESSION"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "[\u2190 \u2192] SELECT   [ENTER] RUN   [ESC] EXIT"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }

                Row {
                    spacing: 10

                    Repeater {
                        model: powerWindow.actions

                        delegate: Rectangle {
                            readonly property bool selected: index === powerWindow.currentIndex
                            width: 96
                            height: 84
                            radius: Theme.radiusInner
                            color: selected ? Theme.accentPrimary : Theme.bgCard
                            border.width: 1
                            border.color: selected ? Theme.accentPrimary : Theme.borderDefault

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.icon
                                    font.family: Theme.fontMono
                                    font.pixelSize: 22
                                    color: selected ? Theme.bgBase : Theme.accentPrimary
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: selected ? Theme.bgBase : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: powerWindow.currentIndex = index
                                onClicked: SystemState.runPowerAction(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
