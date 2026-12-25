// =========================================================================
// [UX] DEVX YOUTUBE — INLINE VIDEO PLAYER, SCRUBBER & CONTROLS
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia

ColumnLayout {
    id: playerCtrlCard
    required property var host
    property var inlinePlayerRef: null
    property alias inlineVideoOut: inlineVideoOut
    width: parent ? parent.width : 300
    spacing: 9

    readonly property bool external: !host.inlineHasMedia && host.mpvState.running
    readonly property real durationMs: external ? host.mpvState.dur * 1000 : (inlinePlayerRef ? inlinePlayerRef.duration : 0)
    readonly property real elapsed: external ? host.mpvState.pos * 1000 : (inlinePlayerRef ? inlinePlayerRef.position : 0)
    readonly property real speed: external ? host.mpvState.speed : (inlinePlayerRef ? inlinePlayerRef.playbackRate : 1.0)
    readonly property var episodeTitles: {
        const eps = host.episodes || [];
        const out = [];
        for (let i = 0; i < eps.length; i++)
            out.push(eps[i].title || "");
        return out;
    }

    property bool muted: false
    property real savedVol: 1.0
    property bool scrubbing: false
    property real scrubRatio: 0.0
    property real pendingMpvSeekSec: -1
    property int pendingMpvVol: -1

    Timer {
        id: seekThrottleTimer
        interval: 50
        repeat: false
        onTriggered: {
            if (playerCtrlCard.pendingMpvSeekSec >= 0) {
                const sec = playerCtrlCard.pendingMpvSeekSec;
                playerCtrlCard.pendingMpvSeekSec = -1;
                playerCtrlCard.host.sendMpv("seek-abs", sec);
            }
        }
    }

    Timer {
        id: volThrottleTimer
        interval: 50
        repeat: false
        onTriggered: {
            if (playerCtrlCard.pendingMpvVol >= 0) {
                const v = playerCtrlCard.pendingMpvVol;
                playerCtrlCard.pendingMpvVol = -1;
                playerCtrlCard.host.sendMpv("volume", v);
            }
        }
    }

    Component.onDestruction: {
        seekThrottleTimer.stop();
        volThrottleTimer.stop();
    }

    DenpaTxt {
        rootRef: playerCtrlCard.host
        text: playerCtrlCard.host.isAnime ? "SHIBUYA   //   ON AIR" : "PREVIEW   /   16:9"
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
            visible: !playerCtrlCard.host.inlineHasMedia
            source: playerCtrlCard.host.selectedVideo?.thumbnail || ""
            asynchronous: true
            cache: true
            sourceSize: Qt.size(480, 270)
            fillMode: Image.PreserveAspectFit
        }
        VideoOutput {
            id: inlineVideoOut
            anchors.fill: parent
            visible: playerCtrlCard.host.inlineHasMedia
            fillMode: VideoOutput.PreserveAspectFit
        }
        DenpaTxt {
            rootRef: playerCtrlCard.host
            anchors.centerIn: parent
            text: playerCtrlCard.host.isResolvingStream ? "Resolving…" : playerCtrlCard.host.selectedVideo ? "" : "DENPA"
            color: "white"
            font.bold: true
        }
        TapHandler {
            onTapped: playerCtrlCard.host.togglePlayback()
        }
    }

    DenpaTxt {
        rootRef: playerCtrlCard.host
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        text: playerCtrlCard.host.selectedVideo?.title || "Select a card"
        font.bold: true
        font.pixelSize: playerCtrlCard.host.fs(16)
        wrapMode: Text.Wrap
        maximumLineCount: 2
    }

    DenpaTxt {
        rootRef: playerCtrlCard.host
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        text: playerCtrlCard.host.selectedVideo?.channel || ""
        opacity: 0.65
    }

    ComboBox {
        id: epCombo
        visible: playerCtrlCard.host.isAnime && count > 0
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        model: playerCtrlCard.episodeTitles
        currentIndex: playerCtrlCard.host.episodeIndex
        onActivated: i => {
            playerCtrlCard.host.episodeIndex = i;
            if (playerCtrlCard.inlinePlayerRef)
                playerCtrlCard.inlinePlayerRef.stop();
            playerCtrlCard.host.streamToken++;
            playerCtrlCard.host.isResolvingStream = false;
            const ep = playerCtrlCard.host.episodes[i];
            playerCtrlCard.host.inlineTitle = (playerCtrlCard.host.selectedVideo?.title || "") + (ep?.title ? (" — " + ep.title) : "");
        }
        contentItem: Text {
            leftPadding: 8
            rightPadding: 22
            text: epCombo.displayText
            textFormat: Text.PlainText
            color: playerCtrlCard.host.fg
            font.pixelSize: 12
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 6
            color: playerCtrlCard.host.cFg08
            border.width: 1
            border.color: epCombo.activeFocus ? playerCtrlCard.host.pop : playerCtrlCard.host.cFg16
        }
        popup: Popup {
            y: epCombo.height + 2
            width: epCombo.width
            implicitHeight: Math.min(240, contentItem.implicitHeight + 8)
            padding: 4
            background: Rectangle {
                radius: 6
                color: playerCtrlCard.host.cBgCard
                border.width: 1
                border.color: playerCtrlCard.host.cPop45
            }
            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: epCombo.popup.visible ? epCombo.delegateModel : null
                ScrollBar.vertical: ScrollBar {}
            }
        }
        delegate: ItemDelegate {
            id: epDelegate
            required property var modelData
            required property int index
            width: epCombo.width - 8
            highlighted: epCombo.highlightedIndex === epDelegate.index
            contentItem: Text {
                text: epDelegate.modelData
                textFormat: Text.PlainText
                color: epDelegate.highlighted ? playerCtrlCard.host.onColor(playerCtrlCard.host.pop) : playerCtrlCard.host.fg
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: 4
                color: epDelegate.highlighted ? playerCtrlCard.host.pop : "transparent"
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        DenpaChip {
            rootRef: playerCtrlCard.host
            Layout.fillWidth: true
            label: "WATCH HERE"
            paint: playerCtrlCard.host.isAnime ? "#ff4d6d" : "#34a853"
            strong: true
            onClicked: playerCtrlCard.host.playInline(playerCtrlCard.host.selectedVideo)
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "MPV"
            onClicked: playerCtrlCard.host.playExternalMpv(playerCtrlCard.host.selectedVideo, "normal")
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "PiP"
            onClicked: playerCtrlCard.host.playExternalMpv(playerCtrlCard.host.selectedVideo, "pip")
        }
    }

    RowLayout {
        visible: playerCtrlCard.host.isAnime
        Layout.fillWidth: true
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "SKIP OP +85s"
            Layout.fillWidth: true
            enabled: playerCtrlCard.host.inlineHasMedia || playerCtrlCard.host.mpvState.running
            onClicked: playerCtrlCard.host.seek(85)
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: playerCtrlCard.host.dubbed ? "DUB" : "SUB"
            onClicked: {
                playerCtrlCard.host.dubbed = !playerCtrlCard.host.dubbed;
                if (playerCtrlCard.host.inlineHasMedia) {
                    const ep = playerCtrlCard.host.episodes[playerCtrlCard.host.episodeIndex];
                    if (ep && (ep.dub || ep.sub))
                        playerCtrlCard.host.playInline(playerCtrlCard.host.selectedVideo);
                    else if (playerCtrlCard.inlinePlayerRef) {
                        if (playerCtrlCard.inlinePlayerRef.audioTracks.length > 1)
                            playerCtrlCard.inlinePlayerRef.activeAudioTrack = playerCtrlCard.host.dubbed ? 1 : 0;
                        else if (playerCtrlCard.host.dubbed)
                            playerCtrlCard.host.errorText = "No secondary audio track";
                        if (playerCtrlCard.inlinePlayerRef.subtitleTracks.length)
                            playerCtrlCard.inlinePlayerRef.activeSubtitleTrack = playerCtrlCard.host.dubbed ? -1 : 0;
                    }
                } else if (playerCtrlCard.host.mpvState.running)
                    playerCtrlCard.host.playExternalMpv(playerCtrlCard.host.selectedVideo, "normal");
            }
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "Anime4K"
            onClicked: playerCtrlCard.host.playExternalMpv(playerCtrlCard.host.selectedVideo, "anime4k")
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: playerCtrlCard.host.autoNextEpisode ? "Auto ✓" : "Auto"
            paint: playerCtrlCard.host.autoNextEpisode ? playerCtrlCard.host.cPop42 : playerCtrlCard.host.cFg075
            onClicked: {
                playerCtrlCard.host.autoNextEpisode = !playerCtrlCard.host.autoNextEpisode;
                playerCtrlCard.host.saveDenpaState();
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "Audio"
            onClicked: playerCtrlCard.host.playExternalMpv(playerCtrlCard.host.selectedVideo, "audio")
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: playerCtrlCard.host.isDownloading ? "…" : "MP4"
            enabled: !playerCtrlCard.host.isDownloading && !playerCtrlCard.host.selectedVideo?.isLocal
            onClicked: playerCtrlCard.host.downloadVideo(playerCtrlCard.host.selectedVideo)
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: playerCtrlCard.host.qualityPreset
            onClicked: playerCtrlCard.host.qualityPreset = playerCtrlCard.host.qualityPreset === "1080p" ? "720p" : playerCtrlCard.host.qualityPreset === "720p" ? "best" : "1080p"
        }
        DenpaChip {
            rootRef: playerCtrlCard.host
            label: "Web"
            Layout.fillWidth: true
            onClicked: playerCtrlCard.host.openInBrowser(playerCtrlCard.host.selectedVideo)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: playerCtrlCard.host.inlineHasMedia || playerCtrlCard.host.mpvState.running
        DenpaTxt {
            rootRef: playerCtrlCard.host
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: (playerCtrlCard.external ? "MPV   " : "QML   ") + playerCtrlCard.host.fmtMs(playerCtrlCard.elapsed) + " / " + playerCtrlCard.host.fmtMs(playerCtrlCard.durationMs) + "  •  " + (playerCtrlCard.external ? playerCtrlCard.host.mpvState.title : playerCtrlCard.host.inlineTitle)
            font.pixelSize: 11
        }
        Rectangle {
            id: track
            Layout.fillWidth: true
            Layout.preferredHeight: 12
            radius: 5
            color: playerCtrlCard.host.cFg12
            Rectangle {
                height: parent.height
                radius: 4
                width: playerCtrlCard.scrubbing
                       ? (parent.width * playerCtrlCard.scrubRatio)
                       : (playerCtrlCard.durationMs ? parent.width * Math.min(1, playerCtrlCard.elapsed / playerCtrlCard.durationMs) : 0)
                color: playerCtrlCard.host.isAnime ? "#ffb703" : "#ea4335"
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
            Loader {
                active: trackMouse.containsMouse && playerCtrlCard.durationMs > 0
                y: -24
                z: 20
                sourceComponent: Rectangle {
                    id: hoverTip
                    width: hoverTimeLbl.implicitWidth + 10
                    height: 18
                    radius: 4
                    color: "#090a0e"
                    border.width: 1
                    border.color: playerCtrlCard.host.pop
                    transform: Translate {
                        x: Math.max(0, Math.min(track.width - hoverTip.width, trackMouse.mouseX - hoverTip.width / 2))
                    }
                    Text {
                        id: hoverTimeLbl
                        anchors.centerIn: parent
                        color: "white"
                        textFormat: Text.PlainText
                        font.pixelSize: 10
                        font.bold: true
                        text: playerCtrlCard.host.fmtMs(Math.max(0, Math.min(1, trackMouse.mouseX / Math.max(1, track.width))) * playerCtrlCard.durationMs)
                    }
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
                function commitSeek(r, immediate) {
                    if (!playerCtrlCard.durationMs)
                        return;
                    const t = r * playerCtrlCard.durationMs;
                    if (playerCtrlCard.external) {
                        if (immediate) {
                            seekThrottleTimer.stop();
                            playerCtrlCard.pendingMpvSeekSec = -1;
                            playerCtrlCard.host.sendMpv("seek-abs", t / 1000);
                        } else {
                            playerCtrlCard.pendingMpvSeekSec = t / 1000;
                            if (!seekThrottleTimer.running)
                                seekThrottleTimer.start();
                        }
                    } else if (playerCtrlCard.inlinePlayerRef) {
                        playerCtrlCard.inlinePlayerRef.position = t;
                    }
                }
                onPressed: m => {
                    playerCtrlCard.scrubbing = true;
                    playerCtrlCard.scrubRatio = ratioAt(m.x);
                    commitSeek(playerCtrlCard.scrubRatio, true);
                }
                onPositionChanged: m => {
                    if (pressed) {
                        playerCtrlCard.scrubRatio = ratioAt(m.x);
                        commitSeek(playerCtrlCard.scrubRatio, false);
                    }
                }
                onReleased: m => {
                    if (playerCtrlCard.scrubbing) {
                        commitSeek(ratioAt(m.x), true);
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
                fgColor: playerCtrlCard.host.fg
                allowAnim: playerCtrlCard.host.motion
                text: (playerCtrlCard.muted || playerCtrlCard.host.inlineVolume <= 0.01) ? "🔇" : "🔊"
                onClicked: {
                    if (!playerCtrlCard.muted && playerCtrlCard.host.inlineVolume > 0.01) {
                        playerCtrlCard.savedVol = playerCtrlCard.host.inlineVolume;
                        playerCtrlCard.muted = true;
                        playerCtrlCard.host.inlineVolume = 0;
                    } else {
                        playerCtrlCard.muted = false;
                        playerCtrlCard.host.inlineVolume = Math.max(0.2, playerCtrlCard.savedVol);
                    }
                    if (playerCtrlCard.external) {
                        volThrottleTimer.stop();
                        playerCtrlCard.pendingMpvVol = -1;
                        playerCtrlCard.host.sendMpv("volume", Math.round(playerCtrlCard.host.inlineVolume * 100));
                    }
                }
            }
            Slider {
                id: volSlider
                Layout.fillWidth: true
                from: 0
                to: 1
                stepSize: 0.05
                value: playerCtrlCard.host.inlineVolume
                onMoved: {
                    playerCtrlCard.muted = value <= 0.01;
                    playerCtrlCard.host.inlineVolume = value;
                    if (playerCtrlCard.external) {
                        playerCtrlCard.pendingMpvVol = Math.round(value * 100);
                        if (!volThrottleTimer.running)
                            volThrottleTimer.start();
                    }
                }
            }
            DenpaTxt {
                rootRef: playerCtrlCard.host
                font.pixelSize: 10
                text: Math.round(playerCtrlCard.host.inlineVolume * 100) + "%"
            }
        }
        RowLayout {
            DenpaChip {
                rootRef: playerCtrlCard.host
                label: "−10"
                onClicked: playerCtrlCard.host.seek(-10)
            }
            DenpaChip {
                rootRef: playerCtrlCard.host
                label: (playerCtrlCard.external ? playerCtrlCard.host.mpvState.paused : (!playerCtrlCard.inlinePlayerRef || playerCtrlCard.inlinePlayerRef.playbackState !== MediaPlayer.PlayingState)) ? "▶" : "Ⅱ"
                onClicked: playerCtrlCard.host.togglePlayback()
            }
            DenpaChip {
                rootRef: playerCtrlCard.host
                label: "+10"
                onClicked: playerCtrlCard.host.seek(10)
            }
            DenpaChip {
                rootRef: playerCtrlCard.host
                label: playerCtrlCard.speed.toFixed(1) + "×"
                onClicked: {
                    const v = playerCtrlCard.speed >= 2 ? 1 : playerCtrlCard.speed + 0.5;
                    if (playerCtrlCard.external)
                        playerCtrlCard.host.sendMpv("speed", v);
                    else if (playerCtrlCard.inlinePlayerRef)
                        playerCtrlCard.inlinePlayerRef.playbackRate = v;
                }
            }
            DenpaChip {
                rootRef: playerCtrlCard.host
                label: "Stop"
                onClicked: {
                    if (playerCtrlCard.inlinePlayerRef)
                        playerCtrlCard.inlinePlayerRef.stop();
                    if (playerCtrlCard.host.mpvState.running)
                        playerCtrlCard.host.sendMpv("quit", "");
                }
            }
        }
    }
}
