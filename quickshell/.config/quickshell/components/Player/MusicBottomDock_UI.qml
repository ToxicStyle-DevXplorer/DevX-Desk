// =========================================================================
// [UI] DEVX MUSIC PLAYER — FLOATING BOTTOM TRANSPORT & WAVEFORM DOCK
// Visual dock: timecodes, 160-bar waveform scrubber, transport & volume
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: dock
    required property var mp

    radius: mp.r(24)
    color: mp.glass(mp.cSurface, mp.isDark ? 0.78 : 0.88)
    border.width: 1
    border.color: mp.cMangaBorder

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 8

        // Tier 1: Timecodes + 160-bar Interactive Waveform Scrubber
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            spacing: 14

            Text {
                text: mp.formatTimeDetailed(mp.positionMs)
                color: mp.cText
                font.family: mp.fontMono; font.pixelSize: mp.fs(11); font.bold: true
                font.features: ({ "tnum": 1 })
                Layout.preferredWidth: 64
            }

            MusicWaveform_UX {
                Layout.fillWidth: true
                Layout.fillHeight: true
                mp: dock.mp
            }

            Text {
                text: mp.formatTimeDetailed(mp.durationMs)
                color: mp.cTextDim
                font.family: mp.fontMono; font.pixelSize: mp.fs(11)
                font.features: ({ "tnum": 1 })
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 64
            }
        }

        // Tier 2: Minimalist Transport & Right Utilities
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 12

            // Left: subtle queue badge (opens library drawer)
            Rectangle {
                height: 28; width: qTxt.implicitWidth + 18; radius: mp.r(14)
                color: qMa.containsMouse ? mp.glass(mp.accent, 0.16) : "transparent"
                border.width: 1; border.color: mp.upNextQueue.length > 0 ? mp.accent : mp.cMangaBorder
                Text {
                    id: qTxt; anchors.centerIn: parent
                    text: mp.upNextQueue.length > 0 ? ("UP NEXT · " + mp.upNextQueue.length) : ("QUEUE · " + mp.filteredTracks.length)
                    color: mp.upNextQueue.length > 0 ? mp.accent : mp.cTextDim
                    font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true
                }
                MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mp.libraryOpen = !mp.libraryOpen }
            }

            Item { Layout.fillWidth: true }

            // Center: Minimalist Transport Controls
            Row {
                spacing: 14
                Repeater {
                    model: [
                        { id: "shuf", lbl: "\uf074", w: 34, primary: false, active: mp.shuffle },
                        { id: "prev", lbl: "\uf048", w: 38, primary: false, active: false },
                        { id: "play", lbl: mp.playing ? "❚❚" : "▶", w: 54, primary: true, active: mp.playing },
                        { id: "next", lbl: "\uf051", w: 38, primary: false, active: false },
                        { id: "loop", lbl: mp.loopMode === "one" ? "1" : "\uf01e", w: 34, primary: false, active: mp.loopMode !== "off" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: modelData.w; height: 34; radius: 17
                        color: modelData.primary
                               ? mp.accent
                               : (modelData.active
                                  ? mp.glass(mp.accent, 0.20)
                                  : (tMa.containsMouse ? mp.glass(mp.cText, 0.08) : "transparent"))
                        border.width: modelData.primary ? 0 : (modelData.active ? 1 : 0)
                        border.color: mp.accent
                        scale: tMa.pressed ? 0.90 : (mp.hoverFx && tMa.containsMouse ? 1.07 : 1.0)
                        Behavior on scale { enabled: mp.fxHeavy; NumberAnimation { duration: mp.dur(120); easing.type: Easing.OutBack } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.lbl
                            color: modelData.primary ? mp.onAccent : (modelData.active ? mp.accent : mp.cText)
                            font.family: mp.fontMono
                            font.pixelSize: modelData.primary ? 15 : 13
                            font.bold: modelData.primary || modelData.active
                        }

                        MouseArea {
                            id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "play") dock.mp.playPause()
                                else if (modelData.id === "prev") dock.mp.prevTrack()
                                else if (modelData.id === "next") dock.mp.nextTrack()
                                else if (modelData.id === "shuf") { dock.mp.shuffle = !dock.mp.shuffle; dock.mp.scheduleSaveState() }
                                else if (modelData.id === "loop") { dock.mp.loopMode = dock.mp.loopMode === "off" ? "all" : (dock.mp.loopMode === "all" ? "one" : "off"); dock.mp.scheduleSaveState() }
                            }
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Right: FAV + SPEED + MUTE + Volume
            RowLayout {
                spacing: 10

                Item {
                    width: 30; height: 30
                    readonly property bool isFavNow: mp.isFavorite(mp.currentTrackPath)
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            visible: mp.fxHeavy && mp.favBurstProg > 0.01 && mp.favBurstProg < 0.99
                            width: 5; height: 5; rotation: 45; color: mp.cCrimson
                            readonly property real ang: (index * Math.PI * 0.5) + Math.PI * 0.25
                            x: 12 + Math.cos(ang) * 16 * mp.favBurstProg
                            y: 12 + Math.sin(ang) * 16 * mp.favBurstProg
                            opacity: 1.0 - mp.favBurstProg
                        }
                    }
                    Text {
                        anchors.centerIn: parent; text: "♥"
                        color: parent.isFavNow ? mp.cCrimson : mp.cTextDim; font.pixelSize: 15
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.toggleFavorite(mp.currentTrack) }
                }

                Rectangle {
                    height: 26; width: spdT.implicitWidth + 14; radius: 13
                    color: Math.abs(mp.playbackSpeed - 1.0) > 0.02 ? mp.glass(mp.accent, 0.20) : "transparent"
                    border.width: 1; border.color: Math.abs(mp.playbackSpeed - 1.0) > 0.02 ? mp.accent : mp.cMangaBorder
                    Text { id: spdT; anchors.centerIn: parent; text: mp.playbackSpeed.toFixed(2).replace(/0$/, "") + "×"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.cycleSpeed() }
                }

                Text {
                    text: mp.muted ? "\uf6a9" : "\uf028"
                    color: mp.muted ? mp.cDanger : mp.cTextDim
                    font.family: mp.fontMono; font.pixelSize: 13
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: mp.toggleMute() }
                }

                Slider {
                    Layout.preferredWidth: 92
                    from: 0; to: 120; stepSize: 2; value: mp.volume
                    onMoved: mp.setVolume(value)
                }
            }
        }
    }
}
