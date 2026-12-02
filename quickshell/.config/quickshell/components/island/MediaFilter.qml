import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "media"
    property string icon: "󰎆"
    property string label: "MEDIA"
    property bool expanded: false
    signal requestCollapse()

    // --- Динамическая высота (114 компактный плеер -> 166 с текстом песни/выходами) ---
    property bool lyricsDrawerOpen: false
    property bool devicesDrawerOpen: false
    readonly property real expandedHeight: (lyricsDrawerOpen || devicesDrawerOpen) ? 166 : 114

    // --- Состояния плееров (MPRIS) ---
    property var mprisPlayers: []
    property int activePlayerIndex: 0
    readonly property string currentPlayerName: (mprisPlayers.length > 0 && activePlayerIndex < mprisPlayers.length)
                                                ? mprisPlayers[activePlayerIndex]
                                                : (SystemState.activePlayer || "mpv")

    // --- Скорость воспроизведения ---
    readonly property var speedSteps: [1.0, 1.25, 1.5, 2.0]
    property int speedIndex: 0
    readonly property real playbackRate: speedSteps[speedIndex]

    // --- Живой Cava спектроанализатор (5 столбиков, 0.0 .. 1.0) ---
    property var cavaBars: [0.15, 0.25, 0.2, 0.3, 0.15]

    // --- Тексты песен / Караоке (LRC) ---
    property var lrcLines: [] // [{ timeSec: 12.4, text: "..." }]
    property string currentLyricLine: ""
    property bool lyricsSearching: false

    // --- Поиск недостающей обложки ---
    property string fetchedArtUrl: ""
    property bool artSearching: false
    readonly property string effectiveArt: SystemState.activeTrackArt !== ""
                                         ? SystemState.activeTrackArt
                                         : fetchedArtUrl

    // --- Буферизация и Shimmer-скелетон ---
    property bool isBuffering: false
    property real _lastRatioCheck: -1
    property int _stalledTicks: 0

    // --- Режим «Только обложка» (Minimal Art Mode) при наведении на винил ---
    property bool artHoverMode: false

    // --- Аудиовыходы (PipeWire / PulseAudio) ---
    property var audioSinks: []

    // --- Авто-пауза при отключении BT-наушников / блокировке ---
    property bool _prevBtEnabled: SystemState.btEnabled

    // Сброс кэшированной обложки и LRC при смене трека
    property string _lastTrackKey: ""
    readonly property string currentTrackKey: (SystemState.activeTrackArtist || "") + " - " + (SystemState.activeTrackTitle || "")

    onCurrentTrackKeyChanged: {
        if (currentTrackKey !== _lastTrackKey) {
            _lastTrackKey = currentTrackKey;
            fetchedArtUrl = "";
            lrcLines = [];
            currentLyricLine = "";
            _stalledTicks = 0;
            isBuffering = false;
            if (SystemState.activeTrackTitle && SystemState.activeTrackTitle !== "") {
                loadOrFetchLyrics();
            }
        }
    }

    // =========================================================================
    // 1. ПЛАВНОЕ ЗАТУХАНИЕ ПРИ ПАУЗЕ (FADE-OUT PAUSE 400ms)
    // =========================================================================
    property real fadeVolBackup: 1.0
    property bool isFadingOut: false

    SequentialAnimation {
        id: fadeOutPauseAnim
        running: false
        ScriptAction {
            script: {
                root.isFadingOut = true;
                Quickshell.execDetached(["sh", "-c",
                    "P=$(playerctl -l 2>/dev/null | head -n1); " +
                    "[ -n \"$P\" ] && playerctl -p \"$P\" volume 2>/dev/null > /tmp/devx_mpris_vol || echo 1.0 > /tmp/devx_mpris_vol"
                ]);
            }
        }
        PauseAnimation { duration: 100 }
        ScriptAction {
            script: Quickshell.execDetached(["sh", "-c", "playerctl volume 0.55 2>/dev/null || true"])
        }
        PauseAnimation { duration: 130 }
        ScriptAction {
            script: Quickshell.execDetached(["sh", "-c", "playerctl volume 0.20 2>/dev/null || true"])
        }
        PauseAnimation { duration: 150 }
        ScriptAction {
            script: {
                SystemState.togglePlayPause();
                Quickshell.execDetached(["sh", "-c",
                    "V=$(cat /tmp/devx_mpris_vol 2>/dev/null); [ -z \"$V\" ] && V=1.0; " +
                    "sleep 0.08; playerctl volume \"$V\" 2>/dev/null || true"
                ]);
                root.isFadingOut = false;
            }
        }
    }

    function smartTogglePlayPause() {
        if (SystemState.activeTrackPlaying && !isFadingOut) {
            fadeOutPauseAnim.restart();
        } else {
            SystemState.togglePlayPause();
        }
    }

    function onMiddleAction() {
        smartTogglePlayPause();
    }

    // =========================================================================
    // 2. CAVA СПЕКТРОАНАЛИЗАТОР (4-5 СТОЛБИКОВ В РЕАЛЬНОМ ВРЕМЕНИ)
    // =========================================================================
    Process {
        id: cavaProc
        running: SystemState.activeTrackPlaying
        command: ["sh", "-c",
            "if command -v cava >/dev/null 2>&1; then " +
            "  printf '[general]\\nbars = 5\\nframerate = 24\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' | cava -p /dev/stdin 2>/dev/null; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                let parts = line.trim().split(";").filter(s => s.length > 0);
                if (parts.length >= 5) {
                    let bars = [];
                    for (let i = 0; i < 5; i++) {
                        let v = parseInt(parts[i], 10);
                        bars.push(isNaN(v) ? 0.15 : Math.max(0.12, Math.min(1.0, v / 100.0)));
                    }
                    root.cavaBars = bars;
                }
            }
        }
    }

    // Плавный резервный генератор ритма, если cava не установлена в системе
    Timer {
        interval: 110
        running: SystemState.activeTrackPlaying && !cavaProc.running
        repeat: true
        onTriggered: {
            let t = Date.now() / 180.0;
            root.cavaBars = [
                0.25 + 0.55 * Math.abs(Math.sin(t)),
                0.35 + 0.60 * Math.abs(Math.cos(t * 1.3)),
                0.40 + 0.55 * Math.abs(Math.sin(t * 0.8 + 1)),
                0.30 + 0.65 * Math.abs(Math.cos(t * 1.7)),
                0.20 + 0.50 * Math.abs(Math.sin(t * 1.1 + 2))
            ];
        }
    }

    // =========================================================================
    // 3. MPRIS ПЛЕЕРЫ, СКОРОСТЬ ВОСПРОИЗВЕДЕНИЯ И АВТО-ПАУЗА (LOCK / BT)
    // =========================================================================
    Process {
        id: mprisPollProc
        command: ["sh", "-c", "playerctl -l 2>/dev/null | tr '\\n' '|'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = text.trim().split("|").filter(s => s.length > 0);
                root.mprisPlayers = list;
                if (root.activePlayerIndex >= list.length) {
                    root.activePlayerIndex = 0;
                }
            }
        }
    }

    // Мониторинг блокировки сессии (loginctl lock-session) -> авто-пауза
    Process {
        id: lockMonitorProc
        running: true
        command: ["sh", "-c",
            "dbus-monitor --system \"type='signal',interface='org.freedesktop.login1.Session',member='Lock'\" 2>/dev/null | " +
            "while read -r line; do echo \"$line\" | grep -q 'member=Lock' && echo LOCKED; done"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (line.trim() === "LOCKED" && SystemState.activeTrackPlaying) {
                    SystemState.togglePlayPause();
                }
            }
        }
    }

    // Авто-пауза при отключении Bluetooth-гарнитуры (Galaxy Buds / OnePlus Buds)
    Connections {
        target: SystemState
        function onBtEnabledChanged() {
            if (root._prevBtEnabled && !SystemState.btEnabled && SystemState.activeTrackPlaying) {
                SystemState.togglePlayPause();
            }
            root._prevBtEnabled = SystemState.btEnabled;
        }
    }

    function cyclePlayer(dir) {
        if (mprisPlayers.length <= 1) return;
        activePlayerIndex = (activePlayerIndex + dir + mprisPlayers.length) % mprisPlayers.length;
        let target = mprisPlayers[activePlayerIndex];
        Quickshell.execDetached(["playerctl", "-p", target, "play"]);
    }

    function cycleSpeed() {
        speedIndex = (speedIndex + 1) % speedSteps.length;
        let rate = speedSteps[speedIndex].toFixed(2);
        Quickshell.execDetached(["sh", "-c",
            "P='" + currentPlayerName + "'; " +
            "playerctl -p \"$P\" rate " + rate + " 2>/dev/null || playerctl rate " + rate + " 2>/dev/null || true"
        ]);
    }

    // =========================================================================
    // 4. СИНХРОНИЗИРОВАННЫЕ ТЕКСТЫ ПЕСЕН (LRC) + АВТО-ПОИСК (SYNCEDLYRICS)
    // =========================================================================
    function parseLrc(rawText) {
        let lines = rawText.split("\n");
        let parsed = [];
        let re = /\[(\d+):(\d+(?:\.\d+)?)\](.*)/;
        for (let i = 0; i < lines.length; i++) {
            let m = re.exec(lines[i]);
            if (m) {
                let sec = parseInt(m[1], 10) * 60 + parseFloat(m[2]);
                let txt = m[3].trim();
                if (txt.length > 0) {
                    parsed.push({ timeSec: sec, text: txt });
                }
            }
        }
        parsed.sort((a, b) => a.timeSec - b.timeSec);
        root.lrcLines = parsed;
    }

    function loadOrFetchLyrics() {
        if (lyricsSearching) return;
        lyricsSearching = true;
        lyricsProc.artist = SystemState.activeTrackArtist || "";
        lyricsProc.title = SystemState.activeTrackTitle || "";
        lyricsProc.running = true;
    }

    Process {
        id: lyricsProc
        property string artist: ""
        property string title: ""
        command: ["python3", "-c",
            "import sys, os, re, json, urllib.request, urllib.parse, subprocess\n" +
            "artist, title = sys.argv[1], sys.argv[2]\n" +
            "cache_dir = os.path.expanduser('~/.cache/devx-lyrics')\n" +
            "os.makedirs(cache_dir, exist_ok=True)\n" +
            "safe_name = re.sub(r'[^a-zA-Z0-9а-яА-Я_-]+', '_', f'{artist}_{title}')[:80] + '.lrc'\n" +
            "cache_file = os.path.join(cache_dir, safe_name)\n" +
            "# 1. Проверяем локальный .lrc рядом с аудиофайлом (через mpris:url)\n" +
            "try:\n" +
            "    url = subprocess.check_output(['playerctl', 'metadata', 'xesam:url'], stderr=subprocess.DEVNULL).decode().strip()\n" +
            "    if url.startswith('file://'):\n" +
            "        local_lrc = os.path.splitext(urllib.parse.unquote(url[7:]))[0] + '.lrc'\n" +
            "        if os.path.exists(local_lrc):\n" +
            "            print(open(local_lrc, encoding='utf-8', errors='ignore').read())\n" +
            "            sys.exit(0)\n" +
            "except Exception:\n" +
            "    pass\n" +
            "# 2. Проверяем кэш\n" +
            "if os.path.exists(cache_file):\n" +
            "    print(open(cache_file, encoding='utf-8', errors='ignore').read())\n" +
            "    sys.exit(0)\n" +
            "# 3. Запрос к lrclib.net (SyncedLyrics API)\n" +
            "try:\n" +
            "    q = urllib.parse.urlencode({'artist_name': artist, 'track_name': title})\n" +
            "    req = urllib.request.Request(f'https://lrclib.net/api/get?{q}', headers={'User-Agent': 'DevxIsland/1.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=5) as resp:\n" +
            "        data = json.loads(resp.read().decode())\n" +
            "        lrc = data.get('syncedLyrics') or ''\n" +
            "        if lrc:\n" +
            "            open(cache_file, 'w', encoding='utf-8').write(lrc)\n" +
            "            print(lrc)\n" +
            "except Exception:\n" +
            "    pass\n",
            lyricsProc.artist, lyricsProc.title
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.lyricsSearching = false;
                if (text.trim().length > 0) {
                    root.parseLrc(text);
                }
            }
        }
    }

    // =========================================================================
    // 5. ПОИСК ОБЛОЖКИ ЧЕРЕЗ iTunes API (ЕСЛИ У ФАЙЛА НЕТ ОБЛОЖКИ)
    // =========================================================================
    function searchMissingCoverArt() {
        if (artSearching || !SystemState.activeTrackTitle) return;
        artSearching = true;
        artFetchProc.query = (SystemState.activeTrackArtist + " " + SystemState.activeTrackTitle).trim();
        artFetchProc.running = true;
    }

    Process {
        id: artFetchProc
        property string query: ""
        command: ["python3", "-c",
            "import sys, json, urllib.request, urllib.parse\n" +
            "q = urllib.parse.urlencode({'term': sys.argv[1], 'entity': 'song', 'limit': 1})\n" +
            "try:\n" +
            "    with urllib.request.urlopen(f'https://itunes.apple.com/search?{q}', timeout=5) as r:\n" +
            "        d = json.loads(r.read().decode())\n" +
            "        if d.get('results'):\n" +
            "            print(d['results'][0].get('artworkUrl100', '').replace('100x100bb', '300x300bb'))\n" +
            "except Exception:\n" +
            "    pass\n",
            artFetchProc.query
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.artSearching = false;
                let url = text.trim();
                if (url.startsWith("http")) {
                    root.fetchedArtUrl = url;
                }
            }
        }
    }

    // =========================================================================
    // 6. ЗАГРУЗКА АУДИОВЫХОДОВ (PACTL)
    // =========================================================================
    Process {
        id: sinksProc
        command: ["sh", "-c",
            "DEF=$(pactl get-default-sink 2>/dev/null); " +
            "pactl list short sinks 2>/dev/null | awk -v d=\"$DEF\" '{print $2 \"|\" ($2==d?\"1\":\"0\")}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(s => s.length > 0);
                let out = [];
                for (let i = 0; i < lines.length; i++) {
                    let p = lines[i].split("|");
                    let raw = p[0];
                    let shortName = raw.replace(/^alsa_output\./, "").replace(/^bluez_output\./, "BT: ").replace(/\..*$/, "");
                    out.push({ full: raw, label: shortName, active: p[1] === "1" });
                }
                root.audioSinks = out;
            }
        }
    }

    // =========================================================================
    // 7. СЕКУНДНЫЙ ТИК: СИНХРОНИЗАЦИЯ КАРАОКЕ + ДЕТЕКТОР БУФЕРИЗАЦИИ
    // =========================================================================
    Timer {
        interval: 400
        running: SystemState.activeTrackPlaying
        repeat: true
        onTriggered: {
            // Детектор буферизации (если трек играет, но позиция не двигается)
            if (Math.abs(SystemState.activeTrackRatio - root._lastRatioCheck) < 0.0001 && SystemState.activeTrackRatio > 0) {
                root._stalledTicks++;
                if (root._stalledTicks >= 4) root.isBuffering = true;
            } else {
                root._stalledTicks = 0;
                root.isBuffering = false;
            }
            root._lastRatioCheck = SystemState.activeTrackRatio;

            // Обновление текущей строчки LRC-караоке
            if (root.lrcLines.length > 0 && SystemState.activeTrackLength > 0) {
                let posSec = SystemState.activeTrackRatio * SystemState.activeTrackLength;
                let found = "";
                for (let i = 0; i < root.lrcLines.length; i++) {
                    if (root.lrcLines[i].timeSec <= posSec) {
                        found = root.lrcLines[i].text;
                    } else {
                        break;
                    }
                }
                root.currentLyricLine = found;
            }
        }
    }

    Timer {
        interval: 3000
        running: root.expanded
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!mprisPollProc.running) mprisPollProc.running = true;
        }
    }

    // Генерация псевдо-волны (36 столбиков) по хэшу названия трека
    readonly property var waveformBars: {
        let seedStr = currentTrackKey || "default_waveform";
        let hash = 2166136261;
        for (let i = 0; i < seedStr.length; i++) {
            hash ^= seedStr.charCodeAt(i);
            hash = Math.imul(hash, 16777619);
        }
        let arr = [];
        for (let j = 0; j < 36; j++) {
            hash ^= (hash << 13);
            hash ^= (hash >>> 17);
            hash ^= (hash << 5);
            let norm = (Math.abs(hash) % 100) / 100.0;
            arr.push(0.22 + 0.78 * norm);
        }
        return arr;
    }

    function playerBadgeGlyph(name) {
        let n = (name || "").toLowerCase();
        if (n.indexOf("firefox") !== -1 || n.indexOf("zen") !== -1) return "󰈹";
        if (n.indexOf("chrom") !== -1 || n.indexOf("brave") !== -1) return "󰊯";
        if (n.indexOf("telegram") !== -1) return "󰈎";
        if (n.indexOf("spotify") !== -1) return "󰓇";
        if (n.indexOf("mpv") !== -1 || n.indexOf("vlc") !== -1) return "󰐌";
        return "󰎆";
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (CAVA ЭКВАЛАЙЗЕР + КАРАОКЕ-СУБТИТРЫ / НАЗВАНИЕ ТРЕКА)
    // =========================================================================
    property Component compactView: Row {
        spacing: 7

        // 5 живых столбиков Cava
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: SystemState.activeTrackPlaying
            spacing: 2
            height: 12

            Repeater {
                model: 5
                delegate: Rectangle {
                    anchors.bottom: parent.bottom
                    width: 2
                    height: Math.max(3, 12 * (root.cavaBars[index] || 0.2))
                    radius: 1
                    color: Theme.accentPrimary
                    Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                }
            }
        }

        // Бегущая строка: приоритет у синхронизированного LRC-караоке, иначе название трека
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(165, implicitWidth)
            elide: Text.ElideRight
            text: !SystemState.activeTrackPlaying
                  ? "NO MEDIA"
                  : (root.currentLyricLine !== "" ? ("󰲸 " + root.currentLyricLine) : SystemState.activeTrackTitle)
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.currentLyricLine !== "" ? Theme.accentPrimary : (SystemState.activeTrackPlaying ? Theme.textPrimary : Theme.textSecondary)
        }

        // Бейдж скорости (если отлична от 1.0x)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: SystemState.activeTrackPlaying && root.playbackRate !== 1.0
            height: 14
            width: spdBadgeTxt.implicitWidth + 6
            radius: 4
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.accentPrimary
            Text {
                id: spdBadgeTxt
                anchors.centerIn: parent
                text: root.playbackRate + "x"
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: Theme.accentPrimary
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ВИНИЛ, БЛЮР-ФОН, WAVEFORM, LRC, MPRIS, МИКШЕР ВЫХОДОВ)
    // =========================================================================
    property Component expandedView: Item {
        id: expContainer

        // --- Полноэкранный размытый арт на фоне карточки ---
        Item {
            anchors.fill: parent
            clip: true
            z: 0

            Image {
                id: bgBlurArt
                anchors.centerIn: parent
                width: parent.width + 24
                height: parent.height + 24
                source: root.effectiveArt
                fillMode: Image.PreserveAspectCrop
                opacity: root.effectiveArt !== "" ? (root.artHoverMode ? 0.55 : 0.22) : 0.0
                Behavior on opacity { NumberAnimation { duration: 260 } }
            }

            // Мягкое затемнение поверх фона для читаемости текста
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, root.artHoverMode ? 0.25 : 0.65)
                Behavior on color { ColorAnimation { duration: 260 } }
            }
        }

        // --- Режим «Только обложка» (Minimal Art Mode при наведении на винил) ---
        Item {
            anchors.fill: parent
            z: 20
            visible: opacity > 0.02
            opacity: root.artHoverMode && root.effectiveArt !== "" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            RowLayout {
                anchors.centerIn: parent
                spacing: 12

                Rectangle {
                    width: 68
                    height: 68
                    radius: 10
                    clip: true
                    border.width: 1.5
                    border.color: Theme.accentPrimary
                    Image {
                        anchors.fill: parent
                        source: root.effectiveArt
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                Column {
                    spacing: 3
                    Text {
                        text: SystemState.activeTrackTitle || "Unknown Track"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: SystemState.activeTrackArtist || ""
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.accentPrimary
                    }
                    Text {
                        text: "MINIMAL ART PREVIEW"
                        font.family: Theme.fontMono
                        font.pixelSize: 7
                        color: Theme.textSecondary
                    }
                }
            }
        }

        // --- Основной интерфейс управления ---
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 6
            z: 10
            opacity: root.artHoverMode && root.effectiveArt !== "" ? 0.08 : 1.0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // 1. Вращающийся винил (48x48) + Бейдж источника (Player Badge)
                Item {
                    Layout.preferredWidth: 50
                    Layout.preferredHeight: 50

                    Rectangle {
                        id: vinylDisc
                        anchors.fill: parent
                        radius: SystemState.activeTrackPlaying ? 25 : 9
                        color: Theme.bgElevated
                        border.width: 1.5
                        border.color: SystemState.activeTrackPlaying ? Theme.accentPrimary : Theme.borderDefault
                        clip: true

                        Behavior on radius { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

                        Image {
                            id: discArt
                            anchors.fill: parent
                            source: root.effectiveArt
                            fillMode: Image.PreserveAspectCrop

                            // Медленное вращение винила с плавной остановкой на паузе
                            RotationAnimator on rotation {
                                from: discArt.rotation
                                to: discArt.rotation + 360
                                duration: 9000
                                loops: Animation.Infinite
                                running: SystemState.activeTrackPlaying && root.expanded
                            }
                        }

                        // Скелетон-загрузка (Shimmer) при сетевой буферизации
                        Rectangle {
                            id: shimmerOverlay
                            anchors.fill: parent
                            visible: root.isBuffering || root.artSearching
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.28) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                            SequentialAnimation on opacity {
                                running: shimmerOverlay.visible
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.2; to: 0.9; duration: 650 }
                                NumberAnimation { from: 0.9; to: 0.2; duration: 650 }
                            }
                        }

                        // Заглушка + кнопка поиска обложки, если картинки нет
                        Item {
                            anchors.fill: parent
                            visible: root.effectiveArt === ""
                            Text {
                                anchors.centerIn: parent
                                text: root.artSearching ? "󰑐" : "󰎆"
                                font.family: Theme.fontMono
                                font.pixelSize: 18
                                color: Theme.accentPrimary
                            }
                        }

                        // Центральное отверстие винила при воспроизведении
                        Rectangle {
                            anchors.centerIn: parent
                            visible: SystemState.activeTrackPlaying && root.effectiveArt !== ""
                            width: 10
                            height: 10
                            radius: 5
                            color: Theme.bgBase
                            border.width: 1.5
                            border.color: Theme.accentPrimary
                        }
                    }

                    // Бейдж источника (mpv, Firefox/Zen, Telegram, Spotify)
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: 17
                        height: 17
                        radius: 8.5
                        color: Theme.bgBase
                        border.width: 1
                        border.color: Theme.accentPrimary

                        Text {
                            anchors.centerIn: parent
                            text: root.playerBadgeGlyph(root.currentPlayerName)
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.accentPrimary
                        }
                    }

                    HoverHandler {
                        onHoveredChanged: root.artHoverMode = hovered
                    }
                }

                // 2. Метаданные трека + Звуковая волна (Waveform) + Буферизация
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            text: SystemState.activeTrackTitle || "No Active Track"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        // Кнопка поиска обложки (если картинка отсутствует)
                        Rectangle {
                            visible: root.effectiveArt === "" && SystemState.activeTrackTitle !== ""
                            height: 15
                            width: fetchArtTxt.implicitWidth + 8
                            radius: 4
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.accentPrimary
                            Text {
                                id: fetchArtTxt
                                anchors.centerIn: parent
                                text: root.artSearching ? "..." : "󰋩 ART"
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.searchMissingCoverArt()
                            }
                        }

                        // Переключатель активных MPRIS-плееров (если открыто > 1)
                        Rectangle {
                            visible: root.mprisPlayers.length > 1
                            height: 15
                            width: mprisRow.implicitWidth + 8
                            radius: 4
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault

                            Row {
                                id: mprisRow
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    text: "◂"
                                    font.pixelSize: 8
                                    color: Theme.accentPrimary
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePlayer(-1) }
                                }
                                Text {
                                    text: (root.activePlayerIndex + 1) + "/" + root.mprisPlayers.length
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: "▸"
                                    font.pixelSize: 8
                                    color: Theme.accentPrimary
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePlayer(1) }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: SystemState.activeTrackArtist || "Idle"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }

                        // Индикатор буферизации при слабом интернете
                        Text {
                            visible: root.isBuffering
                            text: "󰑐 BUFFERING"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: "#F59E0B"
                        }
                    }

                    // Визуальная волна (Waveform) вместо прямой полосы
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 14

                        Row {
                            anchors.fill: parent
                            spacing: 2

                            Repeater {
                                model: 36
                                delegate: Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(2, (parent.width - 35 * 2) / 36)
                                    height: Math.max(3, 14 * (root.waveformBars[index] || 0.3))
                                    radius: 1
                                    property real barRatio: index / 36.0
                                    color: barRatio <= SystemState.activeTrackRatio
                                           ? Theme.accentPrimary
                                           : (root.isBuffering && (index % 2 === 0) ? "#F59E0B" : Theme.bgElevated)
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                            }
                        }
                    }
                }

                // 3. Тактильные кнопки управления с пружиной
                Row {
                    spacing: 6

                    // Кнопка Предыдущий трек
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 11
                        color: Theme.bgElevated
                        border.width: 1; border.color: Theme.borderDefault
                        scale: prevMa.pressed ? 0.84 : 1.0
                        Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.45 } }

                        Text { anchors.centerIn: parent; text: "⏮"; font.pixelSize: 10; color: Theme.textPrimary }
                        MouseArea { id: prevMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.prevTrack() }
                    }

                    // Кнопка Play / Fade-Out Pause
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30; radius: 15
                        color: Theme.accentPrimary
                        scale: playMa.pressed ? 0.84 : 1.0
                        Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.45 } }

                        Text {
                            anchors.centerIn: parent
                            text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                            font.pixelSize: 11
                            color: Theme.bgBase
                        }
                        MouseArea { id: playMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.smartTogglePlayPause() }
                    }

                    // Кнопка Следующий трек
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 11
                        color: Theme.bgElevated
                        border.width: 1; border.color: Theme.borderDefault
                        scale: nextMa.pressed ? 0.84 : 1.0
                        Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.45 } }

                        Text { anchors.centerIn: parent; text: "⏭"; font.pixelSize: 10; color: Theme.textPrimary }
                        MouseArea { id: nextMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.nextTrack() }
                    }
                }
            }

            // =================================================================
            // НИЖНЯЯ ПАНЕЛЬ ИНСТРУМЕНТОВ: СКОРОСТЬ + КАРАОКЕ LRC + АУДИОВЫХОДЫ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                // Переключатель скорости (1.0x, 1.25x, 1.5x, 2.0x)
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: spdLbl.implicitWidth + 10
                    radius: 5
                    color: root.playbackRate !== 1.0 ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.playbackRate !== 1.0 ? Theme.accentPrimary : Theme.borderDefault

                    Text {
                        id: spdLbl
                        anchors.centerIn: parent
                        text: root.playbackRate + "x"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.playbackRate !== 1.0 ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleSpeed()
                    }
                }

                // Кнопка открытия блока текста песни (LRC)
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: lrcBtnTxt.implicitWidth + 10
                    radius: 5
                    color: root.lyricsDrawerOpen ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.lrcLines.length > 0 ? Theme.accentPrimary : Theme.borderDefault

                    Text {
                        id: lrcBtnTxt
                        anchors.centerIn: parent
                        text: root.lyricsSearching ? "LRC..." : (root.lrcLines.length > 0 ? "󰲸 LYRICS" : "󰲸 FIND LRC")
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.lyricsDrawerOpen ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.devicesDrawerOpen = false;
                            root.lyricsDrawerOpen = !root.lyricsDrawerOpen;
                            if (root.lyricsDrawerOpen && root.lrcLines.length === 0) {
                                root.loadOrFetchLyrics();
                            }
                        }
                    }
                }

                // Кнопка переключения аудиовыходов (Наушники / Динамики)
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: outBtnTxt.implicitWidth + 10
                    radius: 5
                    color: root.devicesDrawerOpen ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: outBtnTxt
                        anchors.centerIn: parent
                        text: "󰓃 OUTPUTS"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.devicesDrawerOpen ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.lyricsDrawerOpen = false;
                            root.devicesDrawerOpen = !root.devicesDrawerOpen;
                            if (root.devicesDrawerOpen && !sinksProc.running) {
                                sinksProc.running = true;
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Мини-статус активного плеера
                Text {
                    text: root.currentPlayerName.toUpperCase()
                    font.family: Theme.fontMono
                    font.pixelSize: 7
                    font.bold: true
                    color: Theme.textSecondary
                }
            }

            // --- Выдвижной ящик 1: Синхронизированные субтитры (LRC) ---
            Rectangle {
                visible: root.lyricsDrawerOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: root.currentLyricLine !== ""
                          ? root.currentLyricLine
                          : (root.lyricsSearching ? "Searching synced lyrics..." : "No synced LRC lines for current timestamp")
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: root.currentLyricLine !== "" ? Theme.accentPrimary : Theme.textSecondary
                }
            }

            // --- Выдвижной ящик 2: Список аудиовыходов ---
            Rectangle {
                visible: root.devicesDrawerOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 5

                    Repeater {
                        model: root.audioSinks
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 5
                            color: modelData.active ? Theme.accentPrimary : Theme.bgCard
                            border.width: 1
                            border.color: modelData.active ? Theme.accentPrimary : Theme.borderDefault

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.label
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: modelData.active ? Theme.bgBase : Theme.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["pactl", "set-default-sink", modelData.full]);
                                    sinksProc.running = true;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}