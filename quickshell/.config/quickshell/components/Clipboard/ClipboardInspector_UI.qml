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
    readonly property var root: host
    property var searchInput: null
                            id: dockedInspector
                            readonly property int targetW: root.curItem !== null ? Math.round(375 * root.winScale) : 0
                            Layout.preferredWidth: targetW
                            Layout.fillHeight: true
                            visible: Layout.preferredWidth > 8
                            radius: root.r(20)
                            color: Qt.alpha(root.cBgCard, 0.94)
                            border.width: 1
                            border.color: root.cBorder
                            clip: true

                            Behavior on Layout.preferredWidth {
                                enabled: root.fxHeavy
                                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10
                                visible: root.curItem !== null

                                // Заголовок инспектора
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: (root.curItem && root.curItem.type === "image") ? "OCR // LATEX INSPECTOR" : "TEXT FX // INSPECTOR"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: (root.curItem && root.curItem.type === "image" && root.ocrEngineLabel !== "")
                                                 || (root.curItem && root.curItem.type !== "image" && root.textDraft !== (root.curItem.content || ""))
                                        width: Math.round(inspStatusTxt.implicitWidth + 12)
                                        height: 20
                                        radius: root.r(6)
                                        color: Qt.alpha(root.cAccent, 0.16)

                                        Text {
                                            id: inspStatusTxt
                                            anchors.centerIn: parent
                                            text: (root.curItem && root.curItem.type === "image") ? root.ocrEngineLabel : "MODIFIED"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // ВЕТКА 1: ИНСПЕКТОР ИЗОБРАЖЕНИЯ (OCR / LATEX)
                                // ---------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: root.curItem !== null && root.curItem.type === "image"
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: root.r(10)
                                            readonly property bool isActive: root.activeOcrMode === "text" && (root.ocrDraftText !== "" || root.ocrRunning)
                                            color: isActive ? root.cAccent : (ocrTxtBtnM.containsMouse ? Qt.alpha(root.cText, 0.08) : Qt.alpha(root.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: root.activeOcrMode === "text" ? root.cAccent : root.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "TEXT (Alt+T)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? root.onAccent : root.cText
                                            }

                                            MouseArea {
                                                id: ocrTxtBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("text")
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: root.r(10)
                                            readonly property bool isActive: root.activeOcrMode === "latex" && (root.ocrDraftText !== "" || root.ocrRunning)
                                            color: isActive ? root.cAccent : (ocrTexBtnM.containsMouse ? Qt.alpha(root.cText, 0.08) : Qt.alpha(root.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: root.activeOcrMode === "latex" ? root.cAccent : root.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "LATEX (Alt+M)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? root.onAccent : root.cText
                                            }

                                            MouseArea {
                                                id: ocrTexBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("latex")
                                            }
                                        }
                                    }

                                    // Редактор распознанного текста / формулы с AE Linear Wipe
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: root.r(12)
                                        color: Qt.alpha(root.cBgBase, 0.85)
                                        border.width: ocrDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: ocrDraftEdit.activeFocus ? root.cAccent : root.cBorder
                                        clip: true

                                        Item {
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: root.fxHeavy ? Math.round(parent.width * root.wipeProgress) : parent.width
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
                                                    text: root.ocrDraftText
                                                    onTextChanged: {
                                                        if (root.ocrDraftText !== text) root.ocrDraftText = text;
                                                    }
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(12)
                                                    color: root.cText
                                                    wrapMode: TextEdit.Wrap

                                                    Keys.onPressed: {
                                                        if (event.key === Qt.Key_Escape) {
                                                            searchInput.forceActiveFocus();
                                                            event.accepted = true;
                                                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                            root.copyAndSaveOcr();
                                                            event.accepted = true;
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: root.ocrDraftText === "" && !root.ocrRunning
                                            text: "Press Alt+T for Text\nor Alt+M for LaTeX"
                                            horizontalAlignment: Text.AlignHCenter
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(11)
                                            color: root.cSubtext
                                        }
                                    }

                                    // Кнопки копирования OCR & SAVE и CTRL+ENTER RAW PNG
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 36
                                            radius: root.r(11)
                                            color: root.cAccent
                                            scale: copyOcrMainM.pressed ? 0.96 : 1.0

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.ocrDraftText.trim() !== "" ? "\u21b5 COPY OCR & SAVE" : "\u21b5 COPY IMAGE (PNG)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: root.onAccent
                                            }

                                            MouseArea {
                                                id: copyOcrMainM
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activateCurrentItem(false)
                                            }
                                        }

                                        Rectangle {
                                            visible: root.ocrDraftText.trim() !== ""
                                            width: Math.round(rawPngTxt.implicitWidth + 16)
                                            height: 36
                                            radius: root.r(11)
                                            color: rawPngM.containsMouse ? Qt.alpha(root.cText, 0.12) : Qt.alpha(root.cBgBase, 0.85)
                                            border.width: 1
                                            border.color: root.cBorder

                                            Text {
                                                id: rawPngTxt
                                                anchors.centerIn: parent
                                                text: "CTRL+\u21b5 PNG"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(9)
                                                font.bold: true
                                                color: root.cText
                                            }

                                            MouseArea {
                                                id: rawPngM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activateCurrentItem(true)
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
                                    visible: root.curItem !== null && root.curItem.type !== "image"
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
                                                radius: root.r(8)
                                                color: fxBtnM.containsMouse ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cBgBase, 0.85)
                                                border.width: 1
                                                border.color: fxBtnM.containsMouse ? root.cAccent : root.cBorder
                                                scale: fxBtnM.pressed ? 0.94 : 1.0

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: parent.modelData.label
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(9)
                                                    font.bold: true
                                                    color: fxBtnM.containsMouse ? root.cAccent : root.cText
                                                }

                                                MouseArea {
                                                    id: fxBtnM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.applyTextTransform(parent.modelData.kind)
                                                }
                                            }
                                        }
                                    }

                                    // Редактируемое текстовое поле перед копированием
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: root.r(12)
                                        color: Qt.alpha(root.cBgBase, 0.85)
                                        border.width: textDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: textDraftEdit.activeFocus ? root.cAccent : root.cBorder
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
                                                text: root.textDraft
                                                onTextChanged: {
                                                    if (root.textDraft !== text) root.textDraft = text;
                                                }
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(12)
                                                color: root.cText
                                                wrapMode: TextEdit.Wrap

                                                Keys.onPressed: {
                                                    if (event.key === Qt.Key_Escape) {
                                                        searchInput.forceActiveFocus();
                                                        event.accepted = true;
                                                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                        root.activateCurrentItem(false);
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
                                        radius: root.r(11)
                                        color: root.cAccent
                                        scale: copyTxtMainM.pressed ? 0.96 : 1.0

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\u21b5 COPY TO CLIPBOARD"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: root.onAccent
                                        }

                                        MouseArea {
                                            id: copyTxtMainM
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activateCurrentItem(false)
                                        }
                                    }
                                }
                            }
                        }

