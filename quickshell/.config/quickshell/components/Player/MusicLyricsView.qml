import QtQuick
import QtQuick.Layouts

// =========================================================================
// DEVX MUSIC PLAYER — 6-MODE ANIMATED LYRICS ENGINE + KARAOKE + PLAIN FALLBACK
// Modes: 0=KINETIC SLAM, 1=MANGA BUBBLE, 2=KARAOKE SWEEP, 3=GLITCH CUT,
//        4=CENSOR STRIP, 5=MINIMAL FADE
// =========================================================================
Item {
    id: lyrRoot
    required property var mp
    property bool theaterLarge: false

    readonly property int effMode: (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) ? 5 : mp.lyricMode
    readonly property int totalOffsetMs: (mp.lyricsFileOffsetMs || 0) + (mp.lyricsUserOffsetMs || 0)
    readonly property int effPosMs: Math.max(0, mp.positionMs + totalOffsetMs)
    readonly property var lines: mp.lyricsLines || []
    readonly property int curIdx: mp.activeLyricIndex
    readonly property var curLine: (curIdx >= 0 && curIdx < lines.length) ? lines[curIdx] : null
    readonly property var prevLine: (curIdx > 0 && curIdx - 1 < lines.length) ? lines[curIdx - 1] : null
    readonly property var nextLine: (curIdx + 1 >= 0 && curIdx + 1 < lines.length) ? lines[curIdx + 1] : null

    // Detect instrumental break > 5000ms before next line (or current line is empty)
    readonly property int msUntilNext: (nextLine && nextLine.tMs > effPosMs) ? (nextLine.tMs - effPosMs) : 0
    readonly property bool isInstrumental: {
        if (mp.lyricsMode === "none" || mp.lyricsMode === "plain") return false
        if (lines.length === 0) return false
        if (curIdx < 0 && lines[0] && (lines[0].tMs - effPosMs) > 5000) return true
        if (curLine && (!curLine.text || curLine.text.trim() === "") && msUntilNext > 3000) return true
        if (curLine && curLine.endMs > 0 && effPosMs > curLine.endMs + 1200 && msUntilNext > 5000) return true
        return false
    }

    // Line / word karaoke fill progress (0..1)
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

    // Animation properties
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

    function playLineEntrance() {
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
        NumberAnimation { target: lyrRoot; property: "lineScale"; from: 1.28; to: 1.0; duration: mp.dur(230); easing.type: Easing.OutBack; easing.overshoot: 1.65 }
        NumberAnimation { target: lyrRoot; property: "lineOpacity"; from: 0.25; to: 1.0; duration: mp.dur(140); easing.type: Easing.OutQuad }
        SequentialAnimation {
            NumberAnimation { target: lyrRoot; property: "rgbSplit"; from: 2.6; to: 0.0; duration: 60; easing.type: Easing.OutQuad }
        }
    }

    // 1: MANGA BUBBLE
    ParallelAnimation {
        id: bubbleAnim
        SequentialAnimation {
            NumberAnimation { target: lyrRoot; property: "lineScale"; from: 0.93; to: 1.03; duration: mp.dur(110); easing.type: Easing.OutQuad }
            NumberAnimation { target: lyrRoot; property: "lineScale"; to: 1.0; duration: mp.dur(115); easing.type: Easing.OutCubic }
        }
        NumberAnimation { target: lyrRoot; property: "bubbleReveal"; from: 0.0; to: 1.0; duration: mp.dur(120); easing.type: Easing.OutCubic }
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
        NumberAnimation { target: lyrRoot; property: "lineSpacing"; from: 3.0; to: 0.4; duration: mp.dur(160); easing.type: Easing.OutExpo }
    }

    // 2 / 4 / 5: MINIMAL FADE / CLEAN ENTRANCE
    ParallelAnimation {
        id: fadeAnim
        NumberAnimation { target: lyrRoot; property: "lineOffsetY"; from: 10; to: 0; duration: mp.dur(190); easing.type: Easing.OutCubic }
        NumberAnimation { target: lyrRoot; property: "lineOpacity"; from: 0.0; to: 1.0; duration: mp.dur(180); easing.type: Easing.OutCubic }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // Header bar: source badge + micro offset controls + copy
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: !lyrRoot.theaterLarge

            Text {
                text: "LYRICS // " + (mp.lyricsSource !== "" ? mp.lyricsSource.toUpperCase() : "NONE")
                color: mp.accent
                font.family: mp.fontMono
                font.pixelSize: mp.fs(9)
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            // Micro offset -0.1s / +0.1s / Copy
            Repeater {
                model: [
                    { lbl: "-0.1s", act: "minus" },
                    { lbl: "+0.1s", act: "plus" },
                    { lbl: "COPY",  act: "copy" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    height: 19
                    width: btnT.implicitWidth + 10
                    radius: mp.r(5)
                    color: btnM.containsMouse ? mp.glass(mp.accent, 0.22) : mp.glass(mp.cText, 0.07)
                    border.width: 1
                    border.color: btnM.containsMouse ? mp.accent : Qt.alpha(mp.cTextDim, 0.22)
                    Text {
                        id: btnT
                        anchors.centerIn: parent
                        text: modelData.lbl
                        color: btnM.containsMouse ? mp.accent : mp.cTextDim
                        font.family: mp.fontMono
                        font.pixelSize: mp.fs(8)
                        font.bold: true
                    }
                    MouseArea {
                        id: btnM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.act === "minus") mp.nudgeOffset(-100)
                            else if (modelData.act === "plus") mp.nudgeOffset(100)
                            else mp.copyCurrentLyricLine()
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
                visible: (mp.lyricsMode === "word" || mp.lyricsMode === "line") && !lyrRoot.isInstrumental

                // Previous line
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lyrRoot.prevLine ? lyrRoot.prevLine.text : ""
                    color: mp.cTextDim
                    opacity: 0.45
                    font.family: mp.fontUi
                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 12) * mp.lyricFontScale * mp.fontScale)
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                // ACTIVE LINE CONTAINER (handles all 6 visual modes)
                Item {
                    id: activeLineHost
                    Layout.fillWidth: true
                    implicitHeight: Math.max(mainLineCard.implicitHeight + 8, lyrRoot.theaterLarge ? 86 : 52)
                    scale: lyrRoot.lineScale
                    rotation: lyrRoot.effMode === 0 ? lyrRoot.lineRot : 0
                    opacity: lyrRoot.lineOpacity
                    transform: Translate { x: lyrRoot.lineOffsetX; y: lyrRoot.lineOffsetY }

                    // Hard offset shadow for MANGA BUBBLE mode
                    Rectangle {
                        visible: lyrRoot.effMode === 1
                        anchors.fill: mainLineCard
                        anchors.leftMargin: 4
                        anchors.topMargin: 4
                        anchors.rightMargin: -4
                        anchors.bottomMargin: -4
                        radius: mp.r(10)
                        color: mp.isDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.rgba(0.06, 0.07, 0.10, 0.32)
                    }

                    Rectangle {
                        id: mainLineCard
                        anchors.centerIn: parent
                        width: parent.width - (lyrRoot.effMode === 4 ? 0 : 8)
                        implicitHeight: lineInnerCol.implicitHeight + (lyrRoot.effMode === 4 ? 22 : 16)
                        radius: lyrRoot.effMode === 4 ? 2 : mp.r(10)
                        color: {
                            if (lyrRoot.effMode === 4) return mp.dropInvertActive ? mp.cText : mp.accent
                            if (lyrRoot.effMode === 1) return mp.cSurface
                            return "transparent"
                        }
                        border.width: lyrRoot.effMode === 1 ? 2 : 0
                        border.color: mp.cMangaBorder

                        // Censor Strip top & bottom 2px gradient bars
                        Rectangle {
                            visible: lyrRoot.effMode === 4
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            height: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: mp.cCrimson }
                                GradientStop { position: 0.5; color: mp.accent }
                                GradientStop { position: 1.0; color: mp.cCyan }
                            }
                        }
                        Rectangle {
                            visible: lyrRoot.effMode === 4
                            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                            height: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: mp.cCyan }
                                GradientStop { position: 0.5; color: mp.accent }
                                GradientStop { position: 1.0; color: mp.cCrimson }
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

                                // Chromatic split ghosts (KINETIC SLAM / GLITCH CUT)
                                Text {
                                    visible: lyrRoot.rgbSplit > 0.2
                                    x: -lyrRoot.rgbSplit
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: baseActiveTxt.text
                                    color: Qt.alpha(mp.cCrimson, 0.72)
                                    font: baseActiveTxt.font
                                    wrapMode: Text.WordWrap
                                }
                                Text {
                                    visible: lyrRoot.rgbSplit > 0.2
                                    x: lyrRoot.rgbSplit
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: baseActiveTxt.text
                                    color: Qt.alpha(mp.cCyan, 0.72)
                                    font: baseActiveTxt.font
                                    wrapMode: Text.WordWrap
                                }

                                // Base text (for KARAOKE SWEEP dimmed, else primary)
                                Text {
                                    id: baseActiveTxt
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: lyrRoot.curLine ? lyrRoot.curLine.text : (mp.currentTrack ? mp.currentTrack.title : "")
                                    color: {
                                        if (lyrRoot.effMode === 4) return mp.dropInvertActive ? mp.accent : mp.onAccent
                                        if (lyrRoot.effMode === 2) return Qt.alpha(mp.cTextDim, 0.55)
                                        return mp.cText
                                    }
                                    font.family: mp.fontUi
                                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 38 : 18) * mp.lyricFontScale * mp.fontScale)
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
                                    clip: true

                                    Text {
                                        width: baseActiveTxt.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: baseActiveTxt.text
                                        color: (lyrRoot.effMode === 2 && lyrRoot.lineProgress > 0.85 && mp.bassEnergy > 0.55)
                                               ? mp.cCrimson
                                               : (lyrRoot.effMode === 2 ? mp.accent : mp.cText)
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
                                color: lyrRoot.effMode === 4
                                       ? Qt.alpha(mp.dropInvertActive ? mp.accent : mp.onAccent, 0.85)
                                       : mp.cTextDim
                                font.family: mp.fontUi
                                font.pixelSize: Math.round((lyrRoot.theaterLarge ? 18 : 11) * mp.lyricFontScale * mp.fontScale)
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                // Next line
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lyrRoot.nextLine ? lyrRoot.nextLine.text : ""
                    color: mp.cTextDim
                    opacity: 0.55
                    font.family: mp.fontUi
                    font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 12) * mp.lyricFontScale * mp.fontScale)
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            // B) INSTRUMENTAL INTERLUDE INDICATOR (>5s pause)
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: lyrRoot.isInstrumental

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
                            color: mp.accent
                            scale: 0.85 + 0.35 * mp.bassEnergy
                            opacity: 0.45 + 0.55 * Math.abs(Math.sin(mp.idlePhase * 1.4 + index * 0.9))
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "··· INSTRUMENTAL ···"
                    color: mp.cTextDim
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(lyrRoot.theaterLarge ? 16 : 11)
                    font.bold: true
                    font.letterSpacing: 3
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: lyrRoot.theaterLarge ? 220 : 130
                    height: 3
                    radius: 1.5
                    color: Qt.alpha(mp.cTextDim, 0.22)
                    Rectangle {
                        height: parent.height
                        radius: 1.5
                        color: mp.accent
                        width: parent.width * Math.max(0.05, Math.min(1.0, 1.0 - (lyrRoot.msUntilNext / 12000.0)))
                    }
                }
            }

            // C) PLAIN LYRICS FALLBACK (scrollable + auto-follow trackProgress)
            Flickable {
                id: plainFlick
                anchors.fill: parent
                visible: mp.lyricsMode === "plain"
                contentWidth: width
                contentHeight: plainCol.implicitHeight + 24
                clip: true

                onMovementStarted: {
                    lyrRoot.userManualScroll = true
                    manualScrollResetTimer.restart()
                }

                Connections {
                    target: lyrRoot.mp
                    function onPositionMsChanged() {
                        if (mp.lyricsMode !== "plain" || lyrRoot.userManualScroll) return
                        const maxY = Math.max(0, plainFlick.contentHeight - plainFlick.height)
                        plainFlick.contentY = maxY * mp.trackProgress
                    }
                }

                Column {
                    id: plainCol
                    width: parent.width - 8
                    x: 4
                    spacing: 6
                    Repeater {
                        model: lyrRoot.lines
                        delegate: Text {
                            required property var modelData
                            width: plainCol.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.text || ""
                            color: mp.cText
                            font.family: mp.fontUi
                            font.pixelSize: Math.round((lyrRoot.theaterLarge ? 20 : 13) * mp.lyricFontScale * mp.fontScale)
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            // D) LOADING OR NO LYRICS — online status + manual LRCLIB search bar
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                visible: mp.lyricsMode === "none"
                width: Math.min(parent.width - 16, lyrRoot.theaterLarge ? 520 : parent.width - 12)

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mp.lyricsLoading
                          ? "SEARCHING LRCLIB ONLINE..."
                          : (mp.currentTrack ? mp.currentTrack.title : "DEVX VELOCITY DECK")
                    color: mp.lyricsLoading ? mp.cCyan : mp.cText
                    font.family: mp.lyricsLoading ? mp.fontMono : mp.fontUi
                    font.pixelSize: mp.fs(lyrRoot.theaterLarge ? 24 : 13)
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mp.lyricsLoading
                          ? "Matching synced timestamps & translations"
                          : (mp.currentTrack
                             ? (mp.currentTrack.artist + " · No synced text yet")
                             : "Select a track or drop audio files to play")
                    color: mp.cTextDim
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(lyrRoot.theaterLarge ? 13 : 10)
                    wrapMode: Text.WordWrap
                }

                // Manual online lookup right in place for untagged / cryptic filenames
                RowLayout {
                    visible: Boolean(mp.currentTrack) && !mp.lyricsLoading
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        height: 26
                        radius: mp.r(6)
                        color: mp.glass(mp.cBg, 0.82)
                        border.width: 1
                        border.color: manualLyrIn.activeFocus ? mp.cCyan : Qt.alpha(mp.cTextDim, 0.30)

                        TextInput {
                            id: manualLyrIn
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: mp.cText; selectionColor: mp.accent
                            font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            onActiveFocusChanged: mp.typingInSubInput = activeFocus
                            onAccepted: {
                                mp.searchLyricsOnline(text)
                                focus = false
                            }
                            Text {
                                visible: !manualLyrIn.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Artist - Title (online search)..."
                                color: mp.cTextDim; opacity: 0.65; font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            }
                        }
                    }

                    Rectangle {
                        height: 26; width: fndTxt.implicitWidth + 14; radius: mp.r(6)
                        color: mp.accent
                        Text { id: fndTxt; anchors.centerIn: parent; text: "FIND"; color: mp.onAccent; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                mp.searchLyricsOnline(manualLyrIn.text)
                                manualLyrIn.focus = false
                            }
                        }
                    }
                }
            }
        }
    }
}
