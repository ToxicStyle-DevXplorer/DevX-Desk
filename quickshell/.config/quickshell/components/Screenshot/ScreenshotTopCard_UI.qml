// =========================================================================
// [UI] DEVX SCREENSHOT — TOP OPTIONS & QUICK TOGGLES CARD
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Rectangle {
    id: topHeaderCard
    required property var host
    readonly property bool animOn: !Theme.uiPerfMode && !host.uiReduceMotion && host.dur(100) > 0
    readonly property color cReplayRed: "#EF4444"
    readonly property color cReplaySoft: Qt.rgba(0.937, 0.267, 0.267, host.isLight ? 0.16 : 0.22)
    readonly property color cReplaySoftHover: Qt.rgba(0.937, 0.267, 0.267, host.isLight ? 0.24 : 0.32)

    visible: !host.actionRunning
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: host.dockPosition === "top" ? undefined : parent.top
    anchors.bottom: host.dockPosition === "top" ? parent.bottom : undefined
    anchors.topMargin: host.dockPosition === "top" ? 0 : 20
    anchors.bottomMargin: host.dockPosition === "top" ? 20 : 0
    height: 44
    width: topHeaderRow.implicitWidth + 20
    radius: host.cardRadius
    color: host.bgCard
    border.width: 1
    border.color: host.borderCard

    Row {
        id: topHeaderRow
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 8
            color: topHeaderCard.host.accentSoft

            Text {
                anchors.centerIn: parent
                text: "\uf030"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: 13
                color: topHeaderCard.host.accentFg
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: "Screenshot"
                textFormat: Text.PlainText
                font.family: topHeaderCard.host.fontSansName
                font.pixelSize: 12
                font.bold: true
                color: topHeaderCard.host.fg
            }
            Text {
                text: topHeaderCard.host.replayFeedback !== ""
                      ? topHeaderCard.host.replayFeedback
                      : (topHeaderCard.host.imgWidth + "×" + topHeaderCard.host.imgHeight + " · "
                         + (topHeaderCard.host.saveToFile ? "Save" : "Clipboard only"))
                textFormat: Text.PlainText
                font.family: topHeaderCard.host.fontSansName
                font.pixelSize: 10
                color: topHeaderCard.host.replayFeedback !== "" ? topHeaderCard.host.accentFg : topHeaderCard.host.fgMuted
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 20
            color: topHeaderCard.host.borderCard
        }

        // Replay 60s Buffer toggle pill (tactile iOS spring press, no glass/blur)
        Rectangle {
            id: replayBtn
            readonly property bool active: topHeaderCard.host.replayRunning
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: replayRow.implicitWidth + 16
            radius: 9
            color: active
                   ? (replayMa.containsMouse ? topHeaderCard.cReplaySoftHover : topHeaderCard.cReplaySoft)
                   : (replayMa.containsMouse ? topHeaderCard.host.accentSoft : "transparent")
            border.width: active ? 1 : 0
            border.color: active ? topHeaderCard.cReplayRed : "transparent"
            opacity: topHeaderCard.host.replayBusy ? 0.55 : (topHeaderCard.host.replayInstalled ? 1.0 : 0.55)
            scale: (topHeaderCard.animOn && replayMa.pressed) ? 0.94 : 1.0

            Behavior on scale {
                enabled: topHeaderCard.animOn
                NumberAnimation {
                    duration: replayMa.pressed ? 70 : topHeaderCard.host.dur(170)
                    easing.type: replayMa.pressed ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: 1.4
                }
            }
            Behavior on color {
                enabled: topHeaderCard.animOn
                ColorAnimation { duration: topHeaderCard.host.dur(130) }
            }

            Row {
                id: replayRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 4
                    color: replayBtn.active ? topHeaderCard.cReplayRed : topHeaderCard.host.fgMuted
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: replayBtn.active
                          ? ("Replay " + topHeaderCard.host.replaySec + "s ON")
                          : ("Replay " + topHeaderCard.host.replaySec + "s")
                    textFormat: Text.PlainText
                    font.family: topHeaderCard.host.fontSansName
                    font.pixelSize: 11
                    font.bold: true
                    color: replayBtn.active
                           ? (topHeaderCard.host.isLight ? "#B91C1C" : "#FCA5A5")
                           : topHeaderCard.host.fg
                }
            }

            MouseArea {
                id: replayMa
                anchors.fill: parent
                enabled: !topHeaderCard.host.replayBusy
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topHeaderCard.host.toggleReplayBuffer()
            }
        }

        // Save Clip pill (shown only when Replay Buffer is active)
        Rectangle {
            id: saveClipBtn
            visible: topHeaderCard.host.replayRunning
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: saveClipRow.implicitWidth + 16
            radius: 9
            color: saveClipMa.containsMouse ? topHeaderCard.host.cAccentLight : topHeaderCard.host.accent
            opacity: topHeaderCard.host.replayBusy ? 0.55 : 1.0
            scale: (topHeaderCard.animOn && saveClipMa.pressed) ? 0.94 : 1.0

            Behavior on scale {
                enabled: topHeaderCard.animOn
                NumberAnimation {
                    duration: saveClipMa.pressed ? 70 : topHeaderCard.host.dur(170)
                    easing.type: saveClipMa.pressed ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: 1.4
                }
            }

            Row {
                id: saveClipRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf03d"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: topHeaderCard.host.onAccentColor
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Save Clip"
                    textFormat: Text.PlainText
                    font.family: topHeaderCard.host.fontSansName
                    font.pixelSize: 11
                    font.bold: true
                    color: topHeaderCard.host.onAccentColor
                }
            }

            MouseArea {
                id: saveClipMa
                anchors.fill: parent
                enabled: !topHeaderCard.host.replayBusy
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topHeaderCard.host.saveReplayClip()
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 20
            color: topHeaderCard.host.borderCard
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: prefsBtnRow.implicitWidth + 16
            radius: 9
            color: topHeaderCard.host.quickPrefsOpen
                   ? topHeaderCard.host.accentSoftHover
                   : (prefsMa.containsMouse ? topHeaderCard.host.accentSoft : "transparent")
            border.width: topHeaderCard.host.quickPrefsOpen ? 1 : 0
            border.color: topHeaderCard.host.accent
            scale: (topHeaderCard.animOn && prefsMa.pressed) ? 0.94 : 1.0

            Behavior on scale {
                enabled: topHeaderCard.animOn
                NumberAnimation {
                    duration: prefsMa.pressed ? 70 : topHeaderCard.host.dur(170)
                    easing.type: prefsMa.pressed ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: 1.4
                }
            }

            Row {
                id: prefsBtnRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⚙"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: topHeaderCard.host.accentFg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Options"
                    textFormat: Text.PlainText
                    font.family: topHeaderCard.host.fontSansName
                    font.pixelSize: 11
                    font.bold: true
                    color: topHeaderCard.host.fg
                }
            }

            MouseArea {
                id: prefsMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topHeaderCard.host.quickPrefsOpen = !topHeaderCard.host.quickPrefsOpen
            }
        }
    }
}
