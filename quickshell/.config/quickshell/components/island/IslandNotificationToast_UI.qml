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
    anchors.topMargin: islandRoot.islandCard.cornerRadius + (islandRoot.liveToastActive ? 8 : 0)
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    anchors.bottomMargin: 10
    z: 90
    opacity: islandRoot.liveToastActive ? 1.0 : 0.0
    scale: islandRoot.liveToastActive ? 1.0 : 0.95
    transformOrigin: Item.Top
    enabled: islandRoot.liveToastActive
    visible: opacity > 0.02

    readonly property bool isUrgent: NotifService.latestUrgency === 2
    readonly property color toneColor: isUrgent ? Theme.uiDangerSolid : Theme.uiAccent

    Behavior on opacity { NumberAnimation { duration: Theme.uiDur(islandRoot.liveToastActive ? 180 : 80); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }
    Behavior on anchors.topMargin { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 11

            // Двойной кольцевой аватар с мягким ореолом
            Item {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38

                Rectangle {
                    anchors.centerIn: parent
                    width: 42; height: 42
                    radius: Theme.uiIconStyle === "square" ? Theme.uiRad(10) : 21
                    color: liveToastCard.toneColor
                    opacity: Theme.uiIsDark ? 0.14 : 0.10
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.uiIconStyle === "square" ? Theme.uiRad(9) : 19
                    color: Qt.alpha(liveToastCard.toneColor, Theme.uiIsDark ? 0.18 : 0.13)
                    border.width: 1.5
                    border.color: liveToastCard.toneColor

                    Text {
                        anchors.centerIn: parent
                        text: islandRoot.appGlyph(NotifService.latestAppName + " " + NotifService.latestSummary)
                        font.family: Theme.uiFontMono
                        font.pixelSize: 16
                        color: liveToastCard.toneColor
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: (NotifService.latestAppName || "ALERT").toUpperCase()
                        font.family: Theme.uiFontMono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.4
                        color: liveToastCard.toneColor
                    }

                    Rectangle {
                        height: 14
                        width: liveBadge.implicitWidth + 10
                        radius: Theme.uiRad(5)
                        color: Qt.alpha(liveToastCard.toneColor, Theme.uiIsDark ? 0.22 : 0.14)
                        border.width: 1
                        border.color: Qt.alpha(liveToastCard.toneColor, 0.35)
                        Text {
                            id: liveBadge
                            anchors.centerIn: parent
                            text: liveToastCard.isUrgent ? "URGENT" : "NEW"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: liveToastCard.toneColor
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: NotifService.latestTime
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        color: Theme.uiTextDim
                    }
                }

                Text {
                    visible: NotifService.latestSummary.length > 0
                    text: NotifService.latestSummary
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.uiText
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: NotifService.latestBody.length > 0
                    text: NotifService.latestBody
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 10
                    color: Theme.uiTextDim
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
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: Theme.uiRad(7)
                    color: closeToastHover.hovered ? Qt.alpha(Theme.uiDangerSolid, 0.16) : Theme.uiCard
                    border.width: 1
                    border.color: closeToastHover.hovered ? Theme.uiDangerSolid : Theme.uiBorder
                    scale: closeToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on border.color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: closeToastHover.hovered ? Theme.uiDanger : Theme.uiTextDim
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
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: Theme.uiRad(7)
                    color: inboxToastHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiCard
                    border.width: 1
                    border.color: inboxToastHover.hovered ? Theme.uiAccent : Theme.uiBorder
                    scale: inboxToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on border.color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰂚"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        color: Theme.uiAccent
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
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: Theme.uiRad(7)
                    color: islandRoot.toastReplyOpen
                           ? Theme.uiAccent
                           : (replyToastHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiCard)
                    border.width: 1
                    border.color: Theme.uiAccent
                    scale: replyToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                    Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰑚"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        color: islandRoot.toastReplyOpen ? Theme.uiOnAccent : Theme.uiAccent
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
            Layout.preferredHeight: 26
            radius: Theme.uiRad(8)
            color: Theme.uiCard
            border.width: 1
            border.color: toastReplyField.activeFocus ? Theme.uiAccent : Theme.uiBorder
            Behavior on border.color { ColorAnimation { duration: islandRoot.animFastDuration } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 7
                spacing: 6

                TextInput {
                    id: toastReplyField
                    Layout.fillWidth: true
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 10
                    color: Theme.uiText
                    selectionColor: Theme.uiAccent
                    selectedTextColor: Theme.uiOnAccent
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
                        font.family: Theme.uiFontDisplay
                        font.pixelSize: 10
                        color: Theme.uiTextDim
                    }
                }

                Text {
                    text: "↵"
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.uiAccent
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

        // Тонкая полоса таймера уведомления
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 2.5
            radius: 1.25
            color: Theme.uiTrackBg
            clip: true

            Rectangle {
                width: parent.width * islandRoot.toastProgress
                height: parent.height
                radius: 1.25
                color: liveToastCard.toneColor
            }
        }
    }
}
