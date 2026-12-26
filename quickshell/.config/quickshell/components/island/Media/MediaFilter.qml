pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
    property alias lyricsProc: lyricsProc
    property string filterId: "media"
    property string icon: isPlaying ? "󰎆" : "󰏤"
    property string label: "MEDIA"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    property bool isDormant: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    readonly property bool _cavaNeeded: isPlaying && !isDormant && (isCurrentTab || !expanded)
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property string islandHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/island_helper"
    readonly property string musicFastHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/music_fast_helper"

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(150)
    readonly property int animSmooth: root.sty.dur(280)

    // --- Динамическая высота: 112 базовый -> 176 с кинетической сценой лирики ---
    property string activeDrawer: "" // "", "lyrics"
    readonly property real expandedHeight: activeDrawer !== "" ? 176 : 112

    // --- Состояние плеера и трека ---
    property string currentPlayerName: ""
    property var availablePlayers: []
    property bool isPlaying: SystemState.activeTrackPlaying
    property string trackTitle: "No Media Playing"
    property string trackArtist: "Idle"
    property string trackUrl: ""
    property real positionSec: 0
    property real durationSec: 0
    readonly property real playbackProgress: durationSec > 0 ? Math.max(0, Math.min(1, positionSec / durationSec)) : 0

    // --- Скорость воспроизведения и громкость ---
    readonly property var speedSteps: [1.0, 1.25, 1.5, 2.0, 0.75]
    property int speedIdx: 0
    readonly property real playbackRate: speedSteps[speedIdx]
    property int volumePct: 70
    property bool isMuted: false
    property bool _fadingToPause: false

    // --- 32 симметричные полосы спектра + частотные энергии ---
    readonly property int barCount: 32
    property bool _cavaActive: false
    property real _phaseTick: 0.0
    property real bassEnergy: 0.18
    property real midEnergy: 0.16
    property real highEnergy: 0.14
    property var cavaBars: [
        0.16, 0.26, 0.42, 0.34, 0.56, 0.74, 0.48, 0.32,
        0.60, 0.80, 0.52, 0.28, 0.46, 0.72, 0.86, 0.58,
        0.36, 0.52, 0.68, 0.42, 0.26, 0.48, 0.64, 0.50,
        0.34, 0.56, 0.44, 0.30, 0.42, 0.32, 0.24, 0.16
    ]

    // --- Синхронизированные субтитры (Namida .flac / .lrc / LRCLIB через C++20) ---
    property var lyricLines: []
    property bool lyricsSynced: false
    property int activeLyricIndex: -1
    property int manualLyricOffset: 0
    property string _loadedLyricsKey: ""
    property bool _pendingLyricsReload: false
    property bool _forceNextReload: false

    onActiveLyricIndexChanged: {
        if (manualLyricOffset !== 0) manualLyricOffset = 0;
    }

    onExpandedChanged: {
        if (expanded) {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
            if (root.isCurrentTab || root.activeDrawer === "lyrics") {
                requestLyricsLoad(false);
            }
        } else {
            manualLyricOffset = 0;
        }
    }

    onIsCurrentTabChanged: {
        if (isCurrentTab) {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
            requestLyricsLoad(false);
        }
    }

    onActiveDrawerChanged: {
        manualLyricOffset = 0;
        if (activeDrawer === "lyrics") {
            requestLyricsLoad(root.lyricLines.length === 0);
        }
    }

    Component.onDestruction: {
        mprisFollowProc.running = false;
        cavaProc.running = false;
        metaSnapshotProc.running = false;
        lyricsProc.running = false;
        fadeResetTimer.stop();
        fallbackOscTimer.stop();
        progressTickTimer.stop();
        dbusSyncTimer.stop();
    }

    function fmtTime(sec: real): string {
        let s = Math.max(0, Math.floor(sec || 0));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" + r : r);
    }

    function onMiddleAction(): void {
        togglePlaySmooth();
    }

    function runPlayerCtl(args): void {
        if (root.currentPlayerName !== "") {
            Quickshell.execDetached(["playerctl", "-p", root.currentPlayerName].concat(args));
        } else {
            Quickshell.execDetached(["playerctl"].concat(args));
        }
    }

    function togglePlaySmooth(): void {
        if (isPlaying && currentPlayerName !== "" && !_fadingToPause) {
            _fadingToPause = true;
            Quickshell.execDetached([root.islandHelperPath, "--media-fade-pause", root.currentPlayerName]);
            fadeResetTimer.restart();
        } else {
            runPlayerCtl(["play-pause"]);
        }
    }

    Timer {
        id: fadeResetTimer
        interval: 340
        onTriggered: root._fadingToPause = false
    }

    function prevTrack(): void { runPlayerCtl(["previous"]); }
    function nextTrack(): void { runPlayerCtl(["next"]); }

    function seekToRatio(ratio: real): void {
        if (durationSec <= 0) return;
        let target = Math.max(0, Math.min(durationSec, ratio * durationSec));
        positionSec = target;
        manualLyricOffset = 0;
        updateActiveLyric();
        runPlayerCtl(["position", target.toFixed(2)]);
    }

    function seekToSeconds(sec: real): void {
        if (durationSec <= 0 || sec < 0) return;
        seekToRatio(sec / durationSec);
    }

    function cycleSpeed(): void {
        speedIdx = (speedIdx + 1) % speedSteps.length;
        runPlayerCtl(["rate", String(speedSteps[speedIdx])]);
        root.requestBurst("󰓅", "SPEED " + speedSteps[speedIdx] + "x", root.sty.accent, 1600, "");
    }

    function cyclePlayer(): void {
        if (availablePlayers.length <= 1) return;
        let idx = availablePlayers.indexOf(currentPlayerName);
        currentPlayerName = availablePlayers[(idx + 1) % availablePlayers.length];
        root._loadedLyricsKey = "";
        if (!metaSnapshotProc.running) {
            metaSnapshotProc.targetPlayer = root.currentPlayerName;
            metaSnapshotProc.running = true;
        }
        requestLyricsLoad(true);
    }

    function adjustVolume(deltaPct: int): void {
        let next = Math.max(0, Math.min(150, volumePct + deltaPct));
        volumePct = next;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (deltaPct > 0 ? "+" : "") + deltaPct + "%"]);
    }

    function toggleMute(): void {
        isMuted = !isMuted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function updateFrequencyBands(bars): void {
        if (!bars || bars.length < 12) return;
        let b = 0, m = 0, h = 0;
        let lim = Math.min(32, bars.length);
        for (let i = 0; i < 6; i++) b += bars[i];
        for (let i = 6; i < 20; i++) m += bars[i];
        for (let i = 20; i < lim; i++) h += bars[i];
        root.bassEnergy = b / 6.0;
        root.midEnergy = m / 14.0;
        root.highEnergy = h / Math.max(1, lim - 20);
    }

    function parseLrcText(rawText: string): void {
        if (!rawText || rawText.trim().length === 0) {
            root.lyricLines = [];
            root.lyricsSynced = false;
            root.activeLyricIndex = -1;
            root.manualLyricOffset = 0;
            return;
        }
        let lines = rawText.split(/\r?\n/);
        let synced = [];
        let plain = [];
        let tagRe = /\[(\d+):(\d+(?:\.\d+)?)\]/g;

        for (let i = 0; i < lines.length; i++) {
            let line = lines[i].trim();
            if (!line) continue;

            let matches = [];
            let m;
            tagRe.lastIndex = 0;
            while ((m = tagRe.exec(line)) !== null) {
                matches.push(parseInt(m[1], 10) * 60 + parseFloat(m[2]));
            }

            let cleanText = line.replace(/\[[^\]]+\]/g, "").trim();
            if (matches.length > 0) {
                for (let j = 0; j < matches.length; j++) {
                    synced.push({ timeSec: matches[j], text: cleanText.length > 0 ? cleanText : "•••" });
                }
            } else if (!/^\[(ar|ti|al|by|offset|length|re|ve):/i.test(line)) {
                plain.push({ timeSec: -1, text: line });
            }
        }

        if (synced.length > 0) {
            synced.sort((a, b) => a.timeSec - b.timeSec);
            root.lyricLines = synced;
            root.lyricsSynced = true;
        } else {
            root.lyricLines = plain;
            root.lyricsSynced = false;
        }
        root.manualLyricOffset = 0;
        root.updateActiveLyric();
    }

    function applyLyricsJson(rawText: string): void {
        let trimmed = (rawText || "").trim();
        if (!trimmed) {
            root.lyricLines = [];
            root.lyricsSynced = false;
            root.activeLyricIndex = -1;
            root.manualLyricOffset = 0;
            return;
        }
        if (trimmed.charAt(0) === "{") {
            try {
                let d = JSON.parse(trimmed);
                let arr = Array.isArray(d.lines) ? d.lines : [];
                root.lyricLines = arr;
                root.lyricsSynced = Boolean(d.synced) && arr.length > 0;
                root.manualLyricOffset = 0;
                root.updateActiveLyric();
                return;
            } catch (e) {}
        }
        parseLrcText(trimmed);
    }

    function requestLyricsLoad(forceReload: bool): void {
        if (root.trackTitle === "No Media Playing" || root.trackTitle === "") {
            root.lyricLines = [];
            root.lyricsSynced = false;
            root.activeLyricIndex = -1;
            root.manualLyricOffset = 0;
            return;
        }

        let key = root.currentPlayerName + "|" + root.trackUrl + "|" + root.trackTitle + "|" + root.trackArtist;
        if (!forceReload && key === root._loadedLyricsKey && root.lyricLines.length > 0) return;

        if (lyricsProc.running) {
            root._pendingLyricsReload = true;
            if (forceReload) root._forceNextReload = true;
            return;
        }

        root._loadedLyricsKey = key;
        lyricsProc.mediaUrl = root.trackUrl;
        lyricsProc.titleQuery = root.trackTitle;
        lyricsProc.artistQuery = root.trackArtist;
        lyricsProc.playerName = root.currentPlayerName;
        lyricsProc.forceFlag = forceReload ? "1" : "0";
        lyricsProc.running = true;
    }

    // Бинарный поиск O(log N) по отсортированному таймлайну лирики
    function updateActiveLyric(): void {
        let arr = lyricLines;
        let n = arr ? arr.length : 0;
        if (n === 0) {
            activeLyricIndex = -1;
            return;
        }
        if (lyricsSynced) {
            let t = positionSec + 0.25;
            let lo = 0;
            let hi = n - 1;
            let best = 0;
            while (lo <= hi) {
                let mid = (lo + hi) >> 1;
                if (arr[mid].timeSec <= t) {
                    best = mid;
                    lo = mid + 1;
                } else {
                    hi = mid - 1;
                }
            }
            activeLyricIndex = best;
        } else if (durationSec > 0) {
            let ratio = Math.max(0, Math.min(0.999, positionSec / durationSec));
            activeLyricIndex = Math.floor(ratio * n);
        } else {
            activeLyricIndex = 0;
        }
    }

    // =========================================================================
    // 1. ПОТОКОВЫЙ СЛУШАТЕЛЬ MPRIS (C++20 execvp, 0 /bin/sh)
    // =========================================================================
    Process {
        id: mprisFollowProc
        running: true
        command: [root.islandHelperPath, "--mpris-follow"]
        stdout: SplitParser {
            onRead: (line) => {
                let parts = line.split("|");
                if (parts.length < 4) return;
                let pName = (parts[0] || "").trim();
                let st = (parts[1] || "").trim().toLowerCase();
                let title = (parts[2] || "").trim();
                let artist = (parts[3] || "").trim();
                let lenUs = parseFloat(parts[4] || "0") || 0;
                let url = (parts[5] || "").trim();

                if (pName !== "" && (root.currentPlayerName === "" || st === "playing" || pName === root.currentPlayerName)) {
                    root.currentPlayerName = pName;
                }
                if (pName === root.currentPlayerName) {
                    root.isPlaying = (st === "playing");
                    let oldTitle = root.trackTitle;
                    root.trackTitle = title.length > 0 ? title : "No Media Playing";
                    root.trackArtist = artist.length > 0 ? artist : (root.isPlaying ? "Unknown Artist" : "Idle");
                    root.durationSec = lenUs > 0 ? (lenUs / 1000000.0) : 0;

                    if (url !== root.trackUrl || title !== oldTitle) {
                        root.trackUrl = url;
                        root.positionSec = 0;
                        root._loadedLyricsKey = "";
                        if (root.isCurrentTab || root.activeDrawer === "lyrics") {
                            root.requestLyricsLoad(true);
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. ПОТОКОВЫЙ CAVA VISUALIZER (ПЕРЕИСПОЛЬЗУЕМ music_fast_helper --cava-run)
    // =========================================================================
    Process {
        id: cavaProc
        running: root._cavaNeeded && !Theme.uiPerfMode
        onRunningChanged: if (!running) root._cavaActive = false
        command: [root.musicFastHelperPath, "--cava-run", "30"]
        stdout: SplitParser {
            onRead: (line) => {
                let raw = line.split(";");
                if (raw.length < 12) return;
                root._cavaActive = true;
                let count = root.barCount;
                let len = raw.length - (raw[raw.length - 1] === "" ? 1 : 0);
                if (len <= 0) return;
                let bars = new Array(count);
                for (let i = 0; i < count; i++) {
                    let srcIdx = Math.floor((i * len) / count);
                    let v = (parseInt(raw[srcIdx], 10) || 0) / 100.0;
                    bars[i] = Math.max(0.10, Math.min(1.0, v));
                }
                root.cavaBars = bars;
                root.updateFrequencyBands(bars);
            }
        }
    }

    // Плавный гармонический осциллятор при воспроизведении без cava (отключён в perfMode)
    Timer {
        id: fallbackOscTimer
        interval: 55
        running: root._cavaNeeded && !root._cavaActive && !Theme.uiPerfMode
        repeat: true
        onTriggered: {
            root._phaseTick += 0.26;
            let count = root.barCount;
            let bars = new Array(count);
            for (let i = 0; i < count; i++) {
                let w1 = Math.sin(root._phaseTick + i * 0.44);
                let w2 = Math.cos(root._phaseTick * 1.65 - i * 0.29);
                bars[i] = Math.max(0.12, Math.min(0.96, 0.46 + 0.30 * w1 + 0.18 * w2));
            }
            root.cavaBars = bars;
            root.updateFrequencyBands(bars);
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ ПОЗИЦИИ, МЕТАДАННЫХ И ГРОМКОСТИ (C++20 JSON)
    // =========================================================================
    Process {
        id: metaSnapshotProc
        property string targetPlayer: ""
        command: targetPlayer !== ""
                 ? [root.islandHelperPath, "--media-snapshot", targetPlayer]
                 : [root.islandHelperPath, "--media-snapshot"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let d = JSON.parse(raw);
                    let plist = Array.isArray(d.players) ? d.players : [];
                    root.availablePlayers = plist;
                    root.isMuted = Boolean(d.muted);
                    if (typeof d.vol === "number" && !isNaN(d.vol)) {
                        root.volumePct = Math.round(d.vol);
                    }
                    if (plist.length === 0) {
                        root.currentPlayerName = "";
                        root.isPlaying = false;
                        root.trackTitle = "No Media Playing";
                        root.trackArtist = "Idle";
                        root.trackUrl = "";
                        root.positionSec = 0;
                        root.durationSec = 0;
                        return;
                    }
                    if (d.player && plist.indexOf(root.currentPlayerName) === -1) {
                        root.currentPlayerName = String(d.player);
                    }
                    if (typeof d.pos === "number" && !isNaN(d.pos)) {
                        root.positionSec = d.pos;
                        if (root.activeDrawer === "lyrics") root.updateActiveLyric();
                    }
                    if (typeof d.duration === "number" && d.duration > 0) {
                        root.durationSec = d.duration;
                    }
                    root.isPlaying = String(d.status || "").toLowerCase() === "playing";

                    let snapUrl = String(d.url || "").trim();
                    let snapTit = String(d.title || "").trim();
                    let snapArt = String(d.artist || "").trim();
                    let changed = false;

                    if (snapTit !== "" && snapTit !== root.trackTitle) {
                        root.trackTitle = snapTit;
                        changed = true;
                    }
                    if (snapArt !== "" && snapArt !== root.trackArtist) {
                        root.trackArtist = snapArt;
                        changed = true;
                    }
                    if (snapUrl !== "" && snapUrl !== root.trackUrl) {
                        root.trackUrl = snapUrl;
                        changed = true;
                    }
                    if ((root.isCurrentTab || root.activeDrawer === "lyrics")
                        && (changed || (root.trackTitle !== "No Media Playing" && root.lyricLines.length === 0 && root._loadedLyricsKey === ""))) {
                        root.requestLyricsLoad(changed);
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 4. ЧТЕНИЕ ЛИРИКИ: C++20 (/proc/fd + БИНАРНЫЙ FLAC + NAMIDA + LIBCURL LRCLIB)
    // =========================================================================
    Process {
        id: lyricsProc
        property string mediaUrl: ""
        property string titleQuery: ""
        property string artistQuery: ""
        property string playerName: ""
        property string forceFlag: "0"

        onExited: {
            if (root._pendingLyricsReload) {
                let f = root._forceNextReload;
                root._pendingLyricsReload = false;
                root._forceNextReload = false;
                root.requestLyricsLoad(f);
            }
        }

        command: [
            root.islandHelperPath, "--media-lyrics",
            lyricsProc.mediaUrl, lyricsProc.titleQuery, lyricsProc.artistQuery,
            lyricsProc.playerName, lyricsProc.forceFlag
        ]
        stdout: StdioCollector {
            onStreamFinished: root.applyLyricsJson(text)
        }
    }

    // Локальный тик прогресса (только когда вкладка Media реально открыта)
    Timer {
        id: progressTickTimer
        interval: root.activeDrawer === "lyrics" ? 180 : 1000
        running: root.isPlaying && root.isCurrentTab
        repeat: true
        onTriggered: {
            let step = (interval / 1000.0) * root.playbackRate;
            if (root.durationSec > 0) {
                root.positionSec = Math.min(root.durationSec, root.positionSec + step);
            } else {
                root.positionSec += step;
            }
            if (root.activeDrawer === "lyrics") root.updateActiveLyric();
        }
    }

    // Внешняя синхронизация с D-Bus раз в 5 секунд (остановлена в покое без воспроизведения)
    Timer {
        id: dbusSyncTimer
        interval: 5000
        running: root.isCurrentTab || (root.isPlaying && !root.isDormant)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(132, implicitWidth)
            elide: Text.ElideRight
            text: root.trackTitle
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.isPlaying ? root.sty.text : root.sty.textDim
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isPlaying
            spacing: 2
            height: 10

            Repeater {
                model: 4
                delegate: Rectangle {
                    id: cmpEqBar
                    required property int index
                    anchors.bottom: parent.bottom
                    width: 1.8
                    height: 10
                    radius: 0.9
                    color: root.sty.accent
                    transform: Scale {
                        origin.y: 10
                        yScale: Math.max(0.2, Math.min(1.0, root.cavaBars[cmpEqBar.index * 7] || 0.25))
                        Behavior on yScale { enabled: root.sty.allowAnims; NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }
                    }
                }
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)
        focus: root.isCurrentTab
        Keys.onSpacePressed: root.togglePlaySmooth()
        Keys.onLeftPressed: root.prevTrack()
        Keys.onRightPressed: root.nextTrack()

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // РЯД 1: ОРБИТАЛЬНЫЙ АУДИО-РЕАКТОР + МЕТАДАННЫЕ + LYRICS / SPEED
            MediaTopRow {
                mediaRoot: root
            }

            // РЯД 2: МАГНИТНЫЙ ПЛАЗМЕННЫЙ ФИЛАМЕНТ И GLYPH-ГОРИЗОНТ
            MediaWaveformRow {
                mediaRoot: root
            }

            // ЛЕНИВАЯ ПАНЕЛЬ ЛИРИКИ (загружается строго при открытии LYRICS)
            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 56 : 0
                active: root.isCurrentTab && root.activeDrawer === "lyrics"
                visible: active
                sourceComponent: lyricsPaneComp
            }

            Component {
                id: lyricsPaneComp
                MediaLyricsPane {
                    mediaRoot: root
                }
            }
        }
    }
}
