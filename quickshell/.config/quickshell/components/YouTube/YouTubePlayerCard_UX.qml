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
                                            width: playerCtrlCard.durationMs ? parent.width * Math.min(1, playerCtrlCard.elapsed / playerCtrlCard.durationMs) : 0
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
                                                x: parent.width - 6
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: m => {
                                                const t = m.x / width * playerCtrlCard.durationMs;
                                                if (playerCtrlCard.external)
                                                    host.sendMpv("seek-abs", t / 1000);
                                                else
                                                    inlinePlayerRef.position = t;
                                            }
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

