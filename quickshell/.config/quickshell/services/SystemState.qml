pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris

QtObject {
    id: root

    // --- Настройки из config/settings.json ---
    property string cfgCity: "Tashkent"
    property real cfgLat: 41.2995
    property real cfgLon: 69.2401
    property string cfgWallpaperDir: Quickshell.env("HOME") + "/Projects/DevX-Desk/wallpapers/Pictures/Wallpapers"
    property bool cfgTime24h: true
    property bool cfgAutoPowerSave: true
    property int cfgNightTemp: 4200
    property bool cfgAutoDndEnabled: false
    property int cfgAutoDndStart: 23
    property int cfgAutoDndEnd: 7
    property string cfgRssUrl: "https://archlinux.org/feeds/news/"

    property Process configLoadProc: Process {
        command: ["sh", "-c", "cat \"$HOME/.config/quickshell/config/settings.json\" 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text);
                    if (obj.city) root.cfgCity = obj.city;
                    if (obj.latitude !== undefined) root.cfgLat = Number(obj.latitude);
                    if (obj.longitude !== undefined) root.cfgLon = Number(obj.longitude);
                    if (obj.wallpaperDir) root.cfgWallpaperDir = obj.wallpaperDir.replace(/^~/, Quickshell.env("HOME"));
                    if (obj.timeFormat24h !== undefined) root.cfgTime24h = !!obj.timeFormat24h;
                    if (obj.autoPowerSaveOnBattery !== undefined) root.cfgAutoPowerSave = !!obj.autoPowerSaveOnBattery;
                    if (obj.nightLightTemp) root.cfgNightTemp = Number(obj.nightLightTemp);
                    if (obj.autoDndEnabled !== undefined) root.cfgAutoDndEnabled = !!obj.autoDndEnabled;
                    if (obj.autoDndStart !== undefined) root.cfgAutoDndStart = Number(obj.autoDndStart);
                    if (obj.autoDndEnd !== undefined) root.cfgAutoDndEnd = Number(obj.autoDndEnd);
                    if (obj.rssUrl) root.cfgRssUrl = obj.rssUrl;
                } catch (e) {}
                root.weatherCity = root.cfgCity;
                root.refreshWeather();
            }
        }
    }

    // --- Звук, яркость и аудиовыходы ---
    property int volume: 0
    property bool muted: false
    property int brightness: 100
    property var audioSinks: []
    property string activeSinkName: "OUTPUT"

    // --- Ночной свет (hyprsunset / gammastep) и запись экрана ---
    property bool nightLightEnabled: false
    property bool isRecording: false
    property int recordingSeconds: 0

    // --- Состояние OSD (громкость/яркость/раскладка в Bar.qml) ---
    property string osdType: "volume"
    property bool osdVisible: false

    // --- Аппаратный OSD (питание, низкий заряд, Bluetooth в Osd.qml) ---
    property bool hwOsdVisible: false
    property bool hwOsdAlert: false
    property string hwOsdIcon: ""
    property string hwOsdTitle: ""
    property string hwOsdSub: ""

    // --- Батарея и энергосбережение ---
    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool hasBattery: false
    property string _savedAcProfile: "balanced"

    // --- Раскладка ---
    property string layout: "EN"

    // --- Состояние оверлеев ---
    property bool wallpaperPickerOpen: false
    property bool controlCenterOpen: false
    property bool dashboardOpen: false
    property bool powerMenuOpen: false
    property bool barVisible: true
    property bool locked: false

    // --- Питание и лимит заряда ---
    property string powerProfile: "balanced"
    property int chargeThreshold: 100
    property bool lockOnSuspend: true

    // --- Сеть и Bluetooth ---
    property bool wifiEnabled: true
    property string wifiSsid: ""
    property var wifiList: []
    property var savedWifis: []
    property bool btEnabled: false
    property bool btScanning: false
    property var btDevices: []

    // --- Погода (Open-Meteo из settings.json) ---
    property string weatherCity: "Tashkent"
    property string weatherTemp: "--°"
    property string weatherCond: "LOADING"
    property string weatherHighLow: "↑--° ↓--°"
    property int rainChance: 0
    property string rainStatus: "CHECKING..."
    property string weatherHumidity: "--%"
    property string weatherWind: "-- km/h"

    // --- Единый центр управления медиаплеерами (MPRIS) и LRCLIB ---
    property int playerIndex: 0
    readonly property int playerCount: Mpris.players.values.length
    readonly property var activePlayer: playerCount > 0 ? Mpris.players.values[Math.min(playerIndex, playerCount - 1)] : null
    readonly property string activeTrackTitle: activePlayer ? (activePlayer.trackTitle || "No Track") : "No Player"
    readonly property string activeTrackArtist: activePlayer ? (activePlayer.trackArtist || activePlayer.identity || "Idle") : "Idle"
    readonly property string activeTrackArt: activePlayer ? (activePlayer.trackArtUrl || "") : ""
    readonly property bool activeTrackPlaying: activePlayer ? !!activePlayer.isPlaying : false
    readonly property real activeTrackPos: activePlayer ? (activePlayer.position || 0) : 0
    readonly property real activeTrackLen: activePlayer ? (activePlayer.length || 0) : 0
    readonly property real activeTrackRatio: activeTrackLen > 0 ? Math.min(1, Math.max(0, activeTrackPos / activeTrackLen)) : 0
    property string lyricsText: "PLAY MUSIC TO LOAD LYRICS"
    property string _lastLyricsKey: ""

    // --- Телеметрия ---
    property int cpuUsage: 0
    property int cpuTemp: 0
    property real ramUsedGb: 0.0
    property real ramTotalGb: 0.0
    property int ramPercent: 0
    property int diskPercent: 0
    property string diskLabel: "0 / 0 GB"
    property string uptimeStr: "0m"

    property var cpuHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var ramHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // --- Периферийные статусы, приватность и расширенные свойства Hyprland ---
    property string ccTargetTab: "media"
    property string activeWindowMode: "tile" // "tile", "float", "full", "pin"
    property string submap: ""
    property bool hasSpecialWorkspace: false
    property int urgentWsId: -1
    property bool micActive: false
    property bool camActive: false
    property bool screenShareActive: false
    property bool _autoDndApplied: false
    property bool capsLockOn: false
    property bool vpnActive: false
    property bool usbMounted: false
    property bool gitDirty: false

    // --- Внутренние переменные отслеживания ---
    property int _lastVolume: -1
    property bool _lastMuted: false
    property int _lastBrightness: -1
    property string _lastLayout: ""
    property string _lastBatteryStatus: ""
    property bool _lowBatWarned: false
    property var _connectedBtMap: ({})
    property bool _btMonitorReady: false
    property bool _initialized: false
    property real _prevIdle: 0
    property real _prevTotal: 0

    // --- Нативный IPC-обработчик ---
    property IpcHandler ipc: IpcHandler {
        target: "devx"

        function toggleWall(): void { root.toggleWallpaperPicker(); }
        function toggleCc(): void { root.toggleControlCenter(); }
        function toggleDash(): void { root.toggleDashboard(); }
        function togglePower(): void { root.togglePowerMenu(); }
        function toggleBar(): void { root.toggleBar(); }
        function toggleRecord(): void { root.toggleScreenRecord(); }
        function toggleDnd(): void { NotifService.toggleDnd(); }
        function lock(): void { root.closeAllOverlays(); root.locked = true; }
    }

    function formatTimeSec(sec) {
        if (!sec || sec < 0 || isNaN(sec)) return "00:00";
        let s = Math.floor(sec);
        let m = Math.floor(s / 60);
        let rem = s % 60;
        return (m < 10 ? "0" + m : "" + m) + ":" + (rem < 10 ? "0" + rem : "" + rem);
    }

    function setVolumePercent(pct) {
        let val = Math.round(Math.max(0, Math.min(100, pct)));
        root.volume = val;
        root._lastVolume = val;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", val + "%"]);
    }

    function toggleMute() {
        root.muted = !root.muted;
        root._lastMuted = root.muted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function setBrightnessPercent(pct) {
        let val = Math.max(5, Math.round(Math.max(0, Math.min(100, pct))));
        root.brightness = val;
        root._lastBrightness = val;
        Quickshell.execDetached(["brightnessctl", "set", val + "%"]);
    }

    function seekPlayerRatio(pct) {
        let p = root.activePlayer;
        if (p && p.canSeek && p.length > 0) {
            p.position = Math.max(0, Math.min(1, pct)) * p.length;
            p.positionChanged();
        }
    }

    function seekPlayerOffset(sec) {
        let p = root.activePlayer;
        if (p && p.canSeek) {
            let pos = p.position || 0;
            let len = p.length || 0;
            let target = Math.max(0, (len > 0) ? Math.min(len, pos + sec) : (pos + sec));
            p.position = target;
            p.positionChanged();
        } else {
            let sign = (sec >= 0) ? "+" : "";
            Quickshell.execDetached(["playerctl", "position", sign + sec]);
        }
    }

    function openControlCenterTab(tab) {
        root.ccTargetTab = tab || "media";
        root.controlCenterOpen = true;
    }

    function toggleFloating() {
        Quickshell.execDetached(["hyprctl", "dispatch", "togglefloating"]);
        if (!activeWindowProc.running) activeWindowProc.running = true;
    }

    function toggleSpecialWorkspace() {
        Quickshell.execDetached(["hyprctl", "dispatch", "togglespecialworkspace"]);
        root.updateSpecialWorkspaceState();
    }

    function runDevxWall() {
        Quickshell.execDetached(["sh", "-c", "devx-wall || $HOME/.local/bin/devx-wall || $HOME/Projects/DevX-Desk/scripts/devx-wall || true"]);
    }

    function updateSpecialWorkspaceState() {
        let hasSpecial = false;
        if (Hyprland.workspaces && Hyprland.workspaces.values) {
            for (let ws of Hyprland.workspaces.values) {
                if (ws && (ws.name.indexOf("special") !== -1 || ws.id < 0)) {
                    if (ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0) {
                        hasSpecial = true;
                        break;
                    }
                    if (ws.windows && ws.windows > 0) {
                        hasSpecial = true;
                        break;
                    }
                }
            }
        }
        root.hasSpecialWorkspace = hasSpecial;
    }

    function togglePlayPause() {
        if (root.activePlayer) root.activePlayer.togglePlaying();
    }

    function nextTrack() {
        if (root.activePlayer) root.activePlayer.next();
    }

    function prevTrack() {
        if (root.activePlayer) root.activePlayer.previous();
    }

    function tickPlayerPosition() {
        if (root.activePlayer && root.activePlayer.isPlaying) {
            root.activePlayer.positionChanged();
        }
    }

    function nextPlayer() {
        if (root.playerCount > 1) {
            root.playerIndex = (root.playerIndex + 1) % root.playerCount;
            root._lastLyricsKey = "";
            root.checkLyrics();
        }
    }

    function prevPlayer() {
        if (root.playerCount > 1) {
            root.playerIndex = (root.playerIndex - 1 + root.playerCount) % root.playerCount;
            root._lastLyricsKey = "";
            root.checkLyrics();
        }
    }

    // --- Автоматическое энергосбережение при работе от батареи ---
    function applyBatteryPowerMode(onBattery) {
        if (!root.cfgAutoPowerSave) return;
        if (onBattery) {
            if (root.powerProfile !== "power-saver") {
                root._savedAcProfile = root.powerProfile;
                root.setPowerProfile("power-saver");
            }
            Quickshell.execDetached(["sh", "-c", "echo 1 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled false >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled false >/dev/null 2>&1"]);
        } else {
            let restore = root._savedAcProfile || "balanced";
            if (root.powerProfile === "power-saver" && restore !== "power-saver") {
                root.setPowerProfile(restore);
            }
            Quickshell.execDetached(["sh", "-c", "echo 0 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"]);
        }
    }

    // --- Управление OSD ---
    property Timer osdTimer: Timer {
        interval: 1500
        onTriggered: root.osdVisible = false
    }

    property Timer hwOsdTimer: Timer {
        interval: 2200
        onTriggered: root.hwOsdVisible = false
    }

    function showOsd(type) {
        if (!root._initialized) return;
        root.osdType = type;
        osdTimer.interval = (type === "layout") ? 800 : 1500;
        root.osdVisible = true;
        osdTimer.restart();
    }

    function showHwOsd(icon, title, sub, isAlert) {
        root.hwOsdIcon = icon;
        root.hwOsdTitle = title;
        root.hwOsdSub = sub;
        root.hwOsdAlert = !!isAlert;
        root.hwOsdVisible = true;
        hwOsdTimer.restart();
    }

    function closeAllOverlays() {
        root.wallpaperPickerOpen = false;
        root.controlCenterOpen = false;
        root.dashboardOpen = false;
        root.powerMenuOpen = false;
    }

    function toggleWallpaperPicker() {
        let next = !root.wallpaperPickerOpen;
        closeAllOverlays();
        root.wallpaperPickerOpen = next;
    }

    function toggleControlCenter() {
        let next = !root.controlCenterOpen;
        closeAllOverlays();
        root.controlCenterOpen = next;
        if (next) {
            refreshControlCenter();
            if (!statsProc.running) statsProc.running = true;
            if (!weatherProc.running) weatherProc.running = true;
            checkLyrics();
        }
    }

    function toggleDashboard() {
        let next = !root.dashboardOpen;
        closeAllOverlays();
        root.dashboardOpen = next;
        if (next && !statsProc.running) statsProc.running = true;
    }

    function toggleBar() {
        root.barVisible = !root.barVisible;
    }

    function togglePowerMenu() {
        let next = !root.powerMenuOpen;
        closeAllOverlays();
        root.powerMenuOpen = next;
    }

    function runPowerAction(action) {
        root.powerMenuOpen = false;
        if (action === "lock") {
            root.locked = true;
        } else if (action === "suspend") {
            if (root.lockOnSuspend) {
                root.locked = true;
                Quickshell.execDetached(["sh", "-c", "sleep 0.35 && systemctl suspend"]);
            } else {
                Quickshell.execDetached(["systemctl", "suspend"]);
            }
        } else if (action === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (action === "uefi") {
            Quickshell.execDetached(["systemctl", "reboot", "--firmware-setup"]);
        } else if (action === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        } else if (action === "logout") {
            Quickshell.execDetached(["hyprctl", "dispatch", "exit"]);
        }
    }

    function runQuickAction(action) {
        root.dashboardOpen = false;
        if (action === "screenshot") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.25 && AREA=$(slurp) || exit 0; mkdir -p \"$HOME/Pictures/Screenshots\" && grim -g \"$AREA\" - | tee \"$HOME/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png\" | wl-copy"]);
        } else if (action === "record") {
            root.toggleScreenRecord();
        } else if (action === "wallpapers") {
            root.toggleWallpaperPicker();
        } else if (action === "colorpicker") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.25 && hyprpicker -a"]);
        } else if (action === "clearclip") {
            Quickshell.execDetached(["cliphist", "wipe"]);
        } else if (action === "reload") {
            Quickshell.execDetached(["hyprctl", "reload"]);
        }
    }

    function openTaskManager() {
        root.controlCenterOpen = false;
        Quickshell.execDetached(["kitty", "-e", "btop"]);
    }

    // --- Ночной режим (hyprsunset / gammastep) ---
    function toggleNightLight() {
        let next = !root.nightLightEnabled;
        root.nightLightEnabled = next;
        let temp = root.cfgNightTemp;
        if (next) {
            Quickshell.execDetached(["sh", "-c", "if command -v hyprsunset >/dev/null 2>&1; then hyprsunset -t " + temp + " >/dev/null 2>&1 & elif command -v gammastep >/dev/null 2>&1; then gammastep -O " + temp + " >/dev/null 2>&1 & fi"]);
        } else {
            Quickshell.execDetached(["sh", "-c", "pkill -x hyprsunset 2>/dev/null || true; pkill -x gammastep 2>/dev/null || true"]);
        }
    }

    // --- Запись экрана (wf-recorder / gpu-screen-recorder) ---
    property Timer recordTimer: Timer {
        interval: 1000
        running: root.isRecording
        repeat: true
        onTriggered: root.recordingSeconds++
    }

    function toggleScreenRecord() {
        if (root.isRecording) {
            root.isRecording = false;
            Quickshell.execDetached(["sh", "-c", "pkill -INT -x wf-recorder 2>/dev/null || true; pkill -INT -f gpu-screen-recorder 2>/dev/null || true"]);
            root.showHwOsd("\uDB81\uDC4B", "RECORDING SAVED", "~/VIDEOS/RECORDINGS", false);
        } else {
            root.closeAllOverlays();
            recStartProc.running = true;
        }
    }

    property Process recStartProc: Process {
        command: ["sh", "-c",
            "mkdir -p \"$HOME/Videos/Recordings\"; " +
            "OUT=\"$HOME/Videos/Recordings/rec_$(date +%Y-%m-%d_%H-%M-%S).mp4\"; " +
            "if command -v wf-recorder >/dev/null 2>&1; then nohup wf-recorder -f \"$OUT\" >/dev/null 2>&1 & echo OK; " +
            "elif command -v gpu-screen-recorder >/dev/null 2>&1; then nohup gpu-screen-recorder -w screen -f 60 -a default_output -o \"$OUT\" >/dev/null 2>&1 & echo OK; " +
            "else echo MISSING; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "OK") {
                    root.recordingSeconds = 0;
                    root.isRecording = true;
                    root.showHwOsd("\uDB81\uDC4B", "SCREEN RECORDING", "CLICK REC IN BAR TO STOP", true);
                } else {
                    root.showHwOsd("\uDB81\uDC4B", "RECORDER NOT FOUND", "INSTALL WF-RECORDER", true);
                }
            }
        }
    }

    // --- Переключение аудиовыхода (wpctl) ---
    function setAudioSink(sinkId) {
        Quickshell.execDetached(["wpctl", "set-default", "" + sinkId]);
        scheduleCcRefresh();
    }

    // --- Погода (Open-Meteo по координатам из settings.json) ---
    function refreshWeather() {
        if (!weatherProc.running) {
            weatherProc.command = ["python3", "-c",
                "import urllib.request, json, sys\n" +
                "lat, lon = sys.argv[1], sys.argv[2]\n" +
                "url = f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,rain,weather_code,wind_speed_10m&daily=precipitation_probability_max,temperature_2m_max,temperature_2m_min&timezone=auto'\n" +
                "try:\n" +
                "    data = json.loads(urllib.request.urlopen(url, timeout=4).read().decode())\n" +
                "    cur = data['current']\n" +
                "    day = data['daily']\n" +
                "    code = cur.get('weather_code', 0)\n" +
                "    cond = 'CLEAR' if code == 0 else ('CLOUDY' if code in [1,2,3] else ('FOG' if code in [45,48] else ('RAIN' if code in [51,53,55,61,63,65,80,81,82] else ('SNOW' if code in [71,73,75,85,86] else 'STORM'))))\n" +
                "    prob = int(day['precipitation_probability_max'][0] or 0)\n" +
                "    rain_now = float(cur.get('rain', 0) or 0)\n" +
                "    r_stat = 'RAINING NOW' if rain_now > 0 else ('RAIN LIKELY' if prob >= 40 else 'NO RAIN')\n" +
                "    print(f\"{round(cur['temperature_2m'])}°|{cond}|↑{round(day['temperature_2m_max'][0])}° ↓{round(day['temperature_2m_min'][0])}°|{prob}|{r_stat}|{round(cur['relative_humidity_2m'])}%|{round(cur['wind_speed_10m'])} km/h\")\n" +
                "except Exception:\n" +
                "    print('--°|OFFLINE|↑--° ↓--°|0|NO DATA|--%|-- km/h')\n",
                "" + root.cfgLat, "" + root.cfgLon
            ];
            weatherProc.running = true;
        }
    }

    property Process weatherProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length >= 7) {
                    root.weatherTemp = p[0];
                    root.weatherCond = p[1];
                    root.weatherHighLow = p[2];
                    root.rainChance = parseInt(p[3]) || 0;
                    root.rainStatus = p[4];
                    root.weatherHumidity = p[5];
                    root.weatherWind = p[6];
                }
            }
        }
    }

    property Timer weatherTimer: Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: root.refreshWeather()
    }

    // --- Автозагрузка текста песни (LRCLIB) ---
    onActiveTrackTitleChanged: checkLyrics()
    onActiveTrackArtistChanged: checkLyrics()

    function checkLyrics() {
        let t = root.activePlayer ? (root.activePlayer.trackTitle || "").trim() : "";
        let a = root.activePlayer ? (root.activePlayer.trackArtist || "").trim() : "";
        if (t === "") {
            root._lastLyricsKey = "";
            root.lyricsText = "PLAY MUSIC TO LOAD LYRICS";
            return;
        }
        let key = a + " - " + t;
        if (key === root._lastLyricsKey) return;
        root._lastLyricsKey = key;
        root.lyricsText = "SEARCHING LYRICS...";
        lyricsProc.command = ["python3", "-c",
            "import urllib.request, urllib.parse, json, sys, re\n" +
            "title, artist = sys.argv[1], sys.argv[2]\n" +
            "q = urllib.parse.urlencode({'track_name': title, 'artist_name': artist})\n" +
            "try:\n" +
            "    req = urllib.request.Request('https://lrclib.net/api/search?' + q, headers={'User-Agent': 'DevX-Desk/1.0'})\n" +
            "    res = json.loads(urllib.request.urlopen(req, timeout=4).read().decode())\n" +
            "    if res:\n" +
            "        raw = res[0].get('plainLyrics') or res[0].get('syncedLyrics') or ''\n" +
            "        clean = re.sub(r'\\[\\d+:\\d+\\.\\d+\\]\\s*', '', raw).strip()\n" +
            "        lines = [l.strip() for l in clean.splitlines() if l.strip()]\n" +
            "        print('\\n'.join(lines[:18]) if lines else 'INSTRUMENTAL / NO LYRICS')\n" +
            "    else:\n" +
            "        print('LYRICS NOT FOUND')\n" +
            "except Exception:\n" +
            "    print('LYRICS UNAVAILABLE')\n",
            t, a
        ];
        lyricsProc.running = true;
    }

    property Process lyricsProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let curT = root.activePlayer ? (root.activePlayer.trackTitle || "").trim() : "";
                let curA = root.activePlayer ? (root.activePlayer.trackArtist || "").trim() : "";
                if ((curA + " - " + curT) !== root._lastLyricsKey) return;
                let out = text.trim();
                root.lyricsText = out !== "" ? out : "LYRICS NOT FOUND";
            }
        }
    }

    // --- Управление питанием, Wi-Fi и Bluetooth ---
    function refreshControlCenter() {
        if (!ccStatusProc.running) {
            ccStatusProc.running = true;
        }
    }

    function scheduleCcRefresh() {
        ccRefreshDelay.restart();
        ccRefreshFollowup.restart();
    }

    function setPowerProfile(prof) {
        root.powerProfile = prof;
        Quickshell.execDetached(["powerprofilesctl", "set", prof]);
    }

    function toggleChargeLimit() {
        let nextLimit = (root.chargeThreshold === 75) ? 100 : 75;
        let limVal = nextLimit === 75 ? "75" : "100";
        let consVal = nextLimit === 75 ? "1" : "0";
        let cmd = "BAT_F=$(ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1); " +
                  "if [ -n \"$BAT_F\" ] && [ -w \"$BAT_F\" ]; then echo " + limVal + " > \"$BAT_F\"; " +
                  "elif [ -w /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then echo " + consVal + " > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode; " +
                  "elif [ -n \"$BAT_F\" ]; then pkexec sh -c 'echo " + limVal + " > \"'$BAT_F'\"'; " +
                  "else pkexec sh -c 'echo " + consVal + " > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode'; fi";
        Quickshell.execDetached(["sh", "-c", cmd]);
        scheduleCcRefresh();
    }

    function toggleWifi() {
        let next = !root.wifiEnabled;
        root.wifiEnabled = next;
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"]);
        scheduleCcRefresh();
    }

    function isWifiSaved(ssid) {
        return root.savedWifis.indexOf(ssid) !== -1;
    }

    function connectWifi(ssid, password) {
        root.showHwOsd("\uDB82\uDD28", "WI-FI CONNECTING", ssid.toUpperCase(), false);
        if (password && password.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "nmcli device wifi connect \"$1\" password \"$2\" >/dev/null 2>&1",
                "sh", ssid, password
            ]);
        } else {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]);
        }
        scheduleCcRefresh();
    }

    function toggleBluetooth() {
        let next = !root.btEnabled;
        root.btEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        scheduleCcRefresh();
    }

    property Process btScanProc: Process {
        command: ["bluetoothctl", "--timeout", "10", "scan", "on"]
        onRunningChanged: {
            root.btScanning = running;
            if (!running) root.refreshControlCenter();
        }
    }

    property Timer btScanRefreshTimer: Timer {
        interval: 2500
        running: root.btScanning
        repeat: true
        onTriggered: root.refreshControlCenter()
    }

    function scanBluetooth() {
        if (!root.btEnabled) {
            root.toggleBluetooth();
        }
        if (!btScanProc.running) {
            btScanProc.running = true;
        }
    }

    function handleBtDevice(mac, paired, connected) {
        if (connected) {
            Quickshell.execDetached(["bluetoothctl", "disconnect", mac]);
        } else if (paired) {
            Quickshell.execDetached(["bluetoothctl", "connect", mac]);
        } else {
            Quickshell.execDetached(["sh", "-c", "bluetoothctl pair \"$1\" && bluetoothctl trust \"$1\" && bluetoothctl connect \"$1\"", "sh", mac]);
        }
        scheduleCcRefresh();
    }

    // --- Поллинг звука, яркости и батареи (350 мс) ---
    property Process pollProc: Process {
        command: ["sh", "-c",
            "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.00'; " +
            "brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%' || echo '100'; " +
            "if [ -d /sys/class/power_supply/BAT0 ]; then " +
            "  cat /sys/class/power_supply/BAT0/capacity; cat /sys/class/power_supply/BAT0/status; " +
            "elif [ -d /sys/class/power_supply/BAT1 ]; then " +
            "  cat /sys/class/power_supply/BAT1/capacity; cat /sys/class/power_supply/BAT1/status; " +
            "else echo 'NONE'; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 3) return;

                let volLine = lines[0];
                let volMatch = volLine.match(/Volume:\s*([0-9.]+)/);
                let newVol = volMatch ? Math.round(parseFloat(volMatch[1]) * 100) : 0;
                let newMuted = volLine.indexOf("MUTED") !== -1;

                if (root._lastVolume !== -1 && (newVol !== root._lastVolume || newMuted !== root._lastMuted)) {
                    root.volume = newVol;
                    root.muted = newMuted;
                    root.showOsd("volume");
                }
                root.volume = newVol;
                root.muted = newMuted;
                root._lastVolume = newVol;
                root._lastMuted = newMuted;

                let newBright = parseInt(lines[1]) || 0;
                if (root._lastBrightness !== -1 && newBright !== root._lastBrightness) {
                    root.brightness = newBright;
                    root.showOsd("brightness");
                }
                root.brightness = newBright;
                root._lastBrightness = newBright;

                if (lines[2] !== "NONE" && lines.length >= 4) {
                    root.hasBattery = true;
                    let pct = parseInt(lines[2]) || 0;
                    let st = lines[3].trim();

                    if (root._initialized && root._lastBatteryStatus !== "" && st !== root._lastBatteryStatus) {
                        if (st === "Charging") {
                            root.showHwOsd("\uDB80\uDC84", "AC POWER CONNECTED", "CHARGING • " + pct + "%", false);
                            root._lowBatWarned = false;
                            root.applyBatteryPowerMode(false);
                        } else if (st === "Discharging") {
                            root.showHwOsd("\uDB80\uDC79", "ON BATTERY POWER", "ECO MODE • " + pct + "%", false);
                            root.applyBatteryPowerMode(true);
                        }
                    }

                    if (root._initialized && st === "Discharging" && pct <= 15 && !root._lowBatWarned) {
                        root._lowBatWarned = true;
                        root.showHwOsd("\uDB80\uDC83", "LOW BATTERY WARNING", pct + "% REMAINING — PLUG IN AC", true);
                    } else if (pct > 20) {
                        root._lowBatWarned = false;
                    }

                    root.batteryPercent = pct;
                    root.batteryStatus = st;
                    root._lastBatteryStatus = st;
                } else {
                    root.hasBattery = false;
                }

                root._initialized = true;
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 350
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pollProc.running) pollProc.running = true;
        }
    }

    // --- Мониторинг подключения/отключения Bluetooth-устройств (2.5 с) ---
    property Process btMonitorProc: Process {
        command: ["sh", "-c", "bluetoothctl devices Connected 2>/dev/null | sed 's/^Device //'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let currentMap = {};
                let lines = text.trim().split("\n").filter(s => s.length > 0);
                for (let line of lines) {
                    let sp = line.indexOf(" ");
                    if (sp > 0) {
                        let mac = line.slice(0, sp);
                        let name = line.slice(sp + 1).trim();
                        currentMap[mac] = name;
                    }
                }

                if (root._btMonitorReady) {
                    for (let mac in currentMap) {
                        if (!root._connectedBtMap[mac]) {
                            root.showHwOsd("\uDB80\uDCB1", "BLUETOOTH CONNECTED", currentMap[mac].toUpperCase(), false);
                        }
                    }
                    for (let mac in root._connectedBtMap) {
                        if (!currentMap[mac]) {
                            root.showHwOsd("\uDB80\uDCB2", "BLUETOOTH DISCONNECTED", root._connectedBtMap[mac].toUpperCase(), false);
                        }
                    }
                }

                root._connectedBtMap = currentMap;
                root._btMonitorReady = true;
            }
        }
    }

    property Timer btMonitorTimer: Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!btMonitorProc.running) btMonitorProc.running = true;
        }
    }

    // --- Поллинг Control Center ---
    property Timer ccRefreshDelay: Timer {
        interval: 1200
        onTriggered: root.refreshControlCenter()
    }

    property Timer ccRefreshFollowup: Timer {
        interval: 4500
        onTriggered: root.refreshControlCenter()
    }

    property Process ccStatusProc: Process {
        command: ["sh", "-c",
            "echo \"PROF:$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "BAT_F=$(ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1); " +
            "if [ -n \"$BAT_F\" ]; then " +
            "  echo \"LIM:$(cat \"$BAT_F\")\"; " +
            "elif [ -f /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then " +
            "  [ \"$(cat /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode)\" = \"1\" ] && echo 'LIM:75' || echo 'LIM:100'; " +
            "else echo 'LIM:100'; fi; " +
            "(pgrep -x hyprsunset >/dev/null 2>&1 || pgrep -x gammastep >/dev/null 2>&1) && echo 'SUNSET:1' || echo 'SUNSET:0'; " +
            "echo \"WIFI_ST:$(nmcli radio wifi 2>/dev/null)\"; " +
            "nmcli -t -f NAME connection show 2>/dev/null | sed 's/^/SAVED:/'; " +
            "nmcli -t -f ACTIVE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | head -n 14 | sed 's/^/WIFI:/'; " +
            "echo \"BT_ST:$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2}')\"; " +
            "PAIRED=$(bluetoothctl devices Paired 2>/dev/null | awk '{print $2}'); " +
            "CONN=$(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'); " +
            "bluetoothctl devices 2>/dev/null | while read -r _ mac name; do " +
            "  p=no; echo \"$PAIRED\" | grep -qx \"$mac\" && p=yes; " +
            "  c=no; echo \"$CONN\" | grep -qx \"$mac\" && c=yes; " +
            "  echo \"BT:$mac|$p|$c|$name\"; " +
            "done; " +
            "wpctl status 2>/dev/null | awk '/^[ │├└]*Sinks:/{flag=1; next} /^[ │├└]*(Sink endpoints:|Sources:|Source endpoints:|Filters:|Streams:)/{flag=0} flag && /[0-9]+\\./{print \"SINK:\"$0}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let wifis = [];
                let seenSsids = {};
                let saved = [];
                let bts = [];
                let sinks = [];
                root.wifiSsid = "";
                let lines = text.trim().split("\n");
                for (let line of lines) {
                    if (line.startsWith("PROF:")) root.powerProfile = line.slice(5).trim();
                    else if (line.startsWith("LIM:")) root.chargeThreshold = (parseInt(line.slice(4)) <= 80) ? 75 : 100;
                    else if (line.startsWith("SUNSET:")) root.nightLightEnabled = (line.slice(7).trim() === "1");
                    else if (line.startsWith("WIFI_ST:")) root.wifiEnabled = (line.slice(8).trim() === "enabled");
                    else if (line.startsWith("SAVED:")) saved.push(line.slice(6).trim());
                    else if (line.startsWith("WIFI:")) {
                        let p = line.slice(5).replace(/\\:/g, "\u0001").split(":");
                        let ssidName = (p[1] || "").replace(/\u0001/g, ":");
                        if (p.length >= 3 && ssidName !== "" && !seenSsids[ssidName]) {
                            seenSsids[ssidName] = true;
                            let active = (p[0] === "yes");
                            if (active) root.wifiSsid = ssidName;
                            let sec = (p[3] || "").trim();
                            wifis.push({
                                "active": active,
                                "ssid": ssidName,
                                "signal": p[2],
                                "secured": (sec !== "" && sec !== "--")
                            });
                        }
                    } else if (line.startsWith("BT_ST:")) root.btEnabled = (line.slice(6).trim() === "yes");
                    else if (line.startsWith("BT:")) {
                        let p = line.slice(3).split("|");
                        if (p.length >= 4) {
                            let mac = p[0];
                            let paired = (p[1] === "yes");
                            let conn = (p[2] === "yes");
                            let name = p[3].trim();
                            let isMacOnly = /^[0-9A-Fa-f]{2}([-:][0-9A-Fa-f]{2}){5}$/.test(name);
                            if (paired || !isMacOnly) {
                                bts.push({ "mac": mac, "paired": paired, "connected": conn, "name": name });
                            }
                        }
                    } else if (line.startsWith("SINK:")) {
                        let raw = line.slice(5).replace(/[│├└─]/g, "").trim();
                        let active = raw.startsWith("*");
                        if (active) raw = raw.slice(1).trim();
                        let m = raw.match(/^(\d+)\.\s+(.+?)(\s+\[vol:.*\])?$/);
                        if (m) {
                            let sid = m[1];
                            let sname = m[2].trim();
                            sinks.push({ "id": sid, "active": active, "name": sname });
                            if (active) root.activeSinkName = sname;
                        }
                    }
                }
                bts.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired));
                root.savedWifis = saved;
                root.wifiList = wifis;
                root.btDevices = bts;
                root.audioSinks = sinks;
            }
        }
    }

    // --- Поллинг телеметрии (Dashboard + Control Center) ---
    property Process statsProc: Process {
        command: ["sh", "-c",
            "head -n1 /proc/stat; " +
            "awk '/MemTotal|MemAvailable/{print $1,$2}' /proc/meminfo; " +
            "temp=0; for z in /sys/class/thermal/thermal_zone*; do t=$(cat \"$z/type\" 2>/dev/null); case \"$t\" in x86_pkg_temp|k10temp|zenpower|coretemp|acpitz) [ -r \"$z/temp\" ] && temp=$(cat \"$z/temp\") && break;; esac; done; [ \"$temp\" -eq 0 ] && [ -r /sys/class/thermal/thermal_zone0/temp ] && temp=$(cat /sys/class/thermal/thermal_zone0/temp); echo \"TEMP:$((temp/1000))\"; " +
            "df -BG / | awk 'NR==2{gsub(\"G\",\"\"); print \"DISK:\"$5\"|\"$3\"/\"$2\" GB\"}'; " +
            "uptime -p | sed 's/^up /UP:/'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                let memTotal = 0;
                let memAvail = 0;

                for (let line of lines) {
                    if (line.startsWith("cpu ")) {
                        let p = line.trim().split(/\s+/).slice(1).map(Number);
                        let idle = (p[3] || 0) + (p[4] || 0);
                        let total = p.reduce((a, b) => a + b, 0);
                        if (root._prevTotal > 0 && total > root._prevTotal) {
                            let diffIdle = idle - root._prevIdle;
                            let diffTotal = total - root._prevTotal;
                            root.cpuUsage = Math.max(0, Math.min(100, Math.round((1 - diffIdle / diffTotal) * 100)));
                        }
                        root._prevIdle = idle;
                        root._prevTotal = total;

                        let cHist = root.cpuHistory.slice(1);
                        cHist.push(root.cpuUsage);
                        root.cpuHistory = cHist;
                    } else if (line.startsWith("MemTotal:")) {
                        memTotal = parseInt(line.split(/\s+/)[1]) || 0;
                    } else if (line.startsWith("MemAvailable:")) {
                        memAvail = parseInt(line.split(/\s+/)[1]) || 0;
                    } else if (line.startsWith("TEMP:")) {
                        root.cpuTemp = parseInt(line.slice(5)) || 0;
                    } else if (line.startsWith("DISK:")) {
                        let d = line.slice(5).split("|");
                        root.diskPercent = parseInt(d[0]) || 0;
                        root.diskLabel = d[1] || "";
                    } else if (line.startsWith("UP:")) {
                        root.uptimeStr = line.slice(3).trim();
                    }
                }

                if (memTotal > 0) {
                    let usedKb = memTotal - memAvail;
                    root.ramTotalGb = Math.round((memTotal / 1048576) * 10) / 10;
                    root.ramUsedGb = Math.round((usedKb / 1048576) * 10) / 10;
                    root.ramPercent = Math.round((usedKb / memTotal) * 100);

                    let rHist = root.ramHistory.slice(1);
                    rHist.push(root.ramPercent);
                    root.ramHistory = rHist;
                }
            }
        }
    }

    property Timer statsTimer: Timer {
        interval: 3000
        running: root.dashboardOpen || root.controlCenterOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running) statsProc.running = true;
        }
    }

    // --- Раскладка клавиатуры Hyprland ---
    property Process layoutProc: Process {
        command: ["sh", "-c", "hyprctl devices -j | jq -r '.keyboards[] | select(.main == true) | .active_keymap' 2>/dev/null || hyprctl devices | awk '/main: yes/{found=1} found && /active keymap:/{print; exit}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.toLowerCase();
                let next = (out.indexOf("russian") !== -1) ? "RU" : "EN";
                root.layout = next;
                root._lastLayout = next;
            }
        }
    }

    // --- Опрос активного окна и режима (Tiling / Floating / Fullscreen / Pinned) ---
    property Process activeWindowProc: Process {
        command: ["sh", "-c", "hyprctl activewindow -j 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text);
                    if (!obj || !obj.mapped) {
                        root.activeWindowMode = "tile";
                        return;
                    }
                    if (obj.pinned) {
                        root.activeWindowMode = "pin";
                    } else if (obj.fullscreen && obj.fullscreen !== 0) {
                        root.activeWindowMode = "full";
                    } else if (obj.floating) {
                        root.activeWindowMode = "float";
                    } else {
                        root.activeWindowMode = "tile";
                    }
                } catch (e) {
                    root.activeWindowMode = "tile";
                }
            }
        }
    }

    // --- Опрос приватности (микрофон, камера) и системных статусов (Caps, VPN, USB, Git, Temp) ---
    property Process privStateProc: Process {
        command: ["sh", "-c",
            "pactl list source-outputs short 2>/dev/null | grep -q . && echo 'MIC:1' || echo 'MIC:0'; " +
            "fuser /dev/video* 2>/dev/null | grep -q . && echo 'CAM:1' || echo 'CAM:0'; " +
            "(pw-dump 2>/dev/null | grep -qE 'xdg-desktop-portal|ScreenCast|obs' && pactl list source-outputs 2>/dev/null | grep -qiE 'obs|webrtc|discord|chromium|firefox') && echo 'SCREEN:1' || echo 'SCREEN:0'; " +
            "cat /sys/class/leds/input*::capslock/brightness 2>/dev/null | grep -q '1' && echo 'CAPS:1' || echo 'CAPS:0'; " +
            "ls /sys/class/net/ 2>/dev/null | grep -qE '^(wg|tun|warp|tailscale|ppp)' && echo 'VPN:1' || echo 'VPN:0'; " +
            "find /run/media -mindepth 1 -maxdepth 2 2>/dev/null | grep -q . && echo 'USB:1' || echo 'USB:0'; " +
            "git -C \"$HOME/Projects/DevX-Desk\" status --porcelain 2>/dev/null | grep -q . && echo 'GIT:1' || echo 'GIT:0'; " +
            "temp=0; for z in /sys/class/thermal/thermal_zone*; do t=$(cat \"$z/type\" 2>/dev/null); case \"$t\" in x86_pkg_temp|k10temp|zenpower|coretemp|acpitz) [ -r \"$z/temp\" ] && temp=$(cat \"$z/temp\") && break;; esac; done; [ \"$temp\" -eq 0 ] && [ -r /sys/class/thermal/thermal_zone0/temp ] && temp=$(cat /sys/class/thermal/thermal_zone0/temp); echo \"TEMP:$((temp/1000))\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                for (let line of lines) {
                    let s = line.trim();
                    if (s === "MIC:1") root.micActive = true;
                    else if (s === "MIC:0") root.micActive = false;
                    else if (s === "CAM:1") root.camActive = true;
                    else if (s === "CAM:0") root.camActive = false;
                    else if (s === "SCREEN:1") root.screenShareActive = true;
                    else if (s === "SCREEN:0") root.screenShareActive = false;
                    else if (s === "CAPS:1") root.capsLockOn = true;
                    else if (s === "CAPS:0") root.capsLockOn = false;
                    else if (s === "VPN:1") root.vpnActive = true;
                    else if (s === "VPN:0") root.vpnActive = false;
                    else if (s === "USB:1") root.usbMounted = true;
                    else if (s === "USB:0") root.usbMounted = false;
                    else if (s === "GIT:1") root.gitDirty = true;
                    else if (s === "GIT:0") root.gitDirty = false;
                    else if (s.startsWith("TEMP:")) {
                        let t = parseInt(s.slice(5)) || 0;
                        if (t > 0) root.cpuTemp = t;
                    }
                }
            }
        }
    }

    property Timer privStateTimer: Timer {
        interval: 2800
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!privStateProc.running) privStateProc.running = true;
            root.updateSpecialWorkspaceState();
        }
    }

    property Connections hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") {
                let data = event.data.toLowerCase();
                let next = (data.indexOf("russian") !== -1) ? "RU" : "EN";
                if (root._lastLayout !== "" && next !== root._lastLayout) {
                    root.layout = next;
                    root._lastLayout = next;
                    root.showOsd("layout");
                } else {
                    root.layout = next;
                    root._lastLayout = next;
                }
            } else if (event.name === "submap") {
                let sm = (event.data || "").trim();
                root.submap = (sm === "reset") ? "" : sm;
            } else if (event.name === "activewindow" || event.name === "activewindowv2" ||
                       event.name === "changefloatingmode" || event.name === "fullscreen" || event.name === "pin") {
                if (!activeWindowProc.running) activeWindowProc.running = true;
            } else if (event.name === "urgent") {
                let addr = (event.data || "").trim();
                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    for (let w of Hyprland.toplevels.values) {
                        if (w && w.address === addr && w.workspace) {
                            root.urgentWsId = w.workspace.id;
                            break;
                        }
                    }
                }
            } else if (event.name === "configreloaded") {
                if (!borderColorsProc.running) borderColorsProc.running = true;
            } else if (event.name === "workspace") {
                let wsId = parseInt(event.data);
                if (root.urgentWsId === wsId) {
                    root.urgentWsId = -1;
                }
                root.updateSpecialWorkspaceState();
                if (!activeWindowProc.running) activeWindowProc.running = true;
            }
        }
    }


    function checkAutoDndSchedule() {
        if (!root.cfgAutoDndEnabled) return;
        let h = new Date().getHours();
        let s = root.cfgAutoDndStart;
        let e = root.cfgAutoDndEnd;
        let inWindow = (s > e) ? (h >= s || h < e) : (h >= s && h < e);
        if (inWindow && !root._autoDndApplied) {
            root._autoDndApplied = true;
            NotifService.setDnd(true);
        } else if (!inWindow && root._autoDndApplied) {
            root._autoDndApplied = false;
            NotifService.setDnd(false);
        }
    }

    property Timer autoDndTimer: Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.checkAutoDndSchedule()
    }


    // --- Внешние сервисы: Курсы валют/крипты, Торренты, GitHub & RSS ---
    property string fxUsdUzs: "--"
    property string fxEurUsd: "--"
    property string fxBtcUsd: "--"
    property string fxTonUsd: "--"
    property string torrentSummary: "IDLE"
    property string torrentSpeed: "0 KB/s"
    property int torrentActiveCount: 0
    property int ghUnreadCount: 0
    property string rssHeadline: "NO RSS FEED"

    function refreshFeeds() {
        if (!feedsProc.running) {
            feedsProc.command = ["python3", "-c",
                "import urllib.request, json, subprocess, sys, xml.etree.ElementTree as ET\n" +
                "rss_url = sys.argv[1]\n" +
                "# 1. FX & Crypto (USD/UZS, EUR/USD, BTC, TON)\n" +
                "usd_uzs, eur_usd, btc, ton = '--', '--', '--', '--'\n" +
                "try:\n" +
                "    fx = json.loads(urllib.request.urlopen('https://open.er-api.com/v6/latest/USD', timeout=4).read().decode())['rates']\n" +
                "    usd_uzs = f\"{round(fx['UZS']):,}\".replace(',', ' ')\n" +
                "    eur_usd = f\"{1/fx['EUR']:.2f}\"\n" +
                "except Exception: pass\n" +
                "try:\n" +
                "    cg = json.loads(urllib.request.urlopen('https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,the-open-network&vs_currencies=usd', timeout=4).read().decode())\n" +
                "    btc = f\"${cg['bitcoin']['usd']:,}\"\n" +
                "    ton = f\"${cg['the-open-network']['usd']:.2f}\"\n" +
                "except Exception: pass\n" +
                "# 2. Torrents (qBittorrent WebUI 8080 -> transmission-remote)\n" +
                "t_cnt, t_sum, t_spd = 0, 'NO ACTIVE TORRENTS', '0 KB/s'\n" +
                "try:\n" +
                "    qb = json.loads(urllib.request.urlopen('http://127.0.0.1:8080/api/v2/torrents/info?filter=active', timeout=1.5).read().decode())\n" +
                "    t_cnt = len(qb)\n" +
                "    if t_cnt > 0:\n" +
                "        top = qb[0]\n" +
                "        dl = sum(x.get('dlspeed', 0) for x in qb) / 1048576\n" +
                "        t_spd = f\"↓{dl:.1f} MB/s\"\n" +
                "        t_sum = f\"{top.get('name', 'Torrent')[:24]} ({round(top.get('progress', 0)*100)}%)\"\n" +
                "except Exception:\n" +
                "    try:\n" +
                "        tr = subprocess.run(['transmission-remote', '-l'], capture_output=True, text=True, timeout=1.5)\n" +
                "        lines = [l for l in tr.stdout.splitlines()[1:-1] if l.strip()]\n" +
                "        t_cnt = len(lines)\n" +
                "        if t_cnt > 0:\n" +
                "            parts = lines[0].split()\n" +
                "            t_sum = f\"{' '.join(parts[8:])[:24]} ({parts[1]})\"\n" +
                "            t_spd = f\"↓{parts[4]} KB/s\"\n" +
                "    except Exception: pass\n" +
                "# 3. GitHub Notifications (gh cli)\n" +
                "gh_cnt = 0\n" +
                "try:\n" +
                "    gh = subprocess.run(['gh', 'api', 'notifications', '--jq', 'length'], capture_output=True, text=True, timeout=3)\n" +
                "    if gh.returncode == 0: gh_cnt = int(gh.stdout.strip() or 0)\n" +
                "except Exception: pass\n" +
                "# 4. RSS Headline\n" +
                "rss_title = 'RSS UNAVAILABLE'\n" +
                "try:\n" +
                "    req = urllib.request.Request(rss_url, headers={'User-Agent': 'DevX-Desk/1.0'})\n" +
                "    xml_data = urllib.request.urlopen(req, timeout=4).read()\n" +
                "    tree = ET.fromstring(xml_data)\n" +
                "    item = tree.find('.//item/title') or tree.find('.//{http://www.w3.org/2005/Atom}entry/{http://www.w3.org/2005/Atom}title')\n" +
                "    if item is not None and item.text: rss_title = item.text.strip()[:46]\n" +
                "except Exception: pass\n" +
                "print(f\"{usd_uzs}|{eur_usd}|{btc}|{ton}|{t_cnt}|{t_sum}|{t_spd}|{gh_cnt}|{rss_title}\")\n",
                root.cfgRssUrl
            ];
            feedsProc.running = true;
        }
    }

    property Process feedsProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length >= 9) {
                    root.fxUsdUzs = p[0];
                    root.fxEurUsd = p[1];
                    root.fxBtcUsd = p[2];
                    root.fxTonUsd = p[3];
                    root.torrentActiveCount = parseInt(p[4]) || 0;
                    root.torrentSummary = p[5];
                    root.torrentSpeed = p[6];
                    root.ghUnreadCount = parseInt(p[7]) || 0;
                    root.rssHeadline = p[8];
                }
            }
        }
    }

    property Timer feedsTimer: Timer {
        interval: 300000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshFeeds()
    }

    Component.onCompleted: {
        configLoadProc.running = true;
        layoutProc.running = true;
        activeWindowProc.running = true;
        privStateProc.running = true;
        root.updateSpecialWorkspaceState();
    }
}
