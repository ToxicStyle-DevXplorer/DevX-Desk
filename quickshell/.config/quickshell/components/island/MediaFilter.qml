import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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
    property bool isCurrentTab: false
    property bool isCompactTab: false
    property bool isDormant: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    readonly property bool _cavaNeeded: isPlaying && !isDormant && (isCurrentTab || !expanded)
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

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

    // --- Синхронизированные субтитры (Namida .flac / .lrc / LRCLIB) ---
    property var lyricLines: []
    property bool lyricsSynced: false
    property int activeLyricIndex: -1
    property int manualLyricOffset: 0
    property string _loadedLyricsKey: ""
    property bool _pendingLyricsReload: false
    property bool _forceNextReload: false

    onActiveLyricIndexChanged: {
        // При переходе песни к следующей строке возвращаем фокус на текущее предложение
        if (manualLyricOffset !== 0) manualLyricOffset = 0;
    }

    onExpandedChanged: {
        if (expanded) {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
            requestLyricsLoad(false);
        } else {
            manualLyricOffset = 0;
        }
    }

    onActiveDrawerChanged: {
        manualLyricOffset = 0;
        if (activeDrawer === "lyrics") {
            requestLyricsLoad(root.lyricLines.length === 0);
        }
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
                "ORIG=$(playerctl -p \"$P\" volume 2>/dev/null || echo 1.0); " +
                "[ -z \"$ORIG\" ] && ORIG=1.0; " +
                "for m in 0.72 0.45 0.20 0.04; do " +
                "  V=$(awk -v o=\"$ORIG\" -v k=\"$m\" 'BEGIN{printf \"%.3f\", o*k}'); " +
                "  playerctl -p \"$P\" volume \"$V\" 2>/dev/null || break; " +
                "  sleep 0.04; " +
                "done; " +
                "playerctl -p \"$P\" pause 2>/dev/null || playerctl pause; " +
                "sleep 0.08; playerctl -p \"$P\" volume \"$ORIG\" 2>/dev/null || true",
                "sh", root.currentPlayerName
            ]);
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

    function prevTrack() { runPlayerCtl(["previous"]); }
    function nextTrack() { runPlayerCtl(["next"]); }

    function seekToRatio(ratio) {
        if (durationSec <= 0) return;
        let target = Math.max(0, Math.min(durationSec, ratio * durationSec));
        positionSec = target;
        manualLyricOffset = 0;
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
        root.requestBurst("󰓅", "SPEED " + speedSteps[speedIdx] + "x", Theme.accentPrimary, 1600, "");
    }

    function cyclePlayer() {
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

    function adjustVolume(deltaPct) {
        let next = Math.max(0, Math.min(150, volumePct + deltaPct));
        volumePct = next;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (deltaPct > 0 ? "+" : "") + deltaPct + "%"]);
    }

    function toggleMute() {
        isMuted = !isMuted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function updateFrequencyBands(bars) {
        if (!bars || bars.length < 12) return;
        let b = 0, m = 0, h = 0;
        for (let i = 0; i < 6; i++) b += bars[i];
        for (let i = 6; i < 20; i++) m += bars[i];
        for (let i = 20; i < Math.min(32, bars.length); i++) h += bars[i];
        root.bassEnergy = b / 6.0;
        root.midEnergy = m / 14.0;
        root.highEnergy = h / Math.max(1, Math.min(32, bars.length) - 20);
    }

    function parseLrcText(rawText) {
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

    function requestLyricsLoad(forceReload) {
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
                        root.requestLyricsLoad(true);
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. ПОТОКОВЫЙ CAVA VISUALIZER (32 ПОЛОСЫ + ЭНЕРГИЯ ЧАСТОТ)
    // =========================================================================
    Process {
        id: cavaProc
        running: root._cavaNeeded
        onRunningChanged: if (!running) root._cavaActive = false
        command: ["sh", "-c",
            "command -v cava >/dev/null || exit 0; " +
            "CFG=/tmp/devx_island_cava.conf; " +
            "printf '[general]\\nbars = 32\\nframerate = 30\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' > \"$CFG\"; " +
            "exec cava -p \"$CFG\" 2>/dev/null"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                let raw = line.split(";");
                if (raw.length < 12) return;
                root._cavaActive = true;
                let count = root.barCount;
                let bars = new Array(count);
                let len = raw.length - (raw[raw.length - 1] === "" ? 1 : 0);
                for (let i = 0; i < count; i++) {
                    let v = (parseInt(raw[i % len], 10) || 0) / 100.0;
                    bars[i] = Math.max(0.10, Math.min(1.0, v));
                }
                root.cavaBars = bars;
                root.updateFrequencyBands(bars);
            }
        }
    }

    // Плавный гармонический осциллятор при воспроизведении без cava
    Timer {
        interval: 55
        running: root._cavaNeeded && !root._cavaActive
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
    // 3. СИНХРОНИЗАЦИЯ ПОЗИЦИИ, МЕТАДАННЫХ И ГРОМКОСТИ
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
            "TIT=$([ -n \"$P\" ] && playerctl -p \"$P\" metadata xesam:title 2>/dev/null || echo ''); " +
            "ART=$([ -n \"$P\" ] && playerctl -p \"$P\" metadata xesam:artist 2>/dev/null || echo ''); " +
            "VOL=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.70'); " +
            "printf \"%s|%s|%s|%s|%s|%s|%s|%s\\n\" \"$PL\" \"$P\" \"$POS\" \"$ST\" \"$VOL\" \"$URL\" \"$TIT\" \"$ART\"",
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
                let snapTit = (p[6] || "").trim();
                let snapArt = (p[7] || "").trim();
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
                if (changed || (root.trackTitle !== "No Media Playing" && root.lyricLines.length === 0 && root._loadedLyricsKey === "")) {
                    root.requestLyricsLoad(changed);
                }
            }
        }
    }

    // =========================================================================
    // 4. ЧТЕНИЕ ЛИРИКИ: /PROC/FD + БИНАРНЫЙ FLAC ПАРСЕР + NAMIDA + LRCLIB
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

        command: ["python3", "-c",
            "import json, os, re, struct, subprocess, sys, time, urllib.parse, urllib.request\n" +
            "url, title, artist, player, force_flag = sys.argv[1:6]\n" +
            "AUDIO_EXTS = ('.flac', '.mp3', '.m4a', '.opus', '.ogg', '.wav')\n" +
            "LYRIC_TAGS = ('SYNCEDLYRICS', 'LYRICS', 'UNSYNCEDLYRICS', 'USLT', 'SYLT', 'LYRIC')\n" +
            "\n" +
            "if (not artist or artist.lower() in ('idle', 'unknown artist')) and ' - ' in title:\n" +
            "    parts = title.split(' - ', 1)\n" +
            "    artist, title = parts[0].strip(), parts[1].strip()\n" +
            "\n" +
            "def norm(s):\n" +
            "    s = re.sub(r'\\([^)]*\\)|\\[[^\\]]*\\]', ' ', s or '')\n" +
            "    s = re.sub(r'[^0-9a-zA-Zа-яА-ЯёЁ]+', ' ', s).strip().lower()\n" +
            "    return s\n" +
            "\n" +
            "def read_flac_vorbis_binary(path):\n" +
            "    tags = {}\n" +
            "    try:\n" +
            "        with open(path, 'rb') as f:\n" +
            "            if f.read(4) != b'fLaC':\n" +
            "                return tags\n" +
            "            while True:\n" +
            "                hdr = f.read(4)\n" +
            "                if len(hdr) < 4:\n" +
            "                    break\n" +
            "                is_last = (hdr[0] & 0x80) != 0\n" +
            "                btype = hdr[0] & 0x7F\n" +
            "                blen = int.from_bytes(hdr[1:4], 'big')\n" +
            "                if btype == 4:\n" +
            "                    data = f.read(blen)\n" +
            "                    if len(data) >= 8:\n" +
            "                        vlen = struct.unpack('<I', data[0:4])[0]\n" +
            "                        pos = 4 + vlen\n" +
            "                        if pos + 4 <= len(data):\n" +
            "                            cnt = struct.unpack('<I', data[pos:pos+4])[0]\n" +
            "                            pos += 4\n" +
            "                            for _ in range(cnt):\n" +
            "                                if pos + 4 > len(data):\n" +
            "                                    break\n" +
            "                                ilen = struct.unpack('<I', data[pos:pos+4])[0]\n" +
            "                                pos += 4\n" +
            "                                raw_item = data[pos:pos+ilen].decode('utf-8', 'replace')\n" +
            "                                pos += ilen\n" +
            "                                if '=' in raw_item:\n" +
            "                                    k, v = raw_item.split('=', 1)\n" +
            "                                    tags.setdefault(k.strip().upper(), []).append(v)\n" +
            "                    break\n" +
            "                else:\n" +
            "                    f.seek(blen, 1)\n" +
            "                if is_last:\n" +
            "                    break\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "    return tags\n" +
            "\n" +
            "def read_embedded_lyrics(path):\n" +
            "    if not path or not os.path.isfile(path):\n" +
            "        return ''\n" +
            "    if path.lower().endswith('.flac'):\n" +
            "        vtags = read_flac_vorbis_binary(path)\n" +
            "        for k in LYRIC_TAGS:\n" +
            "            if k in vtags:\n" +
            "                txt = '\\n'.join(vtags[k]).strip()\n" +
            "                if txt:\n" +
            "                    return txt\n" +
            "    try:\n" +
            "        out = subprocess.check_output([\n" +
            "            'ffprobe', '-v', 'quiet',\n" +
            "            '-show_entries', 'format_tags=LYRICS:format_tags=SYNCEDLYRICS:format_tags=UNSYNCEDLYRICS:format_tags=USLT:stream_tags=LYRICS',\n" +
            "            '-of', 'default=nw=1:nk=1', path\n" +
            "        ], stderr=subprocess.DEVNULL).decode('utf-8', 'replace').strip()\n" +
            "        if out:\n" +
            "            return out.replace('\\\\r\\\\n', '\\n').replace('\\\\n', '\\n')\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "    return ''\n" +
            "\n" +
            "def try_audio_file(path):\n" +
            "    if not path or not os.path.isfile(path):\n" +
            "        return ''\n" +
            "    base, _ = os.path.splitext(path)\n" +
            "    for ext in ('.lrc', '.LRC', '.txt'):\n" +
            "        if os.path.isfile(base + ext):\n" +
            "            txt = open(base + ext, encoding='utf-8', errors='replace').read().strip()\n" +
            "            if txt:\n" +
            "                return txt\n" +
            "    return read_embedded_lyrics(path)\n" +
            "\n" +
            "# 0. Проверка локального кэша лирики\n" +
            "cache_dir = os.path.expanduser('~/.cache/devx-lyrics')\n" +
            "os.makedirs(cache_dir, exist_ok=True)\n" +
            "safe_key = re.sub(r'[\\\\/:*?\"<>|]+', '_', f'{artist} - {title}'.strip(' -'))\n" +
            "cache_lrc = os.path.join(cache_dir, safe_key + '.lrc')\n" +
            "cache_none = os.path.join(cache_dir, safe_key + '.none')\n" +
            "if force_flag == '1' and os.path.isfile(cache_none):\n" +
            "    try: os.remove(cache_none)\n" +
            "    except Exception: pass\n" +
            "if safe_key and os.path.isfile(cache_lrc):\n" +
            "    cached_txt = open(cache_lrc, encoding='utf-8', errors='replace').read().strip()\n" +
            "    if cached_txt:\n" +
            "        print(cached_txt); sys.exit(0)\n" +
            "\n" +
            "# 1. Прямой URI из MPRIS\n" +
            "local_path = ''\n" +
            "if url.startswith('file://'):\n" +
            "    local_path = urllib.parse.unquote(urllib.parse.urlparse(url).path)\n" +
            "elif url.startswith('/'):\n" +
            "    local_path = url\n" +
            "res = try_audio_file(local_path)\n" +
            "if res:\n" +
            "    print(res); sys.exit(0)\n" +
            "\n" +
            "# 2. Открытые аудиофайлы текущего пользователя через /proc/<pid>/fd\n" +
            "my_uid = os.getuid()\n" +
            "try:\n" +
            "    for pid in os.listdir('/proc'):\n" +
            "        if not pid.isdigit(): continue\n" +
            "        pdir = f'/proc/{pid}'\n" +
            "        try:\n" +
            "            if os.stat(pdir).st_uid != my_uid: continue\n" +
            "            fd_dir = f'{pdir}/fd'\n" +
            "            for fd in os.listdir(fd_dir):\n" +
            "                try:\n" +
            "                    target = os.readlink(os.path.join(fd_dir, fd))\n" +
            "                except Exception:\n" +
            "                    continue\n" +
            "                if target.lower().endswith(AUDIO_EXTS) and os.path.isfile(target):\n" +
            "                    res = try_audio_file(target)\n" +
            "                    if res:\n" +
            "                        print(res); sys.exit(0)\n" +
            "        except Exception:\n" +
            "            continue\n" +
            "except Exception:\n" +
            "    pass\n" +
            "\n" +
            "# 3. Поиск по музыкальным директориям\n" +
            "n_title = norm(title)\n" +
            "xdg_music = ''\n" +
            "try:\n" +
            "    xdg_music = subprocess.check_output(['xdg-user-dir', 'MUSIC'], stderr=subprocess.DEVNULL).decode('utf-8', 'ignore').strip()\n" +
            "except Exception:\n" +
            "    pass\n" +
            "search_roots = []\n" +
            "for r in [xdg_music, os.path.expanduser('~/Music'), os.path.expanduser('~/Музыка'), os.path.expanduser('~/Namida'),\n" +
            "          os.path.expanduser('~/Downloads'), os.path.expanduser('~/Desktop'),\n" +
            "          os.path.expanduser('~/.local/share/namida'), os.path.expanduser('~/.local/share/com.msob7y.namida'),\n" +
            "          os.path.expanduser('~/.config/namida'), os.path.expanduser('~/.cache/namida'), os.path.expanduser('~/.lyrics')]:\n" +
            "    if r and os.path.isdir(r) and r not in search_roots:\n" +
            "        search_roots.append(r)\n" +
            "\n" +
            "flac_pool = []\n" +
            "if n_title:\n" +
            "    for root_dir in search_roots:\n" +
            "        base_depth = root_dir.rstrip(os.sep).count(os.sep)\n" +
            "        for cur_root, dirs, files in os.walk(root_dir):\n" +
            "            if cur_root.count(os.sep) - base_depth > 5:\n" +
            "                dirs[:] = []\n" +
            "                continue\n" +
            "            for fn in files:\n" +
            "                low = fn.lower()\n" +
            "                fp = os.path.join(cur_root, fn)\n" +
            "                n_fn = norm(os.path.splitext(fn)[0])\n" +
            "                if low.endswith('.lrc') and n_title in n_fn:\n" +
            "                    txt = open(fp, encoding='utf-8', errors='replace').read().strip()\n" +
            "                    if txt:\n" +
            "                        print(txt); sys.exit(0)\n" +
            "                if low.endswith(AUDIO_EXTS):\n" +
            "                    if n_title in n_fn:\n" +
            "                        res = try_audio_file(fp)\n" +
            "                        if res:\n" +
            "                            print(res); sys.exit(0)\n" +
            "                    elif low.endswith('.flac') and len(flac_pool) < 120:\n" +
            "                        flac_pool.append(fp)\n" +
            "    for fp in flac_pool:\n" +
            "        vtags = read_flac_vorbis_binary(fp)\n" +
            "        t_val = ' '.join(vtags.get('TITLE', []))\n" +
            "        if norm(t_val) == n_title:\n" +
            "            res = try_audio_file(fp)\n" +
            "            if res:\n" +
            "                print(res); sys.exit(0)\n" +
            "\n" +
            "# 4. MPRIS xesam:asText\n" +
            "try:\n" +
            "    cmd = ['playerctl'] + (['-p', player] if player else []) + ['metadata', 'xesam:asText']\n" +
            "    mpris_txt = subprocess.check_output(cmd, stderr=subprocess.DEVNULL).decode('utf-8', 'replace').strip()\n" +
            "    if mpris_txt:\n" +
            "        print(mpris_txt); sys.exit(0)\n" +
            "except Exception:\n" +
            "    pass\n" +
            "\n" +
            "# 5. Онлайн-получение синхронизированной лирики (LRCLIB)\n" +
            "if title and not (os.path.isfile(cache_none) and (time.time() - os.path.getmtime(cache_none) < 600)):\n" +
            "    headers = {'User-Agent': 'Quickshell-DevX-Media/1.0'}\n" +
            "    api_urls = []\n" +
            "    if artist and artist.lower() not in ('idle', 'unknown artist'):\n" +
            "        q_get = urllib.parse.urlencode({'artist_name': artist, 'track_name': title})\n" +
            "        api_urls.append('https://lrclib.net/api/get?' + q_get)\n" +
            "    q_search = urllib.parse.urlencode({'q': f'{artist} {title}'.strip()})\n" +
            "    api_urls.append('https://lrclib.net/api/search?' + q_search)\n" +
            "    for api_u in api_urls:\n" +
            "        try:\n" +
            "            req = urllib.request.Request(api_u, headers=headers)\n" +
            "            with urllib.request.urlopen(req, timeout=4) as resp:\n" +
            "                payload = json.loads(resp.read().decode('utf-8', 'replace'))\n" +
            "            items = payload if isinstance(payload, list) else [payload]\n" +
            "            best_txt = ''\n" +
            "            for it in items:\n" +
            "                if not isinstance(it, dict): continue\n" +
            "                s_lrc = (it.get('syncedLyrics') or '').strip()\n" +
            "                p_lrc = (it.get('plainLyrics') or '').strip()\n" +
            "                if s_lrc:\n" +
            "                    best_txt = s_lrc; break\n" +
            "                if p_lrc and not best_txt:\n" +
            "                    best_txt = p_lrc\n" +
            "            if best_txt:\n" +
            "                if safe_key:\n" +
            "                    try: open(cache_lrc, 'w', encoding='utf-8').write(best_txt)\n" +
            "                    except Exception: pass\n" +
            "                print(best_txt); sys.exit(0)\n" +
            "        except Exception:\n" +
            "            pass\n" +
            "    if safe_key:\n" +
            "        try: open(cache_none, 'w').write('0')\n" +
            "        except Exception: pass\n",
            lyricsProc.mediaUrl, lyricsProc.titleQuery, lyricsProc.artistQuery, lyricsProc.playerName, lyricsProc.forceFlag
        ]
        stdout: StdioCollector {
            onStreamFinished: root.parseLrcText(text)
        }
    }

    // Локальный тик прогресса
    Timer {
        interval: root.activeDrawer === "lyrics" ? 180 : 1000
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
        spacing: root.gridGap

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

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isPlaying
            spacing: 2
            height: 10

            Repeater {
                model: 4
                delegate: Rectangle {
                    anchors.bottom: parent.bottom
                    width: 1.8
                    height: Math.max(2, 10 * (root.cavaBars[index * 7] || 0.25))
                    radius: 0.9
                    color: Theme.accentPrimary
                    Behavior on height { NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }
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

            // =================================================================
            // РЯД 1: ОРБИТАЛЬНЫЙ АУДИО-РЕАКТОР + МЕТАДАННЫЕ + LYRICS / SPEED
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Орбитальный аудио-реактор с двумя встречными орбитами и 5-полосным спектром
                Item {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: coreMouse.pressed ? 0.90 : (coreMouse.containsMouse ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    // Пульсирующая басовая волна
                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(Theme.accentPrimary, root.isPlaying ? (0.04 + root.bassEnergy * 0.12) : 0.0)
                        border.width: 1
                        border.color: Theme.accentPrimary
                        opacity: root.isPlaying ? (0.18 + root.bassEnergy * 0.52) : 0.0
                        scale: root.isPlaying ? (0.86 + root.bassEnergy * 0.22) : 0.80
                        Behavior on scale { NumberAnimation { duration: 85; easing.type: Easing.OutQuad } }
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }

                    // Внешняя орбита с маркерами (вращается по часовой)
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.isPlaying && root.isCurrentTab
                            from: 0; to: 360; duration: 7500; loops: Animation.Infinite
                        }

                        Repeater {
                            model: 6
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 60
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 1.5
                                    width: root.isPlaying ? 3.5 : 2.0
                                    height: 1.5
                                    radius: 0.75
                                    color: root.isPlaying ? Theme.accentPrimary : Theme.matrixOff
                                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                                }
                            }
                        }
                    }

                    // Внутренняя встречная орбита (вращается против часовой)
                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.isPlaying && root.isCurrentTab
                            from: 360; to: 0; duration: 5200; loops: Animation.Infinite
                        }

                        Repeater {
                            model: 4
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 90 + 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    width: 1.6
                                    height: 1.6
                                    radius: 0.8
                                    color: Theme.textSecondary
                                    opacity: root.isPlaying ? 0.75 : 0.25
                                }
                            }
                        }
                    }

                    // Дуга прогресса трека
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        antialiasing: true

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: Theme.matrixOff
                            fillColor: "transparent"
                            PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                        }

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: Theme.accentPrimary
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                                startAngle: -90; sweepAngle: root.playbackProgress * 360
                            }
                        }
                    }

                    // Центральная капсула с живым 5-полосным спектром
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: root.isPlaying ? Theme.accentPrimary : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 2
                            height: 14

                            Repeater {
                                model: [
                                    root.highEnergy * 0.85,
                                    root.midEnergy,
                                    root.bassEnergy,
                                    root.midEnergy * 0.95,
                                    root.highEnergy * 0.80
                                ]
                                delegate: Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2.0
                                    height: root.isPlaying
                                            ? Math.max(3.5, 14 * Math.min(1.0, modelData))
                                            : (index === 2 ? 7 : 3.5)
                                    radius: 1.0
                                    color: index === 2 ? Theme.textPrimary : Theme.accentPrimary
                                    Behavior on height { NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: coreMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePlaySmooth()
                    }
                }

                // Метаданные трека с анимацией выезда при смене песни
                ColumnLayout {
                    id: metaBox
                    Layout.fillWidth: true
                    spacing: 2

                    property real slideOffset: 0
                    property real slideAlpha: 1.0

                    Connections {
                        target: root
                        function onTrackTitleChanged() {
                            trackSwitchAnim.restart();
                        }
                    }

                    ParallelAnimation {
                        id: trackSwitchAnim
                        NumberAnimation { target: metaBox; property: "slideOffset"; from: 10; to: 0; duration: 280; easing.type: Easing.OutExpo }
                        NumberAnimation { target: metaBox; property: "slideAlpha"; from: 0.15; to: 1.0; duration: 240; easing.type: Easing.OutCubic }
                    }

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: titleCore.implicitHeight
                        opacity: metaBox.slideAlpha
                        transform: Translate { x: metaBox.slideOffset }

                        Text {
                            visible: root.isPlaying
                            anchors.fill: parent
                            anchors.leftMargin: 0.7
                            anchors.topMargin: -0.5
                            elide: Text.ElideRight
                            text: root.trackTitle
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.34)
                        }
                        Text {
                            id: titleCore
                            anchors.fill: parent
                            elide: Text.ElideRight
                            text: root.trackTitle
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.gridGap
                        opacity: metaBox.slideAlpha
                        transform: Translate { x: metaBox.slideOffset * 0.6 }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.trackArtist
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            color: Theme.textSecondary
                        }

                        Rectangle {
                            visible: root.currentPlayerName !== ""
                            height: 15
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
                    spacing: 4

                    Rectangle {
                        Layout.preferredHeight: 16
                        Layout.preferredWidth: 50
                        radius: 5
                        color: root.activeDrawer === "lyrics" ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: (root.activeDrawer === "lyrics" || root.lyricLines.length > 0) ? Theme.accentPrimary : Theme.borderDefault
                        scale: lyricsBtnMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 3
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.lyricLines.length > 0 || lyricsProc.running
                                width: 4; height: 4; radius: 2
                                color: root.activeDrawer === "lyrics"
                                       ? Theme.bgBase
                                       : (lyricsProc.running ? "#F59E0B" : "#22C55E")
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "LYRICS"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.activeDrawer === "lyrics" ? Theme.bgBase : (root.lyricLines.length > 0 ? Theme.accentPrimary : Theme.textSecondary)
                            }
                        }
                        MouseArea {
                            id: lyricsBtnMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeDrawer = (root.activeDrawer === "lyrics" ? "" : "lyrics")
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 16
                        Layout.preferredWidth: 50
                        radius: 5
                        color: root.speedIdx > 0 ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.speedIdx > 0 ? Theme.accentPrimary : Theme.borderDefault
                        scale: speedBtnMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            anchors.centerIn: parent
                            text: root.playbackRate + "x"
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.speedIdx > 0 ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            id: speedBtnMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cycleSpeed()
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: МАГНИТНЫЙ ПЛАЗМЕННЫЙ ФИЛАМЕНТ И GLYPH-ГОРИЗОНТ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Text {
                    Layout.preferredWidth: 28
                    text: waveMa.containsMouse && root.durationSec > 0
                          ? root.fmtTime((waveMa.mouseX / Math.max(1, waveMa.width)) * root.durationSec)
                          : root.fmtTime(root.positionSec)
                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                    color: waveMa.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Item {
                    id: waveContainer
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24

                    property real flowPhase: 0.0
                    property real energySmooth: root.isPlaying ? 1.0 : 0.0
                    property real hoverSmooth: waveMa.containsMouse ? 1.0 : 0.0
                    property real smoothProgress: root.playbackProgress

                    Behavior on energySmooth { NumberAnimation { duration: 360; easing.type: Easing.OutExpo } }
                    Behavior on hoverSmooth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on smoothProgress {
                        enabled: !waveMa.pressed
                        NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
                    }

                    onSmoothProgressChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onEnergySmoothChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onHoverSmoothChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onWidthChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()

                    Timer {
                        interval: 33 // ~30 FPS плавный поток волны
                        running: root.isCurrentTab && (waveContainer.energySmooth > 0.01 || waveContainer.hoverSmooth > 0.01)
                        repeat: true
                        onTriggered: {
                            waveContainer.flowPhase += 0.16 + root.bassEnergy * 0.14;
                            waveCanvas.requestPaint();
                        }
                    }

                    Canvas {
                        id: waveCanvas
                        anchors.fill: parent
                        antialiasing: true

                        property var _cachedGrad: null
                        property real _gradHeadX: -1
                        property color _gradAcc: "transparent"

                        onPaint: {
                            let ctx = getContext("2d");
                            let w = width;
                            let h = height;
                            ctx.clearRect(0, 0, w, h);
                            if (w <= 4 || h <= 4) return;

                            let midY = h * 0.5;
                            let prog = Math.max(0, Math.min(1, waveContainer.smoothProgress));
                            let headX = prog * w;
                            let energy = waveContainer.energySmooth;
                            let hover = waveContainer.hoverSmooth;
                            let mx = waveMa.mouseX;
                            let my = waveMa.mouseY;
                            let acc = Theme.accentPrimary;
                            let offCol = Theme.matrixOff;
                            let bars = root.cavaBars;
                            let bLen = bars ? bars.length : 0;

                            function sampleY(x, phaseShift, ampScale) {
                                let ratio = x / w;
                                let barIdx = bLen > 0 ? Math.min(bLen - 1, Math.floor(ratio * bLen)) : 0;
                                let spec = bLen > 0 ? (bars[barIdx] || 0.2) : 0.2;

                                // Затухание амплитуды у краёв и усиление ближе к головке
                                let edgeEnv = Math.sin(Math.PI * Math.min(1, Math.max(0, ratio)));
                                let wave = Math.sin(x * 0.085 - waveContainer.flowPhase + phaseShift) * 0.65
                                         + Math.cos(x * 0.17 + waveContainer.flowPhase * 1.3 - phaseShift) * 0.35;
                                let disp = wave * (2.0 + spec * 7.5) * edgeEnv * energy * ampScale;

                                // Магнитное притяжение струны к курсору мыши
                                if (hover > 0.01) {
                                    let dx = x - mx;
                                    let dist = Math.abs(dx);
                                    if (dist < 42) {
                                        let pull = Math.pow(1.0 - dist / 42.0, 2) * hover;
                                        let targetPullY = Math.max(-7, Math.min(7, (my - midY) * 0.75));
                                        disp += targetPullY * pull;
                                    }
                                }
                                return midY + disp;
                            }

                            function drawSmoothCurve(maxX, phaseShift, ampScale) {
                                let step = 8;
                                let prevX = 0;
                                let prevY = sampleY(0, phaseShift, ampScale);
                                ctx.beginPath();
                                ctx.moveTo(prevX, prevY);
                                for (let x = step; x < maxX; x += step) {
                                    let curY = sampleY(x, phaseShift, ampScale);
                                    let midX = (prevX + x) * 0.5;
                                    ctx.quadraticCurveTo(prevX, prevY, midX, (prevY + curY) * 0.5);
                                    prevX = x;
                                    prevY = curY;
                                }
                                let endY = sampleY(maxX, phaseShift, ampScale);
                                ctx.quadraticCurveTo(prevX, prevY, maxX, endY);
                                return endY;
                            }

                            // 1. Будущий трек: минималистичный Glyph-горизонт из микроточек
                            let dotStep = 8;
                            for (let dx = Math.ceil((headX + 5) / dotStep) * dotStep; dx < w - 2; dx += dotStep) {
                                let ripple = Math.sin(dx * 0.12 - waveContainer.flowPhase * 0.8) * 1.2 * energy;
                                let distCursor = hover > 0.01 ? Math.abs(dx - mx) : 999;
                                let nearCursor = distCursor < 28 ? (1.0 - distCursor / 28.0) * hover : 0;

                                ctx.beginPath();
                                ctx.arc(dx, midY + ripple, 1.0 + nearCursor * 0.9, 0, Math.PI * 2);
                                ctx.fillStyle = nearCursor > 0.1
                                    ? Qt.rgba(acc.r, acc.g, acc.b, 0.35 + nearCursor * 0.55)
                                    : Qt.rgba(offCol.r, offCol.g, offCol.b, 0.55);
                                ctx.fill();
                            }

                            // 2. Пройденный трек: двухфазный плазменный филамент (без save/clip/restore)
                            let orbY = midY;
                            if (headX > 1) {
                                if (energy > 0.04) {
                                    drawSmoothCurve(headX, 1.8, 0.72);
                                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.28 * energy);
                                    ctx.lineWidth = 1.2;
                                    ctx.stroke();
                                }

                                if (!_cachedGrad || Math.abs(headX - _gradHeadX) > 4 || _gradAcc !== acc) {
                                    let grad = ctx.createLinearGradient(0, 0, Math.max(12, headX), 0);
                                    grad.addColorStop(0.0, Qt.rgba(acc.r, acc.g, acc.b, 0.28));
                                    grad.addColorStop(0.65, Qt.rgba(acc.r, acc.g, acc.b, 0.82));
                                    grad.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, 1.0));
                                    _cachedGrad = grad;
                                    _gradHeadX = headX;
                                    _gradAcc = acc;
                                }

                                orbY = drawSmoothCurve(headX, 0.0, 1.0);
                                ctx.strokeStyle = _cachedGrad;
                                ctx.lineWidth = 2.0 + hover * 0.4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                // Шлейф из 3 кинетических микро-искр позади головки
                                if (energy > 0.1) {
                                    for (let k = 1; k <= 3; k++) {
                                        let tx = headX - k * 6.5;
                                        if (tx > 2) {
                                            let ty = sampleY(tx, 0.0, 1.0);
                                            ctx.beginPath();
                                            ctx.arc(tx, ty, 1.5 - k * 0.3, 0, Math.PI * 2);
                                            ctx.fillStyle = Qt.rgba(1, 1, 1, (0.55 - k * 0.14) * energy);
                                            ctx.fill();
                                        }
                                    }
                                }
                            } else {
                                orbY = sampleY(headX, 0.0, 1.0);
                            }

                            // 3. Гравитационное кольцо-индикатор в точке воспроизведения
                            let orbR = 3.4 + hover * 1.6 + (root.bassEnergy * 1.2 * energy);

                            // Мягкое внешнее гало
                            ctx.beginPath();
                            ctx.arc(headX, orbY, orbR + 3.0, 0, Math.PI * 2);
                            ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.16 + hover * 0.14);
                            ctx.fill();

                            // Корпус кольца
                            ctx.beginPath();
                            ctx.arc(headX, orbY, orbR, 0, Math.PI * 2);
                            ctx.fillStyle = Theme.bgElevated;
                            ctx.fill();
                            ctx.lineWidth = 1.6;
                            ctx.strokeStyle = acc;
                            ctx.stroke();

                            // Яркое ядро внутри кольца
                            ctx.beginPath();
                            ctx.arc(headX, orbY, 1.3 + hover * 0.4, 0, Math.PI * 2);
                            ctx.fillStyle = Theme.textPrimary;
                            ctx.fill();
                        }
                    }

                    // Тонкий вертикальный прицел при наведении мышью для точной перемотки
                    Rectangle {
                        visible: waveMa.containsMouse && root.durationSec > 0
                        x: Math.max(0, Math.min(parent.width - 1, waveMa.mouseX))
                        y: 2
                        width: 1
                        height: parent.height - 4
                        color: Theme.accentPrimary
                        opacity: 0.45
                    }

                    MouseArea {
                        id: waveMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: (mouse) => {
                            waveCanvas.requestPaint();
                            if (pressed) root.seekToRatio(mouse.x / Math.max(1, width));
                        }
                        onPressed: (mouse) => root.seekToRatio(mouse.x / Math.max(1, width))
                        onExited: waveCanvas.requestPaint()
                    }
                }

                Text {
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: root.fmtTime(root.durationSec)
                    font.family: Theme.fontMono; font.pixelSize: 8
                    color: Theme.textSecondary
                }
            }

            // =================================================================
            // ЧИСТЫЙ ВЫВОД ЛИРИКИ БЕЗ ПОЛОСОК (С ПЛАВНЫМИ ПЕРЕХОДАМИ МЕЖДУ ФРАЗАМИ)
            // =================================================================
            Rectangle {
                id: lyricsBox
                readonly property bool isOpen: root.activeDrawer === "lyrics"
                Layout.fillWidth: true
                Layout.preferredHeight: isOpen ? 56 : 0
                visible: isOpen
                enabled: isOpen
                opacity: isOpen ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault
                clip: true

                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                // Статус поиска + кнопка повторного сканирования
                Row {
                    visible: root.lyricLines.length === 0
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: lyricsProc.running ? "FETCHING LYRICS..." : "NO LYRICS FOUND"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        visible: !lyricsProc.running
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18
                        width: retryTxt.implicitWidth + 10
                        radius: 5
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: retryTxt
                            anchors.centerIn: parent
                            text: "↻ RETRY"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.requestLyricsLoad(true)
                        }
                    }
                }

                // Сцена предложений (прямое Y-позиционирование без схлопывания Column)
                Item {
                    id: lyricViewport
                    visible: root.lyricLines.length > 0
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 3
                    anchors.bottomMargin: 3
                    clip: true

                    readonly property real lineHeight: 16
                    readonly property real centerY: (height - lineHeight) * 0.5
                    readonly property int baseIdx: Math.max(0, Math.min(root.lyricLines.length - 1, root.activeLyricIndex))
                    readonly property int displayIdx: Math.max(0, Math.min(root.lyricLines.length - 1, baseIdx + root.manualLyricOffset))

                    WheelHandler {
                        onWheel: (event) => {
                            if (root.lyricLines.length === 0) return;
                            let step = event.angleDelta.y > 0 ? -1 : 1;
                            let nextOff = root.manualLyricOffset + step;
                            let target = lyricViewport.baseIdx + nextOff;
                            if (target >= 0 && target < root.lyricLines.length) {
                                root.manualLyricOffset = nextOff;
                            }
                        }
                    }

                    Repeater {
                        model: root.activeDrawer === "lyrics" ? root.lyricLines : []
                        delegate: Item {
                            id: lineDelegate
                            width: lyricViewport.width
                            height: lyricViewport.lineHeight

                            readonly property int rel: index - lyricViewport.displayIdx
                            readonly property int dist: Math.abs(rel)
                            readonly property bool isCurrent: rel === 0

                            visible: dist <= 2
                            y: lyricViewport.centerY + (rel * lyricViewport.lineHeight)
                            opacity: isCurrent ? 1.0 : (dist === 1 ? 0.36 : 0.0)
                            scale: isCurrent ? 1.0 : 0.88
                            transformOrigin: Item.Center

                            Behavior on y {
                                NumberAnimation {
                                    duration: 340
                                    easing.type: Easing.OutQuint
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutQuint
                                }
                            }

                            // Мягкий неоновый ореол активного предложения
                            Text {
                                visible: lineDelegate.isCurrent
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 0.6
                                anchors.verticalCenterOffset: -0.5
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.text
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.34)
                            }

                            // Основной текст предложения
                            Text {
                                anchors.centerIn: parent
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.text
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: lineDelegate.isCurrent
                                color: lineDelegate.isCurrent ? Theme.textPrimary : Theme.textSecondary

                                Behavior on color { ColorAnimation { duration: 220 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.lyricsSynced && modelData.timeSec >= 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.manualLyricOffset = 0;
                                    root.seekToSeconds(modelData.timeSec);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
