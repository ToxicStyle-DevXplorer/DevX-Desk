pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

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
    // DEVX LIVE THEME TOKENS (per-component override via Theme.resolveStyle)
    // =========================================================================
    property var st: Theme.resolveStyle("devx-power-console")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "devx-power-console") powerWindow.st = Theme.resolveStyle("devx-power-console");
        }
    }
    readonly property bool isDark: st.isDark
    readonly property color cBg: st.bg
    readonly property color cCard: st.card
    readonly property color cElevated: st.elevated
    readonly property color cText: st.text
    readonly property color cTextDim: st.textDim
    readonly property color cAccent: st.accent
    readonly property color cOnAccent: st.onAccent
    readonly property color cBorder: st.border
    readonly property color cBorderActive: st.borderActive
    readonly property color cDanger: st.danger
    readonly property color cSuccess: st.success
    readonly property color cWarning: st.warning
    readonly property color cInfo: st.info

    // Cached alpha & geometry tokens
    readonly property color cBackdrop: Qt.alpha(cBg, peekMode ? 0.05 : (hyprEcoMode ? 0.94 : (isDark ? 0.78 : 0.80)))
    readonly property color cPanelBg: Qt.alpha(cCard, hyprEcoMode ? 0.96 : Math.max(0.75, st.alpha))
    readonly property color cTileBg: Qt.alpha(cElevated, isDark ? 0.62 : 0.72)
    readonly property color cAccent14: Qt.alpha(cAccent, isDark ? 0.16 : 0.13)
    readonly property color cAccent22: Qt.alpha(cAccent, isDark ? 0.24 : 0.19)
    readonly property color cDanger16: Qt.alpha(cDanger, isDark ? 0.18 : 0.13)
    readonly property color cWarning16: Qt.alpha(cWarning, isDark ? 0.18 : 0.14)
    readonly property color cSuccess16: Qt.alpha(cSuccess, isDark ? 0.18 : 0.14)
    readonly property color cHairline: Qt.alpha(cBorder, isDark ? 0.55 : 0.75)
    readonly property color cHoverTint: Qt.alpha(cText, isDark ? 0.07 : 0.05)

    readonly property int rad6: st.rad(6)
    readonly property int rad8: st.rad(8)
    readonly property int rad10: st.rad(10)
    readonly property int radOuter: st.radOuter

    readonly property int animMs: (st.allowAnims && !Theme.uiPerfMode && !Theme.uiReduceMotion) ? st.dur(135) : 0
    readonly property bool iosAnimOn: !Theme.uiPerfMode && !Theme.uiReduceMotion && st.allowAnims
    readonly property int pressDownMs: iosAnimOn ? 90 : 0
    readonly property int pressUpMs: iosAnimOn ? 220 : 0
    readonly property int slideMs: iosAnimOn ? 240 : 0
    readonly property int colorMs: iosAnimOn ? 150 : 0
    readonly property int safeInset: Math.round(Math.max(18, Math.min(28, width * 0.018)))

    readonly property string fontDrum: st.fontDisplay
    readonly property string fontSans: st.fontDisplay
    readonly property string fontMono: st.fontMono
    readonly property string fontIcon: st.fontMono

    // Battery helper (never named "onBattery" to avoid Qt signal-handler clash)
    readonly property bool isOnBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"

    // =========================================================================
    // CONFIG & C++20 BACKEND PATHS (devx-power.json + power_helper)
    // =========================================================================
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string helperBin: homeDir + "/.config/quickshell/scripts/power_helper"
    readonly property string powerCfgPath: homeDir + "/.config/quickshell/devx-power.json"
    readonly property string legacyUiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property var powerProfiles: ["performance", "balanced", "power-saver"]
    readonly property var dayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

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
    // IDLE, SCHEDULE & COFFEE / LID INHIBIT STATE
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
    property bool coffeeBlockScreen: true
    property bool coffeeBlockLock: true
    property bool coffeeBlockLid: true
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

    readonly property string coffeeInhibitWhat: {
        let parts = [];
        if (coffeeBlockScreen || coffeeBlockLock) parts.push("idle");
        if (coffeeBlockLid) {
            parts.push("sleep");
            parts.push("handle-lid-switch");
        }
        return parts.join(":");
    }
    readonly property bool coffeeShouldInhibit: keepAwake && coffeeInhibitWhat !== ""
    readonly property bool coffeeInhibitRunning: coffeeInhibitProc.running || (_externalCoffeeAlive && coffeeShouldInhibit)
    property string _activeInhibitWhat: ""
    property bool _coffeeRestartPending: false
    property bool _coffeeUserDirty: false
    property bool _externalCoffeeAlive: false
    property string _pendingSaveJson: ""

    // =========================================================================
    // UI STATE
    // =========================================================================
    property int centerTab: 0               // 0 = Triggers, 1 = Display, 2 = Timer, 3 = Coffee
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
    property string timerMode: "in"
    property int timerAtH: 23
    property int timerAtM: 30
    property int timerDurationSec: 1800
    property int timerRemainingSec: 1800
    property string timerTargetAction: "lock"
    readonly property real timerProgress: timerDurationSec > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (timerRemainingSec / timerDurationSec))) : 0.0

    // =========================================================================
    // SMART AUTOMATION TRIGGERS
    // =========================================================================
    property string watcherMode: "torrent"
    property string watcherTargetAction: "lock"

    property bool triggerTorrentEnabled: true
    property bool triggerWifiEnabled: false
    property bool triggerProcessEnabled: false
    property bool triggerBatteryEnabled: false
    readonly property bool anyTriggerEnabled: triggerTorrentEnabled || triggerWifiEnabled || triggerProcessEnabled || triggerBatteryEnabled

    property int torrentHoldSec: 60
    property bool torrentWasBusy: false
    property int torrentActiveCount: 0
    property int idleHoldElapsedSec: 0

    property int wifiStopMinutes: 10
    property bool wifiConnected: true
    property string wifiSsid: ""
    property int zeroTrafficElapsedSec: 0

    property var watchedProcesses: ["pacman"]
    property string watchedProcessName: "pacman"
    property var runningProcesses: []
    property int procHoldElapsedSec: 0

    property int batteryThresholdPct: 15

    property real currentRxKBs: 0.0
    property real currentTxKBs: 0.0
    property real prevRxBytes: -1
    property real prevTxBytes: -1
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
    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function pad2(n: real): string {
        let v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    function fmtDur(sec: int): string {
        if (sec <= 0) return "Never";
        if (sec < 60) return sec + "s";
        if (sec < 3600) return Math.round(sec / 60) + "m";
        let h = Math.floor(sec / 3600);
        let m = Math.round((sec % 3600) / 60);
        return m > 0 ? (h + "h " + m + "m") : (h + "h");
    }

    function fmtClock(ms: real): string {
        let d = new Date(ms);
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function fmtLeft(ms: real): string {
        let s = Math.max(0, Math.ceil(ms / 1000));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let r = s % 60;
        return h > 0 ? (h + ":" + pad2(m) + ":" + pad2(r)) : (pad2(m) + ":" + pad2(r));
    }

    function formatDuration(sec: int): string {
        let s = Math.max(0, Math.floor(sec));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let r = s % 60;
        return pad2(h) + ":" + pad2(m) + ":" + pad2(r);
    }

    function formatSpeed(kbs: real): string {
        if (kbs >= 1024) return (kbs / 1024.0).toFixed(1) + " MB/s";
        if (kbs < 1.5) return "0 KB/s";
        return Math.round(kbs) + " KB/s";
    }

    function formatEta(secFromNow: int): string {
        let target = new Date(Date.now() + Math.max(0, secFromNow) * 1000);
        return pad2(target.getHours()) + ":" + pad2(target.getMinutes());
    }

    function actionLabel(id: string): string {
        for (let i = 0; i < automationActions.length; i++) {
            if (automationActions[i].id === id) return automationActions[i].label;
        }
        return id.toUpperCase();
    }

    function isProcessWatched(name: string): bool {
        return Array.isArray(watchedProcesses) && watchedProcesses.indexOf(name) >= 0;
    }

    function isProcessRunning(name: string): bool {
        return Array.isArray(runningProcesses) && runningProcesses.indexOf(name) >= 0;
    }

    function toggleWatchedProcess(name: string): void {
        let list = Array.isArray(watchedProcesses) ? watchedProcesses.slice() : [];
        let idx = list.indexOf(name);
        if (idx >= 0) list.splice(idx, 1);
        else list.push(name);
        watchedProcesses = list;
        watchedProcessName = list.length > 0 ? list[0] : "";
        if (list.length > 0 && !triggerProcessEnabled) triggerProcessEnabled = true;
        else if (list.length === 0) triggerProcessEnabled = false;
        watcherMode = "process";
        procHoldElapsedSec = 0;
        savePowerCfg();
    }

    function resetWatcherCounters(): void {
        idleHoldElapsedSec = 0;
        zeroTrafficElapsedSec = 0;
        procHoldElapsedSec = 0;
        torrentWasBusy = false;
    }

    function toggleTriggerArm(): void {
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

    function powerCmd(id: string): string {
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

    function screenOn(): void {
        if (!screenIsOff) return;
        screenIsOff = false;
        Quickshell.execDetached(["sh", "-c", powerCmd("screenon")]);
    }

    function _startCoffeeInhibitProc(): void {
        if (!coffeeShouldInhibit) return;
        let what = coffeeInhibitWhat;
        _activeInhibitWhat = what;
        coffeeInhibitProc.command = [
            "systemd-inhibit",
            "--what=" + what,
            "--who=DevX-Coffee",
            "--why=DevX Coffee Mode active",
            "--mode=block",
            "sleep", "infinity"
        ];
        coffeeInhibitProc.running = true;
    }

    function syncCoffeeInhibitor(): void {
        if (!coffeeShouldInhibit) {
            _coffeeRestartPending = false;
            _activeInhibitWhat = "";
            if (coffeeInhibitProc.running) coffeeInhibitProc.running = false;
            if (!coffeeCleanupProc.running) coffeeCleanupProc.running = true;
            return;
        }
        let what = coffeeInhibitWhat;
        if (coffeeInhibitProc.running && _activeInhibitWhat === what) {
            _coffeeRestartPending = false;
            return;
        }
        _coffeeRestartPending = true;
        if (coffeeInhibitProc.running) {
            coffeeInhibitProc.running = false;
        } else if (!coffeeCleanupProc.running) {
            coffeeCleanupProc.running = true;
        }
    }

    onCoffeeInhibitWhatChanged: {
        if (keepAwake && coffeeInhibitWhat === "") {
            setKeepAwake(-1);
            flashStatus("Coffee off (no scopes)");
            return;
        }
        if (keepAwake) syncCoffeeInhibitor();
    }

    function setKeepAwake(mins: int): void {
        _coffeeUserDirty = true;
        nowMs = Date.now();
        if (mins < 0) {
            keepAwake = false;
            keepAwakeUntil = 0;
            keepAwakeMins = -1;
            flashStatus("Coffee Mode off");
        } else {
            if (!coffeeBlockScreen && !coffeeBlockLock && !coffeeBlockLid) {
                coffeeBlockScreen = true;
            }
            keepAwake = true;
            if (mins === 0) {
                keepAwakeUntil = 0;
                keepAwakeMins = 0;
                flashStatus("☕ Coffee Mode on (∞)");
            } else {
                keepAwakeUntil = nowMs + mins * 60000;
                keepAwakeMins = mins;
                flashStatus("☕ Coffee " + fmtDur(mins * 60));
            }
        }
        syncCoffeeInhibitor();
        savePowerCfgNow();
    }

    function toggleCoffeeQuick(): void {
        if (keepAwake) setKeepAwake(-1);
        else setKeepAwake(0);
    }

    function startTimerAtTarget(): void {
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
    // PERSISTENCE (devx-power.json via C++20 power_helper)
    // =========================================================================
    readonly property var powerCfgKeys: [
        "idleEnabled", "screenOffSec", "lockSec", "suspendSec", "respectInhibit",
        "adaptiveIdle", "nightFrom", "nightTo", "nightScreenOffSec",
        "keepAwake", "keepAwakeUntil", "keepAwakeMins",
        "coffeeBlockScreen", "coffeeBlockLock", "coffeeBlockLid",
        "confirmSec", "cmdScreenOff", "cmdScreenOn", "cmdLock",
        "wifiStopMinutes", "torrentHoldSec",
        "triggerTorrentEnabled", "triggerWifiEnabled", "triggerProcessEnabled", "triggerBatteryEnabled",
        "watchedProcesses", "batteryThresholdPct"
    ]

    function applyPowerCfg(d: var): void {
        if (!d) return;
        const coffeeKeys = {
            "keepAwake": true, "keepAwakeUntil": true, "keepAwakeMins": true,
            "coffeeBlockScreen": true, "coffeeBlockLock": true, "coffeeBlockLid": true
        };
        for (let i = 0; i < powerCfgKeys.length; i++) {
            let k = powerCfgKeys[i];
            if (_coffeeUserDirty && coffeeKeys[k]) continue;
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
            keepAwakeMins = -1;
        }
        syncCoffeeInhibitor();
    }

    function _writePowerCfgImmediate(): void {
        let obj = {};
        for (let i = 0; i < powerWindow.powerCfgKeys.length; i++) {
            let k = powerWindow.powerCfgKeys[i];
            obj[k] = powerWindow[k];
        }
        powerWindow._pendingSaveJson = JSON.stringify(obj);
        if (saveCfgProc.running) {
            saveCfgTimer.restart();
            return;
        }
        saveCfgProc.stdinEnabled = true;
        saveCfgProc.command = [powerWindow.helperBin, "save-cfg-stdin", powerWindow.powerCfgPath];
        saveCfgProc.running = true;
        saveCfgProc.write(powerWindow._pendingSaveJson);
        saveCfgProc.stdinEnabled = false;
    }

    function savePowerCfg(): void {
        if (!powerCfgLoaded) return;
        saveCfgTimer.restart();
    }

    function savePowerCfgNow(): void {
        if (!powerCfgLoaded) return;
        saveCfgTimer.stop();
        _writePowerCfgImmediate();
    }

    Timer {
        id: saveCfgTimer
        interval: 220
        repeat: false
        onTriggered: powerWindow._writePowerCfgImmediate()
    }

    Process { id: saveCfgProc }

    Process {
        id: coffeeCleanupProc
        command: [powerWindow.helperBin, "coffee-cleanup"]
        onExited: {
            powerWindow._externalCoffeeAlive = false;
            if (powerWindow._coffeeRestartPending && powerWindow.coffeeShouldInhibit) {
                powerWindow._coffeeRestartPending = false;
                powerWindow._startCoffeeInhibitProc();
            }
        }
    }

    Process {
        id: coffeeInhibitProc
        onExited: {
            powerWindow._activeInhibitWhat = "";
            if (powerWindow._coffeeRestartPending && powerWindow.coffeeShouldInhibit) {
                if (!coffeeCleanupProc.running) coffeeCleanupProc.running = true;
            } else if (!powerWindow.coffeeShouldInhibit) {
                if (!coffeeCleanupProc.running) coffeeCleanupProc.running = true;
            }
        }
    }

    Process {
        id: loadCfgProc
        running: true
        command: [powerWindow.helperBin, "load-cfg", powerWindow.powerCfgPath, powerWindow.legacyUiCfgPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try { powerWindow.applyPowerCfg(JSON.parse(text.trim() || "{}")); } catch (e) {}
                powerWindow.powerCfgLoaded = true;
                if (powerWindow._coffeeUserDirty) {
                    powerWindow.savePowerCfgNow();
                }
            }
        }
    }

    Component.onDestruction: {
        saveCfgTimer.stop();
        if (coffeeInhibitProc.running) coffeeInhibitProc.running = false;
        if (!keepAwake) Quickshell.execDetached([helperBin, "coffee-cleanup"]);
        if (statusProc.running) statusProc.running = false;
        if (watcherProbeProc.running) watcherProbeProc.running = false;
    }

    // =========================================================================
    // IDLE MONITORS (ext-idle-notify, respecting individual Coffee policies)
    // =========================================================================
    IdleMonitor {
        enabled: powerWindow.idleEnabled && !(powerWindow.keepAwake && powerWindow.coffeeBlockScreen) && powerWindow.effScreenOff > 0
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
        enabled: powerWindow.idleEnabled && !(powerWindow.keepAwake && powerWindow.coffeeBlockLock) && powerWindow.lockSec > 0
        timeout: Math.max(1, powerWindow.lockSec)
        respectInhibitors: powerWindow.respectInhibit
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["sh", "-c", powerWindow.powerCmd("lock")])
    }

    IdleMonitor {
        enabled: powerWindow.idleEnabled && !(powerWindow.keepAwake && powerWindow.coffeeBlockLid) && powerWindow.suspendSec > 0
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
    // TELEMETRY & SMART WATCHER (C++20 power_helper, 0 Python/pgrep spawns)
    // =========================================================================
    Process {
        id: statusProc
        command: [powerWindow.helperBin, "status"]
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
                    if (data.coffeeInhibitorAlive !== undefined) {
                        powerWindow._externalCoffeeAlive = !!data.coffeeInhibitorAlive;
                        if (powerWindow.powerCfgLoaded) {
                            if (!powerWindow.coffeeShouldInhibit && powerWindow._externalCoffeeAlive) {
                                if (!coffeeCleanupProc.running) coffeeCleanupProc.running = true;
                            } else if (powerWindow.coffeeShouldInhibit && !powerWindow.coffeeInhibitProc.running && !powerWindow._coffeeRestartPending) {
                                powerWindow.syncCoffeeInhibitor();
                            }
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: watcherProbeProc
        command: [powerWindow.helperBin, "probe"]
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
                    let hasDownloaderProc = !!d.hasDownloader;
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

    function updateClock(): void {
        let now = new Date();
        powerWindow.nowMs = now.getTime();
        powerWindow.clockTimeStr = pad2(now.getHours()) + ":" + pad2(now.getMinutes());
        powerWindow.clockDateStr = dayNames[now.getDay()] + ", " + now.getDate() + " " + monthNames[now.getMonth()];
        if (keepAwake && keepAwakeUntil > 0 && nowMs >= keepAwakeUntil) {
            keepAwake = false;
            keepAwakeUntil = 0;
            keepAwakeMins = -1;
            syncCoffeeInhibitor();
            savePowerCfgNow();
            flashStatus("Coffee Mode finished");
        }
    }

    function refreshStatus(): void {
        updateClock();
        if (!statusProc.running) statusProc.running = true;
    }

    function evaluateWatcher(): void {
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
            if (isOnBattery && SystemState.batteryPercent <= batteryThresholdPct) {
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

    function beginGraceCountdown(actionId: string, reason: string): void {
        gracePendingAction = actionId;
        graceReasonText = reason;
        graceRemainingSec = graceDurationSec;
        SystemState.powerMenuOpen = true;
    }

    function cancelGraceCountdown(): void {
        gracePendingAction = "";
        graceReasonText = "";
        graceRemainingSec = 0;
        flashStatus("Automation cancelled");
    }

    // Clock & Coffee expiry timer (0% CPU when closed with no timed Coffee)
    Timer {
        interval: 1000
        running: powerWindow.visible || powerWindow.keepAwakeUntil > 0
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

    function flashStatus(msg: string): void {
        statusFlashText = msg;
        statusFlashTimer.restart();
    }

    // Click Guard countdown timer (50ms precision; NEVER auto-starts from scrolling)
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

    function cancelConfirmation(): void {
        confirmActionId = "";
        confirmRemainingMs = 0;
    }

    function cyclePowerProfile(): void {
        let idx = powerProfiles.indexOf(SystemState.powerProfile);
        let next = powerProfiles[(idx + 1 + powerProfiles.length) % powerProfiles.length];
        SystemState.setPowerProfile(next);
        flashStatus("CPU: " + (next === "power-saver" ? "Eco" : (next === "performance" ? "Turbo" : "Balanced")));
    }

    function toggleHyprEcoMode(): void {
        let next = !hyprEcoMode;
        hyprEcoMode = next;
        Quickshell.execDetached([helperBin, "eco", next ? "1" : "0"]);
        flashStatus(next ? "Hypr Eco enabled" : "Hypr Eco disabled");
    }

    function switchCenterTab(idx: int): void {
        let clamped = Math.max(0, Math.min(3, idx));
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

    function isAutomationAction(id: string): bool {
        for (let i = 0; i < automationActions.length; i++) {
            if (automationActions[i].id === id) return true;
        }
        return false;
    }

    function selectIndex(idx: int): void {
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

    function selectActionById(id: string): void {
        let idx = actions.findIndex(a => a.id === id);
        if (idx >= 0) {
            selectIndex(idx);
            drumInst.moveToIndex(idx);
        }
    }

    function triggerAction(act: var): void {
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

    function executeAction(actionId: string): void {
        if (actionId === "lock" && cmdLock !== "") {
            SystemState.powerMenuOpen = false;
            Quickshell.execDetached(["sh", "-c", cmdLock]);
            return;
        }
        SystemState.runPowerAction(actionId);
    }

    function handleEscape(): void {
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
    // FULLSCREEN DEVX OVERLAY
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
        Keys.onTabPressed: powerWindow.switchCenterTab((powerWindow.centerTab + 1) % 4)
        Keys.onBacktabPressed: powerWindow.switchCenterTab((powerWindow.centerTab + 3) % 4)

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
            } else if (event.key === Qt.Key_4) {
                powerWindow.switchCenterTab(3);
                event.accepted = true;
            } else if (event.key === Qt.Key_C) {
                powerWindow.toggleCoffeeQuick();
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
            layer.enabled: overlayOpacityAnim.running

            Behavior on opacity {
                NumberAnimation {
                    id: overlayOpacityAnim
                    duration: powerWindow.animMs
                    easing.type: Easing.OutCubic
                }
            }

            readonly property int rightPanelW: Math.round(Math.max(480, Math.min(width * 0.46, 820)))

            // 1. Live DevX Frosted Backdrop (compositor blur via Hyprland layerrule)
            Rectangle {
                anchors.fill: parent
                color: powerWindow.cBackdrop

                Behavior on color {
                    enabled: powerWindow.animMs > 0
                    ColorAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: !powerWindow.peekMode
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.alpha(powerWindow.cAccent, powerWindow.isDark ? 0.06 : 0.05) }
                        GradientStop { position: 0.55; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.alpha(powerWindow.cBg, powerWindow.isDark ? 0.32 : 0.14) }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: SystemState.powerMenuOpen = false
                }
            }

            // 2. Top-right DevX telemetry pills: grace / flash / coffee / bat+net / peek / close
            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: powerWindow.safeInset
                spacing: 8
                z: 40

                // Active grace countdown pill
                Rectangle {
                    visible: powerWindow.isGraceActive
                    height: 26
                    width: graceBannerTxt.implicitWidth + 20
                    radius: powerWindow.rad8
                    color: powerWindow.cDanger
                    anchors.verticalCenter: parent.verticalCenter
                    scale: graceMa.pressed ? 0.94 : ((powerWindow.iosAnimOn && graceMa.containsMouse) ? 1.02 : 1.0)
                    Behavior on scale {
                        enabled: powerWindow.iosAnimOn
                        NumberAnimation { duration: graceMa.pressed ? 90 : 220; easing.type: graceMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }

                    Text {
                        id: graceBannerTxt
                        anchors.centerIn: parent
                        text: powerWindow.graceReasonText.toUpperCase() + " → " + powerWindow.gracePendingAction.toUpperCase() + " " + powerWindow.graceRemainingSec + "S · [ESC]"
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: powerWindow.cOnAccent
                    }

                    MouseArea {
                        id: graceMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: powerWindow.cancelGraceCountdown()
                    }
                }

                // Flash status pill
                Rectangle {
                    visible: !powerWindow.isGraceActive && powerWindow.statusFlashText !== "" && !powerWindow.peekMode
                    height: 26
                    width: flashTxt.implicitWidth + 16
                    radius: powerWindow.rad8
                    color: powerWindow.cAccent14
                    border.width: 1
                    border.color: Qt.alpha(powerWindow.cAccent, 0.45)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: flashTxt
                        anchors.centerIn: parent
                        text: powerWindow.statusFlashText
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontMono
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: powerWindow.cAccent
                    }
                }

                // Active Coffee Mode pill (click to open Coffee tab)
                Rectangle {
                    visible: powerWindow.keepAwake && !powerWindow.peekMode
                    height: 26
                    width: coffeePillTxt.implicitWidth + 16
                    radius: powerWindow.rad8
                    color: powerWindow.cWarning16
                    border.width: 1
                    border.color: Qt.alpha(powerWindow.cWarning, 0.55)
                    anchors.verticalCenter: parent.verticalCenter
                    scale: coffeePillMa.pressed ? 0.94 : ((powerWindow.iosAnimOn && coffeePillMa.containsMouse) ? 1.02 : 1.0)
                    Behavior on scale {
                        enabled: powerWindow.iosAnimOn
                        NumberAnimation { duration: coffeePillMa.pressed ? 90 : 220; easing.type: coffeePillMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }

                    Text {
                        id: coffeePillTxt
                        anchors.centerIn: parent
                        text: "☕ AWAKE " + (powerWindow.keepAwakeUntil > 0
                              ? powerWindow.fmtLeft(powerWindow.keepAwakeUntil - powerWindow.nowMs)
                              : "∞")
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: powerWindow.cWarning
                    }

                    MouseArea {
                        id: coffeePillMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: powerWindow.switchCenterTab(3)
                    }
                }

                // Battery & network speed pill
                Rectangle {
                    visible: !powerWindow.peekMode
                    height: 26
                    width: teleTxt.implicitWidth + 16
                    radius: powerWindow.rad8
                    color: powerWindow.cTileBg
                    border.width: 1
                    border.color: powerWindow.cHairline
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: teleTxt
                        anchors.centerIn: parent
                        text: (SystemState.hasBattery
                               ? (SystemState.batteryPercent + "% " + (powerWindow.isOnBattery ? "BAT" : "AC"))
                               : "AC")
                              + " · " + powerWindow.formatSpeed(powerWindow.currentRxKBs)
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: powerWindow.cTextDim
                    }
                }

                // Per-component visual style trigger
                StyleTriggerBtn_UI {
                    visible: !powerWindow.peekMode
                    anchors.verticalCenter: parent.verticalCenter
                    moduleId: "devx-power-console"
                    moduleTitle: "Power Console"
                    btnSize: 26
                }

                // Peek (blur bypass) pill button
                Rectangle {
                    width: 26
                    height: 26
                    radius: powerWindow.rad8
                    color: (powerWindow.peekMode || eyeMa.containsMouse) ? powerWindow.cAccent14 : powerWindow.cTileBg
                    border.width: 1
                    border.color: (powerWindow.peekMode || eyeMa.containsMouse) ? powerWindow.cAccent : powerWindow.cHairline
                    anchors.verticalCenter: parent.verticalCenter
                    scale: eyeMa.pressed ? 0.94 : ((powerWindow.iosAnimOn && eyeMa.containsMouse) ? 1.02 : 1.0)
                    Behavior on scale {
                        enabled: powerWindow.iosAnimOn
                        NumberAnimation { duration: eyeMa.pressed ? 90 : 220; easing.type: eyeMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: powerWindow.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: powerWindow.iosAnimOn; ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "\uDB80\uDE08"
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontIcon
                        font.pixelSize: 13
                        color: (powerWindow.peekMode || eyeMa.containsMouse) ? powerWindow.cAccent : powerWindow.cTextDim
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

                // Close pill button
                Rectangle {
                    width: 26
                    height: 26
                    radius: powerWindow.rad8
                    color: closeMa.containsMouse ? powerWindow.cDanger16 : powerWindow.cTileBg
                    border.width: 1
                    border.color: closeMa.containsMouse ? powerWindow.cDanger : powerWindow.cHairline
                    anchors.verticalCenter: parent.verticalCenter
                    scale: closeMa.pressed ? 0.94 : ((powerWindow.iosAnimOn && closeMa.containsMouse) ? 1.02 : 1.0)
                    Behavior on scale {
                        enabled: powerWindow.iosAnimOn
                        NumberAnimation { duration: closeMa.pressed ? 90 : 220; easing.type: closeMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: powerWindow.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: powerWindow.iosAnimOn; ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        textFormat: Text.PlainText
                        font.family: powerWindow.fontMono
                        font.pixelSize: 16
                        color: closeMa.containsMouse ? powerWindow.cDanger : powerWindow.cTextDim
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

            // 3. Kinetic Vertical Drum (preserved 1-to-1 on the left half)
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
                    enabled: powerWindow.animMs > 0
                    NumberAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
                }
            }

            // 4. Right DevX Automation & Coffee Panel
            PowerAutomationPanel_UI {
                id: autoPanel
                power: powerWindow
                anchors.right: parent.right
                anchors.rightMargin: powerWindow.safeInset
                anchors.verticalCenter: parent.verticalCenter
                width: overlayRoot.rightPanelW
                height: Math.min(implicitHeight, Math.max(380, overlayRoot.height - powerWindow.safeInset * 2 - 72))
                visible: !powerWindow.peekMode || opacity > 0.01
                enabled: !powerWindow.peekMode
                opacity: powerWindow.peekMode ? 0.0 : 1.0
                z: 20

                Behavior on opacity {
                    enabled: powerWindow.animMs > 0
                    NumberAnimation { duration: powerWindow.animMs; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
