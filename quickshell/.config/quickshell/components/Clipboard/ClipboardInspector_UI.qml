pragma ComponentBehavior: Bound
// =========================================================================
// [UI] DEVX CLIPBOARD — DOCKED INSPECTOR, TEXT TRANSFORMS & OCR
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: dockedInspector
    required property var host
    property var searchInput: null

    readonly property int targetW: host.curItem !== null ? Math.round(375 * host.winScale) : 0
    readonly property bool isImageItem: host.curItem !== null && host.curItem.type === "image"
    readonly property var transformActions: [
        { label: "TRIM",      kind: "trim" },
        { label: "1-LINE",    kind: "oneline" },
        { label: "Aa",        kind: "case" },
        { label: "$$ TeX $$", kind: "tex" }
    ]

    Layout.preferredWidth: targetW
    Layout.fillHeight: true
    visible: Layout.preferredWidth > 8
    radius: host.rad20
    color: host.cPanelBg94
    border.width: 1
    border.color: host.cBorder
    clip: inspWidthAnim.running

    Behavior on Layout.preferredWidth {
        enabled: dockedInspector.host.fxHeavy
        NumberAnimation { id: inspWidthAnim; duration: 220; easing.type: Easing.OutExpo }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        visible: dockedInspector.host.curItem !== null

        // Заголовок инспектора
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: dockedInspector.isImageItem ? "OCR // LATEX INSPECTOR" : "TEXT FX // INSPECTOR"
                textFormat: Text.PlainText
                font.family: dockedInspector.host.fontMono
                font.pixelSize: dockedInspector.host.fs10
                font.bold: true
                color: dockedInspector.host.cAccent
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                visible: (dockedInspector.isImageItem && dockedInspector.host.ocrEngineLabel !== "")
                         || (!dockedInspector.isImageItem && dockedInspector.host.curItem !== null && dockedInspector.host.textDraft !== (dockedInspector.host.curItem.content || ""))
                Layout.preferredWidth: Math.round(inspStatusTxt.implicitWidth + 12)
                Layout.preferredHeight: 20
                radius: dockedInspector.host.rad6
                color: dockedInspector.host.cAccent16

                Text {
                    id: inspStatusTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: dockedInspector.isImageItem ? dockedInspector.host.ocrEngineLabel : "MODIFIED"
                    textFormat: Text.PlainText
                    font.family: dockedInspector.host.fontMono
                    font.pixelSize: dockedInspector.host.fs9
                    font.bold: true
                    color: dockedInspector.host.cAccent
                }
            }
        }

        // Lazy Loader: instantiates ONLY OCR branch OR Text FX branch (never both!)
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            active: dockedInspector.host.curItem !== null
            sourceComponent: dockedInspector.isImageItem ? ocrBranchComp : textFxBranchComp
        }
    }

    // ВЕТКА 1: ИНСПЕКТОР ИЗОБРАЖЕНИЯ (OCR / LATEX)
    Component {
        id: ocrBranchComp
        ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    id: ocrTxtBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: dockedInspector.host.rad10
                    readonly property bool isActive: dockedInspector.host.activeOcrMode === "text" && (dockedInspector.host.ocrDraftText !== "" || dockedInspector.host.ocrRunning)
                    color: isActive ? dockedInspector.host.cAccent : (ocrTxtBtnM.containsMouse ? dockedInspector.host.cHover08 : dockedInspector.host.cBase85)
                    border.width: 1
                    border.color: dockedInspector.host.activeOcrMode === "text" ? dockedInspector.host.cAccent : dockedInspector.host.cBorder

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "TEXT (Alt+T)"
                        textFormat: Text.PlainText
                        font.family: dockedInspector.host.fontMono
                        font.pixelSize: dockedInspector.host.fs10
                        font.bold: true
                        color: ocrTxtBtn.isActive ? dockedInspector.host.cOnAccent : dockedInspector.host.cText
                    }

                    MouseArea {
                        id: ocrTxtBtnM
                        anchors.fill: parent
                        hoverEnabled: dockedInspector.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockedInspector.host.runOcr("text")
                    }
                }

                Rectangle {
                    id: ocrTexBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: dockedInspector.host.rad10
                    readonly property bool isActive: dockedInspector.host.activeOcrMode === "latex" && (dockedInspector.host.ocrDraftText !== "" || dockedInspector.host.ocrRunning)
                    color: isActive ? dockedInspector.host.cAccent : (ocrTexBtnM.containsMouse ? dockedInspector.host.cHover08 : dockedInspector.host.cBase85)
                    border.width: 1
                    border.color: dockedInspector.host.activeOcrMode === "latex" ? dockedInspector.host.cAccent : dockedInspector.host.cBorder

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "LATEX (Alt+M)"
                        textFormat: Text.PlainText
                        font.family: dockedInspector.host.fontMono
                        font.pixelSize: dockedInspector.host.fs10
                        font.bold: true
                        color: ocrTexBtn.isActive ? dockedInspector.host.cOnAccent : dockedInspector.host.cText
                    }

                    MouseArea {
                        id: ocrTexBtnM
                        anchors.fill: parent
                        hoverEnabled: dockedInspector.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockedInspector.host.runOcr("latex")
                    }
                }
            }

            Rectangle {
                id: ocrEditorFrame
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: dockedInspector.host.rad12
                color: dockedInspector.host.cBase85
                border.width: ocrDraftEdit.activeFocus ? 1.5 : 1
                border.color: ocrDraftEdit.activeFocus ? dockedInspector.host.cAccent : dockedInspector.host.cBorder

                Item {
                    anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                    width: dockedInspector.host.fxHeavy ? Math.round(parent.width * dockedInspector.host.wipeProgress) : parent.width
                    clip: dockedInspector.host.fxHeavy && dockedInspector.host.wipeProgress < 0.999

                    Flickable {
                        id: ocrDraftFlick
                        anchors { top: parent.top; bottom: parent.bottom; left: parent.left; margins: 10 }
                        width: ocrEditorFrame.width - 20
                        contentWidth: width
                        contentHeight: Math.max(height, ocrDraftEdit.paintedHeight)
                        clip: true
                        pixelAligned: true
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds

                        TextEdit {
                            id: ocrDraftEdit
                            width: ocrDraftFlick.width
                            height: Math.max(ocrDraftFlick.height, paintedHeight)
                            textFormat: TextEdit.PlainText
                            font.family: dockedInspector.host.fontMono
                            font.pixelSize: dockedInspector.host.fs12
                            color: dockedInspector.host.cText
                            wrapMode: TextEdit.Wrap
                            Component.onCompleted: text = dockedInspector.host.ocrDraftText
                            onTextChanged: {
                                if (dockedInspector.host.ocrDraftText !== text) dockedInspector.host.ocrDraftText = text;
                            }

                            Connections {
                                target: dockedInspector.host
                                function onOcrDraftTextChanged() {
                                    if (ocrDraftEdit.text !== dockedInspector.host.ocrDraftText) {
                                        ocrDraftEdit.text = dockedInspector.host.ocrDraftText;
                                    }
                                }
                            }

                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    if (dockedInspector.searchInput) dockedInspector.searchInput.forceActiveFocus();
                                    event.accepted = true;
                                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                    dockedInspector.host.copyAndSaveOcr();
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: dockedInspector.host.ocrDraftText === "" && !dockedInspector.host.ocrRunning
                    text: "Press Alt+T for Text\nor Alt+M for LaTeX"
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    font.family: dockedInspector.host.fontMono
                    font.pixelSize: dockedInspector.host.fs11
                    color: dockedInspector.host.cSubtext
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: dockedInspector.host.rad11
                    color: dockedInspector.host.cAccent
                    scale: copyOcrMainM.pressed ? 0.96 : 1.0

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: dockedInspector.host.ocrDraftText.trim() !== "" ? "\u21b5 COPY OCR & SAVE" : "\u21b5 COPY IMAGE (PNG)"
                        textFormat: Text.PlainText
                        font.family: dockedInspector.host.fontMono
                        font.pixelSize: dockedInspector.host.fs10
                        font.bold: true
                        color: dockedInspector.host.cOnAccent
                    }

                    MouseArea {
                        id: copyOcrMainM
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockedInspector.host.activateCurrentItem(false)
                    }
                }

                Rectangle {
                    visible: dockedInspector.host.ocrDraftText.trim() !== ""
                    Layout.preferredWidth: Math.round(rawPngTxt.implicitWidth + 16)
                    Layout.preferredHeight: 36
                    radius: dockedInspector.host.rad11
                    color: rawPngM.containsMouse ? dockedInspector.host.cHover12 : dockedInspector.host.cBase85
                    border.width: 1
                    border.color: dockedInspector.host.cBorder

                    Text {
                        id: rawPngTxt
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "CTRL+\u21b5 PNG"
                        textFormat: Text.PlainText
                        font.family: dockedInspector.host.fontMono
                        font.pixelSize: dockedInspector.host.fs9
                        font.bold: true
                        color: dockedInspector.host.cText
                    }

                    MouseArea {
                        id: rawPngM
                        anchors.fill: parent
                        hoverEnabled: dockedInspector.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockedInspector.host.activateCurrentItem(true)
                    }
                }
            }
        }
    }

    // ВЕТКА 2: ИНСПЕКТОР ТЕКСТА (1-КЛИК ТРАНСФОРМАЦИИ + РЕДАКТОР)
    Component {
        id: textFxBranchComp
        ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: dockedInspector.transformActions
                    Rectangle {
                        id: fxBtn
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: dockedInspector.host.rad8
                        color: fxBtnM.containsMouse ? dockedInspector.host.cAccent22 : dockedInspector.host.cBase85
                        border.width: 1
                        border.color: fxBtnM.containsMouse ? dockedInspector.host.cAccent : dockedInspector.host.cBorder
                        scale: fxBtnM.pressed ? 0.94 : 1.0

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: fxBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: dockedInspector.host.fontMono
                            font.pixelSize: dockedInspector.host.fs9
                            font.bold: true
                            color: fxBtnM.containsMouse ? dockedInspector.host.cAccent : dockedInspector.host.cText
                        }

                        MouseArea {
                            id: fxBtnM
                            anchors.fill: parent
                            hoverEnabled: dockedInspector.host.hoverFx
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dockedInspector.host.applyTextTransform(fxBtn.modelData.kind)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: dockedInspector.host.rad12
                color: dockedInspector.host.cBase85
                border.width: textDraftEdit.activeFocus ? 1.5 : 1
                border.color: textDraftEdit.activeFocus ? dockedInspector.host.cAccent : dockedInspector.host.cBorder

                Flickable {
                    id: textDraftFlick
                    anchors.fill: parent
                    anchors.margins: 10
                    contentWidth: width
                    contentHeight: Math.max(height, textDraftEdit.paintedHeight)
                    clip: true
                    pixelAligned: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        id: textDraftEdit
                        width: textDraftFlick.width
                        height: Math.max(textDraftFlick.height, paintedHeight)
                        textFormat: TextEdit.PlainText
                        font.family: dockedInspector.host.fontMono
                        font.pixelSize: dockedInspector.host.fs12
                        color: dockedInspector.host.cText
                        wrapMode: TextEdit.Wrap
                        Component.onCompleted: text = dockedInspector.host.textDraft
                        onTextChanged: {
                            if (dockedInspector.host.textDraft !== text) dockedInspector.host.textDraft = text;
                        }

                        Connections {
                            target: dockedInspector.host
                            function onTextDraftChanged() {
                                if (textDraftEdit.text !== dockedInspector.host.textDraft) {
                                    textDraftEdit.text = dockedInspector.host.textDraft;
                                }
                            }
                        }

                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape) {
                                if (dockedInspector.searchInput) dockedInspector.searchInput.forceActiveFocus();
                                event.accepted = true;
                            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                dockedInspector.host.activateCurrentItem(false);
                                event.accepted = true;
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: dockedInspector.host.rad11
                color: dockedInspector.host.cAccent
                scale: copyTxtMainM.pressed ? 0.96 : 1.0

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "\u21b5 COPY TO CLIPBOARD"
                    textFormat: Text.PlainText
                    font.family: dockedInspector.host.fontMono
                    font.pixelSize: dockedInspector.host.fs10
                    font.bold: true
                    color: dockedInspector.host.cOnAccent
                }

                MouseArea {
                    id: copyTxtMainM
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockedInspector.host.activateCurrentItem(false)
                }
            }
        }
    }
}
