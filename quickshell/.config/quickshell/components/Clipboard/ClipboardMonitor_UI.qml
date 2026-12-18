// =========================================================================
// [UI] DEVX CLIPBOARD — 16:9 PREVIEW MONITOR WITH WHIP-CUT & CHROMATIC FX
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                        Rectangle {
    required property var host
    readonly property var root: host
                            id: previewMonitorFrame
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.r(20)
                            color: Qt.alpha(root.cBgCard, 0.94)
                            border.width: 1
                            border.color: root.cBorder
                            clip: true

                            // Chromatic Split (Cyan / Crimson) на стыках Whip-Cut / Razor Slice / Export Slam
                            Rectangle {
                                visible: root.fxHeavy && root.chromaticSplit > 0.1
                                x: Math.round(-root.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(root.cCyan, 0.75)
                            }
                            Rectangle {
                                visible: root.fxHeavy && root.chromaticSplit > 0.1
                                x: Math.round(root.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(root.cCrimson, 0.75)
                            }

                            // Центрированный 16:9 экран монитора с безопасными зонами
                            Rectangle {
                                id: screen16x9
                                readonly property real availW: parent.width - 24
                                readonly property real availH: parent.height - 24
                                readonly property real fitW: Math.min(availW, Math.round(availH * 16.0 / 9.0))
                                readonly property real fitH: Math.round(fitW * 9.0 / 16.0)
                                readonly property int cornerKick: root.fxHeavy ? Math.round((root.snapPulse - 1.0) * 14) : 0

                                anchors.centerIn: parent
                                width: Math.max(260, Math.round(fitW))
                                height: Math.max(150, Math.round(fitH))
                                radius: root.r(14)
                                color: Qt.alpha(root.cBgBase, 0.95)
                                border.width: 1
                                border.color: Qt.alpha(root.cAccent, 0.35)
                                clip: true
                                scale: 1.0 + root.exportSlamProgress * 0.03

                                // Направляющая безопасной зоны (Action Safe 90%)
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(parent.width * 0.90)
                                    height: Math.round(parent.height * 0.88)
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.alpha(root.cText, 0.07)
                                    visible: !root.perfMode
                                }

                                // Перекрестие видоискателя в центре
                                Item {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    opacity: 0.22
                                    visible: !root.perfMode
                                    Rectangle { anchors.centerIn: parent; width: 16; height: 1; color: root.cText }
                                    Rectangle { anchors.centerIn: parent; width: 1; height: 16; color: root.cText }
                                }

                                // 4 угловых маркера кадра (⌜ ⌝ ⌞ ⌟) с магнитным отскоком при привязке клипа
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }

                                // Верхняя телеметрия монитора + кнопки PIN / DEL
                                RowLayout {
                                    id: monitorHudTop
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.topMargin: 14
                                    anchors.leftMargin: 18
                                    anchors.rightMargin: 18
                                    spacing: 8
                                    z: 20

                                    Rectangle {
                                        width: Math.round(monTagTxt.implicitWidth + 14)
                                        height: 22
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: root.cBorder

                                        Text {
                                            id: monTagTxt
                                            anchors.centerIn: parent
                                            text: "MONITOR // 16:9"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }

                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(monSpecTxt.implicitWidth + 14)
                                        height: 22
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: root.cBorder

                                        Text {
                                            id: monSpecTxt
                                            anchors.centerIn: parent
                                            text: {
                                                if (!root.curItem) return "";
                                                if (root.curItem.type === "image") {
                                                    const dim = root.curItem.width > 0 ? (root.curItem.width + "x" + root.curItem.height) : "RAW";
                                                    return "PNG " + dim + " // " + (root.curItem.timestamp || "");
                                                }
                                                const len = root.textDraft.length;
                                                const sub = (root.curItem.subtype || "TXT").toUpperCase().replace("OCR_", "");
                                                return sub + " // " + len + " CHARS // UTF-8";
                                            }
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            color: root.cSubtext
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: root.filteredItems.length > 0
                                        text: "CLIP " + root.pad2(root.selectedIndex + 1) + " / " + root.pad2(root.filteredItems.length)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.cSubtext
                                    }

                                    // Кнопка-печать PIN (Alt+P)
                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(pinStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: root.r(8)
                                        readonly property bool isPinned: Boolean(root.curItem && root.curItem.pinned)
                                        color: isPinned ? Qt.alpha(root.cGold, 0.22) : (pinMonM.containsMouse ? Qt.alpha(root.cText, 0.1) : Qt.alpha(root.cBgCard, 0.85))
                                        border.width: 1
                                        border.color: isPinned ? root.cGold : root.cBorder

                                        Text {
                                            id: pinStampTxt
                                            anchors.centerIn: parent
                                            text: (parent.isPinned ? "◆ PINNED" : "◆ PIN (Alt+P)")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: parent.isPinned ? root.cGold : root.cSubtext
                                        }

                                        MouseArea {
                                            id: pinMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.togglePinItem(root.curItem)
                                        }
                                    }

                                    // Кнопка-печать DEL (Del)
                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(delStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: root.r(8)
                                        color: delMonM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: delMonM.containsMouse ? root.cDanger : root.cBorder

                                        Text {
                                            id: delStampTxt
                                            anchors.centerIn: parent
                                            text: "\uf1f8 DEL"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: delMonM.containsMouse ? root.cDanger : root.cSubtext
                                        }

                                        MouseArea {
                                            id: delMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.deleteHistoryItem(root.curItem)
                                        }
                                    }
                                }

                                // СЦЕНА КОНТЕНТА С DIRECTIONAL WHIP-CUT ПЕРЕХОДОМ
                                Item {
                                    id: monitorMediaStage
                                    anchors.top: monitorHudTop.bottom
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 16

                                    readonly property real whipK: 1.0 - root.whipProgress
                                    scale: root.fxHeavy ? (1.0 + whipK * 0.055) : 1.0
                                    opacity: root.fxHeavy ? (0.45 + root.whipProgress * 0.55) : 1.0
                                    transform: Translate {
                                        x: root.fxHeavy ? Math.round(monitorMediaStage.whipK * 30 * root.navDir) : 0
                                    }

                                    // КОНТЕНТ МОНИТОРА: ИЗОБРАЖЕНИЕ + ЛАЗЕРНЫЙ СКАНЕР OCR
                                    Item {
                                        anchors.fill: parent
                                        visible: root.curItem !== null && root.curItem.type === "image"

                                        Image {
                                            id: monitorImagePreview
                                            anchors.fill: parent
                                            source: (root.curItem && root.curItem.type === "image" && root.curItem.imagePath)
                                                    ? ("file://" + root.curItem.imagePath)
                                                    : ""
                                            sourceSize: Qt.size(960, 540)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        // Неоновый лазерный сканер во время ocrRunning
                                        Item {
                                            anchors.fill: parent
                                            visible: root.ocrRunning && root.fxHeavy

                                            Rectangle {
                                                y: Math.round(parent.height * root.ocrScanPos) - 18
                                                width: parent.width
                                                height: 20
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 0.85; color: Qt.alpha(root.cCyan, 0.25) }
                                                    GradientStop { position: 1.0; color: root.cCyan }
                                                }
                                            }
                                        }

                                        // Ромб ключевого кадра ◆ после завершения OCR
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 6
                                            width: Math.round(ocrDoneBadge.implicitWidth + 14)
                                            height: 24
                                            radius: root.r(8)
                                            color: Qt.alpha(root.cBgCard, 0.92)
                                            border.width: 1
                                            border.color: root.cGold
                                            visible: root.ocrDraftText !== "" && !root.ocrRunning
                                            scale: root.ocrCompleteDiamond > 0.1 ? root.ocrCompleteDiamond : 1.0

                                            Text {
                                                id: ocrDoneBadge
                                                anchors.centerIn: parent
                                                text: "◆ " + (root.activeOcrMode === "latex" ? "LATEX EXTRACTED" : "OCR EXTRACTED")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(9)
                                                font.bold: true
                                                color: root.cGold
                                            }
                                        }
                                    }

                                    // КОНТЕНТ МОНИТОРА: ТЕКСТ / КОД / URL + AE LINEAR WIPE ШТОРКА
                                    Item {
                                        id: textWipeContainer
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.left: parent.left
                                        width: root.fxHeavy ? Math.round(parent.width * root.wipeProgress) : parent.width
                                        visible: root.curItem !== null && root.curItem.type !== "image"
                                        clip: true

                                        Flickable {
                                            id: monitorTextFlick
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: monitorMediaStage.width
                                            contentWidth: width
                                            contentHeight: monitorTextBody.paintedHeight
                                            clip: true
                                            boundsBehavior: Flickable.StopAtBounds

                                            TextEdit {
                                                id: monitorTextBody
                                                width: monitorTextFlick.width
                                                readOnly: true
                                                selectByMouse: true
                                                text: (root.curItem && root.curItem.type !== "image") ? root.textDraft : ""
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(13)
                                                color: root.cText
                                                wrapMode: TextEdit.Wrap
                                            }
                                        }

                                        // Неоновая кромка среза Linear Wipe при трансформации текста
                                        Rectangle {
                                            visible: root.fxHeavy && root.wipeProgress < 0.995
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: root.cCyan
                                        }
                                    }
                                }

                                // Заглушка пустого монитора
                                Text {
                                    anchors.centerIn: parent
                                    visible: root.curItem === null
                                    text: "NO SIGNAL // MEDIA POOL EMPTY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(13)
                                    font.bold: true
                                    color: root.cSubtext
                                }

                                // 65ms Impact Frame вспышка при копировании (Enter)
                                Rectangle {
                                    anchors.fill: parent
                                    color: root.isDark ? "#ffffff" : "#000000"
                                    opacity: root.impactFlash
                                    visible: root.fxHeavy && root.impactFlash > 0.001
                                    z: 40
                                }

                                // Штамп Beat-Drop Export Slam
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(exportStampTxt.implicitWidth + 36)
                                    height: 44
                                    radius: root.r(12)
                                    color: root.cAccent
                                    visible: root.exporting
                                    scale: 1.06 - root.exportSlamProgress * 0.06
                                    z: 50

                                    Text {
                                        id: exportStampTxt
                                        anchors.centerIn: parent
                                        text: "COPIED TO CLIPBOARD"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        font.bold: true
                                        color: root.onAccent
                                    }
                                }
                            }
                        }

