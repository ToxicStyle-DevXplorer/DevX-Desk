pragma ComponentBehavior: Bound
// =========================================================================
// [UI] DEVX MUSIC PLAYER — FLOATING BOTTOM TRANSPORT & WAVEFORM DOCK
// Visual dock: timecodes, 160-bar waveform scrubber, static transport & throttled volume
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: dock
    required property var mp

    readonly property var transportBtns: [
        { id: "shuf", w: 34, primary: false },
        { id: "prev", w: 38, primary: false },
        { id: "play", w: 54, primary: true  },
        { id: "next", w: 38, primary: false },
        { id: "loop", w: 34, primary: false }
    ]

    property real _pendingVol: -1
    Timer {
        id: volThrottle
        interval: 30
        repeat: false
        onTriggered: {
            if (dock._pendingVol >= 0) {
                const v = dock._pendingVol
                dock._pendingVol = -1
                dock.mp.setVolume(v)
            }
        }
    }

    radius: mp.rad24
    color: mp.cDockBg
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
                text: dock.mp.formatTimeDetailed(dock.mp.positionMs)
                textFormat: Text.PlainText
                color: dock.mp.cText
                font.family: dock.mp.fontMono; font.pixelSize: dock.mp.fs11; font.bold: true
                font.features: ({ "tnum": 1 })
                Layout.preferredWidth: 64
            }

            MusicWaveform_UX {
                Layout.fillWidth: true
                Layout.fillHeight: true
                mp: dock.mp
            }

            Text {
                text: dock.mp.formatTimeDetailed(dock.mp.durationMs)
                textFormat: Text.PlainText
                color: dock.mp.cTextDim
                font.family: dock.mp.fontMono; font.pixelSize: dock.mp.fs11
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
                Layout.preferredHeight: 28
                Layout.preferredWidth: qTxt.implicitWidth + 18
                radius: dock.mp.rad8
                color: qMa.containsMouse ? dock.mp.cAccent16 : dock.mp.cElevated
                border.width: 1; border.color: dock.mp.upNextQueue.length > 0 ? dock.mp.accent : dock.mp.cMangaBorder
                Text {
                    id: qTxt; anchors.centerIn: parent
                    text: dock.mp.upNextQueue.length > 0 ? ("UP NEXT · " + dock.mp.upNextQueue.length) : ("QUEUE · " + dock.mp.filteredTracks.length)
                    textFormat: Text.PlainText
                    color: dock.mp.upNextQueue.length > 0 ? dock.mp.accent : dock.mp.cTextDim
                    font.family: dock.mp.fontMono; font.pixelSize: dock.mp.fs9; font.bold: true
                }
                MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dock.mp.libraryOpen = !dock.mp.libraryOpen }
            }

            Item { Layout.fillWidth: true }

            // Center: Static Transport Controls (zero delegate recreation on Space/Shuffle/Loop!)
            Row {
                spacing: 14
                Repeater {
                    model: dock.transportBtns
                    delegate: Rectangle {
                        id: tBtn
                        required property var modelData
                        readonly property string bid: modelData.id
                        readonly property bool isPrimary: modelData.primary
                        readonly property bool isActive: (bid === "shuf" && dock.mp.shuffle)
                                                      || (bid === "play" && dock.mp.playing)
                                                      || (bid === "loop" && dock.mp.loopMode !== "off")
                        readonly property string lbl: {
                            if (bid === "shuf") return "\uf074"
                            if (bid === "prev") return "\uf048"
                            if (bid === "play") return dock.mp.playing ? "❚❚" : "▶"
                            if (bid === "next") return "\uf051"
                            return dock.mp.loopMode === "one" ? "1" : "\uf01e"
                        }

                        width: modelData.w; height: 34; radius: isPrimary ? dock.mp.rad12 : dock.mp.rad10
                        color: isPrimary
                               ? dock.mp.accent
                               : (isActive
                                  ? dock.mp.cAccent20
                                  : (tMa.containsMouse ? dock.mp.cText10 : dock.mp.cElevated))
                        border.width: isPrimary ? 0 : 1
                        border.color: isActive ? dock.mp.accent : dock.mp.cMangaBorder
                        scale: tMa.pressed ? 0.90 : (dock.mp.hoverFx && tMa.containsMouse ? 1.07 : 1.0)
                        Behavior on scale { enabled: dock.mp.fxHeavy; NumberAnimation { duration: dock.mp.dur(120); easing.type: Easing.OutBack } }

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: tBtn.lbl
                            textFormat: Text.PlainText
                            color: tBtn.isPrimary ? dock.mp.onAccent : (tBtn.isActive ? dock.mp.accent : dock.mp.cText)
                            font.family: dock.mp.fontMono
                            font.pixelSize: tBtn.isPrimary ? 15 : 13
                            font.bold: tBtn.isPrimary || tBtn.isActive
                        }

                        MouseArea {
                            id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (tBtn.bid === "play") dock.mp.playPause()
                                else if (tBtn.bid === "prev") dock.mp.prevTrack()
                                else if (tBtn.bid === "next") dock.mp.nextTrack()
                                else if (tBtn.bid === "shuf") { dock.mp.shuffle = !dock.mp.shuffle; dock.mp.scheduleSaveState() }
                                else if (tBtn.bid === "loop") { dock.mp.loopMode = dock.mp.loopMode === "off" ? "all" : (dock.mp.loopMode === "all" ? "one" : "off"); dock.mp.scheduleSaveState() }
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
                    id: favBtn
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    readonly property bool isFavNow: dock.mp.isFavorite(dock.mp.currentTrackPath)

                    // Lazy 4-diamond burst particles (0 nodes at rest, GPU Translate)
                    Loader {
                        anchors.fill: parent
                        active: dock.mp.fxHeavy && dock.mp.favBurstProg > 0.01 && dock.mp.favBurstProg < 0.99
                        sourceComponent: Component {
                            Item {
                                Repeater {
                                    model: 4
                                    Rectangle {
                                        id: favSpark
                                        required property int index
                                        readonly property real ang: (index * Math.PI * 0.5) + Math.PI * 0.25
                                        x: 12; y: 12; width: 5; height: 5; rotation: 45; color: dock.mp.cCrimson
                                        opacity: 1.0 - dock.mp.favBurstProg
                                        transform: Translate {
                                            x: Math.cos(favSpark.ang) * 16 * dock.mp.favBurstProg
                                            y: Math.sin(favSpark.ang) * 16 * dock.mp.favBurstProg
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "♥"; textFormat: Text.PlainText
                        color: favBtn.isFavNow ? dock.mp.cCrimson : dock.mp.cTextDim; font.pixelSize: 15
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: dock.mp.toggleFavorite(dock.mp.currentTrack) }
                }

                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: spdT.implicitWidth + 14
                    radius: dock.mp.rad8
                    color: Math.abs(dock.mp.playbackSpeed - 1.0) > 0.02 ? dock.mp.cAccent20 : dock.mp.cElevated
                    border.width: 1; border.color: Math.abs(dock.mp.playbackSpeed - 1.0) > 0.02 ? dock.mp.accent : dock.mp.cMangaBorder
                    Text {
                        id: spdT; anchors.centerIn: parent
                        text: dock.mp.playbackSpeed.toFixed(2).replace(/0$/, "") + "×"; textFormat: Text.PlainText
                        color: dock.mp.cText; font.family: dock.mp.fontMono; font.pixelSize: dock.mp.fs9; font.bold: true
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: dock.mp.cycleSpeed() }
                }

                Text {
                    text: dock.mp.muted ? "\uf6a9" : "\uf028"; textFormat: Text.PlainText
                    color: dock.mp.muted ? dock.mp.cDanger : dock.mp.cTextDim
                    font.family: dock.mp.fontMono; font.pixelSize: 13
                    MouseArea { anchors.fill: parent; anchors.margins: -6; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: dock.mp.toggleMute() }
                }

                Item {
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 28

                    Slider {
                        id: volSlider
                        anchors.fill: parent
                        from: 0; to: 120; stepSize: 2; value: dock.mp.volume
                        onMoved: {
                            dock._pendingVol = value
                            if (!volThrottle.running) volThrottle.start()
                        }
                        onPressedChanged: {
                            if (!pressed && dock._pendingVol >= 0) {
                                volThrottle.stop()
                                const v = dock._pendingVol
                                dock._pendingVol = -1
                                dock.mp.setVolume(v)
                            }
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (ev) => {
                            const step = ev.angleDelta.y > 0 ? 5 : -5
                            dock.mp.setVolume(Math.max(0, Math.min(120, dock.mp.volume + step)))
                            ev.accepted = true
                        }
                    }
                }
            }
        }
    }
}
