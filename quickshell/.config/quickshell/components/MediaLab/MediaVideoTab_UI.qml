pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: vidTab
    required property var host
    required property var keyFocusTarget

    spacing: 10

    readonly property var subModes: [
        { idx: 0, key: "compress", title: "Compress" },
        { idx: 1, key: "trim",     title: "Trim" },
        { idx: 2, key: "gif",      title: "GIF / Clip" },
        { idx: 3, key: "audio",    title: "Extract Audio" }
    ]
    readonly property var presets: [
        { key: "tg8",       label: "Telegram 8MB" },
        { key: "discord25", label: "Discord 25MB" },
        { key: "hq",        label: "Balanced" },
        { key: "custom",    label: "Custom" }
    ]
    readonly property var codecs: [
        { key: "h264", label: "H.264" },
        { key: "hevc", label: "HEVC" },
        { key: "av1",  label: "AV1" }
    ]
    readonly property var resOpts: [
        { val: 0,    label: "Orig" },
        { val: 1080, label: "1080p" },
        { val: 720,  label: "720p" }
    ]
    readonly property var gifFpsOpts: [10, 15, 24]
    readonly property var gifWidthOpts: [480, 720]
    readonly property var audioFmts: [
        { key: "mp3",  label: "MP3" },
        { key: "opus", label: "OPUS" },
        { key: "wav",  label: "WAV" }
    ]

    // Missing ffmpeg dependency hint
    Rectangle {
        visible: vidTab.host.depsLoaded && (!vidTab.host.deps.ffmpeg || !vidTab.host.deps.ffprobe)
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: vidTab.host.rad8
        color: vidTab.host.cWarning14
        border.width: 1
        border.color: vidTab.host.cWarning40

        Text {
            anchors.fill: parent
            anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: "Missing ffmpeg/ffprobe — click to copy: sudo pacman -S ffmpeg"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: vidTab.host.fMono
            font.pixelSize: vidTab.host.fs(9)
            font.bold: true
            color: vidTab.host.cWarning
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: vidTab.host.copyInstallCmd("sudo pacman -S ffmpeg")
        }
    }

    // Source input + probe metadata
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: srcCol.implicitHeight + 18
        radius: vidTab.host.rad12
        color: vidTab.host.cCard
        border.width: 1
        border.color: vidTab.host.probedOk ? vidTab.host.cAccent38 : vidTab.host.cBorder

        ColumnLayout {
            id: srcCol
            anchors.fill: parent
            anchors.margins: 9
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TextField {
                    id: pathField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    text: vidTab.host.videoInputPath
                    placeholderText: "Drop video/audio anywhere or paste path…"
                    font.family: vidTab.host.fMono
                    font.pixelSize: vidTab.host.fs(10)
                    color: vidTab.host.cText
                    placeholderTextColor: vidTab.host.cTextDim
                    selectByMouse: true
                    clip: true
                    background: Rectangle {
                        radius: vidTab.host.rad8
                        color: vidTab.host.cElevated
                        border.width: 1
                        border.color: pathField.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder
                    }
                    onAccepted: vidTab.host.probeVideoFile(text)
                    Keys.onEscapePressed: {
                        focus = false;
                        if (vidTab.keyFocusTarget) vidTab.keyFocusTarget.forceActiveFocus();
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(pbTxt.implicitWidth) + 18
                    radius: vidTab.host.rad8
                    color: vidTab.host.cElevated
                    border.width: 1
                    border.color: pbMa.containsMouse ? vidTab.host.cAccent : vidTab.host.cBorder
                    opacity: vidTab.host.probing ? 0.5 : 1.0
                    scale: pbMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: vidTab.host.allowAnims; NumberAnimation { duration: vidTab.host.dur(160); easing.type: Easing.OutBack } }

                    Text {
                        id: pbTxt
                        anchors.centerIn: parent
                        text: vidTab.host.probing ? "…" : "Probe"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vidTab.host.fMono
                        font.pixelSize: vidTab.host.fs(10)
                        font.bold: true
                        color: vidTab.host.cText
                    }
                    MouseArea {
                        id: pbMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: vidTab.host.probeVideoFile(pathField.text)
                    }
                }
            }

            Flow {
                visible: vidTab.host.probedOk
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: vidTab.host.probedOk ? [
                        { k: "FILE",  v: vidTab.host.baseName(vidTab.host.videoInputPath) },
                        { k: "RES",   v: vidTab.host.mediaWidth > 0 ? (vidTab.host.mediaWidth + "×" + vidTab.host.mediaHeight + (vidTab.host.mediaFps > 0 ? (" @" + Math.round(vidTab.host.mediaFps)) : "")) : "Audio" },
                        { k: "CODEC", v: (vidTab.host.mediaVcodec || "—") + (vidTab.host.mediaHasAudio ? (" / " + (vidTab.host.mediaAcodec || "audio")) : "") },
                        { k: "TIME",  v: vidTab.host.fmtDuration(vidTab.host.mediaDuration) },
                        { k: "SIZE",  v: vidTab.host.fmtBytes(vidTab.host.mediaSizeBytes) }
                    ] : []
                    delegate: Rectangle {
                        id: mChip
                        required property var modelData
                        height: 22
                        width: Math.min(240, Math.ceil(mRow.implicitWidth) + 14)
                        radius: vidTab.host.rad6
                        color: vidTab.host.cElevated
                        border.width: 1
                        border.color: vidTab.host.cBorder

                        Row {
                            id: mRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: mChip.modelData.k
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: vidTab.host.fMono
                                font.pixelSize: vidTab.host.fs(8)
                                font.bold: true
                                color: vidTab.host.cAccent
                            }
                            Text {
                                width: Math.min(implicitWidth, 180)
                                elide: Text.ElideRight
                                text: mChip.modelData.v
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: vidTab.host.fMono
                                font.pixelSize: vidTab.host.fs(9)
                                color: vidTab.host.cText
                            }
                        }
                    }
                }
            }
        }
    }

    // Sub-mode switcher (Compress | Trim | GIF / Clip | Extract Audio) with GPU Translate capsule
    Rectangle {
        id: subTrack
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: vidTab.host.rad10
        color: vidTab.host.cCard
        border.width: 1
        border.color: vidTab.host.cBorder

        readonly property real innerW: Math.max(4, width - 6)
        readonly property real slotW: innerW / 4.0

        Rectangle {
            y: 3
            height: parent.height - 6
            width: Math.max(0, subTrack.slotW)
            radius: vidTab.host.rad8
            color: vidTab.host.cAccent
            transform: Translate {
                x: 3 + vidTab.host.videoSubMode * subTrack.slotW
                Behavior on x {
                    enabled: vidTab.host.allowAnims
                    NumberAnimation { duration: vidTab.host.dur(220); easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 3
            spacing: 0

            Repeater {
                model: vidTab.subModes
                delegate: Item {
                    id: smBtn
                    required property var modelData
                    readonly property bool sel: vidTab.host.videoSubMode === modelData.idx
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    scale: smMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: vidTab.host.allowAnims; NumberAnimation { duration: vidTab.host.dur(160); easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        text: smBtn.modelData.title
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vidTab.host.fMono
                        font.pixelSize: vidTab.host.fs(10)
                        font.bold: smBtn.sel
                        color: smBtn.sel ? vidTab.host.cOnAccent : vidTab.host.cText
                    }
                    MouseArea {
                        id: smMa
                        anchors.fill: parent
                        enabled: !vidTab.host.runningJob
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: vidTab.host.videoSubMode = smBtn.modelData.idx
                    }
                }
            }
        }
    }

    // Settings card
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: vidTab.host.rad12
        color: vidTab.host.cCard
        border.width: 1
        border.color: vidTab.host.cBorder

        Flickable {
            anchors.fill: parent
            anchors.margins: 12
            contentHeight: vOptCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: vOptCol
                width: parent.width
                spacing: 10

                // SUBMODE 0: COMPRESS
                ColumnLayout {
                    visible: vidTab.host.videoSubMode === 0
                    Layout.fillWidth: true
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: vidTab.presets
                            delegate: Rectangle {
                                id: preChip
                                required property var modelData
                                readonly property bool sel: vidTab.host.compressPreset === modelData.key
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: vidTab.host.rad8
                                color: sel ? vidTab.host.cAccent : vidTab.host.cElevated
                                border.width: 1
                                border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                scale: preMa.pressed ? 0.94 : 1.0
                                Behavior on scale { enabled: vidTab.host.allowAnims; NumberAnimation { duration: vidTab.host.dur(160); easing.type: Easing.OutBack } }

                                Text {
                                    anchors.centerIn: parent
                                    text: preChip.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: vidTab.host.fMono
                                    font.pixelSize: vidTab.host.fs(10)
                                    font.bold: preChip.sel
                                    color: preChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText
                                }
                                MouseArea {
                                    id: preMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: vidTab.host.compressPreset = preChip.modelData.key
                                }
                            }
                        }
                    }

                    RowLayout {
                        visible: vidTab.host.compressPreset === "custom"
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Target MB (0 = CRF):"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: vidTab.host.fMono
                            font.pixelSize: vidTab.host.fs(10)
                            color: vidTab.host.cTextDim
                        }
                        TextField {
                            id: mbFld
                            Layout.preferredWidth: 82
                            Layout.preferredHeight: 28
                            text: vidTab.host.customTargetMb
                            onTextEdited: vidTab.host.customTargetMb = text
                            font.family: vidTab.host.fMono
                            font.pixelSize: vidTab.host.fs(10)
                            color: vidTab.host.cText
                            selectByMouse: true
                            background: Rectangle {
                                radius: vidTab.host.rad6
                                color: vidTab.host.cElevated
                                border.width: 1
                                border.color: mbFld.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: "CODEC"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: vidTab.codecs
                                    delegate: Rectangle {
                                        id: cChip
                                        required property var modelData
                                        readonly property bool sel: vidTab.host.selectedCodec === modelData.key
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: vidTab.host.rad8
                                        color: sel ? vidTab.host.cAccent : vidTab.host.cElevated
                                        border.width: 1; border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                        scale: cMa.pressed ? 0.94 : 1.0
                                        Behavior on scale { enabled: vidTab.host.allowAnims; NumberAnimation { duration: vidTab.host.dur(160); easing.type: Easing.OutBack } }
                                        Text { anchors.centerIn: parent; text: cChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); font.bold: cChip.sel; color: cChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText }
                                        MouseArea { id: cMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.selectedCodec = cChip.modelData.key }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: "MAX HEIGHT"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: vidTab.resOpts
                                    delegate: Rectangle {
                                        id: rChip
                                        required property var modelData
                                        readonly property bool sel: vidTab.host.maxHeight === modelData.val
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: vidTab.host.rad8
                                        color: sel ? vidTab.host.cAccent : vidTab.host.cElevated
                                        border.width: 1; border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                        scale: rMa.pressed ? 0.94 : 1.0
                                        Behavior on scale { enabled: vidTab.host.allowAnims; NumberAnimation { duration: vidTab.host.dur(160); easing.type: Easing.OutBack } }
                                        Text { anchors.centerIn: parent; text: rChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); font.bold: rChip.sel; color: rChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText }
                                        MouseArea { id: rMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.maxHeight = rChip.modelData.val }
                                    }
                                }
                            }
                        }
                    }

                    // VA-API toggle
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: vidTab.host.rad8
                        color: vidTab.host.cElevated
                        border.width: 1
                        border.color: (vidTab.host.useVaapi && vidTab.host.vaapiAvailable) ? vidTab.host.cAccent38 : vidTab.host.cBorder

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: vidTab.host.vaapiAvailable ? "VA-API GPU Acceleration (/dev/dri/renderD128)" : "VA-API unavailable (software CPU fallback)"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10)
                                color: vidTab.host.vaapiAvailable ? vidTab.host.cText : vidTab.host.cTextDim
                            }
                            Rectangle {
                                Layout.preferredWidth: 52; Layout.preferredHeight: 22; radius: vidTab.host.rad6
                                color: (vidTab.host.useVaapi && vidTab.host.vaapiAvailable) ? vidTab.host.cAccent : vidTab.host.cCard
                                border.width: 1; border.color: (vidTab.host.useVaapi && vidTab.host.vaapiAvailable) ? vidTab.host.cAccent : vidTab.host.cBorder
                                opacity: vidTab.host.vaapiAvailable ? 1.0 : 0.45
                                Text {
                                    anchors.centerIn: parent
                                    text: (vidTab.host.useVaapi && vidTab.host.vaapiAvailable) ? "ON" : "OFF"
                                    textFormat: Text.PlainText; renderType: Text.QtRendering
                                    font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true
                                    color: (vidTab.host.useVaapi && vidTab.host.vaapiAvailable) ? vidTab.host.cOnAccent : vidTab.host.cTextDim
                                }
                                MouseArea {
                                    anchors.fill: parent; enabled: vidTab.host.vaapiAvailable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: vidTab.host.useVaapi = !vidTab.host.useVaapi
                                }
                            }
                        }
                    }

                    // CRF Slider
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 3
                        opacity: (vidTab.host.compressPreset === "hq" || (vidTab.host.compressPreset === "custom" && (parseFloat(vidTab.host.customTargetMb) || 0) <= 0)) ? 1.0 : 0.48
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "QUALITY (CRF/QP)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                            Item { Layout.fillWidth: true }
                            Text { text: "HQ ← " + vidTab.host.qualityCrf + " → Small"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); font.bold: true; color: vidTab.host.cAccent }
                        }
                        Slider {
                            id: qSlider
                            Layout.fillWidth: true; Layout.preferredHeight: 20
                            from: 16; to: 36; stepSize: 1; value: vidTab.host.qualityCrf
                            onMoved: vidTab.host.qualityCrf = Math.round(value)
                            background: Rectangle {
                                x: qSlider.leftPadding; y: qSlider.topPadding + qSlider.availableHeight / 2 - 3
                                width: qSlider.availableWidth; height: 6; radius: 3; color: vidTab.host.cElevated
                                Rectangle { width: qSlider.visualPosition * parent.width; height: 6; radius: 3; color: vidTab.host.cAccent }
                            }
                            handle: Rectangle {
                                x: qSlider.leftPadding + qSlider.visualPosition * (qSlider.availableWidth - 14)
                                y: qSlider.topPadding + qSlider.availableHeight / 2 - 7
                                width: 14; height: 14; radius: 7; color: vidTab.host.cAccent; border.width: 2; border.color: vidTab.host.cPanelBg
                            }
                        }
                    }
                }

                // SUBMODE 1: TRIM
                ColumnLayout {
                    visible: vidTab.host.videoSubMode === 1
                    Layout.fillWidth: true; spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            Text { text: "Start (sec or MM:SS)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cTextDim }
                            TextField {
                                id: tStart; Layout.fillWidth: true; Layout.preferredHeight: 30
                                text: vidTab.host.startText; onTextEdited: vidTab.host.startText = text
                                placeholderText: "0:00"; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cText; selectByMouse: true
                                background: Rectangle { radius: vidTab.host.rad8; color: vidTab.host.cElevated; border.width: 1; border.color: tStart.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            Text { text: "End (sec or MM:SS)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cTextDim }
                            TextField {
                                id: tEnd; Layout.fillWidth: true; Layout.preferredHeight: 30
                                text: vidTab.host.endText; onTextEdited: vidTab.host.endText = text
                                placeholderText: "0:30"; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cText; selectByMouse: true
                                background: Rectangle { radius: vidTab.host.rad8; color: vidTab.host.cElevated; border.width: 1; border.color: tEnd.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 40; radius: vidTab.host.rad8
                        color: vidTab.host.cElevated; border.width: 1; border.color: vidTab.host.losslessTrim ? vidTab.host.cAccent38 : vidTab.host.cBorder
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                            Text { Layout.fillWidth: true; text: "Lossless Stream Copy (-c copy, instant cut)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cText }
                            Rectangle {
                                Layout.preferredWidth: 52; Layout.preferredHeight: 24; radius: vidTab.host.rad6
                                color: vidTab.host.losslessTrim ? vidTab.host.cAccent : vidTab.host.cCard
                                Text { anchors.centerIn: parent; text: vidTab.host.losslessTrim ? "ON" : "OFF"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.losslessTrim ? vidTab.host.cOnAccent : vidTab.host.cTextDim }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.losslessTrim = !vidTab.host.losslessTrim }
                            }
                        }
                    }
                }

                // SUBMODE 2: GIF / CLIP
                ColumnLayout {
                    visible: vidTab.host.videoSubMode === 2
                    Layout.fillWidth: true; spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            Text { text: "FPS"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: vidTab.gifFpsOpts
                                    delegate: Rectangle {
                                        id: fChip; required property int modelData
                                        readonly property bool sel: vidTab.host.gifFps === modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: vidTab.host.rad8
                                        color: sel ? vidTab.host.cAccent : vidTab.host.cElevated; border.width: 1; border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                        Text { anchors.centerIn: parent; text: fChip.modelData + " fps"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); font.bold: fChip.sel; color: fChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.gifFps = fChip.modelData }
                                    }
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            Text { text: "WIDTH"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: vidTab.gifWidthOpts
                                    delegate: Rectangle {
                                        id: wChip; required property int modelData
                                        readonly property bool sel: vidTab.host.gifWidth === modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: vidTab.host.rad8
                                        color: sel ? vidTab.host.cAccent : vidTab.host.cElevated; border.width: 1; border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                        Text { anchors.centerIn: parent; text: wChip.modelData + " px"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); font.bold: wChip.sel; color: wChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.gifWidth = wChip.modelData }
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        TextField {
                            id: gStart; Layout.fillWidth: true; Layout.preferredHeight: 30
                            text: vidTab.host.startText; onTextEdited: vidTab.host.startText = text
                            placeholderText: "Start (0:00)"; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cText; selectByMouse: true
                            background: Rectangle { radius: vidTab.host.rad8; color: vidTab.host.cElevated; border.width: 1; border.color: gStart.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder }
                        }
                        TextField {
                            id: gEnd; Layout.fillWidth: true; Layout.preferredHeight: 30
                            text: vidTab.host.endText; onTextEdited: vidTab.host.endText = text
                            placeholderText: "End (0:08)"; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(10); color: vidTab.host.cText; selectByMouse: true
                            background: Rectangle { radius: vidTab.host.rad8; color: vidTab.host.cElevated; border.width: 1; border.color: gEnd.activeFocus ? vidTab.host.cAccent : vidTab.host.cBorder }
                        }
                    }
                }

                // SUBMODE 3: AUDIO
                ColumnLayout {
                    visible: vidTab.host.videoSubMode === 3
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "AUDIO FORMAT"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(9); font.bold: true; color: vidTab.host.cTextDim }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: vidTab.audioFmts
                            delegate: Rectangle {
                                id: aChip; required property var modelData
                                readonly property bool sel: vidTab.host.audioFmt === modelData.key
                                Layout.fillWidth: true; Layout.preferredHeight: 34; radius: vidTab.host.rad8
                                color: sel ? vidTab.host.cAccent : vidTab.host.cElevated; border.width: 1; border.color: sel ? vidTab.host.cAccent : vidTab.host.cBorder
                                Text { anchors.centerIn: parent; text: aChip.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vidTab.host.fMono; font.pixelSize: vidTab.host.fs(11); font.bold: aChip.sel; color: aChip.sel ? vidTab.host.cOnAccent : vidTab.host.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vidTab.host.audioFmt = aChip.modelData.key }
                            }
                        }
                    }
                }
            }
        }
    }
}
