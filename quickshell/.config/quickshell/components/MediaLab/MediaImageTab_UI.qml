pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: imgTab
    required property var host
    required property var keyFocusTarget

    spacing: 10

    readonly property var formatOpts: [
        { key: "webp", label: "WebP" },
        { key: "avif", label: "AVIF" },
        { key: "jpg",  label: "JPEG" },
        { key: "png",  label: "PNG" },
        { key: "keep", label: "Keep" }
    ]
    readonly property var widthOpts: [
        { val: 0,    label: "Orig" },
        { val: 1920, label: "1920px" },
        { val: 1280, label: "1280px" },
        { val: 800,  label: "800px" }
    ]
    readonly property bool hasImageTool: Boolean(host.deps.magick || (host.imgFormat === "webp" && host.deps.cwebp) || (host.imgFormat === "avif" && host.deps.avifenc))

    // Missing tool hint
    Rectangle {
        visible: imgTab.host.depsLoaded && !imgTab.hasImageTool
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: imgTab.host.rad8
        color: imgTab.host.cWarning14
        border.width: 1
        border.color: imgTab.host.cWarning40

        Text {
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            text: "ImageMagick not installed — click to copy: sudo pacman -S imagemagick"
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); font.bold: true
            color: imgTab.host.cWarning
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: imgTab.host.copyInstallCmd("sudo pacman -S imagemagick")
        }
    }

    // Batch Queue Card (supports multi-drop!)
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 110
        radius: imgTab.host.rad12
        color: imgTab.host.cCard
        border.width: 1
        border.color: imgTab.host.imageFiles.length > 0 ? imgTab.host.cAccent38 : imgTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "IMAGE BATCH QUEUE (" + imgTab.host.imageFiles.length + ")"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); font.bold: true
                    color: imgTab.host.cAccent
                }
                Rectangle {
                    visible: imgTab.host.imageFiles.length > 0
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: Math.ceil(clrImgTxt.implicitWidth) + 14
                    radius: imgTab.host.rad6
                    color: imgTab.host.cElevated
                    border.width: 1; border.color: imgTab.host.cBorder
                    Text {
                        id: clrImgTxt; anchors.centerIn: parent
                        text: "Clear"; textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); color: imgTab.host.cTextDim
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: imgTab.host.imageFiles = []
                    }
                }
            }

            ListView {
                id: imgListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: imgTab.host.imageFiles
                reuseItems: true
                pixelAligned: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    anchors.centerIn: parent
                    visible: imgTab.host.imageFiles.length === 0
                    text: "Drop one or multiple PNG / JPG / WebP / AVIF images anywhere…"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10)
                    color: imgTab.host.cTextDim
                }

                delegate: Rectangle {
                    id: imgRow
                    required property string modelData
                    required property int index
                    width: ListView.view ? ListView.view.width : 0
                    height: 28
                    radius: imgTab.host.rad6
                    color: imgTab.host.cElevated
                    border.width: 1; border.color: imgTab.host.cBorder

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 6
                        Text {
                            text: "󰋩"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); color: imgTab.host.cAccent
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            text: imgTab.host.baseName(imgRow.modelData)
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); color: imgTab.host.cText
                        }
                        Text {
                            text: "✕"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); color: imgTab.host.cTextDim
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: imgTab.host.removeImageAt(imgRow.index)
                            }
                        }
                    }
                }
            }
        }
    }

    // Options Card
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: optCol.implicitHeight + 20
        radius: imgTab.host.rad12
        color: imgTab.host.cCard
        border.width: 1
        border.color: imgTab.host.cBorder

        ColumnLayout {
            id: optCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            // Format row
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text { text: "FORMAT"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); font.bold: true; color: imgTab.host.cTextDim; Layout.preferredWidth: 56 }
                Repeater {
                    model: imgTab.formatOpts
                    delegate: Rectangle {
                        id: fChip; required property var modelData
                        readonly property bool sel: imgTab.host.imgFormat === modelData.key
                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: imgTab.host.rad8
                        color: sel ? imgTab.host.cAccent : imgTab.host.cElevated
                        border.width: 1; border.color: sel ? imgTab.host.cAccent : imgTab.host.cBorder
                        scale: fMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: imgTab.host.allowAnims; NumberAnimation { duration: imgTab.host.dur(160); easing.type: Easing.OutBack } }
                        Text { anchors.centerIn: parent; text: fChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); font.bold: fChip.sel; color: fChip.sel ? imgTab.host.cOnAccent : imgTab.host.cText }
                        MouseArea { id: fMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: imgTab.host.imgFormat = fChip.modelData.key }
                    }
                }
            }

            // Max width row
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text { text: "MAX W"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); font.bold: true; color: imgTab.host.cTextDim; Layout.preferredWidth: 56 }
                Repeater {
                    model: imgTab.widthOpts
                    delegate: Rectangle {
                        id: wChip; required property var modelData
                        readonly property bool sel: imgTab.host.imgMaxWidth === modelData.val
                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: imgTab.host.rad8
                        color: sel ? imgTab.host.cAccent : imgTab.host.cElevated
                        border.width: 1; border.color: sel ? imgTab.host.cAccent : imgTab.host.cBorder
                        scale: wMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: imgTab.host.allowAnims; NumberAnimation { duration: imgTab.host.dur(160); easing.type: Easing.OutBack } }
                        Text { anchors.centerIn: parent; text: wChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); font.bold: wChip.sel; color: wChip.sel ? imgTab.host.cOnAccent : imgTab.host.cText }
                        MouseArea { id: wMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: imgTab.host.imgMaxWidth = wChip.modelData.val }
                    }
                }
            }

            // Quality slider + Strip EXIF toggle
            RowLayout {
                Layout.fillWidth: true; spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "QUALITY"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(9); font.bold: true; color: imgTab.host.cTextDim }
                        Item { Layout.fillWidth: true }
                        Text { text: imgTab.host.imgQuality + "%"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); font.bold: true; color: imgTab.host.cAccent }
                    }
                    Slider {
                        id: iqSlider
                        Layout.fillWidth: true; Layout.preferredHeight: 20
                        from: 40; to: 100; stepSize: 1; value: imgTab.host.imgQuality
                        onMoved: imgTab.host.imgQuality = Math.round(value)
                        background: Rectangle {
                            x: iqSlider.leftPadding; y: iqSlider.topPadding + iqSlider.availableHeight / 2 - 3
                            width: iqSlider.availableWidth; height: 6; radius: 3; color: imgTab.host.cElevated
                            Rectangle { width: iqSlider.visualPosition * parent.width; height: 6; radius: 3; color: imgTab.host.cAccent }
                        }
                        handle: Rectangle {
                            x: iqSlider.leftPadding + iqSlider.visualPosition * (iqSlider.availableWidth - 14)
                            y: iqSlider.topPadding + iqSlider.availableHeight / 2 - 7
                            width: 14; height: 14; radius: 7; color: imgTab.host.cAccent; border.width: 2; border.color: imgTab.host.cPanelBg
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: Math.ceil(exifTxt.implicitWidth) + 18
                    radius: imgTab.host.rad8
                    color: imgTab.host.imgStripExif ? imgTab.host.cAccent : imgTab.host.cElevated
                    border.width: 1; border.color: imgTab.host.imgStripExif ? imgTab.host.cAccent : imgTab.host.cBorder
                    scale: exMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: imgTab.host.allowAnims; NumberAnimation { duration: imgTab.host.dur(160); easing.type: Easing.OutBack } }

                    Text {
                        id: exifTxt; anchors.centerIn: parent
                        text: imgTab.host.imgStripExif ? "󰃢 Strip EXIF ON" : "Strip EXIF OFF"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: imgTab.host.fMono; font.pixelSize: imgTab.host.fs(10); font.bold: imgTab.host.imgStripExif
                        color: imgTab.host.imgStripExif ? imgTab.host.cOnAccent : imgTab.host.cText
                    }
                    MouseArea { id: exMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: imgTab.host.imgStripExif = !imgTab.host.imgStripExif }
                }
            }
        }
    }
}
