pragma ComponentBehavior: Bound
// =========================================================================
// [UI] DEVX CLIPBOARD — 16:9 PREVIEW MONITOR WITH WHIP-CUT & CHROMATIC FX
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: previewMonitorFrame
    required property var host

    readonly property string specLabel: {
        if (!host.curItem) return "";
        if (host.curItem.type === "image") {
            const dim = host.curItem.width > 0 ? (host.curItem.width + "x" + host.curItem.height) : "RAW";
            return "PNG " + dim + " // " + (host.curItem.timestamp || "");
        }
        return (host.curItem._subUpper || "TXT") + " // " + host.textDraft.length + " CHARS // UTF-8";
    }

    Layout.fillWidth: true
    Layout.fillHeight: true
    radius: host.rad20
    color: host.cPanelBg94
    border.width: 1
    border.color: host.cBorder

    // Chromatic Split (GPU Translate)
    Rectangle {
        visible: previewMonitorFrame.host.fxHeavy && previewMonitorFrame.host.chromaticSplit > 0.1
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 2
        border.color: previewMonitorFrame.host.cCyan75
        transform: Translate { x: Math.round(-previewMonitorFrame.host.chromaticSplit) }
    }
    Rectangle {
        visible: previewMonitorFrame.host.fxHeavy && previewMonitorFrame.host.chromaticSplit > 0.1
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 2
        border.color: previewMonitorFrame.host.cCrimson75
        transform: Translate { x: Math.round(previewMonitorFrame.host.chromaticSplit) }
    }

    // Центрированный 16:9 экран монитора
    Rectangle {
        id: screen16x9
        readonly property real availW: parent.width - 24
        readonly property real availH: parent.height - 24
        readonly property real fitW: Math.min(availW, Math.round(availH * 16.0 / 9.0))
        readonly property real fitH: Math.round(fitW * 9.0 / 16.0)
        readonly property int cornerKick: previewMonitorFrame.host.fxHeavy ? Math.round((previewMonitorFrame.host.snapPulse - 1.0) * 14) : 0

        anchors.centerIn: parent
        width: Math.max(260, Math.round(fitW))
        height: Math.max(150, Math.round(fitH))
        radius: previewMonitorFrame.host.rad14
        color: previewMonitorFrame.host.cBase95
        border.width: 1
        border.color: previewMonitorFrame.host.cAccent35
        clip: previewMonitorFrame.host.whipProgress < 0.999 || previewMonitorFrame.host.ocrRunning
        scale: 1.0 + previewMonitorFrame.host.exportSlamProgress * 0.03

        // Action Safe 90%
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.90)
            height: Math.round(parent.height * 0.88)
            color: "transparent"
            border.width: 1
            border.color: previewMonitorFrame.host.cText07
            visible: !previewMonitorFrame.host.perfMode
        }

        // Перекрестие видоискателя
        Item {
            anchors.centerIn: parent
            width: 16
            height: 16
            opacity: 0.22
            visible: !previewMonitorFrame.host.perfMode
            Rectangle { anchors.centerIn: parent; width: 16; height: 1; color: previewMonitorFrame.host.cText }
            Rectangle { anchors.centerIn: parent; width: 1; height: 16; color: previewMonitorFrame.host.cText }
        }

        // 4 угловых маркера кадра с GPU Translate
        Item {
            x: 8; y: 8; width: 12; height: 12
            transform: Translate { x: -screen16x9.cornerKick; y: -screen16x9.cornerKick }
            Rectangle { width: 12; height: 2; color: previewMonitorFrame.host.cAccent }
            Rectangle { width: 2; height: 12; color: previewMonitorFrame.host.cAccent }
        }
        Item {
            x: parent.width - 20; y: 8; width: 12; height: 12
            transform: Translate { x: screen16x9.cornerKick; y: -screen16x9.cornerKick }
            Rectangle { width: 12; height: 2; color: previewMonitorFrame.host.cAccent }
            Rectangle { x: 10; width: 2; height: 12; color: previewMonitorFrame.host.cAccent }
        }
        Item {
            x: 8; y: parent.height - 20; width: 12; height: 12
            transform: Translate { x: -screen16x9.cornerKick; y: screen16x9.cornerKick }
            Rectangle { y: 10; width: 12; height: 2; color: previewMonitorFrame.host.cAccent }
            Rectangle { width: 2; height: 12; color: previewMonitorFrame.host.cAccent }
        }
        Item {
            x: parent.width - 20; y: parent.height - 20; width: 12; height: 12
            transform: Translate { x: screen16x9.cornerKick; y: screen16x9.cornerKick }
            Rectangle { y: 10; width: 12; height: 2; color: previewMonitorFrame.host.cAccent }
            Rectangle { x: 10; width: 2; height: 12; color: previewMonitorFrame.host.cAccent }
        }

        // Верхняя телеметрия монитора + кнопки PIN / DEL
        RowLayout {
            id: monitorHudTop
            anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
            spacing: 8
            z: 20

            Rectangle {
                Layout.preferredWidth: Math.round(monTagTxt.implicitWidth + 14)
                Layout.preferredHeight: 22
                radius: previewMonitorFrame.host.rad8
                color: previewMonitorFrame.host.cPanelBg85
                border.width: 1
                border.color: previewMonitorFrame.host.cBorder

                Text {
                    id: monTagTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "MONITOR // 16:9"
                    textFormat: Text.PlainText
                    font.family: previewMonitorFrame.host.fontMono
                    font.pixelSize: previewMonitorFrame.host.fs9
                    font.bold: true
                    color: previewMonitorFrame.host.cAccent
                }
            }

            Rectangle {
                visible: previewMonitorFrame.host.curItem !== null
                Layout.preferredWidth: Math.round(monSpecTxt.implicitWidth + 14)
                Layout.preferredHeight: 22
                radius: previewMonitorFrame.host.rad8
                color: previewMonitorFrame.host.cPanelBg85
                border.width: 1
                border.color: previewMonitorFrame.host.cBorder

                Text {
                    id: monSpecTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: previewMonitorFrame.specLabel
                    textFormat: Text.PlainText
                    font.family: previewMonitorFrame.host.fontMono
                    font.pixelSize: previewMonitorFrame.host.fs9
                    color: previewMonitorFrame.host.cSubtext
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: previewMonitorFrame.host.filteredItems.length > 0
                text: "CLIP " + previewMonitorFrame.host.pad2(previewMonitorFrame.host.selectedIndex + 1) + " / " + previewMonitorFrame.host.pad2(previewMonitorFrame.host.filteredItems.length)
                textFormat: Text.PlainText
                font.family: previewMonitorFrame.host.fontMono
                font.pixelSize: previewMonitorFrame.host.fs10
                font.bold: true
                color: previewMonitorFrame.host.cSubtext
            }

            Rectangle {
                id: pinMonBtn
                visible: previewMonitorFrame.host.curItem !== null
                Layout.preferredWidth: Math.round(pinStampTxt.implicitWidth + 14)
                Layout.preferredHeight: 24
                radius: previewMonitorFrame.host.rad8
                readonly property bool isPinned: Boolean(previewMonitorFrame.host.curItem && previewMonitorFrame.host.curItem.pinned)
                color: isPinned ? previewMonitorFrame.host.cGold22 : (pinMonM.containsMouse ? previewMonitorFrame.host.cHover10 : previewMonitorFrame.host.cPanelBg85)
                border.width: 1
                border.color: isPinned ? previewMonitorFrame.host.cGold : previewMonitorFrame.host.cBorder

                Text {
                    id: pinStampTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: pinMonBtn.isPinned ? "◆ PINNED" : "◆ PIN (Alt+P)"
                    textFormat: Text.PlainText
                    font.family: previewMonitorFrame.host.fontMono
                    font.pixelSize: previewMonitorFrame.host.fs9
                    font.bold: true
                    color: pinMonBtn.isPinned ? previewMonitorFrame.host.cGold : previewMonitorFrame.host.cSubtext
                }

                MouseArea {
                    id: pinMonM
                    anchors.fill: parent
                    hoverEnabled: previewMonitorFrame.host.hoverFx
                    cursorShape: Qt.PointingHandCursor
                    onClicked: previewMonitorFrame.host.togglePinItem(previewMonitorFrame.host.curItem)
                }
            }

            Rectangle {
                visible: previewMonitorFrame.host.curItem !== null
                Layout.preferredWidth: Math.round(delStampTxt.implicitWidth + 14)
                Layout.preferredHeight: 24
                radius: previewMonitorFrame.host.rad8
                color: delMonM.containsMouse ? previewMonitorFrame.host.cDanger22 : previewMonitorFrame.host.cPanelBg85
                border.width: 1
                border.color: delMonM.containsMouse ? previewMonitorFrame.host.cDanger : previewMonitorFrame.host.cBorder

                Text {
                    id: delStampTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "\uf1f8 DEL"
                    textFormat: Text.PlainText
                    font.family: previewMonitorFrame.host.fontMono
                    font.pixelSize: previewMonitorFrame.host.fs9
                    font.bold: true
                    color: delMonM.containsMouse ? previewMonitorFrame.host.cDanger : previewMonitorFrame.host.cSubtext
                }

                MouseArea {
                    id: delMonM
                    anchors.fill: parent
                    hoverEnabled: previewMonitorFrame.host.hoverFx
                    cursorShape: Qt.PointingHandCursor
                    onClicked: previewMonitorFrame.host.deleteHistoryItem(previewMonitorFrame.host.curItem)
                }
            }
        }

        // СЦЕНА КОНТЕНТА С DIRECTIONAL WHIP-CUT
        Item {
            id: monitorMediaStage
            anchors { top: monitorHudTop.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 16 }

            readonly property real whipK: 1.0 - previewMonitorFrame.host.whipProgress
            scale: previewMonitorFrame.host.fxHeavy ? (1.0 + whipK * 0.055) : 1.0
            opacity: previewMonitorFrame.host.fxHeavy ? (0.45 + previewMonitorFrame.host.whipProgress * 0.55) : 1.0
            transform: Translate {
                x: previewMonitorFrame.host.fxHeavy ? Math.round(monitorMediaStage.whipK * 30 * previewMonitorFrame.host.navDir) : 0
            }

            // ИЗОБРАЖЕНИЕ + ЛАЗЕРНЫЙ СКАНЕР OCR
            Item {
                anchors.fill: parent
                visible: previewMonitorFrame.host.curItem !== null && previewMonitorFrame.host.curItem.type === "image"

                Image {
                    id: monitorImagePreview
                    anchors.fill: parent
                    source: (previewMonitorFrame.host.curItem && previewMonitorFrame.host.curItem.type === "image" && previewMonitorFrame.host.curItem.imagePath)
                            ? ("file://" + previewMonitorFrame.host.curItem.imagePath)
                            : ""
                    sourceSize: Qt.size(960, 540)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: true
                }

                // Неоновый лазерный сканер (GPU Translate)
                Item {
                    anchors.fill: parent
                    visible: previewMonitorFrame.host.ocrRunning && previewMonitorFrame.host.fxHeavy

                    Rectangle {
                        y: 0
                        width: parent.width
                        height: 20
                        transform: Translate { y: Math.round(monitorMediaStage.height * previewMonitorFrame.host.ocrScanPos) - 18 }
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.85; color: previewMonitorFrame.host.cCyan25 }
                            GradientStop { position: 1.0; color: previewMonitorFrame.host.cCyan }
                        }
                    }
                }

                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 6 }
                    width: Math.round(ocrDoneBadge.implicitWidth + 14)
                    height: 24
                    radius: previewMonitorFrame.host.rad8
                    color: previewMonitorFrame.host.cPanelBg92
                    border.width: 1
                    border.color: previewMonitorFrame.host.cGold
                    visible: previewMonitorFrame.host.ocrDraftText !== "" && !previewMonitorFrame.host.ocrRunning
                    scale: previewMonitorFrame.host.ocrCompleteDiamond > 0.1 ? previewMonitorFrame.host.ocrCompleteDiamond : 1.0

                    Text {
                        id: ocrDoneBadge
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "◆ " + (previewMonitorFrame.host.activeOcrMode === "latex" ? "LATEX EXTRACTED" : "OCR EXTRACTED")
                        textFormat: Text.PlainText
                        font.family: previewMonitorFrame.host.fontMono
                        font.pixelSize: previewMonitorFrame.host.fs9
                        font.bold: true
                        color: previewMonitorFrame.host.cGold
                    }
                }
            }

            // ТЕКСТ / КОД / URL + AE LINEAR WIPE (clip ONLY during wipe!)
            Item {
                id: textWipeContainer
                anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                width: previewMonitorFrame.host.fxHeavy ? Math.round(parent.width * previewMonitorFrame.host.wipeProgress) : parent.width
                visible: previewMonitorFrame.host.curItem !== null && previewMonitorFrame.host.curItem.type !== "image"
                clip: previewMonitorFrame.host.fxHeavy && previewMonitorFrame.host.wipeProgress < 0.999

                Flickable {
                    id: monitorTextFlick
                    anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                    width: monitorMediaStage.width
                    contentWidth: width
                    contentHeight: monitorTextBody.paintedHeight
                    clip: true
                    pixelAligned: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        id: monitorTextBody
                        width: monitorTextFlick.width
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        text: (previewMonitorFrame.host.curItem && previewMonitorFrame.host.curItem.type !== "image") ? previewMonitorFrame.host.textDraft : ""
                        font.family: previewMonitorFrame.host.fontMono
                        font.pixelSize: previewMonitorFrame.host.fs13
                        color: previewMonitorFrame.host.cText
                        wrapMode: TextEdit.Wrap
                    }
                }

                Rectangle {
                    visible: previewMonitorFrame.host.fxHeavy && previewMonitorFrame.host.wipeProgress < 0.995
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    width: 2
                    color: previewMonitorFrame.host.cCyan
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: previewMonitorFrame.host.curItem === null
            text: "NO SIGNAL // MEDIA POOL EMPTY"
            textFormat: Text.PlainText
            font.family: previewMonitorFrame.host.fontMono
            font.pixelSize: previewMonitorFrame.host.fs13
            font.bold: true
            color: previewMonitorFrame.host.cSubtext
        }

        Rectangle {
            anchors.fill: parent
            color: previewMonitorFrame.host.isDark ? "#ffffff" : "#000000"
            opacity: previewMonitorFrame.host.impactFlash
            visible: previewMonitorFrame.host.fxHeavy && previewMonitorFrame.host.impactFlash > 0.001
            z: 40
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.round(exportStampTxt.implicitWidth + 36)
            height: 44
            radius: previewMonitorFrame.host.rad12
            color: previewMonitorFrame.host.cAccent
            visible: previewMonitorFrame.host.exporting
            scale: 1.06 - previewMonitorFrame.host.exportSlamProgress * 0.06
            z: 50

            Text {
                id: exportStampTxt
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "COPIED TO CLIPBOARD"
                textFormat: Text.PlainText
                font.family: previewMonitorFrame.host.fontMono
                font.pixelSize: previewMonitorFrame.host.fs13
                font.bold: true
                color: previewMonitorFrame.host.cOnAccent
            }
        }
    }
}
