import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// =========================================================================
// DEVX MUSIC PLAYER — LIVE SETTINGS DRAWER (Over Right Floating Frame)
// Changes CAVA, Lyrics, Carrier, Speed/Reverb, Effects & Folders live
// =========================================================================
Item {
    id: drawer
    required property var mp
    anchors.fill: parent
    visible: mp.settingsOpen || opacity > 0.01
    opacity: mp.settingsOpen ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: mp.dur(180); easing.type: mp.easeStd } }

    // Click backdrop dims underlying frame
    Rectangle {
        anchors.fill: parent
        radius: mp.r(16)
        color: Qt.alpha(mp.cBg, mp.isDark ? 0.94 : 0.96)
        border.width: 2
        border.color: mp.accent
    }

    transform: Translate {
        x: mp.settingsOpen ? 0 : 26
        Behavior on x { enabled: !mp.perfMode && mp.durMul > 0; NumberAnimation { duration: mp.dur(220); easing.type: mp.easeEmph; easing.overshoot: mp.overshoot } }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "PLAYER // SETTINGS"
                color: mp.accent
                font.family: mp.fontMono
                font.pixelSize: mp.fs(11)
                font.bold: true
                Layout.fillWidth: true
            }
            Rectangle {
                height: 22; width: sysTxt.implicitWidth + 12; radius: mp.r(6)
                color: sysMa.containsMouse ? mp.glass(mp.accent, 0.22) : mp.glass(mp.cText, 0.08)
                border.width: 1; border.color: sysMa.containsMouse ? mp.accent : Qt.alpha(mp.cTextDim, 0.25)
                Text { id: sysTxt; anchors.centerIn: parent; text: "DEVX UI ↗"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                MouseArea { id: sysMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mp.openSystemSettings() }
            }
            Rectangle {
                width: 22; height: 22; radius: mp.r(6)
                color: clsMa.containsMouse ? mp.cDanger : mp.glass(mp.cText, 0.08)
                Text { anchors.centerIn: parent; text: "✕"; color: clsMa.containsMouse ? "#ffffff" : mp.cText; font.pixelSize: mp.fs(10); font.bold: true }
                MouseArea { id: clsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mp.settingsOpen = false }
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: sCol.implicitHeight + 12
            clip: true

            ColumnLayout {
                id: sCol
                width: parent.width
                spacing: 10

                // --- 1. STAGE LAYOUT ---
                Text { text: "STAGE LAYOUT"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                GridLayout {
                    Layout.fillWidth: true; columns: 2; columnSpacing: 6; rowSpacing: 5
                    Repeater {
                        model: ["CD DECK SPLIT", "THEATER LYRICS"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool sel: (index === 0 && !mp.theaterMode) || (index === 1 && mp.theaterMode)
                            Layout.fillWidth: true; height: 26; radius: mp.r(6)
                            color: sel ? mp.accent : mp.glass(mp.cSurface, 0.75)
                            border.width: 1; border.color: sel ? mp.accent : Qt.alpha(mp.cTextDim, 0.24)
                            Text { anchors.centerIn: parent; text: modelData; color: sel ? mp.onAccent : mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.theaterMode = (index === 1); mp.scheduleSaveState() } }
                        }
                    }
                }

                // --- 2. CAVA PRESET & TUNING ---
                Text { text: "CAVA VISUALIZER"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                Flow {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: ["MIRROR", "WAVE", "RADIAL", "HALFTONE", "PERIMETER"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool sel: mp.cavaMode === index
                            height: 24; width: cvT.implicitWidth + 14; radius: mp.r(6)
                            color: sel ? mp.accent : mp.glass(mp.cSurface, 0.75)
                            border.width: 1; border.color: sel ? mp.accent : Qt.alpha(mp.cTextDim, 0.24)
                            Text { id: cvT; anchors.centerIn: parent; text: modelData; color: sel ? mp.onAccent : mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.cavaMode = index; mp.triggerSfx("バサッ!", false); mp.scheduleSaveState() } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "GAIN " + Math.round(mp.cavaGain * 100) + "%"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.5; to: 2.2; stepSize: 0.05; value: mp.cavaGain
                        onMoved: { mp.cavaGain = value; mp.scheduleSaveState() }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "BG OP " + Math.round(mp.cavaBgOpacity * 100) + "%"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.10; to: 0.65; stepSize: 0.05; value: mp.cavaBgOpacity
                        onMoved: { mp.cavaBgOpacity = value; mp.scheduleSaveState() }
                    }
                }

                // --- 3. LYRICS ANIMATION, SOURCE & OFFSET ---
                Text { text: "LYRICS ENGINE"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                Flow {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: ["SLAM", "BUBBLE", "KARAOKE", "GLITCH", "CENSOR", "FADE"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool sel: mp.lyricMode === index
                            height: 24; width: lyT.implicitWidth + 14; radius: mp.r(6)
                            color: sel ? mp.accent : mp.glass(mp.cSurface, 0.75)
                            border.width: 1; border.color: sel ? mp.accent : Qt.alpha(mp.cTextDim, 0.24)
                            Text { id: lyT; anchors.centerIn: parent; text: modelData; color: sel ? mp.onAccent : mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.lyricMode = index; mp.lyricAnimTest(); mp.triggerSfx("バサッ!", false); mp.scheduleSaveState() } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "SIZE " + Math.round(mp.lyricFontScale * 100) + "%"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.75; to: 1.45; stepSize: 0.05; value: mp.lyricFontScale
                        onMoved: { mp.lyricFontScale = value; mp.scheduleSaveState() }
                    }
                }

                // Source switcher (when multiple sources exist, e.g. sidecar:.lrc vs mp4:©lyr)
                Flow {
                    visible: mp.lyricsAvailableSources && mp.lyricsAvailableSources.length > 0
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: mp.lyricsAvailableSources || []
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool sel: mp.lyricsSource === modelData
                            height: 22; width: srcT.implicitWidth + 12; radius: mp.r(5)
                            color: sel ? mp.glass(mp.cCyan, 0.24) : mp.glass(mp.cSurface, 0.7)
                            border.width: 1; border.color: sel ? mp.cCyan : Qt.alpha(mp.cTextDim, 0.25)
                            Text { id: srcT; anchors.centerIn: parent; text: modelData; color: sel ? mp.cCyan : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.switchLyricsSource(modelData) }
                        }
                    }
                }

                // Offset & Export .lrc
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Text {
                        text: "OFFSET " + (mp.lyricsUserOffsetMs >= 0 ? "+" : "") + mp.lyricsUserOffsetMs + "ms"
                        color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: [{ l: "-500", d: -500 }, { l: "-100", d: -100 }, { l: "0", d: 0 }, { l: "+100", d: 100 }, { l: "+500", d: 500 }]
                        delegate: Rectangle {
                            required property var modelData
                            height: 22; width: oT.implicitWidth + 10; radius: mp.r(5)
                            color: mp.glass(mp.cSurface, 0.8); border.width: 1; border.color: Qt.alpha(mp.cTextDim, 0.25)
                            Text { id: oT; anchors.centerIn: parent; text: modelData.l; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.d === 0) mp.nudgeOffset(-mp.lyricsUserOffsetMs)
                                    else mp.nudgeOffset(modelData.d)
                                }
                            }
                        }
                    }
                }

                // Manual Online Lyrics Search (LRCLIB + OVH)
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: mp.glass(mp.cSurface, 0.85); border.width: 1; border.color: lyrSearchIn.activeFocus ? mp.cCyan : Qt.alpha(mp.cTextDim, 0.25)
                        TextInput {
                            id: lyrSearchIn
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: mp.cText; selectionColor: mp.accent
                            font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            onActiveFocusChanged: mp.typingInSubInput = activeFocus
                            onAccepted: { mp.searchLyricsOnline(text); focus = false }
                            Text {
                                visible: !lyrSearchIn.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search online lyrics (Artist - Song)..."
                                color: mp.cTextDim; opacity: 0.6; font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            }
                        }
                    }
                    Rectangle {
                        width: 48; height: 26; radius: mp.r(6)
                        color: mp.cCyan
                        Text { anchors.centerIn: parent; text: "FIND"; color: "#101114"; font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { mp.searchLyricsOnline(lyrSearchIn.text); lyrSearchIn.focus = false }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 26; radius: mp.r(6)
                    color: expMa.containsMouse ? mp.glass(mp.accent, 0.24) : mp.glass(mp.cSurface, 0.78)
                    border.width: 1; border.color: expMa.containsMouse ? mp.accent : Qt.alpha(mp.cTextDim, 0.28)
                    Text { anchors.centerIn: parent; text: "EXPORT .LRC NEXT TO TRACK"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                    MouseArea { id: expMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mp.exportCurrentLrc() }
                }

                // --- 4. PHONK SPEED & AUDIO FX ---
                Text { text: "PHONK SPEED & DSP"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                GridLayout {
                    Layout.fillWidth: true; columns: 4; columnSpacing: 5
                    Repeater {
                        model: [{ l: "0.85×", v: 0.85 }, { l: "1.0×", v: 1.0 }, { l: "1.15×", v: 1.15 }, { l: "1.25×", v: 1.25 }]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: Math.abs(mp.playbackSpeed - modelData.v) < 0.02
                            Layout.fillWidth: true; height: 24; radius: mp.r(6)
                            color: sel ? mp.cCrimson : mp.glass(mp.cSurface, 0.75)
                            border.width: 1; border.color: sel ? mp.cCrimson : Qt.alpha(mp.cTextDim, 0.24)
                            Text { anchors.centerIn: parent; text: modelData.l; color: sel ? "#ffffff" : mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.setSpeed(modelData.v); mp.triggerSfx("カチッ", false) } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: mp.pitchLock ? mp.glass(mp.accent, 0.22) : mp.glass(mp.cSurface, 0.72)
                        border.width: 1; border.color: mp.pitchLock ? mp.accent : Qt.alpha(mp.cTextDim, 0.25)
                        Text { anchors.centerIn: parent; text: "PITCH LOCK: " + (mp.pitchLock ? "ON" : "OFF"); color: mp.pitchLock ? mp.accent : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.togglePitchLock() }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: mp.reverbOn ? mp.glass(mp.cCrimson, 0.22) : mp.glass(mp.cSurface, 0.72)
                        border.width: 1; border.color: mp.reverbOn ? mp.cCrimson : Qt.alpha(mp.cTextDim, 0.25)
                        Text { anchors.centerIn: parent; text: "REVERB: " + (mp.reverbOn ? "ON" : "OFF"); color: mp.reverbOn ? mp.cCrimson : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.toggleReverb() }
                    }
                }

                // --- 5. FX & BEHAVIOR ---
                Text { text: "EDIT FX & PLAYBACK"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: mp.shakeEnabled ? mp.glass(mp.accent, 0.20) : mp.glass(mp.cSurface, 0.72)
                        border.width: 1; border.color: mp.shakeEnabled ? mp.accent : Qt.alpha(mp.cTextDim, 0.25)
                        Text { anchors.centerIn: parent; text: "SHAKE: " + (mp.shakeEnabled ? "ON" : "OFF"); color: mp.shakeEnabled ? mp.accent : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.shakeEnabled = !mp.shakeEnabled; mp.scheduleSaveState() } }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: !mp.safeImpactFlash ? mp.glass(mp.cCrimson, 0.20) : mp.glass(mp.cSurface, 0.72)
                        border.width: 1; border.color: !mp.safeImpactFlash ? mp.cCrimson : Qt.alpha(mp.cTextDim, 0.25)
                        Text { anchors.centerIn: parent; text: mp.safeImpactFlash ? "SAFE FLASH" : "FULL FLASH"; color: !mp.safeImpactFlash ? mp.cCrimson : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.safeImpactFlash = !mp.safeImpactFlash; mp.scheduleSaveState() } }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 26; radius: mp.r(6)
                    color: mp.stopAudioOnClose ? mp.glass(mp.cDanger, 0.20) : mp.glass(mp.cSurface, 0.72)
                    border.width: 1; border.color: mp.stopAudioOnClose ? mp.cDanger : Qt.alpha(mp.cTextDim, 0.25)
                    Text { anchors.centerIn: parent; text: "STOP AUDIO ON CLOSE: " + (mp.stopAudioOnClose ? "ON" : "BG PLAY"); color: mp.stopAudioOnClose ? mp.cDanger : mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.stopAudioOnClose = !mp.stopAudioOnClose; mp.scheduleSaveState() } }
                }

                // --- 6. LIBRARY FOLDERS ---
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "MUSIC FOLDERS"; color: mp.cTextDim; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true; Layout.fillWidth: true }
                    Rectangle {
                        height: 20; width: rscT.implicitWidth + 12; radius: mp.r(5)
                        color: mp.glass(mp.accent, 0.20); border.width: 1; border.color: mp.accent
                        Text { id: rscT; anchors.centerIn: parent; text: "RESCAN"; color: mp.accent; font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.rescanLibrary() }
                    }
                }

                Repeater {
                    model: mp.musicDirs || []
                    delegate: RowLayout {
                        required property string modelData
                        Layout.fillWidth: true; spacing: 6
                        Text {
                            Layout.fillWidth: true; text: modelData; color: mp.cText
                            font.family: mp.fontMono; font.pixelSize: mp.fs(9); elide: Text.ElideMiddle
                        }
                        Rectangle {
                            visible: (mp.musicDirs || []).length > 1
                            width: 18; height: 18; radius: 4; color: mp.glass(mp.cDanger, 0.22)
                            Text { anchors.centerIn: parent; text: "✕"; color: mp.cDanger; font.pixelSize: 9; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.removeMusicDir(modelData) }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 26; radius: mp.r(6)
                        color: mp.glass(mp.cSurface, 0.85); border.width: 1; border.color: dirInput.activeFocus ? mp.accent : Qt.alpha(mp.cTextDim, 0.25)
                        TextInput {
                            id: dirInput
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: mp.cText; selectionColor: mp.accent
                            font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            onActiveFocusChanged: mp.typingInSubInput = activeFocus
                            onAccepted: {
                                if (text.trim() !== "") { mp.addMusicDir(text.trim()); text = "" }
                            }
                            Text {
                                visible: !dirInput.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: "~/Downloads/Phonk ..."
                                color: mp.cTextDim; opacity: 0.6; font.family: mp.fontMono; font.pixelSize: mp.fs(9)
                            }
                        }
                    }
                    Rectangle {
                        width: 40; height: 26; radius: mp.r(6)
                        color: mp.accent
                        Text { anchors.centerIn: parent; text: "+ADD"; color: mp.onAccent; font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (dirInput.text.trim() !== "") { mp.addMusicDir(dirInput.text.trim()); dirInput.text = "" }
                        }
                    }
                }
            }
        }
    }
}
