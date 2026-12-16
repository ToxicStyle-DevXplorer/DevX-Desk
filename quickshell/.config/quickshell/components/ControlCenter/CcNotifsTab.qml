import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    id: notifsTabPage
    required property var cc
    readonly property bool active: cc.rightTab === "notifs"
    x: active ? 0 : 18
    scale: active ? 1.0 : 0.96
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 6

    Behavior on x { NumberAnimation { duration: cc.uiDur(210); easing.type: cc.uiEaseStd } }
    Behavior on scale { NumberAnimation { duration: cc.uiDur(200); easing.type: cc.uiEaseStd } }
    Behavior on opacity { NumberAnimation { duration: cc.uiDur(160); easing.type: cc.uiEaseStd } }

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: 18
        Layout.maximumHeight: 18

        Text {
            text: "RECENT ALERTS"
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(8)
            font.bold: true
            color: cc.uiAccent
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: NotifService.history.count > 0
            Layout.preferredHeight: 16
            Layout.preferredWidth: clrTxt.implicitWidth + 10
            radius: cc.uiRad(5)
            color: clrMouse.containsMouse ? cc.uiAccent : cc.uiElevated
            border.width: 1
            border.color: clrMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
            scale: clrMouse.pressed ? 0.93 : 1.0
            Behavior on scale { NumberAnimation { duration: 90 } }

            Text {
                id: clrTxt
                anchors.centerIn: parent
                text: "CLEAR"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(8)
                font.bold: true
                color: clrMouse.containsMouse ? cc.uiOnAccent : cc.uiText
            }
            MouseArea {
                id: clrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    cc.triggerRightEdgePulse();
                    NotifService.clearHistory();
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: cc.uiAccent }
            GradientStop { position: 0.5; color: cc.uiElevated }
            GradientStop { position: 1.0; color: "transparent" }
        }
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
                font.family: cc.uiFontMono
                font.pixelSize: 18
                color: cc.uiMatrixOff
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotifService.dndEnabled ? "DND MODE ACTIVE" : "NO NOTIFICATIONS"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                color: cc.uiTextDim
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
            id: notifItemCard
            width: ListView.view.width
            height: histCol.implicitHeight + 12
            radius: cc.uiRad(7)
            color: notifCardMouse.containsMouse ? cc.uiBg : cc.uiElevated
            border.width: 1
            border.color: notifCardMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
            clip: true

            scale: notifCardMouse.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 90 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: 3
                anchors.bottomMargin: 3
                width: 2.5
                radius: 1
                color: cc.uiAccent
            }

            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 2
                anchors.bottomMargin: 4
                width: 7
                height: 1
                rotation: -45
                color: cc.uiAccent
                opacity: notifCardMouse.containsMouse ? 0.9 : 0.35
            }

            Column {
                id: histCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 9
                anchors.rightMargin: 7
                anchors.topMargin: 6
                spacing: 2

                RowLayout {
                    width: parent.width
                    Text {
                        Layout.fillWidth: true
                        text: model.appName.toUpperCase()
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        font.bold: true
                        color: cc.uiAccent
                        elide: Text.ElideRight
                    }
                    Text {
                        text: model.time
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        color: cc.uiTextDim
                    }
                }

                Text {
                    width: parent.width
                    visible: model.summary !== ""
                    text: model.summary
                    font.family: cc.uiFontDisplay
                    font.pixelSize: cc.uiFs(10)
                    font.bold: true
                    color: cc.uiText
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: model.body !== ""
                    text: model.body
                    font.family: cc.uiFontDisplay
                    font.pixelSize: cc.uiFs(9)
                    color: cc.uiTextDim
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: notifCardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const txt = "[" + model.appName + "] " + model.summary +
                                (model.body !== "" ? (": " + model.body) : "");
                    cc.copyText(txt, "NOTIF", "right");
                }
            }
        }
    }
}