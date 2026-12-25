pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../services"

ColumnLayout {
    id: notifsTabPage
    required property var cc
    readonly property bool active: cc.rightTab === "notifs"
    x: 0
    scale: active ? 1.0 : 0.96
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 6

    transform: Translate {
        x: notifsTabPage.active ? 0 : 18
        Behavior on x { enabled: !notifsTabPage.cc.perfMode; NumberAnimation { duration: notifsTabPage.cc.uiDur(210); easing.type: notifsTabPage.cc.uiEaseStd } }
    }
    Behavior on scale { enabled: !notifsTabPage.cc.perfMode; NumberAnimation { duration: notifsTabPage.cc.uiDur(200); easing.type: notifsTabPage.cc.uiEaseStd } }
    Behavior on opacity { enabled: !notifsTabPage.cc.perfMode; NumberAnimation { duration: notifsTabPage.cc.uiDur(160); easing.type: notifsTabPage.cc.uiEaseStd } }

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: 18
        Layout.maximumHeight: 18

        Text {
            text: "RECENT ALERTS"
            textFormat: Text.PlainText
            font.family: notifsTabPage.cc.uiFontMono
            font.pixelSize: notifsTabPage.cc.fs8
            font.bold: true
            color: notifsTabPage.cc.uiAccent
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: NotifService.history.count > 0
            Layout.preferredHeight: 16
            Layout.preferredWidth: Math.round(clrTxt.implicitWidth + 10)
            radius: notifsTabPage.cc.rad5
            color: clrMouse.containsMouse ? notifsTabPage.cc.uiAccent : notifsTabPage.cc.uiElevated
            border.width: 1
            border.color: clrMouse.containsMouse ? notifsTabPage.cc.uiAccent : notifsTabPage.cc.uiBorderDefault
            scale: clrMouse.pressed ? 0.93 : 1.0
            Behavior on scale { enabled: !notifsTabPage.cc.perfMode; NumberAnimation { duration: 90 } }

            Text {
                id: clrTxt
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "CLEAR"
                textFormat: Text.PlainText
                font.family: notifsTabPage.cc.uiFontMono
                font.pixelSize: notifsTabPage.cc.fs8
                font.bold: true
                color: clrMouse.containsMouse ? notifsTabPage.cc.uiOnAccent : notifsTabPage.cc.uiText
            }
            MouseArea {
                id: clrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    notifsTabPage.cc.triggerRightEdgePulse();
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
            GradientStop { position: 0.0; color: notifsTabPage.cc.uiAccent }
            GradientStop { position: 0.5; color: notifsTabPage.cc.uiElevated }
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
                textFormat: Text.PlainText
                font.family: notifsTabPage.cc.uiFontMono
                font.pixelSize: 18
                color: notifsTabPage.cc.uiMatrixOff
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotifService.dndEnabled ? "DND MODE ACTIVE" : "NO NOTIFICATIONS"
                textFormat: Text.PlainText
                font.family: notifsTabPage.cc.uiFontMono
                font.pixelSize: notifsTabPage.cc.fs9
                color: notifsTabPage.cc.uiTextDim
            }
        }
    }

    ListView {
        visible: NotifService.history.count > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        reuseItems: true
        pixelAligned: true
        cacheBuffer: 240
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        spacing: 6
        model: NotifService.history

        delegate: Rectangle {
            id: notifItemCard
            required property string appName
            required property string time
            required property string summary
            required property string body

            width: ListView.view ? ListView.view.width : 0
            height: Math.round(histCol.implicitHeight + 12)
            radius: notifsTabPage.cc.rad7
            color: notifCardMouse.containsMouse ? notifsTabPage.cc.uiBg : notifsTabPage.cc.uiElevated
            border.width: 1
            border.color: notifCardMouse.containsMouse ? notifsTabPage.cc.uiAccent : notifsTabPage.cc.uiBorderDefault

            scale: notifCardMouse.pressed ? 0.96 : 1.0
            Behavior on scale { enabled: !notifsTabPage.cc.perfMode; NumberAnimation { duration: 90 } }
            Behavior on border.color { enabled: !notifsTabPage.cc.perfMode; ColorAnimation { duration: 130 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: 3
                anchors.bottomMargin: 3
                width: 2.5
                radius: 1
                color: notifsTabPage.cc.uiAccent
            }

            Rectangle {
                visible: !notifsTabPage.cc.perfMode
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 2
                anchors.bottomMargin: 4
                width: 7
                height: 1
                rotation: -45
                color: notifsTabPage.cc.uiAccent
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
                        text: notifItemCard.appName.toUpperCase()
                        textFormat: Text.PlainText
                        font.family: notifsTabPage.cc.uiFontMono
                        font.pixelSize: notifsTabPage.cc.fs8
                        font.bold: true
                        color: notifsTabPage.cc.uiAccent
                        elide: Text.ElideRight
                    }
                    Text {
                        text: notifItemCard.time
                        textFormat: Text.PlainText
                        font.family: notifsTabPage.cc.uiFontMono
                        font.pixelSize: notifsTabPage.cc.fs8
                        color: notifsTabPage.cc.uiTextDim
                    }
                }

                Text {
                    width: parent.width
                    visible: notifItemCard.summary !== ""
                    text: notifItemCard.summary
                    textFormat: Text.PlainText
                    font.family: notifsTabPage.cc.uiFontDisplay
                    font.pixelSize: notifsTabPage.cc.fs10
                    font.bold: true
                    color: notifsTabPage.cc.uiText
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: notifItemCard.body !== ""
                    text: notifItemCard.body
                    textFormat: Text.PlainText
                    font.family: notifsTabPage.cc.uiFontDisplay
                    font.pixelSize: notifsTabPage.cc.fs9
                    color: notifsTabPage.cc.uiTextDim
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
                    const txt = "[" + notifItemCard.appName + "] " + notifItemCard.summary +
                                (notifItemCard.body !== "" ? (": " + notifItemCard.body) : "");
                    notifsTabPage.cc.copyText(txt, "NOTIF", "right");
                }
            }
        }
    }
}
