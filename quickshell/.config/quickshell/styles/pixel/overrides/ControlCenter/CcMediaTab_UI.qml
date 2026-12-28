pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../services"

ColumnLayout {
    id: mediaTabPage
    required property var cc
    readonly property bool active: cc.rightTab === "media"
    readonly property var eqBars: [
        { lo: 4, hi: 14, d1: 240, d2: 310, col: "#ff2a6d", useAccent: false },
        { lo: 5, hi: 18, d1: 190, d2: 260, col: "#ffffff", useAccent: true  },
        { lo: 6, hi: 16, d1: 280, d2: 210, col: "#ffffff", useAccent: false },
        { lo: 4, hi: 17, d1: 210, d2: 290, col: "#ffffff", useAccent: true  },
        { lo: 3, hi: 13, d1: 260, d2: 230, col: "#05d9e8", useAccent: false }
    ]

    x: 0
    scale: active ? 1.0 : 0.96
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 7

    transform: Translate {
        x: mediaTabPage.active ? 0 : -18
        Behavior on x { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: mediaTabPage.cc.uiDur(210); easing.type: mediaTabPage.cc.uiEaseStd } }
    }
    Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: mediaTabPage.cc.uiDur(200); easing.type: mediaTabPage.cc.uiEaseStd } }
    Behavior on opacity { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: mediaTabPage.cc.uiDur(160); easing.type: mediaTabPage.cc.uiEaseStd } }

    function copyCurrentTrack(): void {
        const line = (SystemState.activeTrackArtist ? (SystemState.activeTrackArtist + " — ") : "") + SystemState.activeTrackTitle;
        cc.copyText(line, "TRACK", "right");
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            id: artFrame
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            radius: mediaTabPage.cc.rad9
            color: mediaTabPage.cc.uiElevated
            border.width: 1.2
            border.color: SystemState.activeTrackPlaying ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.cAccent45
            clip: true

            // Неоновая обводка при воспроизведении
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(2, parent.radius - 1)
                color: "transparent"
                border.width: 1
                border.color: SystemState.activeTrackPlaying ? "#05d9e8" : "transparent"
                opacity: 0.55
                z: 4
            }

            Image {
                anchors.fill: parent
                visible: SystemState.activeTrackArt !== ""
                source: SystemState.activeTrackArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(96, 96)
            }

            // Тёмная виньетка снизу под живой эквалайзер
            Rectangle {
                visible: SystemState.activeTrackPlaying
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 20
                z: 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: mediaTabPage.cc.cBlack72 }
                }
            }

            // 5-полосный живой GPU-эквалайзер (Scale.yScale, 0 перерасчётов height!)
            Row {
                id: eqRow
                visible: SystemState.activeTrackPlaying && !mediaTabPage.cc.perfMode
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                spacing: 2.5
                z: 3
                readonly property bool eqRun: SystemState.activeTrackPlaying && SystemState.controlCenterOpen && mediaTabPage.cc.openProg > 0.90 && mediaTabPage.active && !mediaTabPage.cc.perfMode

                Repeater {
                    model: mediaTabPage.eqBars
                    delegate: Rectangle {
                        id: eqBar
                        required property var modelData
                        readonly property real loScale: modelData.lo / modelData.hi
                        anchors.bottom: parent.bottom
                        width: 3
                        height: modelData.hi
                        radius: 1.5
                        color: modelData.useAccent ? mediaTabPage.cc.uiAccent : modelData.col
                        transform: Scale {
                            origin.x: 1.5
                            origin.y: eqBar.height
                            yScale: eqBar.loScale
                            SequentialAnimation on yScale {
                                running: eqRow.eqRun
                                loops: Animation.Infinite
                                NumberAnimation { to: 1.0; duration: eqBar.modelData.d1; easing.type: Easing.OutQuad }
                                NumberAnimation { to: eqBar.loScale; duration: eqBar.modelData.d2; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }

            Item {
                anchors.fill: parent
                visible: SystemState.activeTrackArt === ""

                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    rotation: 45
                    radius: 4
                    color: mediaTabPage.cc.cAccent16
                    border.width: 1
                    border.color: mediaTabPage.cc.uiAccent
                }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "󰎆"
                    textFormat: Text.PlainText
                    font.family: mediaTabPage.cc.uiFontMono
                    font.pixelSize: 15
                    color: mediaTabPage.cc.uiAccent
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 147
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    text: SystemState.activeTrackTitle
                    textFormat: Text.PlainText
                    font.family: mediaTabPage.cc.uiFontDisplay
                    font.pixelSize: mediaTabPage.cc.fs11
                    font.bold: true
                    color: titleCopyMouse.containsMouse ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.uiText
                    elide: Text.ElideRight

                    MouseArea {
                        id: titleCopyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mediaTabPage.copyCurrentTrack()
                    }
                }

                Row {
                    visible: SystemState.playerCount > 1
                    spacing: 3

                    Text {
                        text: "‹"
                        textFormat: Text.PlainText
                        font.family: mediaTabPage.cc.uiFontMono
                        font.pixelSize: mediaTabPage.cc.fs11
                        font.bold: true
                        color: mediaTabPage.cc.uiAccent
                        scale: prevPlMouse.pressed ? 0.88 : 1.0
                        Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: 90 } }
                        MouseArea {
                            id: prevPlMouse
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.prevPlayer()
                        }
                    }

                    Text {
                        text: (SystemState.playerIndex + 1) + "/" + SystemState.playerCount
                        textFormat: Text.PlainText
                        font.family: mediaTabPage.cc.uiFontMono
                        font.pixelSize: mediaTabPage.cc.fs8
                        color: mediaTabPage.cc.uiTextDim
                    }

                    Text {
                        text: "›"
                        textFormat: Text.PlainText
                        font.family: mediaTabPage.cc.uiFontMono
                        font.pixelSize: mediaTabPage.cc.fs11
                        font.bold: true
                        color: mediaTabPage.cc.uiAccent
                        scale: nextPlMouse.pressed ? 0.88 : 1.0
                        Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: 90 } }
                        MouseArea {
                            id: nextPlMouse
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.nextPlayer()
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: SystemState.activeTrackArtist
                textFormat: Text.PlainText
                font.family: mediaTabPage.cc.uiFontMono
                font.pixelSize: mediaTabPage.cc.fs9
                color: artistCopyMouse.containsMouse ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.uiTextDim
                elide: Text.ElideRight

                MouseArea {
                    id: artistCopyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaTabPage.copyCurrentTrack()
                }
            }

            Row {
                spacing: 12
                Layout.topMargin: 2

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏮"
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    color: prevTrkMouse.containsMouse ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.uiText
                    scale: prevTrkMouse.pressed ? 0.90 : 1.0
                    Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: 90 } }
                    MouseArea {
                        id: prevTrkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.prevTrack()
                    }
                }

                Rectangle {
                    width: 23
                    height: 23
                    radius: mediaTabPage.cc.rad7
                    color: mediaTabPage.cc.uiAccent
                    border.width: 1
                    border.color: "#ffffff"
                    scale: playMouse.pressed ? 0.88 : (playMouse.containsMouse ? 1.08 : 1.0)
                    Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: 100; easing.type: Easing.OutBack } }

                    // Пульсирующее неоновое кольцо при воспроизведении
                    Rectangle {
                        visible: SystemState.activeTrackPlaying && !mediaTabPage.cc.perfMode
                        anchors.centerIn: parent
                        width: parent.width + 6
                        height: parent.height + 6
                        radius: parent.radius + 3
                        color: "transparent"
                        border.width: 1.5
                        border.color: mediaTabPage.cc.uiAccent
                        opacity: 0.45
                        SequentialAnimation on scale {
                            running: SystemState.activeTrackPlaying && SystemState.controlCenterOpen && mediaTabPage.cc.openProg > 0.90 && mediaTabPage.active && !mediaTabPage.cc.perfMode
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.96; to: 1.22; duration: 680; easing.type: Easing.OutCubic }
                            NumberAnimation { from: 1.22; to: 0.96; duration: 680; easing.type: Easing.InOutSine }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: mediaTabPage.cc.uiOnAccent
                    }
                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            mediaTabPage.cc.triggerChromaHit();
                            mediaTabPage.cc.triggerRightEdgePulse();
                            SystemState.togglePlayPause();
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏭"
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    color: nextTrkMouse.containsMouse ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.uiText
                    scale: nextTrkMouse.pressed ? 0.90 : 1.0
                    Behavior on scale { enabled: !mediaTabPage.cc.perfMode; NumberAnimation { duration: 90 } }
                    MouseArea {
                        id: nextTrkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.nextTrack()
                    }
                }
            }
        }
    }

    // Полоса прогресса трека с ромбом ◆
    RowLayout {
        Layout.fillWidth: true
        spacing: 5

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackPos)
            textFormat: Text.PlainText
            font.family: mediaTabPage.cc.uiFontMono
            font.pixelSize: mediaTabPage.cc.fs8
            color: mediaTabPage.cc.uiTextDim
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 12

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 3
                radius: 1
                color: mediaTabPage.cc.uiElevated

                Rectangle {
                    id: trackFill
                    width: parent.width * Math.min(1, Math.max(0, SystemState.activeTrackRatio))
                    height: parent.height
                    radius: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ff2a6d" }
                        GradientStop { position: 0.55; color: mediaTabPage.cc.uiAccent }
                        GradientStop { position: 1.0; color: "#05d9e8" }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -1.5
                        radius: 3
                        color: mediaTabPage.cc.uiAccent
                        opacity: 0.25
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 2
                        color: "#ffffff"
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, trackFill.width - width / 2))
                    width: 6
                    height: 6
                    rotation: 45
                    color: "#ffffff"
                    border.width: 1
                    border.color: mediaTabPage.cc.uiAccent
                    antialiasing: true
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => SystemState.seekPlayerRatio(Math.max(0, Math.min(1, m.x / Math.max(1, width))))
            }
        }

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackLen)
            textFormat: Text.PlainText
            font.family: mediaTabPage.cc.uiFontMono
            font.pixelSize: mediaTabPage.cc.fs8
            color: mediaTabPage.cc.uiTextDim
        }
    }

    // Слайдеры звука и яркости (единый DiamondSlider с троттлингом 30 мс и WheelHandler)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾"
                textFormat: Text.PlainText
                font.family: mediaTabPage.cc.uiFontMono
                font.pixelSize: mediaTabPage.cc.fs12
                color: mediaTabPage.cc.uiAccent
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.toggleMute()
                }
            }

            Item {
                id: volSlider
                property real value: SystemState.muted ? 0 : SystemState.volume
                property real _pendingPct: -1
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Timer {
                    id: volSliderThrottle
                    interval: 30
                    repeat: false
                    onTriggered: {
                        if (volSlider._pendingPct >= 0) {
                            const v = volSlider._pendingPct;
                            volSlider._pendingPct = -1;
                            SystemState.setVolumePercent(v);
                        }
                    }
                }
                function emitPct(mx: real, immediate: bool): void {
                    const pct = Math.max(0, Math.min(100, (mx / Math.max(1, width)) * 100));
                    if (immediate) {
                        volSliderThrottle.stop();
                        _pendingPct = -1;
                        SystemState.setVolumePercent(pct);
                    } else {
                        _pendingPct = pct;
                        if (!volSliderThrottle.running) volSliderThrottle.start();
                    }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3.5
                    radius: 1
                    color: mediaTabPage.cc.uiElevated
                    Rectangle {
                        id: volFillRect
                        width: parent.width * Math.min(100, Math.max(0, volSlider.value)) / 100
                        height: parent.height
                        radius: 1
                        color: mediaTabPage.cc.uiAccent
                        Rectangle { anchors.fill: parent; anchors.margins: -2; radius: 3; color: mediaTabPage.cc.uiAccent; opacity: 0.24 }
                        Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: "#ffffff" }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, volFillRect.width - width / 2))
                        width: 7; height: 7; rotation: 45; color: "#ffffff"; border.width: 1; border.color: mediaTabPage.cc.uiAccent; antialiasing: true
                    }
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        const step = ev.angleDelta.y > 0 ? 5 : -5;
                        SystemState.setVolumePercent(Math.max(0, Math.min(100, Math.round(volSlider.value) + step)));
                        ev.accepted = true;
                    }
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: false; preventStealing: true; cursorShape: Qt.PointingHandCursor
                    onPressed: (m) => volSlider.emitPct(m.x, true)
                    onPositionChanged: (m) => { if (pressed) volSlider.emitPct(m.x, false); }
                    onReleased: (m) => volSlider.emitPct(m.x, true)
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.muted ? "MUTE" : (SystemState.volume + "%")
                textFormat: Text.PlainText
                font.family: mediaTabPage.cc.uiFontMono
                font.pixelSize: mediaTabPage.cc.fs8
                font.bold: true
                color: mediaTabPage.cc.uiTextDim
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "󰃠"
                textFormat: Text.PlainText
                font.family: mediaTabPage.cc.uiFontMono
                font.pixelSize: mediaTabPage.cc.fs12
                color: mediaTabPage.cc.uiAccent
            }

            Item {
                id: briSlider
                property real value: SystemState.brightness
                property real _pendingPct: -1
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Timer {
                    id: briSliderThrottle
                    interval: 30
                    repeat: false
                    onTriggered: {
                        if (briSlider._pendingPct >= 0) {
                            const v = briSlider._pendingPct;
                            briSlider._pendingPct = -1;
                            SystemState.setBrightnessPercent(v);
                        }
                    }
                }
                function emitPct(mx: real, immediate: bool): void {
                    const pct = Math.max(0, Math.min(100, (mx / Math.max(1, width)) * 100));
                    if (immediate) {
                        briSliderThrottle.stop();
                        _pendingPct = -1;
                        SystemState.setBrightnessPercent(pct);
                    } else {
                        _pendingPct = pct;
                        if (!briSliderThrottle.running) briSliderThrottle.start();
                    }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3.5
                    radius: 1
                    color: mediaTabPage.cc.uiElevated
                    Rectangle {
                        id: briFillRect
                        width: parent.width * Math.min(100, Math.max(0, briSlider.value)) / 100
                        height: parent.height
                        radius: 1
                        color: mediaTabPage.cc.uiAccent
                        Rectangle { anchors.fill: parent; anchors.margins: -2; radius: 3; color: mediaTabPage.cc.uiAccent; opacity: 0.24 }
                        Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: "#ffffff" }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, briFillRect.width - width / 2))
                        width: 7; height: 7; rotation: 45; color: "#ffffff"; border.width: 1; border.color: mediaTabPage.cc.uiAccent; antialiasing: true
                    }
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        const step = ev.angleDelta.y > 0 ? 5 : -5;
                        SystemState.setBrightnessPercent(Math.max(0, Math.min(100, Math.round(briSlider.value) + step)));
                        ev.accepted = true;
                    }
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: false; preventStealing: true; cursorShape: Qt.PointingHandCursor
                    onPressed: (m) => briSlider.emitPct(m.x, true)
                    onPositionChanged: (m) => { if (pressed) briSlider.emitPct(m.x, false); }
                    onReleased: (m) => briSlider.emitPct(m.x, true)
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.brightness + "%"
                textFormat: Text.PlainText
                font.family: mediaTabPage.cc.uiFontMono
                font.pixelSize: mediaTabPage.cc.fs8
                font.bold: true
                color: mediaTabPage.cc.uiTextDim
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: mediaTabPage.cc.uiAccent }
            GradientStop { position: 0.5; color: mediaTabPage.cc.uiElevated }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: "LYRICS // LIVE"
            textFormat: Text.PlainText
            font.family: mediaTabPage.cc.uiFontMono
            font.pixelSize: mediaTabPage.cc.fs8
            font.bold: true
            color: mediaTabPage.cc.uiAccent

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onDoubleClicked: {
                    if (SystemState.lyricsText && SystemState.lyricsText !== "") {
                        mediaTabPage.cc.copyText(SystemState.lyricsText, "LYRICS", "right");
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            text: "↻"
            textFormat: Text.PlainText
            font.family: mediaTabPage.cc.uiFontMono
            font.pixelSize: mediaTabPage.cc.fs10
            color: lyricsRefMouse.containsMouse ? mediaTabPage.cc.uiAccent : mediaTabPage.cc.uiTextDim
            MouseArea {
                id: lyricsRefMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    SystemState._lastLyricsKey = "";
                    SystemState.checkLyrics();
                }
            }
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: lyricsLabel.implicitHeight
        clip: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Text {
            id: lyricsLabel
            width: parent.width
            text: SystemState.lyricsText
            textFormat: Text.PlainText
            font.family: mediaTabPage.cc.uiFontDisplay
            font.pixelSize: mediaTabPage.cc.fs10
            lineHeight: 1.28
            color: mediaTabPage.cc.uiText
            wrapMode: Text.Wrap
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            propagateComposedEvents: true
            onDoubleClicked: {
                if (SystemState.lyricsText && SystemState.lyricsText !== "") {
                    mediaTabPage.cc.copyText(SystemState.lyricsText, "LYRICS", "right");
                }
            }
            onClicked: (m) => { m.accepted = false; }
            onPressed: (m) => { m.accepted = false; }
        }
    }
}
