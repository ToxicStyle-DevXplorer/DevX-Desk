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
    readonly property var root: host
    property var inlinePlayerRef: null
    readonly property var inlinePlayer: inlinePlayerRef
    property alias inlineVideoOut: inlineVideoOut
                                width: parent.width
                                spacing: 9
                                readonly property bool external: !root.inlineHasMedia && root.mpvState.running
                                readonly property real durationMs: external ? root.mpvState.dur * 1000 : inlinePlayer.duration
                                readonly property real elapsed: external ? root.mpvState.pos * 1000 : inlinePlayer.position
                                readonly property real speed: external ? root.mpvState.speed : inlinePlayer.playbackRate
                                DenpaTxt {
                    rootRef: root
                                    text: root.isAnime ? "SHIBUYA   //   ON AIR" : "PREVIEW   /   16:9"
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
                                        visible: !root.inlineHasMedia
                                        source: root.selectedVideo?.thumbnail || ""
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                    }
                                    VideoOutput {
                                        id: inlineVideoOut
                                        anchors.fill: parent
                                        visible: root.inlineHasMedia
                                        fillMode: VideoOutput.PreserveAspectFit
                                    }
                                    DenpaTxt {
                    rootRef: root
                                        anchors.centerIn: parent
                                        text: root.isResolvingStream ? "Resolving…" : root.selectedVideo ? "" : "DENPA"
                                        color: "white"
                                        font.bold: true
                                    }
                                    TapHandler {
                                        onTapped: root.togglePlayback()
                                    }
                                }
                                DenpaTxt {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: root.selectedVideo?.title || "Select a card"
                                    font.bold: true
                                    font.pixelSize: root.fs(16)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                }
                                DenpaTxt {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: root.selectedVideo?.channel || ""
                                    opacity: 0.65
                                }
                                ComboBox {
                                    visible: root.isAnime && count > 0
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    model: root.episodes.map(e => e.title)
                                    currentIndex: root.episodeIndex
                                    onActivated: i => {
                                        root.episodeIndex = i;
                                        inlinePlayer.stop();
                                        root.streamToken++;
                                        root.isResolvingStream = false;
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        Layout.fillWidth: true
                                        label: "WATCH HERE"
                                        paint: root.isAnime ? "#ff4d6d" : "#34a853"
                                        strong: true
                                        onClicked: root.playInline(root.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "MPV"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "normal")
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "PiP"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "pip")
                                    }
                                }
                                RowLayout {
                                    visible: root.isAnime
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        label: "SKIP OP +85s"
                                        Layout.fillWidth: true
                                        enabled: root.inlineHasMedia || root.mpvState.running
                                        onClicked: root.seek(85)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.dubbed ? "DUB" : "SUB"
                                        onClicked: {
                                            root.dubbed = !root.dubbed;
                                            if (root.inlineHasMedia) {
                                                const ep = root.episodes[root.episodeIndex];
                                                if (ep && (ep.dub || ep.sub))
                                                    root.playInline(root.selectedVideo);
                                                else {
                                                    if (inlinePlayer.audioTracks.length > 1)
                                                        inlinePlayer.activeAudioTrack = root.dubbed ? 1 : 0;
                                                    else if (root.dubbed)
                                                        root.errorText = "No secondary audio track";
                                                    if (inlinePlayer.subtitleTracks.length)
                                                        inlinePlayer.activeSubtitleTrack = root.dubbed ? -1 : 0;
                                                }
                                            } else if (root.mpvState.running)
                                                root.playExternalMpv(root.selectedVideo, "normal");
                                        }
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "Anime4K"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "anime4k")
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        label: "Audio"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "audio")
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.isDownloading ? "…" : "MP4"
                                        enabled: !root.isDownloading && !root.selectedVideo?.isLocal
                                        onClicked: root.downloadVideo(root.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.qualityPreset
                                        onClicked: root.qualityPreset = root.qualityPreset === "1080p" ? "720p" : root.qualityPreset === "720p" ? "best" : "1080p"
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "Web"
                                        Layout.fillWidth: true
                                        onClicked: root.openInBrowser(root.selectedVideo)
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.inlineHasMedia || root.mpvState.running
                                    DenpaTxt {
                    rootRef: root
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: (playerCtrlCard.external ? "MPV   " : "QML   ") + root.fmtMs(playerCtrlCard.elapsed) + " / " + root.fmtMs(playerCtrlCard.durationMs) + "  •  " + (playerCtrlCard.external ? root.mpvState.title : root.inlineTitle)
                                        font.pixelSize: 11
                                    }
                                    Rectangle {
                                        id: track
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 12
                                        radius: 5
                                        color: Qt.alpha(root.fg, 0.12)
                                        Rectangle {
                                            height: parent.height
                                            radius: 4
                                            width: playerCtrlCard.durationMs ? parent.width * Math.min(1, playerCtrlCard.elapsed / playerCtrlCard.durationMs) : 0
                                            color: root.isAnime ? "#ffb703" : "#ea4335"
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
                                                x: parent.width - 6
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: m => {
                                                const t = m.x / width * playerCtrlCard.durationMs;
                                                if (playerCtrlCard.external)
                                                    root.sendMpv("seek-abs", t / 1000);
                                                else
                                                    inlinePlayer.position = t;
                                            }
                                        }
                                    }
                                    RowLayout {
                                        DenpaChip {
                    rootRef: root
                                            label: "−10"
                                            onClicked: root.seek(-10)
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: (playerCtrlCard.external ? root.mpvState.paused : inlinePlayer.playbackState !== MediaPlayer.PlayingState) ? "▶" : "Ⅱ"
                                            onClicked: root.togglePlayback()
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: "+10"
                                            onClicked: root.seek(10)
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: playerCtrlCard.speed.toFixed(1) + "×"
                                            onClicked: {
                                                const v = playerCtrlCard.speed >= 2 ? 1 : playerCtrlCard.speed + 0.5;
                                                if (playerCtrlCard.external)
                                                    root.sendMpv("speed", v);
                                                else
                                                    inlinePlayer.playbackRate = v;
                                            }
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: "Stop"
                                            onClicked: {
                                                inlinePlayer.stop();
                                                if (root.mpvState.running)
                                                    root.sendMpv("quit", "");
                                            }
                                        }
                                    }
                                }
                            }

