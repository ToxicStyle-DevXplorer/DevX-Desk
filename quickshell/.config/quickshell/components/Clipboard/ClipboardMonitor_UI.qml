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
                            id: previewMonitorFrame
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: host.r(20)
                            color: Qt.alpha(host.cBgCard, 0.94)
                            border.width: 1
                            border.color: host.cBorder
                            clip: true

                            // Chromatic Split (Cyan / Crimson) на стыках Whip-Cut / Razor Slice / Export Slam
                            Rectangle {
                                visible: host.fxHeavy && host.chromaticSplit > 0.1
                                x: Math.round(-host.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(host.cCyan, 0.75)
                            }
                            Rectangle {
                                visible: host.fxHeavy && host.chromaticSplit > 0.1
                                x: Math.round(host.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(host.cCrimson, 0.75)
                            }

                            // Центрированный 16:9 экран монитора с безопасными зонами
                            Rectangle {
                                id: screen16x9
                                readonly property real availW: parent.width - 24
                                readonly property real availH: parent.height - 24
                                readonly property real fitW: Math.min(availW, Math.round(availH * 16.0 / 9.0))
                                readonly property real fitH: Math.round(fitW * 9.0 / 16.0)
                                readonly property int cornerKick: host.fxHeavy ? Math.round((host.snapPulse - 1.0) * 14) : 0

                                anchors.centerIn: parent
                                width: Math.max(260, Math.round(fitW))
                                height: Math.max(150, Math.round(fitH))
                                radius: host.r(14)
                                color: Qt.alpha(host.cBgBase, 0.95)
                                border.width: 1
                                border.color: Qt.alpha(host.cAccent, 0.35)
                                clip: true
                                scale: 1.0 + host.exportSlamProgress * 0.03

                                // Направляющая безопасной зоны (Action Safe 90%)
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(parent.width * 0.90)
                                    height: Math.round(parent.height * 0.88)
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.alpha(host.cText, 0.07)
                                    visible: !host.perfMode
                                }

                                // Перекрестие видоискателя в центре
                                Item {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    opacity: 0.22
                                    visible: !host.perfMode
                                    Rectangle { anchors.centerIn: parent; width: 16; height: 1; color: host.cText }
                                    Rectangle { anchors.centerIn: parent; width: 1; height: 16; color: host.cText }
                                }

                                // 4 угловых маркера кадра (⌜ ⌝ ⌞ ⌟) с магнитным отскоком при привязке клипа
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: host.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: host.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: host.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: host.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: host.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: host.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: host.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: host.cAccent }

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
                                        radius: host.r(8)
                                        color: Qt.alpha(host.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: host.cBorder

                                        Text {
                                            id: monTagTxt
                                            anchors.centerIn: parent
                                            text: "MONITOR // 16:9"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                            color: host.cAccent
                                        }
                                    }

                                    Rectangle {
                                        visible: host.curItem !== null
                                        width: Math.round(monSpecTxt.implicitWidth + 14)
                                        height: 22
                                        radius: host.r(8)
                                        color: Qt.alpha(host.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: host.cBorder

                                        Text {
                                            id: monSpecTxt
                                            anchors.centerIn: parent
                                            text: {
                                                if (!host.curItem) return "";
                                                if (host.curItem.type === "image") {
                                                    const dim = host.curItem.width > 0 ? (host.curItem.width + "x" + host.curItem.height) : "RAW";
                                                    return "PNG " + dim + " // " + (host.curItem.timestamp || "");
                                                }
                                                const len = host.textDraft.length;
                                                const sub = (host.curItem.subtype || "TXT").toUpperCase().replace("OCR_", "");
                                                return sub + " // " + len + " CHARS // UTF-8";
                                            }
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            color: host.cSubtext
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: host.filteredItems.length > 0
                                        text: "CLIP " + host.pad2(host.selectedIndex + 1) + " / " + host.pad2(host.filteredItems.length)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(10)
                                        font.bold: true
                                        color: host.cSubtext
                                    }

                                    // Кнопка-печать PIN (Alt+P)
                                    Rectangle {
                                        visible: host.curItem !== null
                                        width: Math.round(pinStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: host.r(8)
                                        readonly property bool isPinned: Boolean(host.curItem && host.curItem.pinned)
                                        color: isPinned ? Qt.alpha(host.cGold, 0.22) : (pinMonM.containsMouse ? Qt.alpha(host.cText, 0.1) : Qt.alpha(host.cBgCard, 0.85))
                                        border.width: 1
                                        border.color: isPinned ? host.cGold : host.cBorder

                                        Text {
                                            id: pinStampTxt
                                            anchors.centerIn: parent
                                            text: (parent.isPinned ? "◆ PINNED" : "◆ PIN (Alt+P)")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                            color: parent.isPinned ? host.cGold : host.cSubtext
                                        }

                                        MouseArea {
                                            id: pinMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: host.togglePinItem(host.curItem)
                                        }
                                    }

                                    // Кнопка-печать DEL (Del)
                                    Rectangle {
                                        visible: host.curItem !== null
                                        width: Math.round(delStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: host.r(8)
                                        color: delMonM.containsMouse ? Qt.alpha(host.cDanger, 0.22) : Qt.alpha(host.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: delMonM.containsMouse ? host.cDanger : host.cBorder

                                        Text {
                                            id: delStampTxt
                                            anchors.centerIn: parent
                                            text: "\uf1f8 DEL"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                            color: delMonM.containsMouse ? host.cDanger : host.cSubtext
                                        }

                                        MouseArea {
                                            id: delMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: host.deleteHistoryItem(host.curItem)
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

                                    readonly property real whipK: 1.0 - host.whipProgress
                                    scale: host.fxHeavy ? (1.0 + whipK * 0.055) : 1.0
                                    opacity: host.fxHeavy ? (0.45 + host.whipProgress * 0.55) : 1.0
                                    transform: Translate {
                                        x: host.fxHeavy ? Math.round(monitorMediaStage.whipK * 30 * host.navDir) : 0
                                    }

                                    // КОНТЕНТ МОНИТОРА: ИЗОБРАЖЕНИЕ + ЛАЗЕРНЫЙ СКАНЕР OCR
                                    Item {
                                        anchors.fill: parent
                                        visible: host.curItem !== null && host.curItem.type === "image"

                                        Image {
                                            id: monitorImagePreview
                                            anchors.fill: parent
                                            source: (host.curItem && host.curItem.type === "image" && host.curItem.imagePath)
                                                    ? ("file://" + host.curItem.imagePath)
                                                    : ""
                                            sourceSize: Qt.size(960, 540)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        // Неоновый лазерный сканер во время ocrRunning
                                        Item {
                                            anchors.fill: parent
                                            visible: host.ocrRunning && host.fxHeavy

                                            Rectangle {
                                                y: Math.round(parent.height * host.ocrScanPos) - 18
                                                width: parent.width
                                                height: 20
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 0.85; color: Qt.alpha(host.cCyan, 0.25) }
                                                    GradientStop { position: 1.0; color: host.cCyan }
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
                                            radius: host.r(8)
                                            color: Qt.alpha(host.cBgCard, 0.92)
                                            border.width: 1
                                            border.color: host.cGold
                                            visible: host.ocrDraftText !== "" && !host.ocrRunning
                                            scale: host.ocrCompleteDiamond > 0.1 ? host.ocrCompleteDiamond : 1.0

                                            Text {
                                                id: ocrDoneBadge
                                                anchors.centerIn: parent
                                                text: "◆ " + (host.activeOcrMode === "latex" ? "LATEX EXTRACTED" : "OCR EXTRACTED")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(9)
                                                font.bold: true
                                                color: host.cGold
                                            }
                                        }
                                    }

                                    // КОНТЕНТ МОНИТОРА: ТЕКСТ / КОД / URL + AE LINEAR WIPE ШТОРКА
                                    Item {
                                        id: textWipeContainer
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.left: parent.left
                                        width: host.fxHeavy ? Math.round(parent.width * host.wipeProgress) : parent.width
                                        visible: host.curItem !== null && host.curItem.type !== "image"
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
                                                text: (host.curItem && host.curItem.type !== "image") ? host.textDraft : ""
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(13)
                                                color: host.cText
                                                wrapMode: TextEdit.Wrap
                                            }
                                        }

                                        // Неоновая кромка среза Linear Wipe при трансформации текста
                                        Rectangle {
                                            visible: host.fxHeavy && host.wipeProgress < 0.995
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: host.cCyan
                                        }
                                    }
                                }

                                // Заглушка пустого монитора
                                Text {
                                    anchors.centerIn: parent
                                    visible: host.curItem === null
                                    text: "NO SIGNAL // MEDIA POOL EMPTY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(13)
                                    font.bold: true
                                    color: host.cSubtext
                                }

                                // 65ms Impact Frame вспышка при копировании (Enter)
                                Rectangle {
                                    anchors.fill: parent
                                    color: host.isDark ? "#ffffff" : "#000000"
                                    opacity: host.impactFlash
                                    visible: host.fxHeavy && host.impactFlash > 0.001
                                    z: 40
                                }

                                // Штамп Beat-Drop Export Slam
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(exportStampTxt.implicitWidth + 36)
                                    height: 44
                                    radius: host.r(12)
                                    color: host.cAccent
                                    visible: host.exporting
                                    scale: 1.06 - host.exportSlamProgress * 0.06
                                    z: 50

                                    Text {
                                        id: exportStampTxt
                                        anchors.centerIn: parent
                                        text: "COPIED TO CLIPBOARD"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(13)
                                        font.bold: true
                                        color: host.onAccent
                                    }
                                }
                            }
                        }

