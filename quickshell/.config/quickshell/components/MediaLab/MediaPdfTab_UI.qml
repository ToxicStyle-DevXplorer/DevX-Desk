pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: pdfTab
    required property var host
    required property var keyFocusTarget

    spacing: 10

    readonly property var pdfModes: [
        { idx: 0, key: "compress", title: "Compress PDF" },
        { idx: 1, key: "merge",    title: "Merge PDFs" },
        { idx: 2, key: "split",    title: "Split Pages" },
        { idx: 3, key: "md2pdf",   title: "MD / Typst → PDF" }
    ]
    readonly property var gsQualities: [
        { key: "screen",  label: "Screen (Smallest)" },
        { key: "ebook",   label: "eBook (Balanced)" },
        { key: "printer", label: "Printer (HQ)" }
    ]

    readonly property string missingHint: {
        if (!host.depsLoaded) return "";
        if (host.pdfSubMode === 0 && !host.deps.gs) return "sudo pacman -S ghostscript";
        if ((host.pdfSubMode === 1 || host.pdfSubMode === 2) && !host.deps.qpdf) return "sudo pacman -S qpdf";
        if (host.pdfSubMode === 3 && !host.deps.pandoc && !host.deps.typst) return "sudo pacman -S pandoc typst";
        return "";
    }

    // Missing CLI hint
    Rectangle {
        visible: pdfTab.missingHint !== ""
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: pdfTab.host.rad8
        color: pdfTab.host.cWarning14
        border.width: 1
        border.color: pdfTab.host.cWarning40

        Text {
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            text: "Tool missing — click to copy: " + pdfTab.missingHint
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(9); font.bold: true
            color: pdfTab.host.cWarning
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: pdfTab.host.copyInstallCmd(pdfTab.missingHint)
        }
    }

    // Sub-mode switcher with GPU Translate capsule
    Rectangle {
        id: pTrack
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: pdfTab.host.rad10
        color: pdfTab.host.cCard
        border.width: 1
        border.color: pdfTab.host.cBorder

        readonly property real innerW: Math.max(4, width - 6)
        readonly property real slotW: innerW / 4.0

        Rectangle {
            y: 3
            height: parent.height - 6
            width: Math.max(0, pTrack.slotW)
            radius: pdfTab.host.rad8
            color: pdfTab.host.cAccent
            transform: Translate {
                x: 3 + pdfTab.host.pdfSubMode * pTrack.slotW
                Behavior on x {
                    enabled: pdfTab.host.allowAnims
                    NumberAnimation { duration: pdfTab.host.dur(220); easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                }
            }
        }

        RowLayout {
            anchors.fill: parent; anchors.margins: 3; spacing: 0
            Repeater {
                model: pdfTab.pdfModes
                delegate: Item {
                    id: pmBtn; required property var modelData
                    readonly property bool sel: pdfTab.host.pdfSubMode === modelData.idx
                    Layout.fillWidth: true; Layout.fillHeight: true
                    scale: pmMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: pdfTab.host.allowAnims; NumberAnimation { duration: pdfTab.host.dur(160); easing.type: Easing.OutBack } }
                    Text {
                        anchors.centerIn: parent
                        text: pmBtn.modelData.title
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(9); font.bold: pmBtn.sel
                        color: pmBtn.sel ? pdfTab.host.cOnAccent : pdfTab.host.cText
                    }
                    MouseArea {
                        id: pmMa; anchors.fill: parent; enabled: !pdfTab.host.runningJob
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: pdfTab.host.pdfSubMode = pmBtn.modelData.idx
                    }
                }
            }
        }
    }

    // Files list / Drop list (multi-drop for merge, single file for split/compress/md2pdf)
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 110
        radius: pdfTab.host.rad12
        color: pdfTab.host.cCard
        border.width: 1
        border.color: pdfTab.host.pdfFiles.length > 0 ? pdfTab.host.cAccent38 : pdfTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: pdfTab.host.pdfSubMode === 1
                          ? ("PDF MERGE ORDER (" + pdfTab.host.pdfFiles.length + " files)")
                          : (pdfTab.host.pdfSubMode === 3 ? "MARKDOWN / TYPST DOCUMENT" : ("PDF DOCUMENT" + (pdfTab.host.pdfPages > 0 ? (" · " + pdfTab.host.pdfPages + " pages") : "")))
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(9); font.bold: true
                    color: pdfTab.host.cAccent
                }
                Rectangle {
                    visible: pdfTab.host.pdfFiles.length > 0
                    Layout.preferredHeight: 22; Layout.preferredWidth: Math.ceil(clrPdfTxt.implicitWidth) + 14
                    radius: pdfTab.host.rad6; color: pdfTab.host.cElevated; border.width: 1; border.color: pdfTab.host.cBorder
                    Text { id: clrPdfTxt; anchors.centerIn: parent; text: "Clear"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(9); color: pdfTab.host.cTextDim }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { pdfTab.host.pdfFiles = []; pdfTab.host.pdfPages = 0; } }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: pdfTab.host.pdfFiles
                reuseItems: true
                pixelAligned: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    anchors.centerIn: parent
                    visible: pdfTab.host.pdfFiles.length === 0
                    text: pdfTab.host.pdfSubMode === 3
                          ? "Drop a .md or .typ file anywhere on this window…"
                          : "Drop one or multiple .pdf files anywhere on this window…"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10)
                    color: pdfTab.host.cTextDim
                }

                delegate: Rectangle {
                    id: pdfRow
                    required property string modelData
                    required property int index
                    width: ListView.view ? ListView.view.width : 0
                    height: 28
                    radius: pdfTab.host.rad6
                    color: pdfTab.host.cElevated
                    border.width: 1; border.color: pdfTab.host.cBorder

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 6
                        Text {
                            text: String(pdfRow.index + 1) + "."
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(9); font.bold: true; color: pdfTab.host.cAccent
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            text: pdfTab.host.baseName(pdfRow.modelData)
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10); color: pdfTab.host.cText
                        }
                        Text {
                            text: "✕"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10); color: pdfTab.host.cTextDim
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: pdfTab.host.removePdfAt(pdfRow.index)
                            }
                        }
                    }
                }
            }
        }
    }

    // Mode-specific options
    Rectangle {
        visible: pdfTab.host.pdfSubMode === 0 || pdfTab.host.pdfSubMode === 2
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        radius: pdfTab.host.rad12
        color: pdfTab.host.cCard
        border.width: 1; border.color: pdfTab.host.cBorder

        RowLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 8

            // Compress quality options
            Repeater {
                model: pdfTab.host.pdfSubMode === 0 ? pdfTab.gsQualities : []
                delegate: Rectangle {
                    id: qChip; required property var modelData
                    readonly property bool sel: pdfTab.host.pdfQuality === modelData.key
                    Layout.fillWidth: true; Layout.preferredHeight: 28; radius: pdfTab.host.rad8
                    color: sel ? pdfTab.host.cAccent : pdfTab.host.cElevated
                    border.width: 1; border.color: sel ? pdfTab.host.cAccent : pdfTab.host.cBorder
                    Text { anchors.centerIn: parent; text: qChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10); font.bold: qChip.sel; color: qChip.sel ? pdfTab.host.cOnAccent : pdfTab.host.cText }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfTab.host.pdfQuality = qChip.modelData.key }
                }
            }

            // Split page range
            Text {
                visible: pdfTab.host.pdfSubMode === 2
                text: "Pages (e.g. 1-5,8):"
                textFormat: Text.PlainText; renderType: Text.QtRendering
                font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10); color: pdfTab.host.cTextDim
            }
            TextField {
                id: pagesFld
                visible: pdfTab.host.pdfSubMode === 2
                Layout.fillWidth: true; Layout.preferredHeight: 28
                text: pdfTab.host.pdfPageRange
                onTextEdited: pdfTab.host.pdfPageRange = text
                placeholderText: "1-5,8"
                font.family: pdfTab.host.fMono; font.pixelSize: pdfTab.host.fs(10); color: pdfTab.host.cText
                selectByMouse: true
                background: Rectangle { radius: pdfTab.host.rad6; color: pdfTab.host.cElevated; border.width: 1; border.color: pagesFld.activeFocus ? pdfTab.host.cAccent : pdfTab.host.cBorder }
                Keys.onEscapePressed: { focus = false; if (pdfTab.keyFocusTarget) pdfTab.keyFocusTarget.forceActiveFocus(); }
            }
        }
    }
}
