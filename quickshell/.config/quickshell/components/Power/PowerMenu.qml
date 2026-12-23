import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: powerWindow

    // =========================================================================
    // SHELL.QML CONTRACT (powerLoader.hasBackgroundJob reads these exact names)
    // =========================================================================
    property bool timerRunning: false
    property bool watcherArmed: false
    readonly property bool isGraceActive: gracePendingAction !== ""

    readonly property bool isOpen: SystemState.powerMenuOpen
    property bool animShown: false

    visible: isOpen || animShown || overlayRoot.opacity > 0.01
    WlrLayershell.namespace: "devx-power-console"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // =========================================================================
    // KINETIC DRUM — DESIGN SYSTEM TOKENS (from HTML reference)
    // =========================================================================
    readonly property color kSurface: "#EAEBEF"
    readonly property color kInk: "#1B1C1E"
    readonly property color kMuted: "#565960"
    readonly property color kOutline: "#CFD2D7"
    readonly property color kHairline: Qt.rgba(27 / 255, 28 / 255, 30 / 255, 0.12)
    readonly property color kPanelBg: Qt.rgba(1.0, 1.0, 1.0, hyprEcoMode ? 0.80 : 0.28)
    readonly property color kCrimson: "#9E2A2B"
    readonly property int animMs: Theme.uiAllowAnims ? 135 : 0
    readonly property int safeInset: Math.round(Math.max(18, Math.min(28, width * 0.018)))

    // Runtime font auto-detection with clean installed fallbacks
    readonly property var installedFonts: Qt.fontFamilies()
    function pickFont(candidates, fallback) {
        for (let i = 0; i < candidates.length; i++) {
            if (installedFonts.indexOf(candidates[i]) >= 0) return candidates[i];
        }
        return fallback;
    }

    readonly property string fontDrum: pickFont(["Barlow Condensed", "Nimbus Sans Narrow", "DejaVu Sans Condensed"], "DejaVu Sans")
    readonly property string fontSans: pickFont(["Instrument Sans", "Adwaita Sans", "Space Grotesk"], Theme.uiFontDisplay)
    readonly property string fontMono: pickFont(["Source Code Pro", "JetBrainsMono Nerd Font", "Space Mono"], Theme.uiFontMono)
    readonly property string fontIcon: Theme.uiFontMono

    // Battery helper (never named "onBattery" to avoid Qt signal-handler clash)
    readonly property bool isOnBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"

    // =========================================================================
    // CONFIG & BACKEND PATHS (devx-power.json)
    // =========================================================================
    readonly property string statusScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/power_status.py"
    readonly property string powerCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-power.json"
    readonly property string legacyUiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    readonly property var powerProfiles: ["performance", "balanced", "power-saver"]

    // Strict 01..06 order for circular PathView drum
    readonly property var actions: [
        { "id": "lock",     "num": "01", "title": "LOCK",     "hotkey": "L", "desc": "Lock screen",      "destructive": false },
        { "id": "suspend",  "num": "02", "title": "SUSPEND",  "hotkey": "S", "desc": "Sleep mode",       "destructive": false },
        { "id": "logout",   "num": "03", "title": "LOGOUT",   "hotkey": "E", "desc": "End session",      "destructive": true  },
        { "id": "reboot",   "num": "04", "title": "REBOOT",   "hotkey": "R", "desc": "Restart PC",       "destructive": true  },
        { "id": "uefi",     "num": "05", "title": "BIOS",     "hotkey": "B", "desc": "Boot to firmware", "destructive": true  },
        { "id": "poweroff", "num": "06", "title": "SHUTDOWN", "hotkey": "P", "desc": "Power off",        "destructive": true  }
    ]

    readonly property var automationActions: [
        { "id": "poweroff", "label": "Shutdown" },
        { "id": "suspend",  "label": "Suspend"  },
        { "id": "reboot",   "label": "Reboot"   },
        { "id": "lock",     "label": "Lock"     }
    ]

    readonly property var processPresets: ["pacman", "yay", "ffmpeg", "steam", "rsync"]

    // =========================================================================
    // IDLE, SCHEDULE & CAFFEINE STATE
    // =========================================================================
    property bool powerCfgLoaded: false
    property bool idleEnabled: true
    property int screenOffSec: 300
    property int lockSec: 600
    property int suspendSec: 0
    property bool respectInhibit: true
    property bool adaptiveIdle: false
    property int nightFrom: 22
    property int nightTo: 7
    property int nightScreenOffSec: 120
    property bool keepAwake: false
    property real keepAwakeUntil: 0
    property int keepAwakeMins: -1
    property int confirmSec: 4
    property string cmdScreenOff: ""
    property string cmdScreenOn: ""
    property string cmdLock: ""
    property bool screenIsOff: false
    property string compositor: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "hyprland"
                              : (Quickshell.env("NIRI_SOCKET") ? "niri"
                              : (Quickshell.env("SWAYSOCK") ? "sway" : "wayland"))

    property real nowMs: Date.now()
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isNight: inRange(nowHour, nightFrom, nightTo)
    readonly property int effScreenOff: (adaptiveIdle && isNight) ? nightScreenOffSec : screenOffSec
    readonly property bool idleActive: idleEnabled && !keepAwake

    // =========================================================================
    // UI STATE
    // =========================================================================
    property int centerTab: 0               // 0 = Triggers, 1 = Display, 2 = Timer
    property real tabReveal: 1.0
    property int currentIndex: 0
    property bool peekMode: false
    property bool requireConfirm: confirmSec > 0

    readonly property int confirmTimeoutMs: Math.max(1500, (confirmSec > 0 ? confirmSec : 4) * 1000)
    property string confirmActionId: ""
    property int confirmRemainingMs: 0
    property string statusFlashText: ""

    property string uptimeLabel: "UP --"
    property string userHostLabel: (Quickshell.env("USER") || "user") + "@linux"
    property string kernelLabel: "Linux"
    property bool hyprEcoMode: false

    property string clockTimeStr: ""
    property string clockDateStr: ""

    readonly property var selectedAction: (currentIndex >= 0 && currentIndex < actions.length) ? actions[currentIndex] : actions[0]
    readonly property bool isConfirming: confirmActionId !== ""
    readonly property real confirmProgress: isConfirming ? Math.max(0.0, Math.min(1.0, confirmRemainingMs / confirmTimeoutMs)) : 0.0

    // =========================================================================
    // TIMER STATE (IN / AT TIME)
    // =========================================================================
    property string timerMode: "in"         // "in" | "at"
    property int timerAtH: 23
    property int timerAtM: 30
    property int timerDurationSec: 1800
    property int timerRemainingSec: 1800
    property string timerTargetAction: "lock"
    readonly property real timerProgress: timerDurationSec > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (timerRemainingSec / timerDurationSec))) : 0.0

    // =========================================================================
    // SMART AUTOMATION TRIGGERS (MULTI-SELECTABLE + BACKWARD-COMPATIBLE)
    // =========================================================================
    property string watcherMode: "torrent"  // kept for compatibility; active set controlled by flags below
    property string watcherTargetAction: "lock"

    property bool triggerTorrentEnabled: true
    property bool triggerWifiEnabled: false
    property bool triggerProcessEnabled: false
    property bool triggerBatteryEnabled: false
    readonly property bool anyTriggerEnabled: triggerTorrentEnabled || triggerWifiEnabled || triggerProcessEnabled || triggerBatteryEnabled

    // Torrent / download finish
    property int torrentHoldSec: 60         // 30 / 60 / 180
    property bool torrentWasBusy: false
    property int torrentActiveCount: 0
    property int idleHoldElapsedSec: 0

    // Full Wi-Fi / network stop (0 KB/s or disconnected)
    property int wifiStopMinutes: 10        // 5 / 10 / 15 / 30
    property bool wifiConnected: true
    property string wifiSsid: ""
    property int zeroTrafficElapsedSec: 0

    // Watched processes (individual toggle chips)
    property var watchedProcesses: ["pacman"]
    property string watchedProcessName: "pacman"
    property var runningProcesses: []
    property int procHoldElapsedSec: 0

    // Battery threshold
    property int batteryThresholdPct: 15

    // Live network & process telemetry
    property real currentRxKBs: 0.0
    property real currentTxKBs: 0.0
    property int prevRxBytes: -1
    property int prevTxBytes: -1
    property real prevNetStampMs: 0
    property string activeDownloadsList: "none active"
    property bool torrentClientBusy: false
    property bool watchedProcessRunning: false
    property string watcherStatusText: "Ready"

    readonly property real watcherProgress: {
        if (!watcherArmed) return 0.0;
        let p = 0.0;
        if (triggerWifiEnabled) p = Math.max(p, Math.min(1.0, zeroTrafficElapsedSec / Math.max(1, wifiStopMinutes * 60)));
        if (triggerTorrentEnabled) p = Math.max(p, Math.min(1.0, idleHoldElapsedSec / Math.max(1, torrentHoldSec)));
        if (triggerProcessEnabled) p = Math.max(p, Math.min(1.0, procHoldElapsedSec / 9.0));
        return p;
    }

    property int graceDurationSec: 15
    property int graceRemainingSec: 0
    property string gracePendingAction: ""
    property string graceReasonText: ""
    readonly property real graceProgress: (isGraceActive && graceDurationSec > 0)
                                          ? Math.max(0.0, Math.min(1.0, graceRemainingSec / graceDurationSec))
                                          : 0.0

    // =========================================================================
    // FORMATTING & HELPER FUNCTIONS
    // =========================================================================
    function inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function pad2(n) {
        let v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    function fmtDur(sec) {
        if (sec <= 0) return "Never";
        if (sec < 60) return sec + "s";
        if (sec < 3600) return Math.round(sec / 60) + "m";
        let h = Math.floor(sec / 3600);
        let m = Math.round((sec % 3600) / 60);
        return m > 0 ? (h + "h " + m + "m") : (h + "h");
    }

    function fmtClock(ms) {
        let d = new Date(ms);
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function fmtLeft(ms) {
        let s = Math.max(0, Math.ceil(ms / 1000));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let r = s % 60;
        return h > 0 ? (h + ":" + pad2(m) + ":" + pad2(r)) : (pad2(m) + ":" + pad2(r));
    }

    function formatDuration(sec) {
        let s = Math.max(0, Math.floor(sec));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let r = s % 60;
        return pad2(h) + ":" + pad2(m) + ":" + pad2(r);
    }

    function formatSpeed(kbs) {
        if (kbs >= 1024) return (kbs / 1024.0).toFixed(1) + " MB/s";
        if (kbs < 1.5) return "0 KB/s";
        return Math.round(kbs) + " KB/s";
    }

    function formatEta(secFromNow) {
        let target = new Date(Date.now() + Math.max(0, secFromNow) * 1000);
        return pad2(target.getHours()) + ":" + pad2(target.getMinutes());
    }

    function actionLabel(id) {
        for (let i = 0; i < automationActions.length; i++) {
            if (automationActions[i].id === id) return automationActions[i].label;
        }
        return id.toUpperCase();
    }

    function isProcessWatched(name) {
        return Array.isArray(watchedProcesses) && watchedProcesses.indexOf(name) >= 0;
    }

    function isProcessRunning(name) {
        return Array.isArray(runningProcesses) && runningProcesses.indexOf(name) >= 0;
    }

    function toggleWatchedProcess(name) {
        let list = Array.isArray(watchedProcesses) ? watchedProcesses.slice() : [];
        let idx = list.indexOf(name);
        if (idx >= 0) {
            list.splice(idx, 1);
        } else {
            list.push(name);
        }
        watchedProcesses = list;
        watchedProcessName = list.length > 0 ? list[0] : "";
        if (list.length > 0 && !triggerProcessEnabled) {
            triggerProcessEnabled = true;
        } else if (list.length === 0) {
            triggerProcessEnabled = false;
        }
        watcherMode = "process";
        procHoldElapsedSec = 0;
        savePowerCfg();
    }

    function activeTriggerSummary() {
        let parts = [];
        if (triggerTorrentEnabled) parts.push("Torrent " + fmtDur(torrentHoldSec));
        if (triggerWifiEnabled) parts.push("Wi-Fi " + wifiStopMinutes + "m");
        if (triggerProcessEnabled && watchedProcesses.length > 0) parts.push(watchedProcesses.join(","));
        if (triggerBatteryEnabled) parts.push("Bat " + batteryThresholdPct + "%");
        return parts.length > 0 ? parts.join(" · ") : "Off";
    }

    function resetWatcherCounters() {
        idleHoldElapsedSec = 0;
        zeroTrafficElapsedSec = 0;
        procHoldElapsedSec = 0;
        torrentWasBusy = false;
    }

    function toggleTriggerArm() {
        if (watcherArmed) {
            watcherArmed = false;
            resetWatcherCounters();
            watcherStatusText = "Ready";
            flashStatus("Trigger disarmed");
            return;
        }
        if (!anyTriggerEnabled) {
            flashStatus("Enable a trigger first");
            return;
        }
        resetWatcherCounters();
        watcherArmed = true;
        watcherStatusText = "Armed · monitoring";
        flashStatus("Armed → " + actionLabel(watcherTargetAction));
    }

    function powerCmd(id) {
        let c = compositor;
        switch (id) {
        case "screenoff":
            if (cmdScreenOff !== "") return cmdScreenOff;
            return ({ hyprland: "hyprctl dispatch dpms off", niri: "niri msg action power-off-monitors", sway: "swaymsg 'output * power off'" })[c] || "wlopm --off '*'";
        case "screenon":
            if (cmdScreenOn !== "") return cmdScreenOn;
            return ({ hyprland: "hyprctl dispatch dpms on", niri: "niri msg action power-on-monitors || true", sway: "swaymsg 'output * power on'" })[c] || "wlopm --on '*'";
        case "lock":
            if (cmdLock !== "") return cmdLock;
            return "quickshell -p \"$HOME/.config/quickshell/lock.qml\"";
        default:
            return "";
        }
    }

    function screenOn() {
        if (!screenIsOff) return;
        screenIsOff = false;
        Quickshell.execDetached(["sh", "-c", powerCmd("screenon")]);
    }

    function setKeepAwake(mins) {
        if (mins < 0) {
            keepAwake = false;
            keepAwakeUntil = 0;
            keepAwakeMins = -1;
            flashStatus("Caffeine off");
        } else if (mins === 0) {
            keepAwake = true;
            keepAwakeUntil = 0;
            keepAwakeMins = 0;
            flashStatus("Caffeine on (∞)");
        } else {
            keepAwake = true;
            keepAwakeUntil = Date.now() + mins * 60000;
            keepAwakeMins = mins;
            flashStatus("Caffeine " + fmtDur(mins * 60));
        }
        savePowerCfg();
    }

    function startTimerAtTarget() {
        let now = new Date();
        let target = new Date(now.getFullYear(), now.getMonth(), now.getDate(), timerAtH, timerAtM, 0, 0);
        if (target.getTime() <= now.getTime()) target = new Date(target.getTime() + 86400000);
        let sec = Math.max(60, Math.round((target.getTime() - now.getTime()) / 1000));
        timerDurationSec = sec;
        timerRemainingSec = sec;
        timerRunning = true;
        flashStatus("Timer set · " + fmtClock(target.getTime()));
    }

    // =========================================================================
    // PERSISTENCE (devx-power.json)
    // =========================================================================
    readonly property var powerCfgKeys: [
        "idleEnabled", "screenOffSec", "lockSec", "suspendSec", "respectInhibit",
        "adaptiveIdle", "nightFrom", "nightTo", "nightScreenOffSec",
        "keepAwake", "keepAwakeUntil", "confirmSec", "cmdScreenOff", "cmdScreenOn", "cmdLock",
        "wifiStopMinutes", "torrentHoldSec",
        "triggerTorrentEnabled", "triggerWifiEnabled", "triggerProcessEnabled", "triggerBatteryEnabled",
        "watchedProcesses", "batteryThresholdPct"
    ]

    function applyPowerCfg(d) {
        if (!d) return;
        for (let i = 0; i < powerCfgKeys.length; i++) {
            let k = powerCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null) {
                if (k === "watchedProcesses") {
                    if (Array.isArray(d[k])) powerWindow.watchedProcesses = d[k].slice();
                } else {
                    powerWindow[k] = d[k];
                }
            }
        }
        watchedProcessName = (Array.isArray(watchedProcesses) && watchedProcesses.length > 0) ? watchedProcesses[0] : "";
        requireConfirm = confirmSec > 0;
        if (keepAwake && keepAwakeUntil > 0 && keepAwakeUntil <= Date.now()) {
            keepAwake = false;
            keepAwakeUntil = 0;
        }
    }

    function savePowerCfg() {
        if (!powerCfgLoaded) return;
        saveCfgTimer.restart();
    }

    Timer {
        id: saveCfgTimer
        interval: 250
        repeat: false
        onTriggered: {
            let obj = {};
            for (let i = 0; i < powerWindow.powerCfgKeys.length; i++) {
                let k = powerWindow.powerCfgKeys[i];
                obj[k] = powerWindow[k];
            }
            saveCfgProc.command = [
                "python3", "-c",
                "import os, sys, pathlib; p = pathlib.Path(os.path.realpath(sys.argv[1])); p.parent.mkdir(parents=True, exist_ok=True); p.write_text(sys.argv[2], encoding='utf-8')",
                powerWindow.powerCfgPath,
                JSON.stringify(obj, null, 2)
            ];
            saveCfgProc.running = true;
        }
    }

    Process { id: saveCfgProc }

    Process {
        id: loadCfgProc
        running: true
        command: [
            "sh", "-c",
            "if [ -f \"$1\" ]; then cat \"$1\"; elif [ -f \"$2\" ]; then cat \"$2\"; else echo '{}'; fi",
            "sh", powerWindow.powerCfgPath, powerWindow.legacyUiCfgPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try { powerWindow.applyPowerCfg(JSON.parse(text.trim() || "{}")); } catch (e) {}
                powerWindow.powerCfgLoaded = true;
            }
        }
    }

    // =========================================================================
    // IDLE MONITORS (ext-idle-notify)
    // =========================================================================
    IdleMonitor {
        enabled: powerWindow.idleActive && powerWindow.effScreenOff > 0
        timeout: Math.max(1, powerWindow.effScreenOff)
        respectInhibitors: powerWindow.respectInhibit
        onIsIdleChanged: {
            if (isIdle) {
                powerWindow.screenIsOff = true;
                Quickshell.execDetached(["sh", "-c", powerWindow.powerCmd("screenoff")]);
            } else {
                powerWindow.screenOn();
            }
        }
    }

    IdleMonitor {
        enabled: powerWindow.idleActive && powerWindow.lockSec > 0
        timeout: Math.max(1, powerWindow.lockSec)
        respectInhibitors: powerWindow.respectInhibit
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["sh", "-c", powerWindow.powerCmd("lock")])
    }

    IdleMonitor {
        enabled: powerWindow.idleActive && powerWindow.suspendSec > 0
        timeout: Math.max(1, powerWindow.suspendSec)
        respectInhibitors: powerWindow.respectInhibit
        onIsIdleChanged: if (isIdle) powerWindow.executeAction("suspend")
    }

    IdleMonitor {
        enabled: powerWindow.screenIsOff
        timeout: 1
        respectInhibitors: false
        onIsIdleChanged: if (!isIdle) powerWindow.screenOn()
    }

    // =========================================================================
    // TELEMETRY & SMART WATCHER PROCESSES
    // =========================================================================
    Process {
        id: statusProc
        command: ["python3", powerWindow.statusScript]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim() || "{}");
                    if (data.uptime) powerWindow.uptimeLabel = data.uptime;
                    if (data.user && data.host) powerWindow.userHostLabel = data.user + "@" + data.host;
                    if (data.kernel) powerWindow.kernelLabel = "Linux " + data.kernel;
                    if (data.profile) SystemState.powerProfile = data.profile;
                    if (data.ecoMode !== undefined) powerWindow.hyprEcoMode = !!data.ecoMode;
                    if (data.hasBattery !== undefined) SystemState.hasBattery = !!data.hasBattery;
                    if (data.batteryPercent !== undefined && data.batteryPercent >= 0) SystemState.batteryPercent = data.batteryPercent;
                    if (data.batteryStatus) SystemState.batteryStatus = data.batteryStatus;
                } catch (e) {}
            }
        }
    }

    Process {
        id: watcherProbeProc
        command: [
            "python3", "-c",
            "import json, subprocess, urllib.request\n" +
            "rx = tx = 0\n" +
            "try:\n" +
            "  with open('/proc/net/dev') as f:\n" +
            "    for line in f.readlines()[2:]:\n" +
            "      p = line.split()\n" +
            "      if not p: continue\n" +
            "      iface = p[0].rstrip(':')\n" +
            "      if iface == 'lo' or iface.startswith(('docker','veth','br-','virbr')): continue\n" +
            "      rx += int(p[1]); tx += int(p[9])\n" +
            "except Exception: pass\n" +
            "wifi_ok, ssid = False, ''\n" +
            "try:\n" +
            "  out = subprocess.check_output(['nmcli', '-t', '-f', 'TYPE,STATE,CONNECTION', 'dev'], timeout=0.8, stderr=subprocess.DEVNULL).decode()\n" +
            "  for ln in out.splitlines():\n" +
            "    parts = ln.split(':')\n" +
            "    if len(parts) >= 3 and parts[1] == 'connected':\n" +
            "      wifi_ok = True\n" +
            "      if parts[0] == 'wifi' or not ssid: ssid = parts[2]\n" +
            "except Exception: wifi_ok = True\n" +
            "procs = []\n" +
            "for name in ['qbittorrent','transmission-daemon','transmission-gtk','deluge','deluged','aria2c','curl','wget','pacman','yay','paru','ffmpeg','rsync','steam','blender']:\n" +
            "  r = subprocess.run(['pgrep', '-x', name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "  if r.returncode == 0: procs.append(name)\n" +
            "tor_count = 0\n" +
            "if 'qbittorrent' in procs:\n" +
            "  try:\n" +
            "    with urllib.request.urlopen('http://127.0.0.1:8080/api/v2/torrents/info?filter=downloading', timeout=0.6) as resp:\n" +
            "      items = json.loads(resp.read().decode())\n" +
            "      tor_count += len(items)\n" +
            "  except Exception: pass\n" +
            "if 'transmission-daemon' in procs or 'transmission-gtk' in procs:\n" +
            "  try:\n" +
            "    out = subprocess.check_output(['transmission-remote', '-l'], timeout=0.8, stderr=subprocess.DEVNULL).decode()\n" +
            "    for ln in out.splitlines()[1:-1]:\n" +
            "      if 'Downloading' in ln or 'Up & Down' in ln: tor_count += 1\n" +
            "  except Exception: pass\n" +
            "print(json.dumps({'rx': rx, 'tx': tx, 'wifi': wifi_ok, 'ssid': ssid, 'procs': procs, 'torCount': tor_count}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim() || "{}");
                    let nowTs = Date.now();
                    if (d.rx !== undefined && d.tx !== undefined) {
                        if (powerWindow.prevRxBytes >= 0 && powerWindow.prevNetStampMs > 0) {
                            let dt = Math.max(0.5, (nowTs - powerWindow.prevNetStampMs) / 1000.0);
                            let dRx = Math.max(0, d.rx - powerWindow.prevRxBytes);
                            let dTx = Math.max(0, d.tx - powerWindow.prevTxBytes);
                            powerWindow.currentRxKBs = (dRx / 1024.0) / dt;
                            powerWindow.currentTxKBs = (dTx / 1024.0) / dt;
                        }
                        powerWindow.prevRxBytes = d.rx;
                        powerWindow.prevTxBytes = d.tx;
                        powerWindow.prevNetStampMs = nowTs;
                    }
                    powerWindow.wifiConnected = d.wifi !== undefined ? !!d.wifi : true;
                    powerWindow.wifiSsid = d.ssid || "";
                    let plist = Array.isArray(d.procs) ? d.procs : [];
                    powerWindow.runningProcesses = plist;
                    powerWindow.activeDownloadsList = plist.length > 0 ? plist.join(", ") : "none active";
                    powerWindow.torrentActiveCount = d.torCount || 0;
                    let hasDownloaderProc = plist.some(p => ["qbittorrent", "transmission-daemon", "transmission-gtk", "deluge", "deluged", "aria2c", "steam", "wget", "curl"].indexOf(p) >= 0);
                    powerWindow.torrentClientBusy = (powerWindow.torrentActiveCount > 0) || (hasDownloaderProc && powerWindow.currentRxKBs >= 30);
                    let wList = Array.isArray(powerWindow.watchedProcesses) ? powerWindow.watchedProcesses : [];
                    powerWindow.watchedProcessRunning = wList.some(p => plist.indexOf(p) >= 0);

                    if (powerWindow.watcherArmed && !powerWindow.isGraceActive) {
                        powerWindow.evaluateWatcher();
                    }
                } catch (e) {}
            }
        }
    }

    function updateClock() {
        let now = new Date();
        powerWindow.nowMs = now.getTime();
        powerWindow.clockTimeStr = pad2(now.getHours()) + ":" + pad2(now.getMinutes());
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        powerWindow.clockDateStr = days[now.getDay()] + ", " + now.getDate() + " " + months[now.getMonth()];
        if (keepAwake && keepAwakeUntil > 0 && nowMs >= keepAwakeUntil) {
            keepAwake = false;
            keepAwakeUntil = 0;
            keepAwakeMins = -1;
            savePowerCfg();
            flashStatus("Caffeine finished");
        }
    }

    function refreshStatus() {
        updateClock();
        if (!statusProc.running) statusProc.running = true;
    }

    function evaluateWatcher() {
        let statuses = [];

        if (triggerTorrentEnabled) {
            if (torrentClientBusy) {
                torrentWasBusy = true;
                idleHoldElapsedSec = 0;
                statuses.push((torrentActiveCount > 0 ? ("Torrents: " + torrentActiveCount) : "DL active") + " ↓ " + formatSpeed(currentRxKBs));
            } else {
                idleHoldElapsedSec += 3;
                statuses.push((torrentWasBusy ? "Torrent done " : "Torrent idle ") + idleHoldElapsedSec + "s/" + torrentHoldSec + "s");
                if (idleHoldElapsedSec >= torrentHoldSec) {
                    watcherArmed = false;
                    resetWatcherCounters();
                    beginGraceCountdown(watcherTargetAction, "Torrent / download finished");
                    return;
                }
            }
        }

        if (triggerWifiEnabled) {
            let trafficStopped = (!wifiConnected) || (currentRxKBs <= 2.0 && currentTxKBs <= 2.0);
            let targetSec = wifiStopMinutes * 60;
            if (trafficStopped) {
                zeroTrafficElapsedSec += 3;
                statuses.push((!wifiConnected ? "Wi-Fi lost " : "Net 0 KB/s ") + fmtLeft(zeroTrafficElapsedSec * 1000) + "/" + fmtLeft(targetSec * 1000));
                if (zeroTrafficElapsedSec >= targetSec) {
                    watcherArmed = false;
                    resetWatcherCounters();
                    beginGraceCountdown(watcherTargetAction, "Wi-Fi / network stopped " + wifiStopMinutes + "m");
                    return;
                }
            } else {
                zeroTrafficElapsedSec = 0;
                statuses.push("Net active");
            }
        }

        if (triggerProcessEnabled) {
            let wList = Array.isArray(watchedProcesses) ? watchedProcesses : [];
            if (wList.length === 0) {
                procHoldElapsedSec = 0;
            } else if (!watchedProcessRunning) {
                procHoldElapsedSec += 3;
                statuses.push("Procs exited " + procHoldElapsedSec + "s/9s");
                if (procHoldElapsedSec >= 9) {
                    watcherArmed = false;
                    resetWatcherCounters();
                    beginGraceCountdown(watcherTargetAction, "Process exited (" + wList.join(", ") + ")");
                    return;
                }
            } else {
                procHoldElapsedSec = 0;
                let alive = wList.filter(p => isProcessRunning(p));
                statuses.push("Waiting: " + alive.join(", "));
            }
        }

        if (triggerBatteryEnabled) {
            let discharging = isOnBattery;
            if (discharging && SystemState.batteryPercent <= batteryThresholdPct) {
                watcherArmed = false;
                resetWatcherCounters();
                beginGraceCountdown(watcherTargetAction, "Battery <= " + batteryThresholdPct + "%");
                return;
            } else {
                statuses.push(SystemState.hasBattery ? ("Bat " + SystemState.batteryPercent + "%/" + batteryThresholdPct + "%") : "No battery");
            }
        }

        watcherStatusText = statuses.length > 0 ? statuses.join(" · ") : "Monitoring";
    }

    function beginGraceCountdown(actionId, reason) {
        gracePendingAction = actionId;
        graceReasonText = reason;
        graceRemainingSec = graceDurationSec;
        SystemState.powerMenuOpen = true;
    }

    function cancelGraceCountdown() {
        gracePendingAction = "";
        graceReasonText = "";
        graceRemainingSec = 0;
        flashStatus("Automation cancelled");
    }

    // Clock & Caffeine expiry timer
    Timer {
        interval: (powerWindow.visible || powerWindow.keepAwakeUntil > 0) ? 1000 : 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: powerWindow.updateClock()
    }

    // System status poll while overlay is open
    Timer {
        interval: 10000
        running: powerWindow.visible
        repeat: true
        onTriggered: if (!statusProc.running) statusProc.running = true
    }

    // Countdown timer
    Timer {
        interval: 1000
        running: powerWindow.timerRunning
        repeat: true
        onTriggered: {
            if (powerWindow.timerRemainingSec > 1) {
                powerWindow.timerRemainingSec -= 1;
            } else {
                powerWindow.timerRunning = false;
                powerWindow.timerRemainingSec = 0;
                powerWindow.beginGraceCountdown(powerWindow.timerTargetAction, "Timer finished");
            }
        }
    }

    // Network / Wi-Fi / process telemetry probe (active while visible or armed)
    Timer {
        interval: 3000
        running: powerWindow.watcherArmed || powerWindow.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!watcherProbeProc.running) watcherProbeProc.running = true
    }

    // 15s grace countdown before executing triggered action
    Timer {
        interval: 1000
        running: powerWindow.isGraceActive
        repeat: true
        onTriggered: {
            if (powerWindow.graceRemainingSec > 1) {
                powerWindow.graceRemainingSec -= 1;
            } else {
                let act = powerWindow.gracePendingAction;
                powerWindow.gracePendingAction = "";
                powerWindow.graceReasonText = "";
                powerWindow.graceRemainingSec = 0;
                powerWindow.executeAction(act);
            }
        }
    }

    Timer {
        id: statusFlashTimer
        interval: 2400
        onTriggered: powerWindow.statusFlashText = ""
    }

    function flashStatus(msg) {
        statusFlashText = msg;
        statusFlashTimer.restart();
    }

    // Click Guard countdown timer (50ms precision; NEVER auto-starts from scrolling!)
    Timer {
        interval: 50
        running: powerWindow.confirmActionId !== ""
        repeat: true
        onTriggered: {
            if (powerWindow.confirmRemainingMs > interval) {
                powerWindow.confirmRemainingMs -= interval;
            } else {
                powerWindow.cancelConfirmation();
            }
        }
    }

    function cancelConfirmation() {
        confirmActionId = "";
        confirmRemainingMs = 0;
    }

    function cyclePowerProfile() {
        let idx = powerProfiles.indexOf(SystemState.powerProfile);
        let next = powerProfiles[(idx + 1 + powerProfiles.length) % powerProfiles.length];
        SystemState.setPowerProfile(next);
        flashStatus("CPU: " + (next === "power-saver" ? "Eco" : (next === "performance" ? "Turbo" : "Balanced")));
    }

    function toggleHyprEcoMode() {
        let next = !hyprEcoMode;
        hyprEcoMode = next;
        if (next) {
            Quickshell.execDetached([
                "sh", "-c",
                "mkdir -p \"$HOME/.cache\" && echo 1 > \"$HOME/.cache/devx-on-battery\"; " +
                "hyprctl keyword decoration:blur:enabled false >/dev/null 2>&1; " +
                "hyprctl keyword decoration:shadow:enabled false >/dev/null 2>&1"
            ]);
            flashStatus("Hypr Eco enabled");
        } else {
            Quickshell.execDetached([
                "sh", "-c",
                "mkdir -p \"$HOME/.cache\" && echo 0 > \"$HOME/.cache/devx-on-battery\"; " +
                "hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; " +
                "hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"
            ]);
            flashStatus("Hypr Eco disabled");
        }
    }

    function switchCenterTab(idx) {
        let clamped = Math.max(0, Math.min(2, idx));
        if (centerTab === clamped) return;
        centerTab = clamped;
        if (animMs <= 0) {
            tabRevealAnim.stop();
            tabReveal = 1.0;
        } else {
            tabReveal = 0.0;
            tabRevealAnim.restart();
        }
    }

    NumberAnimation {
        id: tabRevealAnim
        target: powerWindow
        property: "tabReveal"
        from: 0.0
        to: 1.0
        duration: powerWindow.animMs
        easing.type: Easing.OutCubic
    }

    function isAutomationAction(id) {
        for (let i = 0; i < automationActions.length; i++) {
            if (automationActions[i].id === id) return true;
        }
        return false;
    }

    function selectIndex(idx) {
        if (idx < 0 || idx >= actions.length) return;
        if (currentIndex !== idx) {
            currentIndex = idx;
            if (confirmActionId !== "" && confirmActionId !== actions[idx].id) cancelConfirmation();
            let actId = actions[idx].id;
            if (isAutomationAction(actId)) {
                if (!watcherArmed) watcherTargetAction = actId;
                if (!timerRunning) timerTargetAction = actId;
            }
        }
    }

    function selectActionById(id) {
        let idx = actions.findIndex(a => a.id === id);
        if (idx >= 0) {
            selectIndex(idx);
            drumInst.moveToIndex(idx);
        }
    }

    function triggerAction(act) {
        if (!act) return;
        let idx = actions.findIndex(a => a.id === act.id);
        if (idx >= 0) {
            currentIndex = idx;
            drumInst.moveToIndex(idx);
        }
        if (!act.destructive || !requireConfirm) {
            cancelConfirmation();
            executeAction(act.id);
            return;
        }
        if (confirmActionId === act.id) {
            cancelConfirmation();
            executeAction(act.id);
        } else {
            confirmActionId = act.id;
            confirmRemainingMs = confirmTimeoutMs;
        }
    }

    function executeAction(actionId) {
        if (actionId === "lock" && cmdLock !== "") {
            SystemState.powerMenuOpen = false;
            Quickshell.execDetached(["sh", "-c", cmdLock]);
            return;
        }
        SystemState.runPowerAction(actionId);
    }

    function handleEscape() {
        if (isGraceActive) cancelGraceCountdown();
        else if (confirmActionId !== "") cancelConfirmation();
        else SystemState.powerMenuOpen = false;
    }

    onIsOpenChanged: {
        if (isOpen) {
            cancelConfirmation();
            statusFlashText = "";
            peekMode = false;
            tabReveal = 1.0;
            refreshStatus();
            keyScope.forceActiveFocus();
            Qt.callLater(() => { if (powerWindow.isOpen) powerWindow.animShown = true; });
        } else {
            animShown = false;
            cancelConfirmation();
            peekMode = false;
        }
    }

    // =========================================================================
    // FULLSCREEN FROSTED OVERLAY
    // =========================================================================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: powerWindow.isOpen

        Keys.onEscapePressed: powerWindow.handleEscape()
        Keys.onReturnPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onEnterPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onUpPressed: drumInst.decrement()
        Keys.onDownPressed: drumInst.increment()
        Keys.onTabPressed: powerWindow.switchCenterTab((powerWindow.centerTab + 1) % 3)
        Keys.onBacktabPressed: powerWindow.switchCenterTab((powerWindow.centerTab + 2) % 3)

        Keys.onPressed: (event) => {
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                powerWindow.peekMode = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                powerWindow.switchCenterTab(0);
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                powerWindow.switchCenterTab(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                powerWindow.switchCenterTab(2);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                powerWindow.selectActionById("lock");
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                powerWindow.selectActionById("suspend");
                event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                powerWindow.selectActionById("logout");
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                powerWindow.selectActionById("reboot");
                event.accepted = true;
            } else if (event.key === Qt.Key_B) {
                powerWindow.selectActionById("uefi");
                event.accepted = true;
            } else if (event.key === Qt.Key_P) {
                powerWindow.selectActionById("poweroff");
                event.accepted = true;
            }
        }
        Keys.onReleased: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                powerWindow.peekMode = false;
                event.accepted = true;
            }
        }

        Item {
            id: overlayRoot
            anchors.fill: parent
            opacity: powerWindow.animShown ? 1.0 : 0.0
            Behavior on opacity {
                NumberAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
            }

            readonly property int rightPanelW: Math.round(Math.max(480, Math.min(width * 0.46, 840)))

            // 1. Soft frosted backdrop (compositor blur via Hyprland layerrule)
            Rectangle {
                anchors.fill: parent
                color: powerWindow.peekMode
                       ? Qt.alpha(powerWindow.kSurface, 0.05)
                       : Qt.alpha(powerWindow.kSurface, powerWindow.hyprEcoMode ? 0.94 : 0.76)
                Behavior on color { ColorAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    visible: !powerWindow.peekMode
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.34) }
                        GradientStop { position: 0.52; color: Qt.rgba(242 / 255, 243 / 255, 246 / 255, 0.14) }
                        GradientStop { position: 1.0; color: Qt.rgba(206 / 255, 210 / 255, 218 / 255, 0.28) }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: SystemState.powerMenuOpen = false
                }
            }

            // 2. Top-right: grace alert / flash / quiet battery + speed / eye / close
            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: powerWindow.safeInset
                spacing: 14
                z: 40

                // Active grace countdown banner (sharp 0px crimson)
                Rectangle {
                    visible: powerWindow.isGraceActive
                    height: 24
                    width: graceBannerTxt.implicitWidth + 20
                    radius: 0
                    color: powerWindow.kCrimson
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: graceBannerTxt
                        anchors.centerIn: parent
                        text: powerWindow.graceReasonText.toUpperCase() + " → " + powerWindow.gracePendingAction.toUpperCase() + " " + powerWindow.graceRemainingSec + "S · [ESC] CANCEL"
                        font.family: powerWindow.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.letterSpacing: 1
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: powerWindow.cancelGraceCountdown()
                    }
                }

                // Flash confirmation status text
                Text {
                    visible: !powerWindow.isGraceActive && powerWindow.statusFlashText !== "" && !powerWindow.peekMode
                    anchors.verticalCenter: parent.verticalCenter
                    text: powerWindow.statusFlashText
                    font.family: powerWindow.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: powerWindow.kInk
                }

                // Quiet battery & network speed readout
                Text {
                    visible: !powerWindow.peekMode
                    anchors.verticalCenter: parent.verticalCenter
                    text: (SystemState.hasBattery
                           ? (SystemState.batteryPercent + "% " + (powerWindow.isOnBattery ? "BAT" : "AC"))
                           : "AC")
                          + " · " + powerWindow.formatSpeed(powerWindow.currentRxKBs)
                    font.family: powerWindow.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.letterSpacing: 1
                    color: powerWindow.kMuted
                }

                // Minimalist Eye (Peek / blur bypass preview)
                Item {
                    width: 24
                    height: 24
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "\uDB80\uDE08"
                        font.family: powerWindow.fontIcon
                        font.pixelSize: 14
                        color: (powerWindow.peekMode || eyeMa.containsMouse) ? powerWindow.kInk : powerWindow.kMuted
                        Behavior on color { ColorAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        id: eyeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: powerWindow.peekMode = true
                        onReleased: powerWindow.peekMode = false
                        onCanceled: powerWindow.peekMode = false
                    }
                }

                // Minimalist Close button
                Item {
                    width: 24
                    height: 24
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        font.family: powerWindow.fontMono
                        font.pixelSize: 18
                        color: closeMa.containsMouse ? powerWindow.kCrimson : powerWindow.kMuted
                        Behavior on color { ColorAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.powerMenuOpen = false
                    }
                }
            }

            // 3. Kinetic Vertical Drum (always positioned on the left half)
            PowerKineticDrum_UI {
                id: drumInst
                power: powerWindow
                x: powerWindow.safeInset
                width: Math.round(Math.max(440, overlayRoot.width - powerWindow.safeInset * 2 - overlayRoot.rightPanelW - 20))
                y: powerWindow.safeInset + 32
                height: Math.max(320, overlayRoot.height - (powerWindow.safeInset + 32) * 2)
                opacity: powerWindow.peekMode ? 0.08 : 1.0
                enabled: !powerWindow.peekMode
                z: 10

                Behavior on opacity {
                    NumberAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
                }
            }

            // 4. Borderless Right Automation Panel (always visible alongside drum)
            PowerAutomationPanel_UI {
                id: autoPanel
                power: powerWindow
                anchors.right: parent.right
                anchors.rightMargin: powerWindow.safeInset
                anchors.verticalCenter: parent.verticalCenter
                width: overlayRoot.rightPanelW
                height: Math.min(implicitHeight, Math.max(360, overlayRoot.height - powerWindow.safeInset * 2 - 72))
                visible: !powerWindow.peekMode || opacity > 0.01
                enabled: !powerWindow.peekMode
                opacity: powerWindow.peekMode ? 0.0 : 1.0
                z: 20

                Behavior on opacity {
                    NumberAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
