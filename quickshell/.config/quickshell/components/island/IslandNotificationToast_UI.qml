pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    required property var islandRoot
    readonly property var sty: islandRoot.sty
    id: liveToastCard
    anchors.fill: parent
    anchors.topMargin: islandRoot.islandCard.cornerRadius + 8
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    anchors.bottomMargin: 10
    z: 90
    opacity: islandRoot.liveToastActive ? 1.0 : 0.0
    scale: islandRoot.liveToastActive ? 1.0 : 0.95
    transformOrigin: Item.Top
    transform: Translate {
        y: liveToastCard.islandRoot.liveToastActive ? 0 : -8
        Behavior on y { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animDuration; easing.type: liveToastCard.islandRoot.animEasing } }
    }
    enabled: islandRoot.liveToastActive
    visible: opacity > 0.02

    readonly property bool isUrgent: NotifService.latestUrgency === 2
    readonly property color toneColor: isUrgent ? liveToastCard.sty.dangerSolid : liveToastCard.sty.accent

    Behavior on opacity { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.sty.dur(liveToastCard.islandRoot.liveToastActive ? 180 : 80); easing.type: Easing.OutCubic } }
    Behavior on scale { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animDuration; easing.type: liveToastCard.islandRoot.animEasing } }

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
                    radius: liveToastCard.sty.iconStyle === "square" ? liveToastCard.sty.rad(10) : 21
                    color: liveToastCard.toneColor
                    opacity: liveToastCard.sty.isDark ? 0.14 : 0.10
                }

                Rectangle {
                    anchors.fill: parent
                    radius: liveToastCard.sty.iconStyle === "square" ? liveToastCard.sty.rad(9) : 19
                    color: Qt.alpha(liveToastCard.toneColor, liveToastCard.sty.isDark ? 0.18 : 0.13)
                    border.width: 1.5
                    border.color: liveToastCard.toneColor

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: liveToastCard.islandRoot.appGlyph(NotifService.latestAppName + " " + NotifService.latestSummary)
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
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
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.4
                        color: liveToastCard.toneColor
                    }

                    Rectangle {
                        Layout.preferredHeight: 14
                        Layout.preferredWidth: liveBadge.implicitWidth + 10
                        radius: liveToastCard.sty.rad(5)
                        color: Qt.alpha(liveToastCard.toneColor, liveToastCard.sty.isDark ? 0.22 : 0.14)
                        border.width: 1
                        border.color: Qt.alpha(liveToastCard.toneColor, 0.35)
                        Text {
                            id: liveBadge
                            anchors.centerIn: parent
                            text: liveToastCard.isUrgent ? "URGENT" : "NEW"
                            textFormat: Text.PlainText
                            font.family: liveToastCard.sty.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: liveToastCard.toneColor
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: NotifService.latestTime
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 8
                        color: liveToastCard.sty.textDim
                    }
                }

                Text {
                    visible: NotifService.latestSummary.length > 0
                    text: NotifService.latestSummary
                    textFormat: Text.PlainText
                    font.family: liveToastCard.sty.fontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    color: liveToastCard.sty.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: NotifService.latestBody.length > 0
                    text: NotifService.latestBody
                    textFormat: Text.PlainText
                    font.family: liveToastCard.sty.fontDisplay
                    font.pixelSize: 10
                    color: liveToastCard.sty.textDim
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
                    radius: liveToastCard.sty.rad(7)
                    color: closeToastHover.hovered ? Qt.alpha(liveToastCard.sty.dangerSolid, 0.16) : liveToastCard.sty.card
                    border.width: 1
                    border.color: closeToastHover.hovered ? liveToastCard.sty.dangerSolid : liveToastCard.sty.border
                    scale: closeToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    Behavior on border.color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    Behavior on scale { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animFastDuration; easing.type: liveToastCard.islandRoot.animEasing } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "✕"
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: closeToastHover.hovered ? liveToastCard.sty.danger : liveToastCard.sty.textDim
                        Behavior on color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    }
                    HoverHandler { id: closeToastHover; enabled: liveToastCard.islandRoot.liveToastActive }
                    MouseArea {
                        id: closeToastMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            liveToastCard.islandRoot.toastReplyOpen = false;
                            liveToastCard.islandRoot.liveToastActive = false;
                            liveToastCard.islandRoot.expanded = false;
                            if (liveToastCard.islandRoot.autoHideStrip) liveToastCard.islandRoot.dormantTimer.restart();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: liveToastCard.sty.rad(7)
                    color: inboxToastHover.hovered ? Qt.alpha(liveToastCard.sty.accent, 0.16) : liveToastCard.sty.card
                    border.width: 1
                    border.color: inboxToastHover.hovered ? liveToastCard.sty.accent : liveToastCard.sty.border
                    scale: inboxToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    Behavior on border.color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    Behavior on scale { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animFastDuration; easing.type: liveToastCard.islandRoot.animEasing } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰂚"
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 10
                        color: liveToastCard.sty.accent
                    }
                    HoverHandler { id: inboxToastHover; enabled: liveToastCard.islandRoot.liveToastActive }
                    MouseArea {
                        id: inboxToastMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            liveToastCard.islandRoot.selectMode(6);
                            liveToastCard.islandRoot.toastReplyOpen = false;
                            liveToastCard.islandRoot.liveToastActive = false;
                        }
                    }
                }

                Rectangle {
                    visible: NotifService.latestHasReply
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: liveToastCard.sty.rad(7)
                    color: liveToastCard.islandRoot.toastReplyOpen
                           ? liveToastCard.sty.accent
                           : (replyToastHover.hovered ? Qt.alpha(liveToastCard.sty.accent, 0.16) : liveToastCard.sty.card)
                    border.width: 1
                    border.color: liveToastCard.sty.accent
                    scale: replyToastMa.pressed ? 0.90 : 1.0
                    Behavior on color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }
                    Behavior on scale { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animFastDuration; easing.type: liveToastCard.islandRoot.animEasing } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰑚"
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 10
                        color: liveToastCard.islandRoot.toastReplyOpen ? liveToastCard.sty.onAccent : liveToastCard.sty.accent
                    }
                    HoverHandler { id: replyToastHover; enabled: liveToastCard.islandRoot.liveToastActive }
                    MouseArea {
                        id: replyToastMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: liveToastCard.islandRoot.toastReplyOpen = !liveToastCard.islandRoot.toastReplyOpen
                    }
                }
            }
        }

        // Ленивое поле ответа тоста
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: active ? 26 : 0
            active: liveToastCard.islandRoot.toastReplyOpen && NotifService.latestHasReply
            visible: active
            sourceComponent: toastReplyComp
        }

        Component {
            id: toastReplyComp
            Rectangle {
                radius: liveToastCard.sty.rad(8)
                color: liveToastCard.sty.card
                border.width: 1
                border.color: toastReplyField.activeFocus ? liveToastCard.sty.accent : liveToastCard.sty.border
                Behavior on border.color { enabled: liveToastCard.sty.allowAnims; ColorAnimation { duration: liveToastCard.islandRoot.animFastDuration } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 7
                    spacing: 6

                    TextInput {
                        id: toastReplyField
                        Layout.fillWidth: true
                        font.family: liveToastCard.sty.fontDisplay
                        font.pixelSize: 10
                        color: liveToastCard.sty.text
                        selectionColor: liveToastCard.sty.accent
                        selectedTextColor: liveToastCard.sty.onAccent
                        clip: true
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onReturnPressed: {
                            NotifService.sendInlineReply(NotifService.latestId, text);
                            text = "";
                            liveToastCard.islandRoot.toastReplyOpen = false;
                            liveToastCard.islandRoot.liveToastActive = false;
                            liveToastCard.islandRoot.expanded = false;
                        }
                        Keys.onEscapePressed: {
                            liveToastCard.islandRoot.toastReplyOpen = false;
                            liveToastCard.islandRoot.liveToastActive = false;
                            liveToastCard.islandRoot.expanded = false;
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: toastReplyField.text.length === 0
                            text: NotifService.latestReplyPlaceholder
                            textFormat: Text.PlainText
                            font.family: liveToastCard.sty.fontDisplay
                            font.pixelSize: 10
                            color: liveToastCard.sty.textDim
                        }
                    }

                    Text {
                        text: "↵"
                        textFormat: Text.PlainText
                        font.family: liveToastCard.sty.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        color: liveToastCard.sty.accent
                        scale: sendReplyMa.pressed ? 0.88 : 1.0
                        Behavior on scale { enabled: liveToastCard.sty.allowAnims; NumberAnimation { duration: liveToastCard.islandRoot.animFastDuration; easing.type: liveToastCard.islandRoot.animEasing } }

                        MouseArea {
                            id: sendReplyMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                NotifService.sendInlineReply(NotifService.latestId, toastReplyField.text);
                                toastReplyField.text = "";
                                liveToastCard.islandRoot.toastReplyOpen = false;
                                liveToastCard.islandRoot.liveToastActive = false;
                                liveToastCard.islandRoot.expanded = false;
                            }
                        }
                    }
                }
            }
        }

        // Тонкая полоса таймера уведомления (GPU Scale)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 2.5
            radius: 1.25
            color: liveToastCard.sty.trackBg
            clip: true

            Rectangle {
                anchors.fill: parent
                radius: 1.25
                color: liveToastCard.toneColor
                transform: Scale {
                    origin.x: 0
                    xScale: Math.max(0.0, Math.min(1.0, liveToastCard.islandRoot.toastProgress))
                }
            }
        }
    }
}
