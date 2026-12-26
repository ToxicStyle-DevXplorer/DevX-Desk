// =========================================================================
// [UI] DEVX SCREENSHOT — FLOATING BOTTOM ACTION & MODE DOCK
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Rectangle {
    id: bottomDock
    required property var host
    property alias noSelFlash: noSelFlash
    readonly property bool animOn: !Theme.uiPerfMode && !host.uiReduceMotion && host.dur(100) > 0
    readonly property int activeModeIndex: Math.max(0, host.modeOrder.indexOf(host.mode))

    readonly property var modeItems: [
        { "id": "region", "label": "Region", "key": "1", "icon": "\uf125" },
        { "id": "window", "label": "Window", "key": "2", "icon": "\uf2d0" },
        { "id": "screen", "label": "Screen", "key": "3", "icon": "\uf108" },
        { "id": "color",  "label": "Color",  "key": "4", "icon": "\uf1fb" }
    ]

    visible: !host.actionRunning
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: host.dockPosition === "bottom" ? parent.bottom : undefined
    anchors.top: host.dockPosition === "top" ? parent.top : undefined
    anchors.bottomMargin: host.dockPosition === "bottom" ? 26 : 0
    anchors.topMargin: host.dockPosition === "top" ? 22 : 0
    height: 54
    width: dockRow.implicitWidth + 22
    radius: host.cardRadius
    color: host.bgCard
    border.width: 1
    border.color: host.borderCard

    property real shakeOffset: 0
    transform: Translate { x: bottomDock.shakeOffset }

    SequentialAnimation {
        id: noSelFlash
        NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -8; duration: 45 }
        NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 8; duration: 55 }
        NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -5; duration: 45 }
        NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 0; duration: 40 }
    }

    Row {
        id: dockRow
        anchors.centerIn: parent
        spacing: 8

        // Mode segmented pill (tactile iOS GPU sliding capsule + spring press, no glass/blur)
        Rectangle {
            id: modeSegBox
            anchors.verticalCenter: parent.verticalCenter
            height: 38
            width: modesSegRow.implicitWidth + 8
            radius: bottomDock.host.pillRadius
            color: bottomDock.host.bgSubtle
            border.width: 1
            border.color: bottomDock.host.borderCard

            // GPU-accelerated sliding capsule (transform: Translate + OutBack)
            Rectangle {
                id: modeSlidePill
                readonly property Item targetChip: modeChipRep.count > 0 ? modeChipRep.itemAt(bottomDock.activeModeIndex) : null
                visible: targetChip !== null
                x: 4
                y: 4
                height: 30
                width: targetChip ? Math.round(targetChip.width) : 0
                radius: Math.max(8, bottomDock.host.pillRadius - 3)
                color: bottomDock.host.accent

                transform: Translate {
                    x: modeSlidePill.targetChip ? Math.round(modeSlidePill.targetChip.x) : 0
                    Behavior on x {
                        enabled: bottomDock.animOn
                        NumberAnimation { duration: bottomDock.host.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                    }
                }
                Behavior on width {
                    enabled: bottomDock.animOn
                    NumberAnimation { duration: bottomDock.host.dur(220); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }
            }

            Row {
                id: modesSegRow
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    id: modeChipRep
                    model: bottomDock.modeItems
                    delegate: Rectangle {
                        id: modeChip
                        required property var modelData
                        readonly property bool active: bottomDock.host.mode === modelData.id

                        height: 30
                        width: modeItemRow.implicitWidth + 18
                        radius: Math.max(8, bottomDock.host.pillRadius - 3)
                        color: active
                               ? "transparent"
                               : (modeMa.containsMouse ? bottomDock.host.accentSoft : "transparent")
                        scale: (bottomDock.animOn && modeMa.pressed) ? 0.94 : 1.0

                        Behavior on scale {
                            enabled: bottomDock.animOn
                            NumberAnimation { duration: modeMa.pressed ? 70 : bottomDock.host.dur(170); easing.type: modeMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.4 }
                        }
                        Behavior on color {
                            enabled: bottomDock.animOn
                            ColorAnimation { duration: bottomDock.host.dur(130) }
                        }

                        Row {
                            id: modeItemRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeChip.modelData.icon
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: modeChip.active ? bottomDock.host.onAccentColor : bottomDock.host.fgMuted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeChip.modelData.label
                                textFormat: Text.PlainText
                                font.family: bottomDock.host.fontSansName
                                font.pixelSize: 12
                                font.bold: modeChip.active
                                color: modeChip.active ? bottomDock.host.onAccentColor : bottomDock.host.fg
                            }

                            Text {
                                visible: bottomDock.host.showShortcutHints && !modeChip.active
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeChip.modelData.key
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: bottomDock.host.fgMuted
                                opacity: 0.75
                            }
                        }

                        MouseArea {
                            id: modeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bottomDock.host.switchMode(modeChip.modelData.id)
                        }
                    }
                }
            }
        }

        // Status / Dimensions / HEX readout
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 38
            width: Math.max(116, statusRow.implicitWidth + 22)
            radius: bottomDock.host.pillRadius
            color: bottomDock.host.bgSubtle
            border.width: 1
            border.color: bottomDock.host.borderCard

            Row {
                id: statusRow
                anchors.centerIn: parent
                spacing: 7

                Rectangle {
                    visible: bottomDock.host.mode === "color"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    radius: 4
                    color: bottomDock.host.pickedColor
                    border.width: 1
                    border.color: bottomDock.host.borderCard
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: bottomDock.host.hasSelection || bottomDock.host.mode === "color"
                    color: (bottomDock.host.hasSelection || bottomDock.host.mode === "color")
                           ? bottomDock.host.fg : bottomDock.host.fgMuted
                    text: {
                        if (bottomDock.host.mode === "color") return bottomDock.host.pickedHex;
                        if (!bottomDock.host.hasSelection) return "Select area";
                        let iw = Math.max(1, Math.round(bottomDock.host.selW * bottomDock.host.scaleX));
                        let ih = Math.max(1, Math.round(bottomDock.host.selH * bottomDock.host.scaleY));
                        if (bottomDock.host.mode === "window" && bottomDock.host.activeWinName !== "") {
                            return bottomDock.host.activeWinName + " · " + iw + "×" + ih;
                        }
                        return iw + " × " + ih;
                    }
                }
            }
        }

        // Capture / Copy HEX button
        Rectangle {
            id: captureBtn
            readonly property bool ready: bottomDock.host.hasSelection || bottomDock.host.mode === "color"
            anchors.verticalCenter: parent.verticalCenter
            height: 38
            width: capRow.implicitWidth + 26
            radius: 19
            color: ready
                   ? (capMa.containsMouse ? bottomDock.host.cAccentLight : bottomDock.host.accent)
                   : bottomDock.host.bgSubtle
            border.width: ready ? 0 : 1
            border.color: bottomDock.host.borderCard
            scale: (bottomDock.animOn && capMa.pressed) ? 0.94 : 1.0

            Behavior on scale {
                enabled: bottomDock.animOn
                NumberAnimation { duration: capMa.pressed ? 70 : bottomDock.host.dur(170); easing.type: capMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.4 }
            }
            Behavior on color {
                enabled: bottomDock.animOn
                ColorAnimation { duration: bottomDock.host.dur(130) }
            }

            Row {
                id: capRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "✓"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.bold: true
                    color: captureBtn.ready ? bottomDock.host.onAccentColor : bottomDock.host.fgMuted
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: bottomDock.host.mode === "color" ? "Copy HEX" : "Capture"
                    textFormat: Text.PlainText
                    font.family: bottomDock.host.fontSansName
                    font.pixelSize: 12
                    font.bold: true
                    color: captureBtn.ready ? bottomDock.host.onAccentColor : bottomDock.host.fgMuted
                }
            }

            MouseArea {
                id: capMa
                anchors.fill: parent
                enabled: captureBtn.ready
                hoverEnabled: true
                cursorShape: captureBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: bottomDock.host.executeAction("capture")
            }
        }

        // Edit button
        Rectangle {
            visible: bottomDock.host.mode !== "color"
            anchors.verticalCenter: parent.verticalCenter
            height: 38
            width: editRow.implicitWidth + 22
            radius: 19
            color: editMa.containsMouse ? bottomDock.host.accentSoftHover : bottomDock.host.accentSoft
            opacity: bottomDock.host.hasSelection ? 1.0 : 0.45
            scale: (bottomDock.animOn && editMa.pressed) ? 0.94 : 1.0
            Behavior on scale {
                enabled: bottomDock.animOn
                NumberAnimation { duration: editMa.pressed ? 70 : bottomDock.host.dur(170); easing.type: editMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.4 }
            }

            Row {
                id: editRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "✎"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: bottomDock.host.accentFg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Edit"
                    textFormat: Text.PlainText
                    font.family: bottomDock.host.fontSansName
                    font.pixelSize: 12
                    font.bold: true
                    color: bottomDock.host.fg
                }
            }

            MouseArea {
                id: editMa
                anchors.fill: parent
                enabled: bottomDock.host.hasSelection
                hoverEnabled: true
                cursorShape: bottomDock.host.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: bottomDock.host.executeAction("edit")
            }
        }

        // OCR button
        Rectangle {
            visible: bottomDock.host.mode !== "color"
            anchors.verticalCenter: parent.verticalCenter
            height: 38
            width: ocrRow.implicitWidth + 22
            radius: 19
            color: ocrMa.containsMouse ? bottomDock.host.accentSoftHover : bottomDock.host.accentSoft
            opacity: bottomDock.host.hasSelection ? 1.0 : 0.45
            scale: (bottomDock.animOn && ocrMa.pressed) ? 0.94 : 1.0
            Behavior on scale {
                enabled: bottomDock.animOn
                NumberAnimation { duration: ocrMa.pressed ? 70 : bottomDock.host.dur(170); easing.type: ocrMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.4 }
            }

            Row {
                id: ocrRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⎘"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: bottomDock.host.accentFg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Text"
                    textFormat: Text.PlainText
                    font.family: bottomDock.host.fontSansName
                    font.pixelSize: 12
                    font.bold: true
                    color: bottomDock.host.fg
                }
            }

            MouseArea {
                id: ocrMa
                anchors.fill: parent
                enabled: bottomDock.host.hasSelection
                hoverEnabled: true
                cursorShape: bottomDock.host.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: bottomDock.host.executeAction("ocr")
            }
        }

        // Close button
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 36
            width: 36
            radius: 18
            color: closeMa.containsMouse ? bottomDock.host.cCloseHoverBg : bottomDock.host.bgSubtle
            border.width: 1
            border.color: closeMa.containsMouse ? "#F43F5E" : bottomDock.host.borderCard
            scale: (bottomDock.animOn && closeMa.pressed) ? 0.94 : 1.0
            Behavior on scale {
                enabled: bottomDock.animOn
                NumberAnimation { duration: closeMa.pressed ? 70 : bottomDock.host.dur(170); easing.type: closeMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.4 }
            }

            Text {
                anchors.centerIn: parent
                text: "×"
                textFormat: Text.PlainText
                font.family: bottomDock.host.fontSansName
                font.pixelSize: 16
                font.bold: true
                color: closeMa.containsMouse ? "#F43F5E" : bottomDock.host.fg
            }

            MouseArea {
                id: closeMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bottomDock.host.executeAction("cleanup")
            }
        }
    }
}
