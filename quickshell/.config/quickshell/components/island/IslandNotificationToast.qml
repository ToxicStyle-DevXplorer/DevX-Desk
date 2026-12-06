import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

Item {
    required property var islandRoot
    id: liveToastCard
    anchors.fill: parent
    anchors.topMargin: islandRoot.islandCard.cornerRadius + (islandRoot.liveToastActive ? 6 : 0)
    anchors.leftMargin: 10
    anchors.rightMargin: 10
    anchors.bottomMargin: 8
    z: 90
    opacity: islandRoot.liveToastActive ? 1.0 : 0.0
    scale: islandRoot.liveToastActive ? 1.0 : 0.95
    transformOrigin: Item.Top
    enabled: islandRoot.liveToastActive
    visible: opacity > 0.02

    Behavior on opacity { NumberAnimation { duration: islandRoot.liveToastActive ? 180 : 80; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }
    Behavior on anchors.topMargin { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }

    ColumnLayout {
        anchors.fill: parent
        spacing: islandRoot.gridGap

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: 18
                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                border.width: 1.5
                border.color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary

                Text {
                    anchors.centerIn: parent
                    text: islandRoot.appGlyph(NotifService.latestAppName + " " + NotifService.latestSummary)
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: islandRoot.gridGap

                    Text {
                        text: (NotifService.latestAppName || "ALERT").toUpperCase()
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Rectangle {
                        height: 13
                        width: liveBadge.implicitWidth + 8
                        radius: 4
                        color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.2)
                        Text {
                            id: liveBadge
                            anchors.centerIn: parent
                            text: "NEW"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: NotifService.latestTime
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                }

                Text {
                    visible: NotifService.latestSummary.length > 0
                    text: NotifService.latestSummary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: NotifService.latestBody.length > 0
                    text: NotifService.latestBody
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            ColumnLayout {
                spacing: 4
                Layout.alignment: Qt.AlignTop

                Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 6
                    color: closeToastHover.hovered ? Qt.alpha("#F43F5E", 0.16) : Theme.bgElevated
                    border.width: 1
                    border.color: closeToastHover.hovered ? "#F43F5E" : Theme.borderDefault
                    scale: closeToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on border.color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: closeToastHover.hovered ? "#F43F5E" : Theme.textSecondary
                        Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    }
                    HoverHandler { id: closeToastHover }
                    MouseArea {
                        id: closeToastMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            islandRoot.toastReplyOpen = false;
                            islandRoot.liveToastActive = false;
                            islandRoot.expanded = false;
                            if (islandRoot.autoHideStrip) islandRoot.dormantTimer.restart();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 6
                    color: inboxToastHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgElevated
                    border.width: 1
                    border.color: inboxToastHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    scale: inboxToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on border.color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰂚"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.accentPrimary
                    }
                    HoverHandler { id: inboxToastHover }
                    MouseArea {
                        id: inboxToastMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            islandRoot.selectMode(6);
                            islandRoot.toastReplyOpen = false;
                            islandRoot.liveToastActive = false;
                        }
                    }
                }

                Rectangle {
                    visible: NotifService.latestHasReply
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 6
                    color: islandRoot.toastReplyOpen
                           ? Theme.accentPrimary
                           : (replyToastHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgElevated)
                    border.width: 1
                    border.color: Theme.accentPrimary
                    scale: replyToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰑚"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: islandRoot.toastReplyOpen ? Theme.bgBase : Theme.accentPrimary
                    }
                    HoverHandler { id: replyToastHover }
                    MouseArea {
                        id: replyToastMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: islandRoot.toastReplyOpen = !islandRoot.toastReplyOpen
                    }
                }
            }
        }

        Rectangle {
            visible: islandRoot.toastReplyOpen && NotifService.latestHasReply
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            radius: 6
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.accentPrimary

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 6
                spacing: islandRoot.gridGap

                TextInput {
                    id: toastReplyField
                    Layout.fillWidth: true
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textPrimary
                    clip: true
                    focus: visible
                    onVisibleChanged: if (visible) forceActiveFocus()
                    Keys.onReturnPressed: {
                        NotifService.sendInlineReply(NotifService.latestId, text);
                        text = "";
                        islandRoot.toastReplyOpen = false;
                        islandRoot.liveToastActive = false;
                        islandRoot.expanded = false;
                    }
                    Keys.onEscapePressed: {
                        islandRoot.toastReplyOpen = false;
                        islandRoot.liveToastActive = false;
                        islandRoot.expanded = false;
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: toastReplyField.text.length === 0
                        text: NotifService.latestReplyPlaceholder
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }

                Text {
                    text: "↵"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.accentPrimary
                    scale: sendReplyMa.pressed ? 0.88 : 1.0
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    MouseArea {
                        id: sendReplyMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            NotifService.sendInlineReply(NotifService.latestId, toastReplyField.text);
                            toastReplyField.text = "";
                            islandRoot.toastReplyOpen = false;
                            islandRoot.liveToastActive = false;
                            islandRoot.expanded = false;
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 2
            radius: 1
            color: Qt.rgba(1, 1, 1, 0.08)

            Rectangle {
                width: parent.width * islandRoot.toastProgress
                height: parent.height
                radius: 1
                color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary
            }
        }
    }
}
