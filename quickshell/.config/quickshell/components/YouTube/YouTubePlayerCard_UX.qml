// =========================================================================
// [UX] DEVX YOUTUBE — INLINE VIDEO PLAYER, SCRUBBER & CONTROLS
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                            ColumnLayout {
                                id: playerCtrlCard
    required property var host
    property var inlinePlayerRef: null
    property alias inlineVideoOut: inlineVideoOut
                                width: parent.width
                                spacing: 9
                                readonly property bool external: !host.inlineHasMedia && host.mpvState.running
                                readonly property real durationMs: external ? host.mpvState.dur * 1000 : inlinePlayerRef.duration
                                readonly property real elapsed: external ? host.mpvState.pos * 1000 : inlinePlayerRef.position
                                readonly property real speed: external ? host.mpvState.speed : inlinePlayerRef.playbackRate
                                property bool muted: false
                                property real savedVol: 1.0
                                property bool scrubbing: false
                                property real scrubRatio: 0.0
                                DenpaTxt {
                    rootRef: host
                                    text: host.isAnime ? "SHIBUYA   //   ON AIR" : "PREVIEW   /   16:9"
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: width * 9 / 16
                                    color: "#09090b"
                                    radius: 6
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        visible: !host.inlineHasMedia
                                        source: host.selectedVideo?.thumbnail || ""
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                    }
                                    VideoOutput {
                                        id: inlineVideoOut
                                        anchors.fill: parent
                                        visible: host.inlineHasMedia
                                        fillMode: VideoOutput.PreserveAspectFit
                                    }
                                    DenpaTxt {
                    rootRef: host
                                        anchors.centerIn: parent
                                        text: host.isResolvingStream ? "Resolving…" : host.selectedVideo ? "" : "DENPA"
                                        color: "white"
                                        font.bold: true
                                    }
                                    TapHandler {
                                        onTapped: host.togglePlayback()
                                    }
                                }
                                DenpaTxt {
                    rootRef: host
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: host.selectedVideo?.title || "Select a card"
                                    font.bold: true
                                    font.pixelSize: host.fs(16)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                }
                                DenpaTxt {
                    rootRef: host
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: host.selectedVideo?.channel || ""
                                    opacity: 0.65
                                }
                                ComboBox {
                                    id: epCombo
                                    visible: host.isAnime && count > 0
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    model: host.episodes.map(e => e.title)
                                    currentIndex: host.episodeIndex
                                    onActivated: i => {
                                        host.episodeIndex = i;
                                        inlinePlayerRef.stop();
                                        host.streamToken++;
                                        host.isResolvingStream = false;
                                        const ep = host.episodes[i];
                                        host.inlineTitle = (host.selectedVideo?.title || "") + (ep?.title ? (" — " + ep.title) : "");
                                    }
                                    contentItem: Text {
                                        leftPadding: 8
                                        rightPadding: 22
                                        text: epCombo.displayText
                                        color: host.fg
                                        font.pixelSize: 12
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                    }
                                    background: Rectangle {
                                        radius: 6
                                        color: Qt.alpha(host.fg, 0.08)
                                        border.width: 1
                                        border.color: epCombo.activeFocus ? host.pop : Qt.alpha(host.fg, 0.16)
                                    }
                                    popup: Popup {
                                        y: epCombo.height + 2
                                        width: epCombo.width
                                        implicitHeight: Math.min(240, contentItem.implicitHeight + 8)
                                        padding: 4
                                        background: Rectangle {
                                            radius: 6
                                            color: host.cBgCard
                                            border.width: 1
                                            border.color: Qt.alpha(host.pop, 0.45)
                                        }
                                        contentItem: ListView {
                                            clip: true
                                            implicitHeight: contentHeight
                                            model: epCombo.popup.visible ? epCombo.delegateModel : null
                                            ScrollBar.vertical: ScrollBar {}
                                        }
                                    }
                                    delegate: ItemDelegate {
                                        required property var modelData
                                        required property int index
                                        width: epCombo.width - 8
                                        highlighted: epCombo.highlightedIndex === index
                                        contentItem: Text {
                                            text: modelData
                                            color: highlighted ? host.onColor(host.pop) : host.fg
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                        background: Rectangle {
                                            radius: 4
                                            color: highlighted ? host.pop : "transparent"
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: host
                                        Layout.fillWidth: true
                                        label: "WATCH HERE"
                                        paint: host.isAnime ? "#ff4d6d" : "#34a853"
                                        strong: true
                                        onClicked: host.playInline(host.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: "MPV"
                                        onClicked: host.playExternalMpv(host.selectedVideo, "normal")
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: "PiP"
                                        onClicked: host.playExternalMpv(host.selectedVideo, "pip")
                                    }
                                }
                                RowLayout {
                                    visible: host.isAnime
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: host
                                        label: "SKIP OP +85s"
                                        Layout.fillWidth: true
                                        enabled: host.inlineHasMedia || host.mpvState.running
                                        onClicked: host.seek(85)
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: host.dubbed ? "DUB" : "SUB"
                                        onClicked: {
                                            host.dubbed = !host.dubbed;
                                            if (host.inlineHasMedia) {
                                                const ep = host.episodes[host.episodeIndex];
                                                if (ep && (ep.dub || ep.sub))
                                                    host.playInline(host.selectedVideo);
                                                else {
                                                    if (inlinePlayerRef.audioTracks.length > 1)
                                                        inlinePlayerRef.activeAudioTrack = host.dubbed ? 1 : 0;
                                                    else if (host.dubbed)
                                                        host.errorText = "No secondary audio track";
                                                    if (inlinePlayerRef.subtitleTracks.length)
                                                        inlinePlayerRef.activeSubtitleTrack = host.dubbed ? -1 : 0;
                                                }
                                            } else if (host.mpvState.running)
                                                host.playExternalMpv(host.selectedVideo, "normal");
                                        }
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: "Anime4K"
                                        onClicked: host.playExternalMpv(host.selectedVideo, "anime4k")
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: host.autoNextEpisode ? "Auto ✓" : "Auto"
                                        paint: host.autoNextEpisode ? Qt.alpha(host.pop, 0.42) : Qt.alpha(host.fg, 0.075)
                                        onClicked: {
                                            host.autoNextEpisode = !host.autoNextEpisode;
                                            host.saveDenpaState();
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: host
                                        label: "Audio"
                                        onClicked: host.playExternalMpv(host.selectedVideo, "audio")
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: host.isDownloading ? "…" : "MP4"
                                        enabled: !host.isDownloading && !host.selectedVideo?.isLocal
                                        onClicked: host.downloadVideo(host.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: host.qualityPreset
                                        onClicked: host.qualityPreset = host.qualityPreset === "1080p" ? "720p" : host.qualityPreset === "720p" ? "best" : "1080p"
                                    }
                                    DenpaChip {
                    rootRef: host
                                        label: "Web"
                                        Layout.fillWidth: true
                                        onClicked: host.openInBrowser(host.selectedVideo)
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: host.inlineHasMedia || host.mpvState.running
                                    DenpaTxt {
                    rootRef: host
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: (playerCtrlCard.external ? "MPV   " : "QML   ") + host.fmtMs(playerCtrlCard.elapsed) + " / " + host.fmtMs(playerCtrlCard.durationMs) + "  •  " + (playerCtrlCard.external ? host.mpvState.title : host.inlineTitle)
                                        font.pixelSize: 11
                                    }
                                    Rectangle {
                                        id: track
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 12
                                        radius: 5
                                        color: Qt.alpha(host.fg, 0.12)
                                        Rectangle {
                                            height: parent.height
                                            radius: 4
                                            width: playerCtrlCard.scrubbing
                                                   ? (parent.width * playerCtrlCard.scrubRatio)
                                                   : (playerCtrlCard.durationMs ? parent.width * Math.min(1, playerCtrlCard.elapsed / playerCtrlCard.durationMs) : 0)
                                            color: host.isAnime ? "#ffb703" : "#ea4335"
                                            Rectangle {
                                                width: parent.width
                                                height: 2
                                                y: 7
                                                color: "#50ffffff"
                                            }
                                            Rectangle {
                                                width: 12
                                                height: 12
                                                radius: 6
                                                color: "#ffd60a"
                                                x: Math.max(0, parent.width - 6)
                                            }
                                        }
                                        Rectangle {
                                            visible: trackMouse.containsMouse && playerCtrlCard.durationMs > 0
                                            y: -24
                                            x: Math.max(0, Math.min(parent.width - width, trackMouse.mouseX - width / 2))
                                            width: hoverTimeLbl.implicitWidth + 10
                                            height: 18
                                            radius: 4
                                            color: "#090a0e"
                                            border.width: 1
                                            border.color: host.pop
                                            z: 20
                                            Text {
                                                id: hoverTimeLbl
                                                anchors.centerIn: parent
                                                color: "white"
                                                font.pixelSize: 10
                                                font.bold: true
                                                text: host.fmtMs(Math.max(0, Math.min(1, trackMouse.mouseX / Math.max(1, track.width))) * playerCtrlCard.durationMs)
                                            }
                                        }
                                        MouseArea {
                                            id: trackMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            function ratioAt(mx) {
                                                return Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                            }
                                            function commitSeek(r) {
                                                if (!playerCtrlCard.durationMs)
                                                    return;
                                                const t = r * playerCtrlCard.durationMs;
                                                if (playerCtrlCard.external)
                                                    host.sendMpv("seek-abs", t / 1000);
                                                else
                                                    inlinePlayerRef.position = t;
                                            }
                                            onPressed: m => {
                                                playerCtrlCard.scrubbing = true;
                                                playerCtrlCard.scrubRatio = ratioAt(m.x);
                                                commitSeek(playerCtrlCard.scrubRatio);
                                            }
                                            onPositionChanged: m => {
                                                if (pressed) {
                                                    playerCtrlCard.scrubRatio = ratioAt(m.x);
                                                    commitSeek(playerCtrlCard.scrubRatio);
                                                }
                                            }
                                            onReleased: m => {
                                                if (playerCtrlCard.scrubbing) {
                                                    commitSeek(ratioAt(m.x));
                                                    playerCtrlCard.scrubbing = false;
                                                }
                                            }
                                        }
                                    }
                                    // Громкость + Mute (QML AudioOutput + MPV)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        DenpaKey {
                                            fgColor: host.fg
                                            text: (playerCtrlCard.muted || host.inlineVolume <= 0.01) ? "🔇" : "🔊"
                                            onClicked: {
                                                if (!playerCtrlCard.muted && host.inlineVolume > 0.01) {
                                                    playerCtrlCard.savedVol = host.inlineVolume;
                                                    playerCtrlCard.muted = true;
                                                    host.inlineVolume = 0;
                                                } else {
                                                    playerCtrlCard.muted = false;
                                                    host.inlineVolume = Math.max(0.2, playerCtrlCard.savedVol);
                                                }
                                                if (playerCtrlCard.external)
                                                    host.sendMpv("volume", Math.round(host.inlineVolume * 100));
                                            }
                                        }
                                        Slider {
                                            id: volSlider
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 1
                                            stepSize: 0.05
                                            value: host.inlineVolume
                                            onMoved: {
                                                playerCtrlCard.muted = value <= 0.01;
                                                host.inlineVolume = value;
                                                if (playerCtrlCard.external)
                                                    host.sendMpv("volume", Math.round(value * 100));
                                            }
                                        }
                                        DenpaTxt {
                                            rootRef: host
                                            font.pixelSize: 10
                                            text: Math.round(host.inlineVolume * 100) + "%"
                                        }
                                    }
                                    RowLayout {
                                        DenpaChip {
                    rootRef: host
                                            label: "−10"
                                            onClicked: host.seek(-10)
                                        }
                                        DenpaChip {
                    rootRef: host
                                            label: (playerCtrlCard.external ? host.mpvState.paused : inlinePlayerRef.playbackState !== MediaPlayer.PlayingState) ? "▶" : "Ⅱ"
                                            onClicked: host.togglePlayback()
                                        }
                                        DenpaChip {
                    rootRef: host
                                            label: "+10"
                                            onClicked: host.seek(10)
                                        }
                                        DenpaChip {
                    rootRef: host
                                            label: playerCtrlCard.speed.toFixed(1) + "×"
                                            onClicked: {
                                                const v = playerCtrlCard.speed >= 2 ? 1 : playerCtrlCard.speed + 0.5;
                                                if (playerCtrlCard.external)
                                                    host.sendMpv("speed", v);
                                                else
                                                    inlinePlayerRef.playbackRate = v;
                                            }
                                        }
                                        DenpaChip {
                    rootRef: host
                                            label: "Stop"
                                            onClicked: {
                                                inlinePlayerRef.stop();
                                                if (host.mpvState.running)
                                                    host.sendMpv("quit", "");
                                            }
                                        }
                                    }
                                }
                            }

