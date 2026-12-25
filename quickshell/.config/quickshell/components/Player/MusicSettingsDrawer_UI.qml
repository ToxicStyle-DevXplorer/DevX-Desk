pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// =========================================================================
// DEVX MUSIC PLAYER — LIVE SETTINGS DRAWER (Static Models + Cached Tokens)
// Changes CAVA, Lyrics, Speed/Reverb, Effects & Folders live
// =========================================================================
Item {
    id: drawer
    required property var mp

    readonly property var stageLayoutOpts: ["CD DECK SPLIT", "THEATER LYRICS"]
    readonly property var offsetOpts: [
        { l: "-500", d: -500 },
        { l: "-100", d: -100 },
        { l: "0",    d: 0    },
        { l: "+100", d: 100  },
        { l: "+500", d: 500  }
    ]
    readonly property var speedOpts: [
        { l: "0.85×", v: 0.85 },
        { l: "1.0×",  v: 1.0  },
        { l: "1.15×", v: 1.15 },
        { l: "1.25×", v: 1.25 }
    ]

    visible: mp.settingsOpen || opacity > 0.01
    opacity: mp.settingsOpen ? 1.0 : 0.0
    Behavior on opacity { enabled: drawer.mp.allowAnims; NumberAnimation { duration: drawer.mp.dur(180); easing.type: drawer.mp.easeStd } }

    Rectangle {
        anchors.fill: parent
        radius: drawer.mp.rad14
        color: drawer.mp.cSettingsBg
        border.width: 1
        border.color: drawer.mp.cMangaBorder
    }

    transform: Translate {
        x: drawer.mp.settingsOpen ? 0 : 26
        Behavior on x { enabled: drawer.mp.allowAnims; NumberAnimation { duration: drawer.mp.dur(220); easing.type: drawer.mp.easeEmph; easing.overshoot: drawer.mp.overshoot } }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "PLAYER // SETTINGS"; textFormat: Text.PlainText
                color: drawer.mp.accent
                font.family: drawer.mp.fontMono
                font.pixelSize: drawer.mp.fs11
                font.bold: true
                Layout.fillWidth: true
            }
            Rectangle {
                Layout.preferredHeight: 24; Layout.preferredWidth: sysTxt.implicitWidth + 12; radius: drawer.mp.rad6
                color: sysMa.containsMouse ? drawer.mp.cAccent22 : drawer.mp.cText08
                border.width: 1; border.color: sysMa.containsMouse ? drawer.mp.accent : drawer.mp.cDim25
                Text { id: sysTxt; anchors.centerIn: parent; text: "DEVX UI ↗"; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                MouseArea { id: sysMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.openSystemSettings() }
            }
            Rectangle {
                Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: drawer.mp.rad6
                color: clsMa.containsMouse ? drawer.mp.cDanger : drawer.mp.cText08
                Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "✕"; textFormat: Text.PlainText; color: clsMa.containsMouse ? "#ffffff" : drawer.mp.cText; font.pixelSize: drawer.mp.fs10; font.bold: true }
                MouseArea { id: clsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.settingsOpen = false }
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: sCol.implicitHeight + 12
            boundsBehavior: Flickable.StopAtBounds
            pixelAligned: true
            interactive: contentHeight > height
            clip: true

            ColumnLayout {
                id: sCol
                width: parent.width
                spacing: 10

                // --- 1. STAGE LAYOUT ---
                Text { text: "STAGE LAYOUT"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                GridLayout {
                    Layout.fillWidth: true; columns: 2; columnSpacing: 6; rowSpacing: 5
                    Repeater {
                        model: drawer.stageLayoutOpts
                        delegate: Rectangle {
                            id: layBtn
                            required property string modelData
                            required property int index
                            readonly property bool sel: (index === 0 && !drawer.mp.theaterMode) || (index === 1 && drawer.mp.theaterMode)
                            Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                            color: sel ? drawer.mp.accent : drawer.mp.cSurf75
                            border.width: 1; border.color: sel ? drawer.mp.accent : drawer.mp.cDim24
                            Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: layBtn.modelData; textFormat: Text.PlainText; color: layBtn.sel ? drawer.mp.onAccent : drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: layBtn.sel }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.theaterMode = (layBtn.index === 1); drawer.mp.scheduleSaveState() } }
                        }
                    }
                }

                // --- 2. CAVA PRESET & TUNING ---
                Text { text: "CAVA VISUALIZER"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                Flow {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: drawer.mp.cavaModeNames
                        delegate: Rectangle {
                            id: cvBtn
                            required property string modelData
                            required property int index
                            readonly property bool sel: drawer.mp.cavaMode === index
                            height: 24; width: cvT.implicitWidth + 14; radius: drawer.mp.rad6
                            color: sel ? drawer.mp.accent : drawer.mp.cSurf75
                            border.width: 1; border.color: sel ? drawer.mp.accent : drawer.mp.cDim24
                            Text { id: cvT; anchors.centerIn: parent; text: cvBtn.modelData; textFormat: Text.PlainText; color: cvBtn.sel ? drawer.mp.onAccent : drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: cvBtn.sel }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.cavaMode = cvBtn.index; drawer.mp.triggerSfx("バサッ!", false); drawer.mp.scheduleSaveState() } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "GAIN " + Math.round(drawer.mp.cavaGain * 100) + "%"; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.5; to: 2.2; stepSize: 0.05; value: drawer.mp.cavaGain
                        onMoved: { drawer.mp.cavaGain = value; drawer.mp.scheduleSaveState() }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "BG OP " + Math.round(drawer.mp.cavaBgOpacity * 100) + "%"; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.10; to: 0.65; stepSize: 0.05; value: drawer.mp.cavaBgOpacity
                        onMoved: { drawer.mp.cavaBgOpacity = value; drawer.mp.scheduleSaveState() }
                    }
                }

                // --- 3. LYRICS ANIMATION, SOURCE & OFFSET ---
                Text { text: "LYRICS ENGINE"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                Flow {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: drawer.mp.lyricModeNames
                        delegate: Rectangle {
                            id: lyBtn
                            required property string modelData
                            required property int index
                            readonly property bool sel: drawer.mp.lyricMode === index
                            height: 24; width: lyT.implicitWidth + 14; radius: drawer.mp.rad6
                            color: sel ? drawer.mp.accent : drawer.mp.cSurf75
                            border.width: 1; border.color: sel ? drawer.mp.accent : drawer.mp.cDim24
                            Text { id: lyT; anchors.centerIn: parent; text: lyBtn.modelData; textFormat: Text.PlainText; color: lyBtn.sel ? drawer.mp.onAccent : drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: lyBtn.sel }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.lyricMode = lyBtn.index; drawer.mp.lyricAnimTest(); drawer.mp.triggerSfx("バサッ!", false); drawer.mp.scheduleSaveState() } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "SIZE " + Math.round(drawer.mp.lyricFontScale * 100) + "%"; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; Layout.preferredWidth: 74 }
                    Slider {
                        Layout.fillWidth: true; from: 0.75; to: 1.45; stepSize: 0.05; value: drawer.mp.lyricFontScale
                        onMoved: { drawer.mp.lyricFontScale = value; drawer.mp.scheduleSaveState() }
                    }
                }

                // Source switcher
                Flow {
                    visible: drawer.mp.lyricsAvailableSources && drawer.mp.lyricsAvailableSources.length > 0
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: drawer.mp.lyricsAvailableSources || []
                        delegate: Rectangle {
                            id: srcBtn
                            required property string modelData
                            readonly property bool sel: drawer.mp.lyricsSource === modelData
                            height: 22; width: srcT.implicitWidth + 12; radius: drawer.mp.rad5
                            color: sel ? drawer.mp.cCyan24 : drawer.mp.cSurf70
                            border.width: 1; border.color: sel ? drawer.mp.cCyan : drawer.mp.cDim25
                            Text { id: srcT; anchors.centerIn: parent; text: srcBtn.modelData; textFormat: Text.PlainText; color: srcBtn.sel ? drawer.mp.cCyan : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: srcBtn.sel }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.switchLyricsSource(srcBtn.modelData) }
                        }
                    }
                }

                // Offset & Export .lrc
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Text {
                        text: "OFFSET " + (drawer.mp.lyricsUserOffsetMs >= 0 ? "+" : "") + drawer.mp.lyricsUserOffsetMs + "ms"
                        textFormat: Text.PlainText
                        color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: drawer.offsetOpts
                        delegate: Rectangle {
                            id: offBtn
                            required property var modelData
                            Layout.preferredHeight: 22; Layout.preferredWidth: oT.implicitWidth + 10; radius: drawer.mp.rad5
                            color: drawer.mp.cSurf80; border.width: 1; border.color: drawer.mp.cDim25
                            Text { id: oT; anchors.centerIn: parent; text: offBtn.modelData.l; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs8; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (offBtn.modelData.d === 0) drawer.mp.nudgeOffset(-drawer.mp.lyricsUserOffsetMs)
                                    else drawer.mp.nudgeOffset(offBtn.modelData.d)
                                }
                            }
                        }
                    }
                }

                // Manual Online Lyrics Search (LRCLIB + OVH)
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.cSurf85; border.width: 1; border.color: lyrSearchIn.activeFocus ? drawer.mp.cCyan : drawer.mp.cDim25
                        TextInput {
                            id: lyrSearchIn
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true
                            clip: true
                            color: drawer.mp.cText; selectionColor: drawer.mp.accent
                            font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9
                            onActiveFocusChanged: drawer.mp.typingInSubInput = activeFocus
                            onAccepted: { drawer.mp.searchLyricsOnline(text); focus = false }
                            Text {
                                visible: !lyrSearchIn.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search online lyrics (Artist - Song)..."; textFormat: Text.PlainText
                                color: drawer.mp.cTextDim; opacity: 0.6; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 48; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.cCyan
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "FIND"; textFormat: Text.PlainText; color: "#101114"; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs8; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                            onClicked: { drawer.mp.searchLyricsOnline(lyrSearchIn.text); lyrSearchIn.focus = false }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                    color: expMa.containsMouse ? drawer.mp.cAccent24 : drawer.mp.cSurf78
                    border.width: 1; border.color: expMa.containsMouse ? drawer.mp.accent : drawer.mp.cDim28
                    Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "EXPORT .LRC NEXT TO TRACK"; textFormat: Text.PlainText; color: drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                    MouseArea { id: expMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.exportCurrentLrc() }
                }

                // --- 4. PHONK SPEED & AUDIO FX ---
                Text { text: "PHONK SPEED & DSP"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                GridLayout {
                    Layout.fillWidth: true; columns: 4; columnSpacing: 5
                    Repeater {
                        model: drawer.speedOpts
                        delegate: Rectangle {
                            id: spdBtn
                            required property var modelData
                            readonly property bool sel: Math.abs(drawer.mp.playbackSpeed - modelData.v) < 0.02
                            Layout.fillWidth: true; Layout.preferredHeight: 24; radius: drawer.mp.rad6
                            color: sel ? drawer.mp.cCrimson : drawer.mp.cSurf75
                            border.width: 1; border.color: sel ? drawer.mp.cCrimson : drawer.mp.cDim24
                            Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: spdBtn.modelData.l; textFormat: Text.PlainText; color: spdBtn.sel ? "#ffffff" : drawer.mp.cText; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: spdBtn.sel }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.setSpeed(spdBtn.modelData.v); drawer.mp.triggerSfx("カチッ", false) } }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.pitchLock ? drawer.mp.cAccent22 : drawer.mp.cSurf72
                        border.width: 1; border.color: drawer.mp.pitchLock ? drawer.mp.accent : drawer.mp.cDim25
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "PITCH LOCK: " + (drawer.mp.pitchLock ? "ON" : "OFF"); textFormat: Text.PlainText; color: drawer.mp.pitchLock ? drawer.mp.accent : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.togglePitchLock() }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.reverbOn ? drawer.mp.cCrimson22 : drawer.mp.cSurf72
                        border.width: 1; border.color: drawer.mp.reverbOn ? drawer.mp.cCrimson : drawer.mp.cDim25
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "REVERB: " + (drawer.mp.reverbOn ? "ON" : "OFF"); textFormat: Text.PlainText; color: drawer.mp.reverbOn ? drawer.mp.cCrimson : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.toggleReverb() }
                    }
                }

                // --- 5. FX & BEHAVIOR ---
                Text { text: "EDIT FX & PLAYBACK"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.shakeEnabled ? drawer.mp.cAccent20 : drawer.mp.cSurf72
                        border.width: 1; border.color: drawer.mp.shakeEnabled ? drawer.mp.accent : drawer.mp.cDim25
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "SHAKE: " + (drawer.mp.shakeEnabled ? "ON" : "OFF"); textFormat: Text.PlainText; color: drawer.mp.shakeEnabled ? drawer.mp.accent : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.shakeEnabled = !drawer.mp.shakeEnabled; drawer.mp.scheduleSaveState() } }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: !drawer.mp.safeImpactFlash ? drawer.mp.cCrimson20 : drawer.mp.cSurf72
                        border.width: 1; border.color: !drawer.mp.safeImpactFlash ? drawer.mp.cCrimson : drawer.mp.cDim25
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: drawer.mp.safeImpactFlash ? "SAFE FLASH" : "FULL FLASH"; textFormat: Text.PlainText; color: !drawer.mp.safeImpactFlash ? drawer.mp.cCrimson : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.safeImpactFlash = !drawer.mp.safeImpactFlash; drawer.mp.scheduleSaveState() } }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                    color: drawer.mp.stopAudioOnClose ? drawer.mp.cDanger20 : drawer.mp.cSurf72
                    border.width: 1; border.color: drawer.mp.stopAudioOnClose ? drawer.mp.cDanger : drawer.mp.cDim25
                    Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "STOP AUDIO ON CLOSE: " + (drawer.mp.stopAudioOnClose ? "ON" : "BG PLAY"); textFormat: Text.PlainText; color: drawer.mp.stopAudioOnClose ? drawer.mp.cDanger : drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true }
                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { drawer.mp.stopAudioOnClose = !drawer.mp.stopAudioOnClose; drawer.mp.scheduleSaveState() } }
                }

                // --- 6. LIBRARY FOLDERS ---
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "MUSIC FOLDERS"; textFormat: Text.PlainText; color: drawer.mp.cTextDim; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; font.bold: true; Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredHeight: 20; Layout.preferredWidth: rscT.implicitWidth + 12; radius: drawer.mp.rad5
                        color: drawer.mp.cAccent20; border.width: 1; border.color: drawer.mp.accent
                        Text { id: rscT; anchors.centerIn: parent; text: "RESCAN"; textFormat: Text.PlainText; color: drawer.mp.accent; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs8; font.bold: true }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.rescanLibrary() }
                    }
                }

                Repeater {
                    model: drawer.mp.musicDirs || []
                    delegate: RowLayout {
                        id: dirRow
                        required property string modelData
                        Layout.fillWidth: true; spacing: 6
                        Text {
                            Layout.fillWidth: true; text: dirRow.modelData; textFormat: Text.PlainText; color: drawer.mp.cText
                            font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9; elide: Text.ElideMiddle
                        }
                        Rectangle {
                            visible: (drawer.mp.musicDirs || []).length > 1
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 4; color: drawer.mp.cDanger22
                            Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "✕"; textFormat: Text.PlainText; color: drawer.mp.cDanger; font.pixelSize: 9; font.bold: true }
                            MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawer.mp.removeMusicDir(dirRow.modelData) }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.cSurf85; border.width: 1; border.color: dirInput.activeFocus ? drawer.mp.accent : drawer.mp.cDim25
                        TextInput {
                            id: dirInput
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true
                            clip: true
                            color: drawer.mp.cText; selectionColor: drawer.mp.accent
                            font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9
                            onActiveFocusChanged: drawer.mp.typingInSubInput = activeFocus
                            onAccepted: {
                                if (text.trim() !== "") { drawer.mp.addMusicDir(text.trim()); text = "" }
                            }
                            Text {
                                visible: !dirInput.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: "~/Downloads/Phonk ..."; textFormat: Text.PlainText
                                color: drawer.mp.cTextDim; opacity: 0.6; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs9
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 40; Layout.preferredHeight: 26; radius: drawer.mp.rad6
                        color: drawer.mp.accent
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "+ADD"; textFormat: Text.PlainText; color: drawer.mp.onAccent; font.family: drawer.mp.fontMono; font.pixelSize: drawer.mp.fs8; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                            onClicked: if (dirInput.text.trim() !== "") { drawer.mp.addMusicDir(dirInput.text.trim()); dirInput.text = "" }
                        }
                    }
                }
            }
        }
    }
}
