import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "media"
    property string icon: isPlaying ? "󰎆" : "󰏤"
    property string label: "MEDIA"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Компактная динамическая высота: 114 базовый -> 160 с 3-строчной лирикой ---
    property string activeDrawer: "" // "", "lyrics"
    readonly property real expandedHeight: activeDrawer !== "" ? 160 : 114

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

    // --- 52 тонкие полосы Cava Waveform ---
    readonly property int barCount: 52
    property var cavaBars: [
        0.14, 0.20, 0.32, 0.26, 0.42, 0.58, 0.40, 0.28, 0.50, 0.68, 0.46, 0.24, 0.36,
        0.62, 0.78, 0.52, 0.38, 0.30, 0.55, 0.72, 0.44, 0.26, 0.42, 0.60, 0.48, 0.32,
        0.46, 0.66, 0.38, 0.24, 0.34, 0.52, 0.30, 0.20, 0.16, 0.28, 0.45, 0.64, 0.42,
        0.25, 0.38, 0.56, 0.44, 0.29, 0.48, 0.62, 0.36, 0.22, 0.30, 0.24, 0.18, 0.14
    ]

    // --- Синхронизированные субтитры (.flac теги + .lrc) ---
    property var lyricLines: []
    property bool lyricsSynced: false
    property int activeLyricIndex: -1
    property string _loadedLyricsKey: ""

    onExpandedChanged: {
        if (expanded) {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
            requestLyricsLoad();
        }
    }

    onActiveDrawerChanged: {
        if (activeDrawer === "lyrics") requestLyricsLoad();
    }

    function fmtTime(sec) {
        let s = Math.max(0, Math.floor(sec || 0));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" + r : r);
    }

    function onMiddleAction() {
        togglePlaySmooth();
    }

    function runPlayerCtl(args) {
        if (root.currentPlayerName !== "") {
            Quickshell.execDetached(["playerctl", "-p", root.currentPlayerName].concat(args));
        } else {
            Quickshell.execDetached(["playerctl"].concat(args));
        }
    }

    function togglePlaySmooth() {
        if (isPlaying && currentPlayerName !== "" && !_fadingToPause) {
            _fadingToPause = true;
            Quickshell.execDetached(["sh", "-c",
                "P=\"$1\"; " +
                "for v in 0.75 0.50 0.25 0.05; do playerctl -p \"$P\" volume \"$v\" 2>/dev/null || break; sleep 0.045; done; " +
                "playerctl -p \"$P\" pause 2>/dev/null || playerctl pause; " +
                "sleep 0.1; playerctl -p \"$P\" volume 1.0 2>/dev/null || true",
                "sh", root.currentPlayerName
            ]);
            fadeResetTimer.restart();
        } else {
            runPlayerCtl(["play-pause"]);
        }
    }

    Timer {
        id: fadeResetTimer
        interval: 350
        onTriggered: root._fadingToPause = false
    }

    function prevTrack() { runPlayerCtl(["previous"]); }
    function nextTrack() { runPlayerCtl(["next"]); }

    function seekToRatio(ratio) {
        if (durationSec <= 0) return;
        let target = Math.max(0, Math.min(durationSec, ratio * durationSec));
        positionSec = target;
        updateActiveLyric();
        runPlayerCtl(["position", target.toFixed(2)]);
    }

    function seekToSeconds(sec) {
        if (durationSec <= 0 || sec < 0) return;
        seekToRatio(sec / durationSec);
    }

    function cycleSpeed() {
        speedIdx = (speedIdx + 1) % speedSteps.length;
        runPlayerCtl(["rate", String(speedSteps[speedIdx])]);
        root.requestBurst("󰓅", "SPEED " + speedSteps[speedIdx] + "x", Theme.accentPrimary, 1800, "");
    }

    function cyclePlayer() {
        if (availablePlayers.length <= 1) return;
        let idx = availablePlayers.indexOf(currentPlayerName);
        currentPlayerName = availablePlayers[(idx + 1) % availablePlayers.length];
        if (!metaSnapshotProc.running) {
            metaSnapshotProc.targetPlayer = root.currentPlayerName;
            metaSnapshotProc.running = true;
        }
    }

    function adjustVolume(deltaPct) {
        let next = Math.max(0, Math.min(150, volumePct + deltaPct));
        volumePct = next;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (deltaPct > 0 ? "+" : "") + deltaPct + "%"]);
    }

    function toggleMute() {
        isMuted = !isMuted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function parseLrcText(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.lyricLines = [];
            root.lyricsSynced = false;
            root.activeLyricIndex = -1;
            return;
        }
        let lines = rawText.split(/\r?\n/);
        let synced = [];
        let plain = [];
        // Поддержка [mm:ss.xx] и нескольких таймкодов в одной строке [00:12.00][01:05.00]Текст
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
            } else if (!/^\[(ar|ti|al|by|offset|length):/i.test(line)) {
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
        root.updateActiveLyric();
    }

    function requestLyricsLoad() {
        let key = root.trackUrl + "|" + root.trackTitle + "|" + root.trackArtist;
        if (key === root._loadedLyricsKey) return;
        root._loadedLyricsKey = key;
        if (root.trackTitle === "No Media Playing" || root.trackTitle === "") {
            root.lyricLines = [];
            root.lyricsSynced = false;
            root.activeLyricIndex = -1;
            return;
        }
        lyricsProc.mediaUrl = root.trackUrl;
        lyricsProc.titleQuery = root.trackTitle;
        lyricsProc.artistQuery = root.trackArtist;
        lyricsProc.playerName = root.currentPlayerName;
        if (!lyricsProc.running) lyricsProc.running = true;
    }

    function updateActiveLyric() {
        if (!lyricLines || lyricLines.length === 0) {
            activeLyricIndex = -1;
            return;
        }
        if (lyricsSynced) {
            let idx = 0;
            for (let i = 0; i < lyricLines.length; i++) {
                if (positionSec + 0.25 >= lyricLines[i].timeSec) {
                    idx = i;
                } else {
                    break;
                }
            }
            activeLyricIndex = idx;
        } else if (durationSec > 0) {
            // Плавная оценка текущей строки для несинхронизированного текста внутри .flac
            let ratio = Math.max(0, Math.min(0.999, positionSec / durationSec));
            activeLyricIndex = Math.floor(ratio * lyricLines.length);
        } else {
            activeLyricIndex = 0;
        }
    }

    // =========================================================================
    // 1. ПОТОКОВЫЙ СЛУШАТЕЛЬ MPRIS (БЕЗ ПОЛЛИНГА)
    // =========================================================================
    Process {
        id: mprisFollowProc
        running: true
        command: ["sh", "-c",
            "command -v playerctl >/dev/null || exit 0; " +
            "exec playerctl -F metadata --format '{{playerName}}|{{status}}|{{title}}|{{artist}}|{{mpris:length}}|{{xesam:url}}' 2>/dev/null"
        ]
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
                        if (root.expanded || root.activeDrawer === "lyrics") {
                            root.requestLyricsLoad();
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. ПОТОКОВЫЙ CAVA VISUALIZER (52 ТОНКИЕ ПОЛОСЫ)
    // =========================================================================
    Process {
        id: cavaProc
        running: root.isPlaying && root.expanded
        command: ["sh", "-c",
            "command -v cava >/dev/null || exit 0; " +
            "CFG=/tmp/devx_island_cava.conf; " +
            "printf '[general]\\nbars = 52\\nframerate = 30\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' > \"$CFG\"; " +
            "exec cava -p \"$CFG\" 2>/dev/null"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                let raw = line.split(";");
                if (raw.length < 16) return;
                let count = root.barCount;
                let bars = new Array(count);
                let len = raw.length - (raw[raw.length - 1] === "" ? 1 : 0);
                for (let i = 0; i < count; i++) {
                    let v = (parseInt(raw[i % len], 10) || 0) / 100.0;
                    bars[i] = Math.max(0.08, Math.min(1.0, v));
                }
                root.cavaBars = bars;
            }
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ ПОЗИЦИИ, URL И ГРОМКОСТИ (РАЗ В 5 СЕК)
    // =========================================================================
    Process {
        id: metaSnapshotProc
        property string targetPlayer: ""
        command: ["sh", "-c",
            "PL=$(playerctl -l 2>/dev/null | tr '\\n' ','); " +
            "P=\"$1\"; [ -z \"$P\" ] && P=${PL%%,*}; " +
            "POS=$([ -n \"$P\" ] && playerctl -p \"$P\" position 2>/dev/null || echo 0); " +
            "ST=$([ -n \"$P\" ] && playerctl -p \"$P\" status 2>/dev/null || echo Stopped); " +
            "URL=$([ -n \"$P\" ] && playerctl -p \"$P\" metadata xesam:url 2>/dev/null || echo ''); " +
            "VOL=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.70'); " +
            "printf \"%s|%s|%s|%s|%s|%s\\n\" \"$PL\" \"$P\" \"$POS\" \"$ST\" \"$VOL\" \"$URL\"",
            "sh", metaSnapshotProc.targetPlayer
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length < 5) return;
                let plist = p[0].split(",").filter(s => s.length > 0);
                root.availablePlayers = plist;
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
                if (p[1] && plist.indexOf(root.currentPlayerName) === -1) {
                    root.currentPlayerName = p[1];
                }
                let pos = parseFloat(p[2]);
                if (!isNaN(pos)) {
                    root.positionSec = pos;
                    if (root.activeDrawer === "lyrics") root.updateActiveLyric();
                }
                root.isPlaying = (p[3].trim().toLowerCase() === "playing");

                let vStr = p[4];
                root.isMuted = vStr.indexOf("MUTED") !== -1;
                let m = vStr.match(/([0-9]+\.[0-9]+)/);
                if (m) {
                    root.volumePct = Math.round(parseFloat(m[1]) * 100);
                }

                let snapUrl = (p[5] || "").trim();
                if (snapUrl !== "" && snapUrl !== root.trackUrl) {
                    root.trackUrl = snapUrl;
                    root._loadedLyricsKey = "";
                    if (root.expanded || root.activeDrawer === "lyrics") {
                        root.requestLyricsLoad();
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. ИЗВЛЕЧЕНИЕ ЛИРИКИ ИЗ .FLAC ТЕГОВ (metaflac/ffprobe) И .LRC ФАЙЛОВ
    // =========================================================================
    Process {
        id: lyricsProc
        property string mediaUrl: ""
        property string titleQuery: ""
        property string artistQuery: ""
        property string playerName: ""
        command: ["python3", "-c",
            "import os, re, subprocess, sys, urllib.parse\n" +
            "url, title, artist, player = sys.argv[1:5]\n" +
            "def read_flac_tags(path):\n" +
            "    if not os.path.isfile(path):\n" +
            "        return ''\n" +
            "    if path.lower().endswith('.flac'):\n" +
            "        for tag in ('LYRICS', 'SYNCEDLYRICS', 'UNSYNCEDLYRICS'):\n" +
            "            try:\n" +
            "                out = subprocess.check_output(['metaflac', f'--show-tag={tag}', path], stderr=subprocess.DEVNULL).decode('utf-8', 'replace')\n" +
            "                cleaned = re.sub(rf'^{tag}=', '', out, flags=re.IGNORECASE | re.MULTILINE).strip()\n" +
            "                if cleaned:\n" +
            "                    return cleaned\n" +
            "            except Exception:\n" +
            "                pass\n" +
            "    try:\n" +
            "        out = subprocess.check_output(['ffprobe', '-v', 'quiet', '-show_entries', 'format_tags=LYRICS:format_tags=SYNCEDLYRICS:format_tags=UNSYNCEDLYRICS:stream_tags=LYRICS', '-of', 'default=nw=1:nk=1', path], stderr=subprocess.DEVNULL).decode('utf-8', 'replace').strip()\n" +
            "        if out:\n" +
            "            return out\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "    return ''\n" +
            "local_path = ''\n" +
            "if url.startswith('file://'):\n" +
            "    local_path = urllib.parse.unquote(urllib.parse.urlparse(url).path)\n" +
            "elif url.startswith('/'):\n" +
            "    local_path = url\n" +
            "if local_path:\n" +
            "    base, _ = os.path.splitext(local_path)\n" +
            "    if os.path.isfile(base + '.lrc'):\n" +
            "        print(open(base + '.lrc', encoding='utf-8', errors='replace').read())\n" +
            "        sys.exit(0)\n" +
            "    embedded = read_flac_tags(local_path)\n" +
            "    if embedded:\n" +
            "        print(embedded)\n" +
            "        sys.exit(0)\n" +
            "safe_t = re.sub(r'[\\\\/:*?\"<>|]', '', title).strip()\n" +
            "safe_a = re.sub(r'[\\\\/:*?\"<>|]', '', artist).strip()\n" +
            "for d in (os.path.expanduser('~/.lyrics'), os.path.expanduser('~/Music')):\n" +
            "    for cand in (f'{safe_a} - {safe_t}.lrc', f'{safe_t}.lrc'):\n" +
            "        fp = os.path.join(d, cand)\n" +
            "        if safe_t and os.path.isfile(fp):\n" +
            "            print(open(fp, encoding='utf-8', errors='replace').read())\n" +
            "            sys.exit(0)\n" +
            "    if not local_path and safe_t and os.path.isdir(d):\n" +
            "        for fn in os.listdir(d):\n" +
            "            if fn.lower().endswith('.flac') and safe_t.lower() in fn.lower():\n" +
            "                embedded = read_flac_tags(os.path.join(d, fn))\n" +
            "                if embedded:\n" +
            "                    print(embedded)\n" +
            "                    sys.exit(0)\n" +
            "try:\n" +
            "    cmd = ['playerctl'] + (['-p', player] if player else []) + ['metadata', 'xesam:asText']\n" +
            "    mpris_txt = subprocess.check_output(cmd, stderr=subprocess.DEVNULL).decode('utf-8', 'replace').strip()\n" +
            "    if mpris_txt:\n" +
            "        print(mpris_txt)\n" +
            "except Exception:\n" +
            "    pass\n",
            lyricsProc.mediaUrl, lyricsProc.titleQuery, lyricsProc.artistQuery, lyricsProc.playerName
        ]
        stdout: StdioCollector {
            onStreamFinished: root.parseLrcText(text)
        }
    }

    // Локальный тик прогресса (плавное обновление строк каждые 250 мс при открытой лирике)
    Timer {
        interval: root.activeDrawer === "lyrics" ? 250 : 1000
        running: root.isPlaying && (root.expanded || root.activeDrawer === "lyrics")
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

    // Внешняя синхронизация с D-Bus раз в 5 секунд
    Timer {
        interval: 5000
        running: root.expanded || root.isPlaying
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
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(132, implicitWidth)
            elide: Text.ElideRight
            text: root.trackTitle
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.isPlaying ? Theme.textPrimary : Theme.textSecondary
        }

        // Тонкий мини-эквалайзер (5 полосок)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isPlaying
            spacing: 1.5
            height: 11

            Repeater {
                model: 5
                delegate: Rectangle {
                    anchors.bottom: parent.bottom
                    width: 1.5
                    height: Math.max(2, 11 * (root.cavaBars[index * 4] || 0.25))
                    radius: 0.75
                    color: Theme.accentPrimary
                }
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + 8
        focus: root.expanded
        Keys.onSpacePressed: root.togglePlaySmooth()
        Keys.onLeftPressed: root.prevTrack()
        Keys.onRightPressed: root.nextTrack()

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: GLYPH-ДИСК + НАЗВАНИЕ/АРТИСТ + КОМПАКТНЫЕ ПИЛЛЫ УПРАВЛЕНИЯ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Виниловый / Glyph индикатор с точками по контуру
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 17
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.isPlaying ? Theme.accentPrimary : Theme.borderDefault

                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.isPlaying && root.expanded
                            from: 0; to: 360; duration: 9000; loops: Animation.Infinite
                        }

                        Repeater {
                            model: 8
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 3
                                    width: 1.5; height: 1.5; radius: 0.75
                                    color: root.isPlaying ? Theme.accentPrimary : Theme.matrixOff
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.isPlaying ? "󰎈" : "󰎊"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: root.isPlaying ? Theme.accentPrimary : Theme.textSecondary
                        }
                    }
                }

                // Метаданные трека
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.trackTitle
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.trackArtist
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            color: Theme.textSecondary
                        }

                        // Бейдж активного плеера
                        Rectangle {
                            visible: root.currentPlayerName !== ""
                            height: 14
                            width: plTxt.implicitWidth + 8
                            radius: 4
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: root.availablePlayers.length > 1 ? Theme.accentPrimary : Theme.borderDefault

                            Text {
                                id: plTxt
                                anchors.centerIn: parent
                                text: root.currentPlayerName.split(".")[0].toUpperCase()
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: Theme.accentPrimary
                            }

                            WheelHandler { onWheel: root.cyclePlayer() }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cyclePlayer()
                            }
                        }
                    }
                }

                // Правый блок пиллов: LYRICS + SPEED
                ColumnLayout {
                    spacing: 3

                    Rectangle {
                        Layout.preferredHeight: 15
                        Layout.preferredWidth: 46
                        radius: 4
                        color: root.activeDrawer === "lyrics" ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.lyricLines.length > 0 ? Theme.accentPrimary : Theme.borderDefault

                        Row {
                            anchors.centerIn: parent
                            spacing: 3
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.lyricLines.length > 0
                                width: 3.5; height: 3.5; radius: 1.75
                                color: root.activeDrawer === "lyrics" ? Theme.bgBase : "#22C55E"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "LYRICS"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.activeDrawer === "lyrics" ? Theme.bgBase : (root.lyricLines.length > 0 ? Theme.accentPrimary : Theme.textSecondary)
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeDrawer = (root.activeDrawer === "lyrics" ? "" : "lyrics")
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 15
                        Layout.preferredWidth: 46
                        radius: 4
                        color: root.speedIdx > 0 ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: root.playbackRate + "x"
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.speedIdx > 0 ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cycleSpeed()
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: ТОНКИЙ 52-ПОЛОСНЫЙ WAVEFORM SEEK-BAR + ТАЙМИНГИ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.preferredWidth: 26
                    text: waveMa.containsMouse && root.durationSec > 0
                          ? root.fmtTime((waveMa.mouseX / Math.max(1, waveMa.width)) * root.durationSec)
                          : root.fmtTime(root.positionSec)
                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                    color: waveMa.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                }

                Item {
                    id: waveContainer
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18

                    Row {
                        anchors.centerIn: parent
                        height: parent.height
                        spacing: 1.5

                        Repeater {
                            model: root.barCount
                            delegate: Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(1.2, (waveContainer.width - (root.barCount - 1) * 1.5) / root.barCount)
                                property real amp: root.isPlaying
                                                   ? (root.cavaBars[index] || 0.14)
                                                   : (0.14 + 0.11 * Math.sin(index * 0.45))
                                height: Math.max(2.5, parent.height * amp)
                                radius: 0.8
                                property real barPos: (index + 0.5) / root.barCount
                                property bool passed: barPos <= root.playbackProgress
                                color: passed ? Theme.accentPrimary : Theme.matrixOff
                                opacity: passed ? 1.0 : 0.65
                                Behavior on height { NumberAnimation { duration: 65 } }
                            }
                        }
                    }

                    // Тонкий вертикальный курсор при наведении мышью
                    Rectangle {
                        visible: waveMa.containsMouse && root.durationSec > 0
                        x: Math.max(0, Math.min(parent.width - 1, waveMa.mouseX))
                        width: 1
                        height: parent.height
                        color: Theme.textPrimary
                        opacity: 0.7
                    }

                    MouseArea {
                        id: waveMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: (mouse) => root.seekToRatio(mouse.x / Math.max(1, width))
                        onPositionChanged: (mouse) => {
                            if (pressed) root.seekToRatio(mouse.x / Math.max(1, width));
                        }
                    }
                }

                Text {
                    Layout.preferredWidth: 26
                    horizontalAlignment: Text.AlignRight
                    text: root.fmtTime(root.durationSec)
                    font.family: Theme.fontMono; font.pixelSize: 7
                    color: Theme.textSecondary
                }
            }

            // =================================================================
            // РЯД 3: МИНИМАЛИСТИЧНЫЙ ТРАНСПОРТ + ГРОМКОСТЬ С ПОЛОСКОЙ УРОВНЯ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                // Громкость + мини-индикатор
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: 66
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.isMuted ? "#F43F5E" : Theme.borderDefault

                    Rectangle {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        height: 1.5
                        width: (parent.width - 4) * Math.min(1.0, root.volumePct / 100.0)
                        radius: 0.75
                        color: root.isMuted ? "#F43F5E" : Theme.accentPrimary
                        opacity: 0.8
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.5
                        text: (root.isMuted ? "󰖁 " : "󰕾 ") + root.volumePct + "%"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.isMuted ? "#FCA5A5" : Theme.textPrimary
                    }

                    WheelHandler {
                        onWheel: (event) => root.adjustVolume(event.angleDelta.y > 0 ? 5 : -5)
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleMute()
                    }
                }

                Item { Layout.fillWidth: true }

                // Назад
                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰒮"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.prevTrack() }
                }

                // Play / Pause
                Rectangle {
                    Layout.preferredWidth: 44; Layout.preferredHeight: 20; radius: 5
                    color: Theme.accentPrimary
                    scale: playMa.pressed ? 0.93 : 1.0
                    Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.55 } }
                    Text { anchors.centerIn: parent; text: root.isPlaying ? "󰏤" : "󰐊"; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true; color: Theme.bgBase }
                    MouseArea { id: playMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.togglePlaySmooth() }
                }

                // Вперёд
                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰒭"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nextTrack() }
                }

                Item { Layout.fillWidth: true }

                // Шаг -10s / +10s
                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "-10"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.seekToSeconds(root.positionSec - 10) }
                }
                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "+10"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.seekToSeconds(root.positionSec + 10) }
                }
            }

            // =================================================================
            // КОМПАКТНЫЙ 3-СТРОЧНЫЙ БЛОК ЛИРИКИ (ПРЕДЫДУЩАЯ / ТЕКУЩАЯ / СЛЕДУЮЩАЯ)
            // =================================================================
            Rectangle {
                visible: root.activeDrawer === "lyrics"
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: 6
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderActive

                Text {
                    visible: root.lyricLines.length === 0
                    anchors.centerIn: parent
                    text: "NO LYRICS IN .FLAC OR .LRC"
                    font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                }

                Column {
                    visible: root.lyricLines.length > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 0

                    Repeater {
                        model: root.lyricLines.length > 0 ? [-1, 0, 1] : []
                        delegate: Item {
                            id: lyricSlot
                            property int lineIdx: (root.activeLyricIndex < 0 ? 0 : root.activeLyricIndex) + modelData
                            property bool valid: lineIdx >= 0 && lineIdx < root.lyricLines.length
                            property bool isCurrent: modelData === 0
                            width: parent.width
                            height: isCurrent ? 14 : 11

                            Text {
                                id: lyricTxt
                                anchors.centerIn: parent
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: lyricSlot.valid ? root.lyricLines[lyricSlot.lineIdx].text : " "
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: lyricSlot.isCurrent
                                color: lyricSlot.isCurrent ? Theme.accentPrimary : Theme.textSecondary
                                opacity: lyricSlot.isCurrent ? 1.0 : 0.42
                                scale: lyricSlot.isCurrent ? 1.0 : 0.80
                                transformOrigin: Item.Center

                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: lyricSlot.valid && root.lyricsSynced
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.seekToSeconds(root.lyricLines[lyricSlot.lineIdx].timeSec)
                            }
                        }
                    }
                }
            }
        }
    }
}