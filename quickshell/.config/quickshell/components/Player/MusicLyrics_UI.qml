pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// =========================================================================
// DEVX MUSIC PLAYER — 6-MODE ANIMATED LYRICS ENGINE + LAZY BRANCHES
// Modes: 0=KINETIC SLAM, 1=MANGA BUBBLE, 2=KARAOKE SWEEP, 3=GLITCH CUT,
//        4=CENSOR STRIP, 5=MINIMAL FADE
// =========================================================================
Item {
    id: lyrRoot
    required property var mp
    property bool theaterLarge: false

    readonly property var offsetBtns: [
        { lbl: "-0.1s", act: "minus" },
        { lbl: "+0.1s", act: "plus"  },
        { lbl: "COPY",  act: "copy"  }
    ]

    readonly property int effMode: (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) ? 5 : mp.lyricMode
    readonly property int totalOffsetMs: (mp.lyricsFileOffsetMs || 0) + (mp.lyricsUserOffsetMs || 0)
    readonly property int effPosMs: Math.max(0, mp.positionMs + totalOffsetMs)
    readonly property var lines: mp.lyricsLines || []
    readonly property int curIdx: mp.activeLyricIndex
    readonly property var curLine: (curIdx >= 0 && curIdx < lines.length) ? lines[curIdx] : null
    readonly property var prevLine: (curIdx > 0 && curIdx - 1 < lines.length) ? lines[curIdx - 1] : null
    readonly property var nextLine: (curIdx + 1 >= 0 && curIdx + 1 < lines.length) ? lines[curIdx + 1] : null

    readonly property int msUntilNext: (nextLine && nextLine.tMs > effPosMs) ? (nextLine.tMs - effPosMs) : 0
    readonly property bool isInstrumental: {
        if (mp.lyricsMode === "none" || mp.lyricsMode === "plain") return false
        if (lines.length === 0) return false
        if (curIdx < 0 && lines[0] && (lines[0].tMs - effPosMs) > 5000) return true
        if (curLine && (!curLine.text || curLine.text.trim() === "") && msUntilNext > 3000) return true
        if (curLine && curLine.endMs > 0 && effPosMs > curLine.endMs + 1200 && msUntilNext > 5000) return true
        return false
    }

    readonly property real lineProgress: {
        if (!curLine) return 0.0
        const words = curLine.words || []
        if (mp.lyricsMode === "word" && words.length > 0) {
            let totalChars = 0
            for (let i = 0; i < words.length; i++) totalChars += Math.max(1, (words[i].text || "").length)
            let doneChars = 0
            for (let j = 0; j < words.length; j++) {
                const w = words[j]
                const wLen = Math.max(1, (w.text || "").length)
                if (effPosMs >= w.endMs) {
                    doneChars += wLen
                } else if (effPosMs >= w.tMs) {
                    const span = Math.max(80, w.endMs - w.tMs)
                    doneChars += wLen * Math.min(1.0, (effPosMs - w.tMs) / span)
                    break
                } else {
                    break
                }
            }
            return Math.max(0.0, Math.min(1.0, doneChars / Math.max(1, totalChars)))
        }
        const span = Math.max(400, (curLine.endMs || (curLine.tMs + 3000)) - curLine.tMs)
        return Math.max(0.0, Math.min(1.0, (effPosMs - curLine.tMs) / span))
    }

    property real lineScale: 1.0
    property real lineRot: 0.0
    property real lineOffsetY: 0.0
    property real lineOffsetX: 0.0
    property real lineOpacity: 1.0
    property real lineSpacing: 0.4
    property real rgbSplit: 0.0
    property real bubbleReveal: 1.0
    property bool userManualScroll: false

    Timer {
        id: manualScrollResetTimer
        interval: 6000
        repeat: false
        onTriggered: lyrRoot.userManualScroll = false
    }

    function playLineEntrance(): void {
        const m = effMode
        slamAnim.stop(); bubbleAnim.stop(); glitchAnim.stop(); fadeAnim.stop()
        lineScale = 1.0; lineRot = 0.0; lineOffsetY = 0.0; lineOffsetX = 0.0; lineOpacity = 1.0; lineSpacing = 0.4; rgbSplit = 0.0; bubbleReveal = 1.0
        if (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) return

        if (m === 0) {
            lineRot = mp.lyricLineParity ? -1.8 : 1.8
            slamAnim.restart()
        } else if (m === 1) {
            bubbleAnim.restart()
        } else if (m === 3) {
            glitchAnim.restart()
        } else {
            fadeAnim.restart()
        }
    }

    onCurIdxChanged: playLineEntrance()

    Connections {
        target: lyrRoot.mp
        function onLyricAnimTest() { lyrRoot.playLineEntrance() }
    }

    // 0: KINETIC SLAM
    ParallelAnimation {
        id: slamAnim
        NumberAnimation { target: lyrRoot; property: "lineScale"; from: 1.28; to: 1.0; duration: lyrRoot.mp.dur(230); easing.type: Easing.OutBack; easing.overshoot: 1.65 }
        NumberAnimation { target: lyrRoot; property: "lineOpacity"; from: 0.25; to: 1.0; duration: lyrRoot.mp.dur(140); easing.type: Easing.OutQuad }
        NumberAnimation { target: lyrRoot; property: "rgbSplit"; from: 2.6; to: 0.0; duration: 60; easing.type: Easing.OutQuad }
    }

    // 1: MANGA BUBBLE
    ParallelAnimation {
        id: bubbleAnim
        SequentialAnimation {
            NumberAnimation { target: lyrRoot; property: "lineScale"; from: 0.93; to: 1.03; duration: lyrRoot.mp.dur(110); easing.type: Easing.OutQuad }
            NumberAnimation { target: lyrRoot; property: "lineScale"; to: 1.0; duration: lyrRoot.mp.dur(115); easing.type: Easing.OutCubic }
        }
        NumberAnimation { target: lyrRoot; property: "bubbleReveal"; from: 0.0; to: 1.0; duration: lyrRoot.mp.dur(120); easing.type: Easing.OutCubic }
    }

    // 3: GLITCH CUT
    ParallelAnimation {
        id: glitchAnim
        SequentialAnimation {
            NumberAnimation { target: lyrRoot; property: "lineOffsetX"; from: 7; to: -5; duration: 35 }
            NumberAnimation { target: lyrRoot; property: "lineOffsetX"; to: 2; duration: 35 }
            NumberAnimation { target: lyrRoot; property: "lineOffsetX"; to: 0; duration: 45; easing.type: Easing.OutQuad }
        }
        NumberAnimation { target: lyrRoot; property: "rgbSplit"; from: 4.0; to: 0.0; duration: 75 }
        NumberAnimation { target: lyrRoot; property: "lineSpacing"; from: 3.0; to: 0.4; duration: lyrRoot.mp.dur(160); easing.type: Easing.OutExpo }
    }

    // 2 / 4 / 5: MINIMAL FADE / CLEAN ENTRANCE
    ParallelAnimation {
        id: fadeAnim
        NumberAnimation { target: lyrRoot; property: "lineOffsetY"; from: 10; to: 0; duration: lyrRoot.mp.dur(190); easing.type: Easing.OutCubic }
        NumberAnimation { target: lyrRoot; property: "lineOpacity"; from: 0.0; to: 1.0; duration: lyrRoot.mp.dur(180); easing.type: Easing.OutCubic }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // Header bar: source badge + static micro offset controls + copy
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: !lyrRoot.theaterLarge

            Text {
                text: "LYRICS // " + (lyrRoot.mp.lyricsSource !== "" ? lyrRoot.mp.lyricsSource.toUpperCase() : "NONE")
                textFormat: Text.PlainText
                color: lyrRoot.mp.accent
                font.family: lyrRoot.mp.fontMono
                font.pixelSize: lyrRoot.mp.fs9
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Repeater {
                model: lyrRoot.offsetBtns
                delegate: Rectangle {
                    id: offPill
                    required property var modelData
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: btnT.implicitWidth + 10
                    radius: lyrRoot.mp.rad5
                    color: btnM.containsMouse ? lyrRoot.mp.cAccent22 : lyrRoot.mp.cText07
                    border.width: 1
                    border.color: btnM.containsMouse ? lyrRoot.mp.accent : lyrRoot.mp.cDim22
                    Text {
                        id: btnT
                        anchors.centerIn: parent
                        text: offPill.modelData.lbl; textFormat: Text.PlainText
                        color: btnM.containsMouse ? lyrRoot.mp.accent : lyrRoot.mp.cTextDim
                        font.family: lyrRoot.mp.fontMono
                        font.pixelSize: lyrRoot.mp.fs8
                        font.bold: true
                    }
                    MouseArea {
                        id: btnM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (offPill.modelData.act === "minus") lyrRoot.mp.nudgeOffset(-100)
                            else if (offPill.modelData.act === "plus") lyrRoot.mp.nudgeOffset(100)
                            else lyrRoot.mp.copyCurrentLyricLine()
                        }
                    }
                }
            }
        }

        // =============================================================
        // MAIN LYRIC STAGE
        // =============================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // A) SYNCED LYRICS (word or line)
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 8
                spacing: lyrRoot.theaterLarge ? 18 : 10
                visible: (lyrRoot.mp.lyricsMode === "word" || lyrRoot.mp.lyricsMode === "line") && !lyrRoot.isInstrumental

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lyrRoot.prevLine ? lyrRoot.prevLine.text : ""
                    textFormat: Text.PlainText
                    color: lyrRoot.mp.cTextDim
                    opacity: 0.45
                    font.family: lyrRoot.mp.fontUi
                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 12) * lyrRoot.mp.lyricFontScale * lyrRoot.mp.fontScale)
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Item {
                    id: activeLineHost
                    Layout.fillWidth: true
                    implicitHeight: Math.max(mainLineCard.implicitHeight + 8, lyrRoot.theaterLarge ? 86 : 52)
                    scale: lyrRoot.lineScale
                    rotation: lyrRoot.effMode === 0 ? lyrRoot.lineRot : 0
                    opacity: lyrRoot.lineOpacity
                    transform: Translate { x: lyrRoot.lineOffsetX; y: lyrRoot.lineOffsetY }

                    Rectangle {
                        visible: lyrRoot.effMode === 1
                        anchors.fill: mainLineCard
                        anchors.leftMargin: 4
                        anchors.topMargin: 4
                        anchors.rightMargin: -4
                        anchors.bottomMargin: -4
                        radius: lyrRoot.mp.rad10
                        color: lyrRoot.mp.cBubbleShadow
                    }

                    Rectangle {
                        id: mainLineCard
                        anchors.centerIn: parent
                        width: parent.width - (lyrRoot.effMode === 4 ? 0 : 8)
                        implicitHeight: lineInnerCol.implicitHeight + (lyrRoot.effMode === 4 ? 22 : 16)
                        radius: lyrRoot.effMode === 4 ? 2 : lyrRoot.mp.rad10
                        color: {
                            if (lyrRoot.effMode === 4) return lyrRoot.mp.dropInvertActive ? lyrRoot.mp.cText : lyrRoot.mp.accent
                            if (lyrRoot.effMode === 1) return lyrRoot.mp.cSurface
                            return "transparent"
                        }
                        border.width: lyrRoot.effMode === 1 ? 2 : 0
                        border.color: lyrRoot.mp.cMangaBorder

                        Rectangle {
                            visible: lyrRoot.effMode === 4
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            height: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: lyrRoot.mp.cCrimson }
                                GradientStop { position: 0.5; color: lyrRoot.mp.accent }
                                GradientStop { position: 1.0; color: lyrRoot.mp.cCyan }
                            }
                        }
                        Rectangle {
                            visible: lyrRoot.effMode === 4
                            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                            height: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: lyrRoot.mp.cCyan }
                                GradientStop { position: 0.5; color: lyrRoot.mp.accent }
                                GradientStop { position: 1.0; color: lyrRoot.mp.cCrimson }
                            }
                        }

                        ColumnLayout {
                            id: lineInnerCol
                            anchors.centerIn: parent
                            width: parent.width - 20
                            spacing: 4

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: baseActiveTxt.implicitHeight

                                // Chromatic split ghosts (GPU Translate!)
                                Text {
                                    visible: lyrRoot.rgbSplit > 0.2
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: baseActiveTxt.text; textFormat: Text.PlainText
                                    color: lyrRoot.mp.cCrimson72
                                    font: baseActiveTxt.font
                                    wrapMode: Text.WordWrap
                                    transform: Translate { x: -lyrRoot.rgbSplit }
                                }
                                Text {
                                    visible: lyrRoot.rgbSplit > 0.2
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: baseActiveTxt.text; textFormat: Text.PlainText
                                    color: lyrRoot.mp.cCyan72
                                    font: baseActiveTxt.font
                                    wrapMode: Text.WordWrap
                                    transform: Translate { x: lyrRoot.rgbSplit }
                                }

                                Text {
                                    id: baseActiveTxt
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: lyrRoot.curLine ? lyrRoot.curLine.text : (lyrRoot.mp.currentTrack ? lyrRoot.mp.currentTrack.title : "")
                                    textFormat: Text.PlainText
                                    color: {
                                        if (lyrRoot.effMode === 4) return lyrRoot.mp.dropInvertActive ? lyrRoot.mp.accent : lyrRoot.mp.onAccent
                                        if (lyrRoot.effMode === 2) return lyrRoot.mp.cDim55
                                        return lyrRoot.mp.cText
                                    }
                                    font.family: lyrRoot.mp.fontUi
                                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 38 : 18) * lyrRoot.mp.lyricFontScale * lyrRoot.mp.fontScale)
                                    font.weight: Font.Black
                                    font.letterSpacing: lyrRoot.lineSpacing
                                    wrapMode: Text.WordWrap
                                }

                                // Karaoke Sweep / Bubble Reveal clipped foreground layer
                                Item {
                                    visible: lyrRoot.effMode === 2 || (lyrRoot.effMode === 1 && lyrRoot.bubbleReveal < 0.99)
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    width: parent.width * (lyrRoot.effMode === 2 ? lyrRoot.lineProgress : lyrRoot.bubbleReveal)
                                    clip: visible

                                    Text {
                                        width: baseActiveTxt.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: baseActiveTxt.text; textFormat: Text.PlainText
                                        color: (lyrRoot.effMode === 2 && lyrRoot.lineProgress > 0.85 && lyrRoot.mp.bassEnergy > 0.55)
                                               ? lyrRoot.mp.cCrimson
                                               : (lyrRoot.effMode === 2 ? lyrRoot.mp.accent : lyrRoot.mp.cText)
                                        font: baseActiveTxt.font
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            // Bilingual / Translation / Romaji line (altText)
                            Text {
                                visible: Boolean(lyrRoot.curLine && lyrRoot.curLine.altText && lyrRoot.curLine.altText !== "")
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: (lyrRoot.curLine && lyrRoot.curLine.altText) ? lyrRoot.curLine.altText : ""
                                textFormat: Text.PlainText
                                color: lyrRoot.effMode === 4
                                       ? (lyrRoot.mp.dropInvertActive ? lyrRoot.mp.cAccent75 : lyrRoot.mp.cOnAccent85)
                                       : lyrRoot.mp.cTextDim
                                font.family: lyrRoot.mp.fontUi
                                font.pixelSize: Math.round((lyrRoot.theaterLarge ? 18 : 11) * lyrRoot.mp.lyricFontScale * lyrRoot.mp.fontScale)
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lyrRoot.nextLine ? lyrRoot.nextLine.text : ""
                    textFormat: Text.PlainText
                    color: lyrRoot.mp.cTextDim
                    opacity: 0.55
                    font.family: lyrRoot.mp.fontUi
                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 12) * lyrRoot.mp.lyricFontScale * lyrRoot.mp.fontScale)
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            // B) LAZY INSTRUMENTAL INTERLUDE INDICATOR (>5s pause)
            Loader {
                anchors.centerIn: parent
                active: lyrRoot.isInstrumental
                sourceComponent: Component {
                    Column {
                        spacing: 10
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10
                            Repeater {
                                model: 3
                                Rectangle {
                                    required property int index
                                    width: lyrRoot.theaterLarge ? 14 : 9
                                    height: width
                                    radius: width * 0.5
                                    color: lyrRoot.mp.accent
                                    scale: 0.85 + 0.35 * lyrRoot.mp.bassEnergy
                                    opacity: 0.45 + 0.55 * Math.abs(Math.sin(lyrRoot.mp.idlePhase * 1.4 + index * 0.9))
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "··· INSTRUMENTAL ···"; textFormat: Text.PlainText
                            color: lyrRoot.mp.cTextDim
                            font.family: lyrRoot.mp.fontMono
                            font.pixelSize: lyrRoot.mp.fs(lyrRoot.theaterLarge ? 16 : 11)
                            font.bold: true
                            font.letterSpacing: 3
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: lyrRoot.theaterLarge ? 220 : 130
                            height: 3
                            radius: 1.5
                            color: lyrRoot.mp.cDim22
                            Rectangle {
                                height: parent.height
                                radius: 1.5
                                color: lyrRoot.mp.accent
                                width: parent.width * Math.max(0.05, Math.min(1.0, 1.0 - (lyrRoot.msUntilNext / 12000.0)))
                            }
                        }
                    }
                }
            }

            // C) LAZY PLAIN LYRICS FALLBACK (pooled ListView + auto-follow)
            Loader {
                anchors.fill: parent
                active: lyrRoot.mp.lyricsMode === "plain"
                sourceComponent: Component {
                    ListView {
                        id: plainList
                        anchors.fill: parent
                        model: lyrRoot.lines
                        reuseItems: true
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentHeight > height
                        spacing: 6
                        topMargin: 6
                        bottomMargin: 18
                        clip: true

                        onMovementStarted: {
                            lyrRoot.userManualScroll = true
                            manualScrollResetTimer.restart()
                        }

                        Connections {
                            target: lyrRoot.mp
                            function onPositionMsChanged() {
                                if (lyrRoot.mp.lyricsMode !== "plain" || lyrRoot.userManualScroll) return
                                const maxY = Math.max(0, plainList.contentHeight - plainList.height)
                                plainList.contentY = maxY * lyrRoot.mp.trackProgress
                            }
                        }

                        delegate: Text {
                            required property var modelData
                            width: Math.max(40, (ListView.view ? ListView.view.width : 0) - 8)
                            x: 4
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.text || ""
                            textFormat: Text.PlainText
                            color: lyrRoot.mp.cText
                            font.family: lyrRoot.mp.fontUi
                            font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 13) * lyrRoot.mp.lyricFontScale * lyrRoot.mp.fontScale)
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            // D) LAZY LOADING OR NO LYRICS — online status + manual LRCLIB search bar
            Loader {
                anchors.centerIn: parent
                width: Math.min(parent.width - 16, lyrRoot.theaterLarge ? 520 : parent.width - 12)
                active: lyrRoot.mp.lyricsMode === "none"
                sourceComponent: Component {
                    ColumnLayout {
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: lyrRoot.mp.lyricsLoading
                                  ? "SEARCHING LRCLIB ONLINE..."
                                  : (lyrRoot.mp.currentTrack ? lyrRoot.mp.currentTrack.title : "DEVX VELOCITY DECK")
                            textFormat: Text.PlainText
                            color: lyrRoot.mp.lyricsLoading ? lyrRoot.mp.cCyan : lyrRoot.mp.cText
                            font.family: lyrRoot.mp.lyricsLoading ? lyrRoot.mp.fontMono : lyrRoot.mp.fontUi
                            font.pixelSize: lyrRoot.mp.fs(lyrRoot.theaterLarge ? 24 : 13)
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: lyrRoot.mp.lyricsLoading
                                  ? "Matching synced timestamps & translations"
                                  : (lyrRoot.mp.currentTrack
                                     ? (lyrRoot.mp.currentTrack.artist + " · No synced text yet")
                                     : "Select a track or drop audio files to play")
                            textFormat: Text.PlainText
                            color: lyrRoot.mp.cTextDim
                            font.family: lyrRoot.mp.fontMono
                            font.pixelSize: lyrRoot.mp.fs(lyrRoot.theaterLarge ? 13 : 10)
                            wrapMode: Text.WordWrap
                        }

                        RowLayout {
                            visible: Boolean(lyrRoot.mp.currentTrack) && !lyrRoot.mp.lyricsLoading
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: lyrRoot.mp.rad6
                                color: lyrRoot.mp.cBg82
                                border.width: 1
                                border.color: manualLyrIn.activeFocus ? lyrRoot.mp.cCyan : lyrRoot.mp.cDim30

                                TextInput {
                                    id: manualLyrIn
                                    anchors.fill: parent
                                    anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    selectByMouse: true
                                    clip: true
                                    color: lyrRoot.mp.cText; selectionColor: lyrRoot.mp.accent
                                    font.family: lyrRoot.mp.fontMono; font.pixelSize: lyrRoot.mp.fs9
                                    onActiveFocusChanged: lyrRoot.mp.typingInSubInput = activeFocus
                                    onAccepted: {
                                        lyrRoot.mp.searchLyricsOnline(text)
                                        focus = false
                                    }
                                    Text {
                                        visible: !manualLyrIn.text
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Artist - Title (online search)..."; textFormat: Text.PlainText
                                        color: lyrRoot.mp.cTextDim; opacity: 0.65; font.family: lyrRoot.mp.fontMono; font.pixelSize: lyrRoot.mp.fs9
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 26; Layout.preferredWidth: fndTxt.implicitWidth + 14; radius: lyrRoot.mp.rad6
                                color: lyrRoot.mp.accent
                                Text { id: fndTxt; anchors.centerIn: parent; text: "FIND"; textFormat: Text.PlainText; color: lyrRoot.mp.onAccent; font.family: lyrRoot.mp.fontMono; font.pixelSize: lyrRoot.mp.fs9; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        lyrRoot.mp.searchLyricsOnline(manualLyrIn.text)
                                        manualLyrIn.focus = false
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
