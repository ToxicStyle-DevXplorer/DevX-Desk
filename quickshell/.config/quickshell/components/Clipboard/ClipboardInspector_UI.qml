// =========================================================================
// [UI] DEVX CLIPBOARD — DOCKED INSPECTOR, TEXT TRANSFORMS & OCR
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
    property var searchInput: null
                            id: dockedInspector
                            readonly property int targetW: host.curItem !== null ? Math.round(375 * host.winScale) : 0
                            Layout.preferredWidth: targetW
                            Layout.fillHeight: true
                            visible: Layout.preferredWidth > 8
                            radius: host.r(20)
                            color: Qt.alpha(host.cBgCard, 0.94)
                            border.width: 1
                            border.color: host.cBorder
                            clip: true

                            Behavior on Layout.preferredWidth {
                                enabled: host.fxHeavy
                                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10
                                visible: host.curItem !== null

                                // Заголовок инспектора
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: (host.curItem && host.curItem.type === "image") ? "OCR // LATEX INSPECTOR" : "TEXT FX // INSPECTOR"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(10)
                                        font.bold: true
                                        color: host.cAccent
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: (host.curItem && host.curItem.type === "image" && host.ocrEngineLabel !== "")
                                                 || (host.curItem && host.curItem.type !== "image" && host.textDraft !== (host.curItem.content || ""))
                                        width: Math.round(inspStatusTxt.implicitWidth + 12)
                                        height: 20
                                        radius: host.r(6)
                                        color: Qt.alpha(host.cAccent, 0.16)

                                        Text {
                                            id: inspStatusTxt
                                            anchors.centerIn: parent
                                            text: (host.curItem && host.curItem.type === "image") ? host.ocrEngineLabel : "MODIFIED"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                            color: host.cAccent
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // ВЕТКА 1: ИНСПЕКТОР ИЗОБРАЖЕНИЯ (OCR / LATEX)
                                // ---------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: host.curItem !== null && host.curItem.type === "image"
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: host.r(10)
                                            readonly property bool isActive: host.activeOcrMode === "text" && (host.ocrDraftText !== "" || host.ocrRunning)
                                            color: isActive ? host.cAccent : (ocrTxtBtnM.containsMouse ? Qt.alpha(host.cText, 0.08) : Qt.alpha(host.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: host.activeOcrMode === "text" ? host.cAccent : host.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "TEXT (Alt+T)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? host.onAccent : host.cText
                                            }

                                            MouseArea {
                                                id: ocrTxtBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: host.runOcr("text")
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: host.r(10)
                                            readonly property bool isActive: host.activeOcrMode === "latex" && (host.ocrDraftText !== "" || host.ocrRunning)
                                            color: isActive ? host.cAccent : (ocrTexBtnM.containsMouse ? Qt.alpha(host.cText, 0.08) : Qt.alpha(host.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: host.activeOcrMode === "latex" ? host.cAccent : host.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "LATEX (Alt+M)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? host.onAccent : host.cText
                                            }

                                            MouseArea {
                                                id: ocrTexBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: host.runOcr("latex")
                                            }
                                        }
                                    }

                                    // Редактор распознанного текста / формулы с AE Linear Wipe
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: host.r(12)
                                        color: Qt.alpha(host.cBgBase, 0.85)
                                        border.width: ocrDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: ocrDraftEdit.activeFocus ? host.cAccent : host.cBorder
                                        clip: true

                                        Item {
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: host.fxHeavy ? Math.round(parent.width * host.wipeProgress) : parent.width
                                            clip: true

                                            Flickable {
                                                id: ocrDraftFlick
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                anchors.left: parent.left
                                                anchors.margins: 10
                                                width: parent.parent.width - 20
                                                contentWidth: width
                                                contentHeight: Math.max(height, ocrDraftEdit.paintedHeight)
                                                clip: true

                                                TextEdit {
                                                    id: ocrDraftEdit
                                                    width: ocrDraftFlick.width
                                                    height: Math.max(ocrDraftFlick.height, paintedHeight)
                                                    text: host.ocrDraftText
                                                    onTextChanged: {
                                                        if (host.ocrDraftText !== text) host.ocrDraftText = text;
                                                    }
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: host.fs(12)
                                                    color: host.cText
                                                    wrapMode: TextEdit.Wrap

                                                    Keys.onPressed: {
                                                        if (event.key === Qt.Key_Escape) {
                                                            searchInput.forceActiveFocus();
                                                            event.accepted = true;
                                                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                            host.copyAndSaveOcr();
                                                            event.accepted = true;
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: host.ocrDraftText === "" && !host.ocrRunning
                                            text: "Press Alt+T for Text\nor Alt+M for LaTeX"
                                            horizontalAlignment: Text.AlignHCenter
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(11)
                                            color: host.cSubtext
                                        }
                                    }

                                    // Кнопки копирования OCR & SAVE и CTRL+ENTER RAW PNG
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 36
                                            radius: host.r(11)
                                            color: host.cAccent
                                            scale: copyOcrMainM.pressed ? 0.96 : 1.0

                                            Text {
                                                anchors.centerIn: parent
                                                text: host.ocrDraftText.trim() !== "" ? "\u21b5 COPY OCR & SAVE" : "\u21b5 COPY IMAGE (PNG)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(10)
                                                font.bold: true
                                                color: host.onAccent
                                            }

                                            MouseArea {
                                                id: copyOcrMainM
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: host.activateCurrentItem(false)
                                            }
                                        }

                                        Rectangle {
                                            visible: host.ocrDraftText.trim() !== ""
                                            width: Math.round(rawPngTxt.implicitWidth + 16)
                                            height: 36
                                            radius: host.r(11)
                                            color: rawPngM.containsMouse ? Qt.alpha(host.cText, 0.12) : Qt.alpha(host.cBgBase, 0.85)
                                            border.width: 1
                                            border.color: host.cBorder

                                            Text {
                                                id: rawPngTxt
                                                anchors.centerIn: parent
                                                text: "CTRL+\u21b5 PNG"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(9)
                                                font.bold: true
                                                color: host.cText
                                            }

                                            MouseArea {
                                                id: rawPngM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: host.activateCurrentItem(true)
                                            }
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // ВЕТКА 2: ИНСПЕКТОР ТЕКСТА (1-КЛИК ТРАНСФОРМАЦИИ + РЕДАКТОР)
                                // ---------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: host.curItem !== null && host.curItem.type !== "image"
                                    spacing: 8

                                    // Панель 4 быстрых 1-клик трансформаций
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Repeater {
                                            model: [
                                                { label: "TRIM",   kind: "trim" },
                                                { label: "1-LINE", kind: "oneline" },
                                                { label: "Aa",     kind: "case" },
                                                { label: "$$ TeX $$", kind: "tex" }
                                            ]
                                            Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                height: 28
                                                radius: host.r(8)
                                                color: fxBtnM.containsMouse ? Qt.alpha(host.cAccent, 0.22) : Qt.alpha(host.cBgBase, 0.85)
                                                border.width: 1
                                                border.color: fxBtnM.containsMouse ? host.cAccent : host.cBorder
                                                scale: fxBtnM.pressed ? 0.94 : 1.0

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: parent.modelData.label
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: host.fs(9)
                                                    font.bold: true
                                                    color: fxBtnM.containsMouse ? host.cAccent : host.cText
                                                }

                                                MouseArea {
                                                    id: fxBtnM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: host.applyTextTransform(parent.modelData.kind)
                                                }
                                            }
                                        }
                                    }

                                    // Редактируемое текстовое поле перед копированием
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: host.r(12)
                                        color: Qt.alpha(host.cBgBase, 0.85)
                                        border.width: textDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: textDraftEdit.activeFocus ? host.cAccent : host.cBorder
                                        clip: true

                                        Flickable {
                                            id: textDraftFlick
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            contentWidth: width
                                            contentHeight: Math.max(height, textDraftEdit.paintedHeight)
                                            clip: true

                                            TextEdit {
                                                id: textDraftEdit
                                                width: textDraftFlick.width
                                                height: Math.max(textDraftFlick.height, paintedHeight)
                                                text: host.textDraft
                                                onTextChanged: {
                                                    if (host.textDraft !== text) host.textDraft = text;
                                                }
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(12)
                                                color: host.cText
                                                wrapMode: TextEdit.Wrap

                                                Keys.onPressed: {
                                                    if (event.key === Qt.Key_Escape) {
                                                        searchInput.forceActiveFocus();
                                                        event.accepted = true;
                                                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                        host.activateCurrentItem(false);
                                                        event.accepted = true;
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Кнопка копирования текста
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 36
                                        radius: host.r(11)
                                        color: host.cAccent
                                        scale: copyTxtMainM.pressed ? 0.96 : 1.0

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\u21b5 COPY TO CLIPBOARD"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            font.bold: true
                                            color: host.onAccent
                                        }

                                        MouseArea {
                                            id: copyTxtMainM
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: host.activateCurrentItem(false)
                                        }
                                    }
                                }
                            }
                        }

