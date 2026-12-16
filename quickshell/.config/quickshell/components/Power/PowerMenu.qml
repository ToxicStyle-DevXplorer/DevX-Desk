import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: powerWindow

    readonly property bool isOpen: SystemState.powerMenuOpen

    visible: isOpen || consoleShell.opacity > 0.01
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
    // КОНФИГУРАЦИЯ МОДУЛЯ
    // =========================================================================
    readonly property string statusScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/power_status.py"
    readonly property string fallbackWallPath: Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
    readonly property int confirmTimeoutMs: 3500
    readonly property var powerProfiles: ["performance", "balanced", "power-saver"]

    readonly property var pages: [
        { "id": "power",   "label": "POWER",   "icon": "\uDB81\uDC25" },
        { "id": "timer",   "label": "TIMER",   "icon": "\uDB80\uDD50" },
        { "id": "watcher", "label": "WATCH",   "icon": "\uDB80\uDDA0" },
        { "id": "tuning",  "label": "TUNING",  "icon": "\uDB81\uDC93" }
    ]

    readonly property var actions: [
        {
            "id": "lock",
            "title": "LOCK",
            "hotkey": "L",
            "icon": "\uDB80\uDF3E",
            "tag": "SEC",
            "desc": "Lock session",
            "destructive": false,
            "tint": Theme.accentPrimary
        },
        {
            "id": "suspend",
            "title": "SUSPEND",
            "hotkey": "S",
            "icon": "\uDB81\uDD94",
            "tag": "RAM",
            "desc": "Sleep to RAM",
            "destructive": false,
            "tint": "#38BDF8"
        },
        {
            "id": "logout",
            "title": "LOGOUT",
            "hotkey": "E",
            "icon": "\uDB80\uDF43",
            "tag": "EXIT",
            "desc": "End session",
            "destructive": true,
            "tint": "#FACC15"
        },
        {
            "id": "reboot",
            "title": "REBOOT",
            "hotkey": "R",
            "icon": "\uDB81\uDF09",
            "tag": "SYS",
            "desc": "Restart OS",
            "destructive": true,
            "tint": "#FACC15"
        },
        {
            "id": "uefi",
            "title": "UEFI",
            "hotkey": "B",
            "icon": "\uDB80\uDF5B",
            "tag": "BIOS",
            "desc": "Firmware setup",
            "destructive": true,
            "tint": "#FACC15"
        },
        {
            "id": "poweroff",
            "title": "SHUTDOWN",
            "hotkey": "P",
            "icon": "\uDB81\uDC25",
            "tag": "HALT",
            "desc": "Power off",
            "destructive": true,
            "tint": "#F43F5E"
        }
    ]

    readonly property var automationActions: [
        { "id": "poweroff", "label": "SHUTDOWN", "tint": "#F43F5E" },
        { "id": "suspend",  "label": "SUSPEND",  "tint": "#38BDF8" },
        { "id": "reboot",   "label": "REBOOT",   "tint": "#FACC15" },
        { "id": "lock",     "label": "LOCK",     "tint": Theme.accentPrimary }
    ]

    // =========================================================================
    // ОБЩЕЕ СОСТОЯНИЕ И ТЕЛЕМЕТРИЯ
    // =========================================================================
    property int currentPage: 0
    property int automationTab: 0
    property int currentIndex: 0
    property bool peekMode: false
    property bool requireConfirm: true
    property real corePulseAngle: 0

    property string confirmActionId: ""
    property int confirmRemainingMs: 0
    property string statusFlashText: ""

    property string uptimeLabel: "UP --M"
    property string userHostLabel: (Quickshell.env("USER") || "user") + "@linux"
    property string kernelLabel: "LINUX"
    property bool hyprEcoMode: false
    property string wallBackdropPath: ""

    property string clockTimeStr: ""
    property string clockDateStr: ""

    readonly property var selectedAction: (currentIndex >= 0 && currentIndex < actions.length) ? actions[currentIndex] : actions[0]
    readonly property bool isConfirming: confirmActionId !== ""
    readonly property real confirmProgress: isConfirming ? Math.max(0.0, Math.min(1.0, confirmRemainingMs / confirmTimeoutMs)) : 0.0

    // =========================================================================
    // СОСТОЯНИЕ ТАЙМЕРА ВЫКЛЮЧЕНИЯ / СНА
    // =========================================================================
    property int timerDurationSec: 1800
    property int timerRemainingSec: 1800
    property bool timerRunning: false
    property string timerTargetAction: "poweroff"
    readonly property real timerProgress: timerDurationSec > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (timerRemainingSec / timerDurationSec))) : 0.0

    // =========================================================================
    // СОСТОЯНИЕ УМНЫХ ТРИГГЕРОВ (WATCHER)
    // =========================================================================
    property bool watcherArmed: false
    property string watcherMode: "download"
    property string watcherTargetAction: "poweroff"
    property int rxThresholdKBs: 250
    property int idleHoldRequiredSec: 60
    property int idleHoldElapsedSec: 0
    property string watchedProcessName: "pacman"
    property int batteryThresholdPct: 15

    property real currentRxKBs: 0.0
    property real currentTxKBs: 0.0
    property int prevRxBytes: -1
    property int prevTxBytes: -1
    property real prevNetStampMs: 0
    property string activeDownloadsList: ""
    property bool torrentClientBusy: false
    property bool watchedProcessRunning: false
    property string watcherStatusText: "MONITORING STANDBY"

    property int graceDurationSec: 15
    property int graceRemainingSec: 0
    property string gracePendingAction: ""
    property string graceReasonText: ""
    readonly property bool isGraceActive: gracePendingAction !== ""
    readonly property real graceProgress: (isGraceActive && graceDurationSec > 0)
                                          ? Math.max(0.0, Math.min(1.0, graceRemainingSec / graceDurationSec))
                                          : 0.0

    // =========================================================================
    // СКРИПТЫ ТЕЛЕМЕТРИИ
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
                    if (data.kernel) powerWindow.kernelLabel = "LINUX " + data.kernel;
                    if (data.profile) SystemState.powerProfile = data.profile;
                    if (data.ecoMode !== undefined) powerWindow.hyprEcoMode = !!data.ecoMode;
                    if (data.wallPath !== undefined) powerWindow.wallBackdropPath = data.wallPath;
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
            "procs = []\n" +
            "for name in ['qbittorrent','transmission-daemon','transmission-gtk','deluge','aria2c','curl','wget','pacman','yay','paru','ffmpeg','rsync','steam']:\n" +
            "  r = subprocess.run(['pgrep', '-x', name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "  if r.returncode == 0: procs.append(name)\n" +
            "qbt_busy = False\n" +
            "if 'qbittorrent' in procs:\n" +
            "  try:\n" +
            "    with urllib.request.urlopen('http://127.0.0.1:8080/api/v2/torrents/info?filter=downloading', timeout=0.6) as resp:\n" +
            "      items = json.loads(resp.read().decode())\n" +
            "      qbt_busy = len(items) > 0\n" +
            "  except Exception: pass\n" +
            "if not qbt_busy and ('transmission-daemon' in procs or 'transmission-gtk' in procs):\n" +
            "  try:\n" +
            "    out = subprocess.check_output(['transmission-remote', '-l'], timeout=0.8, stderr=subprocess.DEVNULL).decode()\n" +
            "    for ln in out.splitlines()[1:-1]:\n" +
            "      if 'Downloading' in ln or 'Up & Down' in ln:\n" +
            "        qbt_busy = True; break\n" +
            "  except Exception: pass\n" +
            "print(json.dumps({'rx': rx, 'tx': tx, 'procs': procs, 'torrentBusy': qbt_busy}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim() || "{}");
                    let nowMs = Date.now();
                    if (d.rx !== undefined && d.tx !== undefined) {
                        if (powerWindow.prevRxBytes >= 0 && powerWindow.prevNetStampMs > 0) {
                            let dt = Math.max(0.5, (nowMs - powerWindow.prevNetStampMs) / 1000.0);
                            let dRx = Math.max(0, d.rx - powerWindow.prevRxBytes);
                            let dTx = Math.max(0, d.tx - powerWindow.prevTxBytes);
                            powerWindow.currentRxKBs = (dRx / 1024.0) / dt;
                            powerWindow.currentTxKBs = (dTx / 1024.0) / dt;
                        }
                        powerWindow.prevRxBytes = d.rx;
                        powerWindow.prevTxBytes = d.tx;
                        powerWindow.prevNetStampMs = nowMs;
                    }
                    let plist = d.procs || [];
                    powerWindow.activeDownloadsList = plist.length > 0 ? plist.join(", ").toUpperCase() : "NONE";
                    powerWindow.torrentClientBusy = !!d.torrentBusy;
                    powerWindow.watchedProcessRunning = plist.indexOf(powerWindow.watchedProcessName) >= 0;

                    if (powerWindow.watcherArmed && !powerWindow.isGraceActive) {
                        powerWindow.evaluateWatcher();
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // ЛОГИКА ЧАСОВ, ТАЙМЕРОВ И УМНЫХ ТРИГГЕРОВ
    // =========================================================================
    function formatDuration(sec) {
        let s = Math.max(0, Math.floor(sec));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let r = s % 60;
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        return pad(h) + ":" + pad(m) + ":" + pad(r);
    }

    function formatSpeed(kbs) {
        if (kbs >= 1024) return (kbs / 1024.0).toFixed(1) + " MB/S";
        return Math.round(kbs) + " KB/S";
    }

    function formatEta(secFromNow) {
        let target = new Date(Date.now() + Math.max(0, secFromNow) * 1000);
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        return pad(target.getHours()) + ":" + pad(target.getMinutes());
    }

    function updateClock() {
        let now = new Date();
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        powerWindow.clockTimeStr = pad(now.getHours()) + ":" + pad(now.getMinutes());
        let days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        powerWindow.clockDateStr = days[now.getDay()] + ", " + pad(now.getDate()) + " " + months[now.getMonth()];
    }

    function refreshStatus() {
        updateClock();
        if (!statusProc.running) statusProc.running = true;
    }

    function evaluateWatcher() {
        if (watcherMode === "download") {
            let speedIdle = currentRxKBs < rxThresholdKBs;
            if (speedIdle && !torrentClientBusy) {
                idleHoldElapsedSec += 3;
                watcherStatusText = "IDLE HOLD " + idleHoldElapsedSec + "S / " + idleHoldRequiredSec + "S";
                if (idleHoldElapsedSec >= idleHoldRequiredSec) {
                    watcherArmed = false;
                    idleHoldElapsedSec = 0;
                    beginGraceCountdown(watcherTargetAction, "DOWNLOADS & TORRENTS IDLE");
                }
            } else {
                idleHoldElapsedSec = 0;
                watcherStatusText = torrentClientBusy
                                    ? ("TORRENT ACTIVE · ↓ " + formatSpeed(currentRxKBs))
                                    : ("NET ACTIVE · ↓ " + formatSpeed(currentRxKBs));
            }
        } else if (watcherMode === "process") {
            if (!watchedProcessRunning) {
                idleHoldElapsedSec += 3;
                watcherStatusText = watchedProcessName.toUpperCase() + " EXITED (" + idleHoldElapsedSec + "S)";
                if (idleHoldElapsedSec >= 9) {
                    watcherArmed = false;
                    idleHoldElapsedSec = 0;
                    beginGraceCountdown(watcherTargetAction, watchedProcessName.toUpperCase() + " COMPLETED");
                }
            } else {
                idleHoldElapsedSec = 0;
                watcherStatusText = "WAITING FOR " + watchedProcessName.toUpperCase() + "...";
            }
        } else if (watcherMode === "battery") {
            let discharging = SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging";
            if (discharging && SystemState.batteryPercent <= batteryThresholdPct) {
                watcherArmed = false;
                beginGraceCountdown(watcherTargetAction, "BATTERY <= " + batteryThresholdPct + "%");
            } else {
                watcherStatusText = SystemState.hasBattery
                                    ? ("BAT " + SystemState.batteryPercent + "% (GUARD <= " + batteryThresholdPct + "%)")
                                    : "NO BATTERY DETECTED";
            }
        }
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
        flashStatus("AUTO-ACTION CANCELLED");
    }

    Timer {
        interval: 40
        running: powerWindow.visible
        repeat: true
        onTriggered: {
            let step = (powerWindow.isConfirming || powerWindow.isGraceActive) ? 0.16 : 0.045;
            powerWindow.corePulseAngle = (powerWindow.corePulseAngle + step) % (Math.PI * 2);
            powerHeaderInst.powerLogoCanvas.requestPaint();
        }
    }

    Timer {
        id: clockRefreshTimer
        interval: 10000
        running: powerWindow.visible
        repeat: true
        onTriggered: powerWindow.refreshStatus()
    }

    Timer {
        id: shutdownTicker
        interval: 1000
        running: powerWindow.timerRunning
        repeat: true
        onTriggered: {
            if (powerWindow.timerRemainingSec > 1) {
                powerWindow.timerRemainingSec -= 1;
            } else {
                powerWindow.timerRunning = false;
                powerWindow.timerRemainingSec = 0;
                powerWindow.beginGraceCountdown(powerWindow.timerTargetAction, "SCHEDULED TIMER FINISHED");
            }
        }
    }

    Timer {
        id: watcherProbeTimer
        interval: 3000
        running: powerWindow.watcherArmed || (powerWindow.visible && powerWindow.automationTab === 1)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!watcherProbeProc.running) watcherProbeProc.running = true;
        }
    }

    Timer {
        id: graceTicker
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
        interval: 2200
        onTriggered: powerWindow.statusFlashText = ""
    }

    function flashStatus(msg) {
        statusFlashText = msg;
        statusFlashTimer.restart();
    }

    Timer {
        id: confirmTicker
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
        flashStatus("PROFILE // " + next.toUpperCase());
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
            flashStatus("HYPR ECO // ENABLED");
        } else {
            Quickshell.execDetached([
                "sh", "-c",
                "mkdir -p \"$HOME/.cache\" && echo 0 > \"$HOME/.cache/devx-on-battery\"; " +
                "hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; " +
                "hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"
            ]);
            flashStatus("HYPR ECO // DISABLED");
        }
    }

    function goToPage(idx) {
        let clamped = Math.max(0, Math.min(pages.length - 1, idx));
        currentPage = clamped;
        if (clamped === 1) automationTab = 0;
        else if (clamped === 2) automationTab = 1;
    }

    function selectIndex(idx) {
        if (idx < 0 || idx >= actions.length) return;
        if (currentIndex !== idx) {
            currentIndex = idx;
            if (confirmActionId !== "" && confirmActionId !== actions[idx].id) {
                cancelConfirmation();
            }
        }
    }

    function triggerAction(act) {
        if (!act) return;
        let idx = actions.findIndex(a => a.id === act.id);
        if (idx >= 0) currentIndex = idx;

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

    function triggerActionByHotkey(id) {
        let idx = actions.findIndex(a => a.id === id);
        if (idx >= 0) {
            goToPage(0);
            triggerAction(actions[idx]);
        }
    }

    function executeAction(actionId) {
        SystemState.runPowerAction(actionId);
    }

    function handleEscape() {
        if (isGraceActive) {
            cancelGraceCountdown();
        } else if (confirmActionId !== "") {
            cancelConfirmation();
        } else {
            SystemState.powerMenuOpen = false;
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            cancelConfirmation();
            statusFlashText = "";
            peekMode = false;
            refreshStatus();
            keyScope.forceActiveFocus();
            powerHeaderInst.powerLogoCanvas.requestPaint();
        } else {
            cancelConfirmation();
            peekMode = false;
        }
    }

    // =========================================================================
    // ЗАТЕМНЕНИЕ ФОНА
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: powerWindow.peekMode ? "#14030508" : "#B4030508"
        opacity: consoleShell.opacity
        Behavior on color { ColorAnimation { duration: 150 } }

        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.powerMenuOpen = false
        }
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: powerWindow.isOpen

        Keys.onEscapePressed: powerWindow.handleEscape()
        Keys.onReturnPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onEnterPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onLeftPressed: {
            if (powerWindow.currentIndex % 2 === 1) powerWindow.selectIndex(powerWindow.currentIndex - 1);
        }
        Keys.onRightPressed: {
            if (powerWindow.currentIndex % 2 === 0 && powerWindow.currentIndex + 1 < powerWindow.actions.length)
                powerWindow.selectIndex(powerWindow.currentIndex + 1);
        }
        Keys.onUpPressed: {
            if (powerWindow.currentIndex >= 2) powerWindow.selectIndex(powerWindow.currentIndex - 2);
        }
        Keys.onDownPressed: {
            if (powerWindow.currentIndex + 2 < powerWindow.actions.length) powerWindow.selectIndex(powerWindow.currentIndex + 2);
        }
        Keys.onTabPressed: powerWindow.selectIndex((powerWindow.currentIndex + 1) % powerWindow.actions.length)
        Keys.onBacktabPressed: powerWindow.automationTab = (powerWindow.automationTab + 1) % 2

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                powerWindow.peekMode = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                powerWindow.goToPage(0); event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                powerWindow.goToPage(1); event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                powerWindow.goToPage(2); event.accepted = true;
            } else if (event.key === Qt.Key_4) {
                powerWindow.goToPage(3); event.accepted = true;
            } else if (event.key === Qt.Key_BracketLeft) {
                powerWindow.automationTab = 0; event.accepted = true;
            } else if (event.key === Qt.Key_BracketRight) {
                powerWindow.automationTab = 1; event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                powerWindow.triggerActionByHotkey("lock"); event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                powerWindow.triggerActionByHotkey("suspend"); event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                powerWindow.triggerActionByHotkey("logout"); event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                powerWindow.triggerActionByHotkey("reboot"); event.accepted = true;
            } else if (event.key === Qt.Key_B) {
                powerWindow.triggerActionByHotkey("uefi"); event.accepted = true;
            } else if (event.key === Qt.Key_P || event.key === Qt.Key_X || event.key === Qt.Key_Delete) {
                powerWindow.triggerActionByHotkey("poweroff"); event.accepted = true;
            }
        }

        Keys.onReleased: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                powerWindow.peekMode = false;
                event.accepted = true;
            }
        }

        // =====================================================================
        // ГЛАВНЫЙ КОРПУС: DEVX-POWER MINIMALIST CONSOLE
        // =====================================================================
        Rectangle {
            id: consoleShell
            readonly property real designW: 960
            readonly property real designH: 446
            readonly property real fitScale: Math.max(0.45, Math.min((parent.width - 32) / designW, (parent.height - 32) / designH, 1.0))
            anchors.centerIn: parent
            width: designW
            height: designH
            radius: 24
            color: Theme.bgBase
            border.width: (powerWindow.isConfirming || powerWindow.isGraceActive) ? 1.5 : 1
            border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderActive
            antialiasing: true

            opacity: powerWindow.isOpen ? (powerWindow.peekMode ? 0.14 : 1.0) : 0.0
            scale: (powerWindow.isOpen ? (powerWindow.peekMode ? 0.97 : 1.0) : 0.95) * fitScale
            transformOrigin: Item.Center

            Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 23
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // =============================================================
                // ВЕРХНЯЯ ШИНА
                // =============================================================
                PowerHeader {
                    id: powerHeaderInst
                    power: powerWindow 
                }

                // =============================================================
                // ТРЁХКРЫЛАЯ МИНИМАЛИСТИЧНАЯ КОНСОЛЬ
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // =========================================================
                    // ЛЕВОЕ КРЫЛО (296px): SESSION & POWER KEYCAPS (2x3)
                    // =========================================================
                    PowerActionsWing { power: powerWindow }

                    // =========================================================
                    // ЦЕНТРАЛЬНОЕ КРЫЛО (364px): AUTOMATION (TIMER / WATCHER)
                    // =========================================================
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 330
                        Layout.preferredWidth: 364
                        Layout.fillHeight: true
                        radius: 18
                        color: Theme.bgCard
                        border.width: 1
                        border.color: (powerWindow.timerRunning || powerWindow.watcherArmed) ? Theme.accentPrimary : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            // Шапка центрального крыла: переключатель TIMER / WATCHER
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: 6

                                Text {
                                    text: "AUTOMATION"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Theme.textSecondary
                                }

                                Item { Layout.fillWidth: true }

                                LiquidPillTrack {
                                    Layout.preferredHeight: 22
                                    Layout.preferredWidth: implicitWidth
                                    equalWidth: false
                                    showTrackBorder: true
                                    showSlotBorders: false
                                    trackRadius: 11
                                    padding: 3
                                    spacing: 2
                                    fontSize: 8
                                    defaultTint: Theme.accentPrimary
                                    currentId: powerWindow.automationTab === 0 ? "timer" : "watcher"
                                    items: [
                                        { "id": "timer",   "label": "TIMER",   "tint": Theme.accentPrimary, "activeDot": powerWindow.timerRunning },
                                        { "id": "watcher", "label": "WATCHER", "tint": Theme.accentPrimary, "activeDot": powerWindow.watcherArmed }
                                    ]
                                    onSelected: (itemId) => powerWindow.automationTab = (itemId === "watcher" ? 1 : 0)
                                }
                            }

                            // -------------------------------------------------
                            // РЕЖИМ A: ТАЙМЕР (TIMER)
                            // -------------------------------------------------
                            PowerTimerView { power: powerWindow }

                            // -------------------------------------------------
                            // РЕЖИМ B: УМНЫЕ ТРИГГЕРЫ (WATCHER)
                            // -------------------------------------------------
                            PowerWatcherView { power: powerWindow }
                        }
                    }

                    // =========================================================
                    // ПРАВОЕ КРЫЛО (256px): TUNING & TELEMETRY
                    // =========================================================
                    PowerTelemetryWing { power: powerWindow }
                }
            }
        }
    }
}
