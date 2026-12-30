pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../theme"

Singleton {
    id: root

    // --- Настройки из settings.json ---
    property string cfgCity: "Tashkent"
    property real cfgLat: 41.2995
    property real cfgLon: 69.2401
    property string cfgWallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property bool cfgTime24h: true
    property bool cfgAutoPowerSave: true
    property int cfgNightTemp: 4200
    property bool cfgAutoDndEnabled: false
    property int cfgAutoDndStart: 23
    property int cfgAutoDndEnd: 7
    property string cfgRssUrl: "https://archlinux.org/feeds/news/"

    onCfgAutoPowerSaveChanged: BatteryService.autoPowerSave = root.cfgAutoPowerSave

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
                    if (obj.autoPowerSaveOnBattery !== undefined) {
                        root.cfgAutoPowerSave = !!obj.autoPowerSaveOnBattery;
                        BatteryService.autoPowerSave = root.cfgAutoPowerSave;
                    }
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

    // --- Делегируемые свойства: AudioService ---
    property int volume: AudioService.volume
    property bool muted: AudioService.muted
    property int brightness: AudioService.brightness
    property var audioSinks: AudioService.audioSinks
    property string activeSinkName: AudioService.activeSinkName

    property Connections audioConn: Connections {
        target: AudioService
        function onVolumeChanged() { root.volume = AudioService.volume; }
        function onMutedChanged() { root.muted = AudioService.muted; }
        function onBrightnessChanged() { root.brightness = AudioService.brightness; }
        function onAudioSinksChanged() { root.audioSinks = AudioService.audioSinks; }
        function onActiveSinkNameChanged() { root.activeSinkName = AudioService.activeSinkName; }
        function onOsdRequested(osdType) { root.showOsd(osdType); }
    }

    // --- Ночной режим и запись экрана ---
    property bool nightLightEnabled: false
    property bool isRecording: false
    property int recordingSeconds: 0

    // --- OSD ---
    property string osdType: "volume"
    property bool osdVisible: false
    property bool hwOsdVisible: false
    property bool hwOsdAlert: false
    property string hwOsdIcon: ""
    property string hwOsdTitle: ""
    property string hwOsdSub: ""

    // --- Делегируемые свойства: BatteryService ---
    property int batteryPercent: BatteryService.batteryPercent
    property string batteryStatus: BatteryService.batteryStatus
    property bool hasBattery: BatteryService.hasBattery
    property string powerProfile: BatteryService.powerProfile
    property int chargeThreshold: BatteryService.chargeThreshold
    property bool lockOnSuspend: BatteryService.lockOnSuspend

    property Connections batteryConn: Connections {
        target: BatteryService
        function onBatteryPercentChanged() { root.batteryPercent = BatteryService.batteryPercent; }
        function onBatteryStatusChanged() { root.batteryStatus = BatteryService.batteryStatus; }
        function onHasBatteryChanged() { root.hasBattery = BatteryService.hasBattery; }
        function onPowerProfileChanged() { root.powerProfile = BatteryService.powerProfile; }
        function onChargeThresholdChanged() { root.chargeThreshold = BatteryService.chargeThreshold; }
        function onLockOnSuspendChanged() { root.lockOnSuspend = BatteryService.lockOnSuspend; }
        function onHwOsdRequested(icon, title, sub, isAlert) { root.showHwOsd(icon, title, sub, isAlert); }
    }

    // --- Раскладка и состояние окон / оверлеев ---
    property string layout: "EN"
    property string _lastLayout: ""
    property bool overviewOpen: false
    property bool wallpaperPickerOpen: false
    property bool controlCenterOpen: false
    property bool dashboardOpen: false
    property bool powerMenuOpen: false
    property bool barVisible: true
    property bool locked: false
    signal settingsTabRequested(string tabName)

    function openSettingsTab(tabName) {
        closeAllOverlays();
        settingsTabRequested(tabName || "display");
    }

    // --- Делегируемые свойства: NetworkService ---
    property bool wifiEnabled: NetworkService.wifiEnabled
    property string wifiSsid: NetworkService.wifiSsid
    property var wifiList: NetworkService.wifiList
    property var savedWifis: NetworkService.savedWifis
    property bool btEnabled: NetworkService.btEnabled
    property bool btScanning: NetworkService.btScanning
    property var btDevices: NetworkService.btDevices
    property bool vpnActive: NetworkService.vpnActive

    property Connections networkConn: Connections {
        target: NetworkService
        function onWifiEnabledChanged() { root.wifiEnabled = NetworkService.wifiEnabled; }
        function onWifiSsidChanged() { root.wifiSsid = NetworkService.wifiSsid; }
        function onWifiListChanged() { root.wifiList = NetworkService.wifiList; }
        function onSavedWifisChanged() { root.savedWifis = NetworkService.savedWifis; }
        function onBtEnabledChanged() { root.btEnabled = NetworkService.btEnabled; }
        function onBtScanningChanged() { root.btScanning = NetworkService.btScanning; }
        function onBtDevicesChanged() { root.btDevices = NetworkService.btDevices; }
        function onVpnActiveChanged() { root.vpnActive = NetworkService.vpnActive; }
        function onHwOsdRequested(icon, title, sub, isAlert) { root.showHwOsd(icon, title, sub, isAlert); }
    }

    // --- Погода ---
    property string weatherCity: "Tashkent"
    property string weatherTemp: "--°"
    property string weatherCond: "LOADING"
    property string weatherHighLow: "↑--° ↓--°"
    property int rainChance: 0
    property string rainStatus: "CHECKING..."
    property string weatherHumidity: "--%"
    property string weatherWind: "-- km/h"

    // --- Медиаплеер (MPRIS) и тексты песен ---
    property int playerIndex: 0
    readonly property int playerCount: Mpris.players.values.length
    readonly property var activePlayer: playerCount > 0 ? Mpris.players.values[Math.min(playerIndex, playerCount - 1)] : null
    readonly property string activeTrackTitle: activePlayer ? (activePlayer.trackTitle || "No Track") : "No Track"
    readonly property string activeTrackArtist: activePlayer ? (activePlayer.trackArtist || activePlayer.identity || "Idle") : "Idle"
    readonly property string activeTrackArt: activePlayer ? (activePlayer.trackArtUrl || "") : ""
    readonly property bool activeTrackPlaying: activePlayer ? !!activePlayer.isPlaying : false
    readonly property real activeTrackPos: activePlayer ? (activePlayer.position || 0) : 0
    readonly property real activeTrackLen: activePlayer ? (activePlayer.length || 0) : 0
    readonly property real activeTrackRatio: activeTrackLen > 0 ? Math.min(1, Math.max(0, activeTrackPos / activeTrackLen)) : 0
    property string lyricsText: "PLAY MUSIC TO LOAD LYRICS"
    property string _lastLyricsKey: ""

    // --- Делегируемые свойства: StatsService ---
    property int cpuUsage: StatsService.cpuUsage
    property int cpuTemp: StatsService.cpuTemp
    property real ramUsedGb: StatsService.ramUsedGb
    property real ramTotalGb: StatsService.ramTotalGb
    property int ramPercent: StatsService.ramPercent
    property int diskPercent: StatsService.diskPercent
    property string diskLabel: StatsService.diskLabel
    property string uptimeStr: StatsService.uptimeStr
    property var cpuHistory: StatsService.cpuHistory
    property var ramHistory: StatsService.ramHistory

    property Connections statsConn: Connections {
        target: StatsService
        function onCpuUsageChanged() { root.cpuUsage = StatsService.cpuUsage; }
        function onCpuTempChanged() { root.cpuTemp = StatsService.cpuTemp; }
        function onRamUsedGbChanged() { root.ramUsedGb = StatsService.ramUsedGb; }
        function onRamTotalGbChanged() { root.ramTotalGb = StatsService.ramTotalGb; }
        function onRamPercentChanged() { root.ramPercent = StatsService.ramPercent; }
        function onDiskPercentChanged() { root.diskPercent = StatsService.diskPercent; }
        function onDiskLabelChanged() { root.diskLabel = StatsService.diskLabel; }
        function onUptimeStrChanged() { root.uptimeStr = StatsService.uptimeStr; }
        function onCpuHistoryChanged() { root.cpuHistory = StatsService.cpuHistory; }
        function onRamHistoryChanged() { root.ramHistory = StatsService.ramHistory; }
    }

    // --- Состояние Hyprland и приватности ---
    property string ccTargetTab: "media"
    property string activeWindowMode: "tile"
    property string submap: ""
    property bool hasSpecialWorkspace: false
    property int urgentWsId: -1
    property bool micActive: false
    property bool camActive: false
    property bool screenShareActive: false
    property bool _autoDndApplied: false
    property bool capsLockOn: false
    property bool usbMounted: false
    property bool gitDirty: false

    // --- Нативный IPC-обработчик ---
    property IpcHandler ipc: IpcHandler {
        target: "devx"

        function toggleOverview(): void { root.toggleOverview(); }
        function toggleWall(): void { root.toggleWallpaperPicker(); }
        function toggleCc(): void { root.toggleControlCenter(); }
        function toggleDash(): void { root.toggleDashboard(); }
        function togglePower(): void { root.togglePowerMenu(); }
        function toggleBar(): void { root.toggleBar(); }
        function toggleRecord(): void { root.toggleScreenRecord(); }
        function toggleDnd(): void { NotifService.toggleDnd(); }
        function lock(): void { root.closeAllOverlays(); Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")]); }
    }

    function formatTimeSec(sec) {
        if (!sec || sec < 0 || isNaN(sec)) return "00:00";
        let s = Math.floor(sec);
        let m = Math.floor(s / 60);
        let rem = s % 60;
        return (m < 10 ? "0" + m : "" + m) + ":" + (rem < 10 ? "0" + rem : "" + rem);
    }

    // --- Прокси-методы AudioService ---
    function setVolumePercent(pct) { AudioService.setVolumePercent(pct); }
    function toggleMute() { AudioService.toggleMute(); }
    function setBrightnessPercent(pct) { AudioService.setBrightnessPercent(pct); }
    function setAudioSink(sinkId) { AudioService.setAudioSink(sinkId); }

    // --- Прокси-методы BatteryService ---
    function applyBatteryPowerMode(onBattery) { BatteryService.applyBatteryPowerMode(onBattery); }
    function setPowerProfile(prof) { BatteryService.setPowerProfile(prof); }
    function toggleChargeLimit() { BatteryService.toggleChargeLimit(); }

    // --- Прокси-методы NetworkService ---
    function toggleWifi() { NetworkService.toggleWifi(); }
    function isWifiSaved(ssid) { return NetworkService.isWifiSaved(ssid); }
    function connectWifi(ssid, password) { NetworkService.connectWifi(ssid, password); }
    function toggleBluetooth() { NetworkService.toggleBluetooth(); }
    function scanBluetooth() { NetworkService.scanBluetooth(); }
    function handleBtDevice(mac, paired, connected) { NetworkService.handleBtDevice(mac, paired, connected); }

    function refreshControlCenter() {
        AudioService.refreshSinks();
        BatteryService.refreshPowerStatus();
        NetworkService.refresh();
        if (!sunsetCheckProc.running) sunsetCheckProc.running = true;
    }

    function scheduleCcRefresh() {
        AudioService.scheduleRefresh();
        BatteryService.scheduleRefresh();
        NetworkService.scheduleRefresh();
    }

    property Process sunsetCheckProc: Process {
        command: ["sh", "-c", "(pgrep -x hyprsunset >/dev/null 2>&1 || pgrep -x gammastep >/dev/null 2>&1) && echo '1' || echo '0'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.nightLightEnabled = (text.trim() === "1");
            }
        }
    }

    // --- Управление плеером ---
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
        if (!Theme.isSlotEnabled("ControlCenter")) {
            console.info("[StylePack] Slot disabled in active style: ControlCenter");
            return;
        }
        root.ccTargetTab = tab || "media";
        if (!root.controlCenterOpen) {
            closeAllOverlays();
            root.controlCenterOpen = true;
            ccDeferredRefreshTimer.restart();
        }
    }

    function toggleFloating() {
        Quickshell.execDetached(["hyprctl", "dispatch", "togglefloating"]);
        if (!activeWindowProc.running) activeWindowProc.running = true;
    }

    function toggleSpecialWorkspace() {
        Quickshell.execDetached(["hyprctl", "dispatch", "togglespecialworkspace"]);
        externalCacheView.reload();
        root.updateSpecialWorkspaceState();
    }

    function runDevxWall() {
        Quickshell.execDetached(["sh", "-c", "WALL=$(cat \"$HOME/.cache/devx-current-wall\" 2>/dev/null); (command -v devx-wall >/dev/null 2>&1 && devx-wall \"$WALL\") || \"$HOME/.local/bin/devx-wall\" \"$WALL\" || true"]);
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

    // --- Управление OSD и оверлеями ---
    property Timer osdTimer: Timer {
        interval: 1500
        onTriggered: root.osdVisible = false
    }

    property Timer hwOsdTimer: Timer {
        interval: 2200
        onTriggered: root.hwOsdVisible = false
    }

    function showOsd(type) {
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
        root.overviewOpen = false;
        root.wallpaperPickerOpen = false;
        root.controlCenterOpen = false;
        root.dashboardOpen = false;
        root.powerMenuOpen = false;
    }

    function toggleOverview() {
        let next = !root.overviewOpen;
        if (next && !Theme.isSlotEnabled("Overview")) {
            console.info("[StylePack] Slot disabled in active style: Overview");
            return;
        }
        closeAllOverlays();
        root.overviewOpen = next;
    }

    function toggleWallpaperPicker() {
        let next = !root.wallpaperPickerOpen;
        if (next && !Theme.isSlotEnabled("Wallpaper")) {
            console.info("[StylePack] Slot disabled in active style: Wallpaper");
            return;
        }
        closeAllOverlays();
        root.wallpaperPickerOpen = next;
    }

    // Отложенное обновление тяжёлых внешних данных ПОСЛЕ завершения 220ms анимации открытия CC
    property Timer ccDeferredRefreshTimer: Timer {
        interval: 260
        repeat: false
        onTriggered: {
            if (!root.controlCenterOpen) return;
            root.refreshControlCenter();
            StatsService.refresh();
            root.syncExternalData(false);
            root.checkLyrics();
        }
    }

    function toggleControlCenter() {
        let next = !root.controlCenterOpen;
        if (next && !Theme.isSlotEnabled("ControlCenter")) {
            console.info("[StylePack] Slot disabled in active style: ControlCenter");
            return;
        }
        closeAllOverlays();
        root.controlCenterOpen = next;
        if (next) {
            ccDeferredRefreshTimer.restart();
        } else {
            ccDeferredRefreshTimer.stop();
        }
    }

    function toggleDashboard() {
        let next = !root.dashboardOpen;
        if (next && !Theme.isSlotEnabled("Dashboard")) {
            console.info("[StylePack] Slot disabled in active style: Dashboard");
            return;
        }
        closeAllOverlays();
        root.dashboardOpen = next;
        if (next) StatsService.refresh();
    }

    function toggleBar() {
        if (!Theme.isSlotEnabled("Bar")) {
            console.info("[StylePack] Slot disabled in active style: Bar");
            return;
        }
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
            Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")]);
        } else if (action === "suspend") {
            if (root.lockOnSuspend) {
                Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")]);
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
            Quickshell.execDetached(["sh", "-c", "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t \"$XDG_RUNTIME_DIR/hypr\" 2>/dev/null | head -n1)}\"; hyprctl dispatch exit || uwsm stop || loginctl terminate-session \"$XDG_SESSION_ID\""]);
        }
    }

    function runQuickAction(action) {
        root.dashboardOpen = false;
        if (action === "screenshot") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.2 && $HOME/.config/scripts/devx-screenshot.sh"]);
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

    // --- Запись экрана ---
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

    // --- Текст песни (LRCLIB) ---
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

    // --- Hyprland и индикаторы приватности ---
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

    property int _privTick: 0

    property Process privStateProc: Process {
        command: ["sh", "-c",
            "SO=$(pactl list source-outputs 2>/dev/null); " +
            "[ -n \"$SO\" ] && echo 'MIC:1' || echo 'MIC:0'; " +
            "(printf '%s' \"$SO\" | grep -qiE 'obs|webrtc|discord|chromium|firefox|xdg-desktop-portal' || pgrep -x obs >/dev/null 2>&1) && echo 'SCREEN:1' || echo 'SCREEN:0'; " +
            "if [ -e /dev/video0 ]; then fuser /dev/video* >/dev/null 2>&1 && echo 'CAM:1' || echo 'CAM:0'; else echo 'CAM:0'; fi; " +
            "cat /sys/class/leds/input*::capslock/brightness 2>/dev/null | grep -q '1' && echo 'CAPS:1' || echo 'CAPS:0'; " +
            "find /run/media -mindepth 1 -maxdepth 2 2>/dev/null | grep -q . && echo 'USB:1' || echo 'USB:0'; " +
            "if [ \"$1\" = '1' ]; then REPO_DIR=$(realpath \"$HOME/.config/quickshell\" 2>/dev/null || echo \"$HOME/.config/quickshell\"); git -C \"$REPO_DIR\" status --porcelain 2>/dev/null | grep -q . && echo 'GIT:1' || echo 'GIT:0'; fi",
            "sh", (root._privTick % 6 === 0) ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                for (let line of text.trim().split("\n")) {
                    let s = line.trim();
                    if (s === "MIC:1") root.micActive = true;
                    else if (s === "MIC:0") root.micActive = false;
                    else if (s === "CAM:1") root.camActive = true;
                    else if (s === "CAM:0") root.camActive = false;
                    else if (s === "SCREEN:1") root.screenShareActive = true;
                    else if (s === "SCREEN:0") root.screenShareActive = false;
                    else if (s === "CAPS:1") root.capsLockOn = true;
                    else if (s === "CAPS:0") root.capsLockOn = false;
                    else if (s === "USB:1") root.usbMounted = true;
                    else if (s === "USB:0") root.usbMounted = false;
                    else if (s === "GIT:1") root.gitDirty = true;
                    else if (s === "GIT:0") root.gitDirty = false;
                }
            }
        }
    }

    property Timer privStateTimer: Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            if (!privStateProc.running) {
                root._privTick++;
                privStateProc.running = true;
            }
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
            } else if (event.name === "workspace") {
                let wsId = parseInt(event.data);
                if (root.urgentWsId === wsId) {
                    root.urgentWsId = -1;
                }
                externalCacheView.reload();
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

    // --- Единый кэшированный синхронизатор (Погода, Курсы, Торренты, GitHub, RSS) ---
    property string fxUsdUzs: "--"
    property string fxEurUsd: "--"
    property string fxBtcUsd: "--"
    property string fxUsdCny: "--"
    property string torrentSummary: "IDLE"
    property string torrentSpeed: "0 KB/s"
    property int torrentActiveCount: 0
    property int ghUnreadCount: 0
    property string rssHeadline: "NO RSS FEED"
    property real _lastExternalSyncMs: 0

    function _applyExternalPayload(line) {
        let p = line.trim().split("|");
        if (p.length >= 16) {
            root.weatherTemp = p[0];
            root.weatherCond = p[1];
            root.weatherHighLow = p[2];
            root.rainChance = parseInt(p[3]) || 0;
            root.rainStatus = p[4];
            root.weatherHumidity = p[5];
            root.weatherWind = p[6];
            root.fxUsdUzs = p[7];
            root.fxEurUsd = p[8];
            root.fxBtcUsd = p[9];
            root.fxUsdCny = p[10];
            root.torrentActiveCount = parseInt(p[11]) || 0;
            root.torrentSummary = p[12];
            root.torrentSpeed = p[13];
            root.ghUnreadCount = parseInt(p[14]) || 0;
            root.rssHeadline = p[15];
        }
    }

    function refreshWeather() {
        syncExternalData(true);
    }

    function refreshFeeds() {
        syncExternalData(false);
    }

    function syncExternalData(force) {
        let now = Date.now();
        if (!force && root._lastExternalSyncMs > 0 && (now - root._lastExternalSyncMs) < 120000) return;
        if (syncProc.running) return;
        root._lastExternalSyncMs = now;
        syncProc.command = ["python3", "-c",
            "import urllib.request, json, subprocess, sys, os, pathlib, concurrent.futures, xml.etree.ElementTree as ET\n" +
            "lat, lon, rss_url = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "cache_p = pathlib.Path.home() / '.cache/devx-external-sync.txt'\n" +
            "def get_weather():\n" +
            "    try:\n" +
            "        u = f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,rain,weather_code,wind_speed_10m&daily=precipitation_probability_max,temperature_2m_max,temperature_2m_min&timezone=auto'\n" +
            "        d = json.loads(urllib.request.urlopen(u, timeout=4).read().decode())\n" +
            "        c, day = d['current'], d['daily']\n" +
            "        code = c.get('weather_code', 0)\n" +
            "        cond = 'CLEAR' if code == 0 else ('CLOUDY' if code in [1,2,3] else ('FOG' if code in [45,48] else ('RAIN' if code in [51,53,55,61,63,65,80,81,82] else ('SNOW' if code in [71,73,75,85,86] else 'STORM'))))\n" +
            "        prob = int(day['precipitation_probability_max'][0] or 0)\n" +
            "        r_stat = 'RAINING NOW' if float(c.get('rain', 0) or 0) > 0 else ('RAIN LIKELY' if prob >= 40 else 'NO RAIN')\n" +
            "        return [f\"{round(c['temperature_2m'])}°\", cond, f\"↑{round(day['temperature_2m_max'][0])}° ↓{round(day['temperature_2m_min'][0])}°\", str(prob), r_stat, f\"{round(c['relative_humidity_2m'])}%\", f\"{round(c['wind_speed_10m'])} km/h\"]\n" +
            "    except Exception:\n" +
            "        return ['--°', 'OFFLINE', '↑--° ↓--°', '0', 'NO DATA', '--%', '-- km/h']\n" +
            "def get_fx():\n" +
            "    u_uzs, e_usd, btc, u_cny = '--', '--', '--', '--'\n" +
            "    try:\n" +
            "        fx = json.loads(urllib.request.urlopen('https://open.er-api.com/v6/latest/USD', timeout=4).read().decode())['rates']\n" +
            "        u_uzs = f\"{round(fx['UZS']):,}\".replace(',', ' ')\n" +
            "        e_usd = f\"{1/fx['EUR']:.2f}\"\n" +
            "        u_cny = f\"{fx['CNY']:.2f}\"\n" +
            "    except Exception: pass\n" +
            "    try:\n" +
            "        cg = json.loads(urllib.request.urlopen('https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd', timeout=4).read().decode())\n" +
            "        btc = f\"${cg['bitcoin']['usd']:,}\"\n" +
            "    except Exception: pass\n" +
            "    return [u_uzs, e_usd, btc, u_cny]\n" +
            "def get_torrents():\n" +
            "    try:\n" +
            "        qb = json.loads(urllib.request.urlopen('http://127.0.0.1:8080/api/v2/torrents/info?filter=active', timeout=1.5).read().decode())\n" +
            "        if qb:\n" +
            "            dl = sum(x.get('dlspeed', 0) for x in qb) / 1048576\n" +
            "            return [str(len(qb)), f\"{qb[0].get('name', 'Torrent')[:24]} ({round(qb[0].get('progress', 0)*100)}%)\", f\"↓{dl:.1f} MB/s\"]\n" +
            "    except Exception:\n" +
            "        try:\n" +
            "            tr = subprocess.run(['transmission-remote', '-l'], capture_output=True, text=True, timeout=1.5)\n" +
            "            ls = [l for l in tr.stdout.splitlines()[1:-1] if l.strip()]\n" +
            "            if ls:\n" +
            "                p = ls[0].split()\n" +
            "                return [str(len(ls)), f\"{' '.join(p[8:])[:24]} ({p[1]})\", f\"↓{p[4]} KB/s\"]\n" +
            "        except Exception: pass\n" +
            "    return ['0', 'NO ACTIVE TORRENTS', '0 KB/s']\n" +
            "def get_gh_rss():\n" +
            "    gh_c, rss_t = '0', 'RSS UNAVAILABLE'\n" +
            "    try:\n" +
            "        gh = subprocess.run(['gh', 'api', 'notifications', '--jq', 'length'], capture_output=True, text=True, timeout=3)\n" +
            "        if gh.returncode == 0: gh_c = str(int(gh.stdout.strip() or 0))\n" +
            "    except Exception: pass\n" +
            "    try:\n" +
            "        req = urllib.request.Request(rss_url, headers={'User-Agent': 'DevX-Desk/1.0'})\n" +
            "        tree = ET.fromstring(urllib.request.urlopen(req, timeout=4).read())\n" +
            "        it = tree.find('.//item/title') or tree.find('.//{http://www.w3.org/2005/Atom}entry/{http://www.w3.org/2005/Atom}title')\n" +
            "        if it is not None and it.text: rss_t = it.text.strip()[:46]\n" +
            "    except Exception: pass\n" +
            "    return [gh_c, rss_t]\n" +
            "with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:\n" +
            "    fw, ff, ft, fg = ex.submit(get_weather), ex.submit(get_fx), ex.submit(get_torrents), ex.submit(get_gh_rss)\n" +
            "    out = '|'.join(fw.result() + ff.result() + ft.result() + fg.result())\n" +
            "cache_p.parent.mkdir(parents=True, exist_ok=True)\n" +
            "cache_p.write_text(out)\n" +
            "print(out)\n",
            "" + root.cfgLat, "" + root.cfgLon, root.cfgRssUrl
        ];
        syncProc.running = true;
    }

    FileView {
        id: externalCacheView
        path: Quickshell.env("HOME") + "/.cache/devx-external-sync.txt"
        blockLoading: false
        onLoaded: root._applyExternalPayload(text())
    }

    property Process syncProc: Process {
        stdout: StdioCollector {
            onStreamFinished: root._applyExternalPayload(text)
        }
    }

    property Timer externalSyncTimer: Timer {
        interval: 600000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.syncExternalData(false)
    }

    Component.onCompleted: {
        configLoadProc.running = true;
        layoutProc.running = true;
        activeWindowProc.running = true;
        privStateProc.running = true;
        sunsetCheckProc.running = true;
        externalCacheView.reload();
        root.updateSpecialWorkspaceState();
    }
}
