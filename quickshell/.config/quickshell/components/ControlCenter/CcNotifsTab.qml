import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    required property var cc
    id: notifsTabPage
    readonly property bool active: cc.rightTab === "notifs"
    x: active ? 0 : 24
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 6

    Behavior on x {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: 18
        Layout.maximumHeight: 18

        Text {
            text: "RECENT ALERTS"
            font.family: Theme.fontMono
            font.pixelSize: 8
            font.bold: true
            color: Theme.accentPrimary
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: NotifService.history.count > 0
            Layout.preferredHeight: 16
            Layout.preferredWidth: clrTxt.implicitWidth + 10
            radius: 5
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault

            Text {
                id: clrTxt
                anchors.centerIn: parent
                text: "CLEAR"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.textPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: NotifService.clearHistory()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.bgElevated
    }

    Item {
        visible: NotifService.history.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true

        Column {
            anchors.centerIn: parent
            spacing: 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotifService.dndEnabled ? "󰂛" : "󰂚"
                font.family: Theme.fontMono
                font.pixelSize: 18
                color: Theme.matrixOff
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotifService.dndEnabled ? "DND MODE ACTIVE" : "NO NOTIFICATIONS"
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }
        }
    }

    ListView {
        visible: NotifService.history.count > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: NotifService.history

        delegate: Rectangle {
            width: ListView.view.width
            height: histCol.implicitHeight + 12
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault

            Column {
                id: histCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                spacing: 2

                RowLayout {
                    width: parent.width
                    Text {
                        Layout.fillWidth: true
                        text: model.appName.toUpperCase()
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.accentPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        text: model.time
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                }

                Text {
                    width: parent.width
                    visible: model.summary !== ""
                    text: model.summary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: model.body !== ""
                    text: model.body
                    font.family: Theme.fontDisplay
                    font.pixelSize: 9
                    color: Theme.textSecondary
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }
    }
}
