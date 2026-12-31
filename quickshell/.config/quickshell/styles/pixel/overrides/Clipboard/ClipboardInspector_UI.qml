pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var host
    property var searchInput: null

    readonly property var cur: host ? host.curItem : null
    readonly property bool isImg: Boolean(cur && cur.type === "image")
    readonly property bool isPinned: Boolean(cur && cur.pinned)
    readonly property int curIdx: host ? host.selectedIndex : 0
    readonly property int totalFiltered: host ? host.filteredItems.length : 0

    property bool _syncingDraft: false
    property bool _syncingOcr: false

    function fileUrl(p: string): string {
        if (!p) return "";
        return "file://" + String(p).replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    color: "#f3e8d0"
    border.width: 2
    border.color: "#0d0805"

    // Outer brass bevel
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "transparent"
        border.width: 1
        border.color: "#6e4f23"
        z: 10
    }

    function syncEditorText(): void {
        if (!host || isImg) return;
        const target = host.textDraft || "";
        if (textEditor.text !== target) {
            _syncingDraft = true;
            textEditor.text = target;
            _syncingDraft = false;
        }
    }

    function syncOcrText(): void {
        if (!host || !isImg) return;
        const target = host.ocrDraftText || "";
        if (ocrEdit.text !== target) {
            _syncingOcr = true;
            ocrEdit.text = target;
            _syncingOcr = false;
        }
    }

    Connections {
        target: root.host
        function onTextDraftChanged(): void { root.syncEditorText(); }
        function onOcrDraftTextChanged(): void { root.syncOcrText(); }
        function onCurItemChanged(): void {
            root.syncEditorText();
            root.syncOcrText();
        }
    }

    Component.onCompleted: {
        syncEditorText();
        syncOcrText();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 0

        // Header (walnut light)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            color: "#38271b"
            border.width: 0

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: "#0d0805"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "TEXT FX // INSPECTOR"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 11
                    font.bold: true
                    color: "#f0b64d"
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: {
                        if (!root.cur) return "EMPTY · UTF-8";
                        const num = (root.curIdx + 1) < 10 ? ("0" + (root.curIdx + 1)) : ("" + (root.curIdx + 1));
                        return "CLIP " + num + " / " + root.totalFiltered + " · UTF-8";
                    }
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    color: "#f3e8d0"
                }
            }
        }

        // 4-button FX bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            color: "#eadbc0"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: "#bfa882"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                anchors.topMargin: 7
                anchors.bottomMargin: 8
                spacing: 6

                Repeater {
                    model: root.isImg
                        ? [
                            { label: "OCR TXT", act: "ocr_text" },
                            { label: "OCR TeX", act: "ocr_latex" },
                            { label: "COPY IMG", act: "copy_img" },
                            { label: "CLR OCR", act: "clr_ocr" }
                        ]
                        : [
                            { label: "TRIM", act: "trim" },
                            { label: "1-LINE", act: "oneline" },
                            { label: "Aa", act: "case" },
                            { label: "$$ TeX $$", act: "tex" }
                        ]

                    Rectangle {
                        id: fxBtn
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: fxMouse.containsMouse ? "#f0b64d" : "#f3e8d0"
                        border.width: 2
                        border.color: fxMouse.containsMouse ? "#271b16" : "#6b533b"

                        Text {
                            anchors.centerIn: parent
                            text: fxBtn.modelData.label
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: "#271b16"
                        }

                        MouseArea {
                            id: fxMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.host) return;
                                const a = fxBtn.modelData.act;
                                if (a === "ocr_text") root.host.runOcr("text");
                                else if (a === "ocr_latex") root.host.runOcr("latex");
                                else if (a === "copy_img") root.host.activateCurrentItem(true);
                                else if (a === "clr_ocr") { root.host.ocrDraftText = ""; root.host.ocrEngineLabel = ""; }
                                else root.host.applyTextTransform(a);
                            }
                        }
                    }
                }
            }
        }

        // Sub-action strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: "#dcc7a1"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: "#bfa882"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: {
                        if (!root.cur) return "ROOT VAULT // " + (root.host ? root.host.poolCounts[0] : 0) + " ITEMS";
                        if (root.isImg) {
                            const dims = (root.cur.width > 0 && root.cur.height > 0)
                                ? (root.cur.width + "×" + root.cur.height) : "PNG";
                            return "IMAGE // " + dims + (root.host.ocrEngineLabel !== "" ? (" // " + root.host.ocrEngineLabel) : "");
                        }
                        const chars = (root.host.textDraft || "").length;
                        const tag = root.cur._isUrl ? "URL" : (root.cur._subUpper || "TEXT");
                        return tag + " // " + chars + " CHARS";
                    }
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#271b16"
                }

                // PIN button
                Rectangle {
                    Layout.preferredWidth: Math.round(pinTxt.implicitWidth + 14)
                    Layout.preferredHeight: 22
                    color: root.isPinned ? "#f0b64d" : (pinM.containsMouse ? "#eadbc0" : "#f3e8d0")
                    border.width: 1
                    border.color: "#271b16"

                    Text {
                        id: pinTxt
                        anchors.centerIn: parent
                        text: root.isPinned ? "◆ UNPIN" : "◆ PIN (Alt+P)"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#271b16"
                    }
                    MouseArea {
                        id: pinM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.host && root.cur) root.host.togglePinItem(root.cur)
                    }
                }

                // DEL button
                Rectangle {
                    Layout.preferredWidth: Math.round(delTxt.implicitWidth + 14)
                    Layout.preferredHeight: 22
                    color: delM.containsMouse ? "#b34532" : "#f3e8d0"
                    border.width: 1
                    border.color: "#b34532"

                    Text {
                        id: delTxt
                        anchors.centerIn: parent
                        text: "DEL"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: delM.containsMouse ? "#f3e8d0" : "#b34532"
                    }
                    MouseArea {
                        id: delM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.host && root.cur) root.host.deleteHistoryItem(root.cur)
                    }
                }
            }
        }

        // Dark preview box (#14100d)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            color: "#14100d"
            border.width: 2
            border.color: "#271b16"
            clip: true

            // Text / Empty editor
            Flickable {
                id: textFlick
                anchors.fill: parent
                anchors.margins: 10
                visible: !root.isImg
                contentWidth: width
                contentHeight: Math.max(height, textEditor.implicitHeight)
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                TextEdit {
                    id: textEditor
                    width: textFlick.width
                    height: Math.max(textFlick.height, implicitHeight)
                    color: "#f3e8d0"
                    selectionColor: "#c8943e"
                    selectedTextColor: "#14100d"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    wrapMode: TextEdit.WrapAnywhere
                    textFormat: TextEdit.PlainText
                    renderType: Text.QtRendering
                    selectByMouse: true
                    readOnly: !root.cur
                    onTextChanged: {
                        if (!root._syncingDraft && root.host && root.cur && !root.isImg) {
                            root.host.textDraft = text;
                        }
                    }
                    Keys.onEscapePressed: {
                        if (root.searchInput) root.searchInput.forceActiveFocus();
                        else Qt.quit();
                    }
                    Keys.onReturnPressed: (ev) => {
                        if (ev.modifiers & Qt.ControlModifier) {
                            ev.accepted = true;
                            if (root.host) root.host.activateCurrentItem(false);
                        }
                    }
                }
            }

            // Placeholder summary when no item is selected
            Text {
                anchors.fill: parent
                anchors.margins: 12
                visible: !root.cur
                text: "// RUNEFORGE CLIPBOARD CORE\n// Active Pool: " + (root.host ? root.host.poolCounts[0] : 0) + " Clips\n// Select any node on the spider-web to inspect, transform, or copy."
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 11
                color: "#c8943e"
                wrapMode: Text.WordWrap
            }

            // Image preview + OCR output
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                visible: root.isImg
                spacing: 8

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Image {
                        anchors.fill: parent
                        source: (root.cur && root.cur.imagePath) ? root.fileUrl(root.cur.imagePath) : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: true
                        mipmap: false
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        visible: Boolean(root.host && root.host.ocrRunning)
                        width: 170
                        height: 30
                        color: "#18110c"
                        border.width: 2
                        border.color: "#f0b64d"
                        Text {
                            anchors.centerIn: parent
                            text: "SCANNING RUNE OCR..."
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "Silkscreen"
                            font.pixelSize: 10
                            color: "#f0b64d"
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 120
                    visible: Boolean(root.host && (root.host.ocrDraftText !== "" || root.host.ocrRunning))
                    color: "#1d1610"
                    border.width: 1
                    border.color: "#c8943e"
                    clip: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 6
                        contentWidth: width
                        contentHeight: Math.max(height, ocrEdit.implicitHeight)
                        clip: true

                        TextEdit {
                            id: ocrEdit
                            width: parent.width
                            textFormat: TextEdit.PlainText
                            renderType: Text.QtRendering
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: "#f3e8d0"
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            onTextChanged: {
                                if (!root._syncingOcr && root.host && root.isImg && root.host.ocrDraftText !== text) {
                                    root.host.ocrDraftText = text;
                                }
                            }
                            Keys.onEscapePressed: {
                                if (root.searchInput) root.searchInput.forceActiveFocus();
                                else Qt.quit();
                            }
                            Keys.onReturnPressed: (ev) => {
                                if (ev.modifiers & Qt.ControlModifier) {
                                    ev.accepted = true;
                                    if (root.host) root.host.activateCurrentItem(false);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Sage COPY TO CLIPBOARD button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.bottomMargin: 10
            color: copyM.containsMouse ? "#74b35d" : "#649c4f"
            border.width: 2
            border.color: "#271b16"

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 2
                height: 2
                color: "#9be084"
            }

            Text {
                anchors.centerIn: parent
                text: (root.isImg && (!root.host || root.host.ocrDraftText.trim() === ""))
                      ? "↵ COPY IMAGE TO CLIPBOARD"
                      : "↵ COPY TO CLIPBOARD"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "Silkscreen"
                font.pixelSize: 12
                font.bold: true
                color: "#0e1f09"
            }

            MouseArea {
                id: copyM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.host && root.cur) root.host.activateCurrentItem(false)
            }
        }
    }
}
