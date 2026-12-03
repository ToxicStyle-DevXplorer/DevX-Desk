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

    // --- Динамическая высота: 118 базовый -> 172 с текстом песни ---
    property string activeDrawer: "" // "", "lyrics"
    readonly property real expandedHeight: activeDrawer !== "" ? 172 : 118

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

    // --- 36-полосный Cava Waveform ---
    property var cavaBars: [
        0.15, 0.22, 0.35, 0.28, 0.45, 0.60, 0.42, 0.30, 0.52, 0.70, 0.48, 0.25,
        0.38, 0.65, 0.80, 0.55, 0.40, 0.32, 0.58, 0.74, 0.46, 0.28, 0.44, 0.62,
        0.50, 0.34, 0.48, 0.68, 0.40, 0.26, 0.36, 0.54, 0.32, 0.22, 0.18, 0.14
    ]

    // --- Синхронизированные LRC-субтитры (ленивая загрузка) ---
    property var lyricLines: []
    property int activeLyricIndex: -1
    property string _loadedLyricsKey: ""

    onExpandedChanged: {
        if (expanded) {
            if (!metaSnapshotProc.running) {
                metaSnapshotProc.targetPlayer = root.currentPlayerName;
                metaSnapshotProc.running = true;
            }
            if (activeDrawer === "lyrics") requestLyricsLoad();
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
            // Выполняем плавное затухание одним фоновым процессом вместо спавна 15 процессов из QML-анимации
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
        if (durationSec <= 0) return;
        seekToRatio(sec / durationSec);
    }

    function cycleSpeed() {
        speedIdx = (speedIdx + 1) % speedSteps.length;
        runPlayerCtl(["rate", String(speedSteps[speedIdx])]);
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
        if (!rawText) {
            root.lyricLines = [];
            root.activeLyricIndex = -1;
            return;
        }
        let lines = rawText.split(/\r?\n/);
        let out = [];
        let re = /^\[(\d+):(\d+(?:\.\d+)?)\](.*)$/;
        for (let i = 0; i < lines.length; i++) {
            let m = re.exec(lines[i].trim());
            if (m) {
                let t = parseInt(m[1], 10) * 60 + parseFloat(m[2]);
                let txt = m[3].trim();
                if (txt.length > 0) out.push({ timeSec: t, text: txt });
            }
        }
        out.sort((a, b) => a.timeSec - b.timeSec);
        root.lyricLines = out;
        root.updateActiveLyric();
    }

    function requestLyricsLoad() {
        let key = root.trackUrl + "|" + root.trackTitle + "|" + root.trackArtist;
        if (key === root._loadedLyricsKey) return;
        root._loadedLyricsKey = key;
        if (root.trackTitle === "No Media Playing" || root.trackTitle === "") {
            root.lyricLines = [];
            root.activeLyricIndex = -1;
            return;
        }
        lyricsProc.mediaUrl = root.trackUrl;
        lyricsProc.titleQuery = root.trackTitle;
        lyricsProc.artistQuery = root.trackArtist;
        if (!lyricsProc.running) lyricsProc.running = true;
    }

    function updateActiveLyric() {
        if (!lyricLines || lyricLines.length === 0) {
            activeLyricIndex = -1;
            return;
        }
        let idx = -1;
        for (let i = 0; i < lyricLines.length; i++) {
            if (positionSec + 0.25 >= lyricLines[i].timeSec) {
                idx = i;
            } else {
                break;
            }
        }
        activeLyricIndex = idx;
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
                        if (root.activeDrawer === "lyrics") {
                            root.requestLyricsLoad();
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. ПОТОКОВЫЙ CAVA VISUALIZER (ТОЛЬКО КОГДА ПАНЕЛЬ ОТКРЫТА И ИГРАЕТ МУЗЫКА)
    // =========================================================================
    Process {
        id: cavaProc
        running: root.isPlaying && root.expanded
        command: ["sh", "-c",
            "command -v cava >/dev/null || exit 0; " +
            "CFG=/tmp/devx_island_cava.conf; " +
            "printf '[general]\\nbars = 36\\nframerate = 24\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' > \"$CFG\"; " +
            "exec cava -p \"$CFG\" 2>/dev/null"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                let raw = line.split(";");
                if (raw.length < 16) return;
                let bars = new Array(36);
                let len = raw.length - (raw[raw.length - 1] === "" ? 1 : 0);
                for (let i = 0; i < 36; i++) {
                    let v = (parseInt(raw[i % len], 10) || 0) / 100.0;
                    bars[i] = Math.max(0.08, Math.min(1.0, v));
                }
                root.cavaBars = bars;
            }
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ ПОЗИЦИИ И ГРОМКОСТИ (РАЗ В 5 СЕК ВМЕСТО 1 СЕК)
    // =========================================================================
    Process {
        id: metaSnapshotProc
        property string targetPlayer: ""
        command: ["sh", "-c",
            "PL=$(playerctl -l 2>/dev/null | tr '\\n' ','); " +
            "P=\"$1\"; [ -z \"$P\" ] && P=${PL%%,*}; " +
            "POS=$([ -n \"$P\" ] && playerctl -p \"$P\" position 2>/dev/null || echo 0); " +
            "ST=$([ -n \"$P\" ] && playerctl -p \"$P\" status 2>/dev/null || echo Stopped); " +
            "VOL=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.70'); " +
            "printf \"%s|%s|%s|%s|%s\\n\" \"$PL\" \"$P\" \"$POS\" \"$ST\" \"$VOL\"",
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
            }
        }
    }

    // =========================================================================
    // 4. ЛЕНИВЫЙ ПОИСК .LRC БЕЗ PYTHON (ТОЛЬКО КОГДА ОТКРЫТА ВКЛАДКА LYRICS)
    // =========================================================================
    Process {
        id: lyricsProc
        property string mediaUrl: ""
        property string titleQuery: ""
        property string artistQuery: ""
        command: ["sh", "-c",
            "URL=\"$1\"; TITLE=\"$2\"; ARTIST=\"$3\"; " +
            "if [ \"${URL#file://}\" != \"$URL\" ]; then " +
            "  P=$(printf '%b' \"$(printf '%s' \"${URL#file://}\" | sed 's/%/\\\\x/g')\"); " +
            "  LRC=\"${P%.*}.lrc\"; " +
            "  [ -f \"$LRC\" ] && cat \"$LRC\" && exit 0; " +
            "fi; " +
            "ST=$(printf '%s' \"$TITLE\" | tr -d '\\\\/:*?\"<>|'); " +
            "SA=$(printf '%s' \"$ARTIST\" | tr -d '\\\\/:*?\"<>|'); " +
            "for D in \"$HOME/.lyrics\" \"$HOME/Music\"; do " +
            "  [ -n \"$SA\" ] && [ -f \"$D/$SA - $ST.lrc\" ] && cat \"$D/$SA - $ST.lrc\" && exit 0; " +
            "  [ -f \"$D/$ST.lrc\" ] && cat \"$D/$ST.lrc\" && exit 0; " +
            "done",
            "sh", lyricsProc.mediaUrl, lyricsProc.titleQuery, lyricsProc.artistQuery
        ]
        stdout: StdioCollector {
            onStreamFinished: root.parseLrcText(text)
        }
    }

    // Локальный тик прогресса (без спавна процессов каждую секунду)
    Timer {
        interval: 1000
        running: root.isPlaying && (root.expanded || root.activeDrawer === "lyrics")
        repeat: true
        onTriggered: {
            if (root.durationSec > 0) {
                root.positionSec = Math.min(root.durationSec, root.positionSec + root.playbackRate);
            } else {
                root.positionSec += root.playbackRate;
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
            width: Math.min(130, implicitWidth)
            elide: Text.ElideRight
            text: root.trackTitle
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.isPlaying ? Theme.textPrimary : Theme.textSecondary
        }

        // Мини-эквалайзер (4 столбика)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isPlaying
            spacing: 1.5
            height: 11

            Repeater {
                model: 4
                delegate: Rectangle {
                    anchors.bottom: parent.bottom
                    width: 2
                    height: Math.max(2, 11 * (root.cavaBars[index * 3] || 0.25))
                    radius: 1
                    color: Theme.accentPrimary
                }
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        focus: root.expanded
        Keys.onSpacePressed: root.togglePlaySmooth()
        Keys.onLeftPressed: root.prevTrack()
        Keys.onRightPressed: root.nextTrack()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: ИНФОРМАЦИЯ О ТРЕКЕ + БЕЙДЖ ПЛЕЕРА + LYRICS / SPEED
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 9
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.isPlaying ? Theme.accentPrimary : Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: root.isPlaying ? "󰎈" : "󰎊"
                        font.family: Theme.fontMono
                        font.pixelSize: 17
                        color: root.isPlaying ? Theme.accentPrimary : Theme.textSecondary

                        RotationAnimator on rotation {
                            running: root.isPlaying && root.expanded
                            from: 0; to: 360; duration: 8000; loops: Animation.Infinite
                        }
                    }
                }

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

                ColumnLayout {
                    spacing: 3

                    Rectangle {
                        Layout.preferredHeight: 15
                        Layout.preferredWidth: 44
                        radius: 4
                        color: root.activeDrawer === "lyrics" ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.lyricLines.length > 0 ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: "LYRICS"
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.activeDrawer === "lyrics" ? Theme.bgBase : (root.lyricLines.length > 0 ? Theme.accentPrimary : Theme.textSecondary)
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeDrawer = (root.activeDrawer === "lyrics" ? "" : "lyrics")
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 15
                        Layout.preferredWidth: 44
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
            // РЯД 2: КЛИКАБЕЛЬНЫЙ 36-ПОЛОСНЫЙ WAVEFORM SEEK-BAR + ТАЙМИНГИ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: waveMa.containsMouse && root.durationSec > 0
                          ? root.fmtTime((waveMa.mouseX / Math.max(1, waveMa.width)) * root.durationSec)
                          : root.fmtTime(root.positionSec)
                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                    color: waveMa.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20

                    Row {
                        anchors.fill: parent
                        spacing: 2

                        Repeater {
                            model: 36
                            delegate: Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(2, (parent.width - 35 * 2) / 36)
                                property real amp: root.isPlaying ? (root.cavaBars[index] || 0.15) : (0.14 + 0.12 * Math.sin(index * 0.55))
                                height: Math.max(3, parent.height * amp)
                                radius: 1.5
                                property real barPos: (index + 0.5) / 36.0
                                color: barPos <= root.playbackProgress ? Theme.accentPrimary : Theme.matrixOff
                                Behavior on height { NumberAnimation { duration: 75 } }
                            }
                        }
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
                    text: root.fmtTime(root.durationSec)
                    font.family: Theme.fontMono; font.pixelSize: 7
                    color: Theme.textSecondary
                }
            }

            // =================================================================
            // РЯД 3: КНОПКИ ТРАНСПОРТА + ГРОМКОСТЬ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: 68
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.isMuted ? "#F43F5E" : Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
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

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 22; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰒮"; font.family: Theme.fontMono; font.pixelSize: 12; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.prevTrack() }
                }

                Rectangle {
                    Layout.preferredWidth: 46; Layout.preferredHeight: 22; radius: 6
                    color: Theme.accentPrimary
                    Text { anchors.centerIn: parent; text: root.isPlaying ? "󰏤" : "󰐊"; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true; color: Theme.bgBase }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.togglePlaySmooth() }
                }

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 22; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰒭"; font.family: Theme.fontMono; font.pixelSize: 12; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nextTrack() }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 22; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "-10s"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.seekToSeconds(root.positionSec - 10) }
                }
                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 22; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "+10s"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.seekToSeconds(root.positionSec + 10) }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: 3 СИНХРОНИЗИРОВАННЫЕ СТРОКИ LRC-СУБТИТРОВ
            // =================================================================
            Rectangle {
                visible: root.activeDrawer === "lyrics"
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 2

                    Text {
                        visible: root.lyricLines.length === 0
                        Layout.alignment: Qt.AlignCenter
                        text: "NO LOCAL .LRC FILE FOUND FOR THIS TRACK"
                        font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                    }

                    Repeater {
                        model: root.lyricLines.length > 0 ? [-1, 0, 1] : []
                        delegate: Text {
                            property int lineIdx: (root.activeLyricIndex < 0 ? 0 : root.activeLyricIndex) + modelData
                            property bool valid: lineIdx >= 0 && lineIdx < root.lyricLines.length
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: valid ? root.lyricLines[lineIdx].text : " "
                            font.family: Theme.fontMono
                            font.pixelSize: modelData === 0 ? 9 : 7
                            font.bold: modelData === 0
                            color: modelData === 0 ? Theme.accentPrimary : Theme.textSecondary
                            opacity: modelData === 0 ? 1.0 : 0.65

                            MouseArea {
                                anchors.fill: parent
                                enabled: parent.valid
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.seekToSeconds(root.lyricLines[parent.lineIdx].timeSec)
                            }
                        }
                    }
                }
            }
        }
    }
}