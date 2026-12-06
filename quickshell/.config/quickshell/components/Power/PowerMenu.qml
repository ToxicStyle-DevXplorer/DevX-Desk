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
    property string userHostLabel: "noname@NonameArch"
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
            powerLogoCanvas.requestPaint();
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
            powerLogoCanvas.requestPaint();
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
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, 960)
            height: 446
            radius: 24
            color: Theme.bgBase
            border.width: (powerWindow.isConfirming || powerWindow.isGraceActive) ? 1.5 : 1
            border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderActive
            antialiasing: true

            opacity: powerWindow.isOpen ? (powerWindow.peekMode ? 0.14 : 1.0) : 0.0
            scale: powerWindow.isOpen ? (powerWindow.peekMode ? 0.97 : 1.0) : 0.95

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
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 42
                    Layout.maximumHeight: 42
                    radius: 14
                    color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? Qt.rgba(0.96, 0.25, 0.37, 0.14) : Theme.bgCard
                    border.width: 1
                    border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 7
                        spacing: 10

                        Item {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30

                            Canvas {
                                id: powerLogoCanvas
                                anchors.fill: parent
                                antialiasing: true

                                onPaint: {
                                    let w = width;
                                    let h = height;
                                    if (w <= 4 || h <= 4) return;
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, w, h);

                                    let cx = w * 0.5;
                                    let cy = h * 0.5;
                                    let isAlert = powerWindow.isConfirming || powerWindow.isGraceActive;
                                    let col = isAlert ? "#F43F5E" : Theme.accentPrimary;
                                    let ang = powerWindow.corePulseAngle;

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 11.5, 0, Math.PI * 2);
                                    ctx.lineWidth = 1.1;
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.12)";
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 11.5, ang, ang + Math.PI * 1.15);
                                    ctx.lineWidth = 1.8;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = col;
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 5.2, -Math.PI * 0.28, Math.PI * 1.28);
                                    ctx.lineWidth = 1.6;
                                    ctx.strokeStyle = isAlert ? "#F43F5E" : "rgba(255, 255, 255, 0.85)";
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.moveTo(cx, cy - 6.8);
                                    ctx.lineTo(cx, cy - 1.5);
                                    ctx.lineWidth = 1.6;
                                    ctx.strokeStyle = col;
                                    ctx.stroke();
                                }
                            }
                        }

                        Text {
                            text: "DevX-Power"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.bold: true
                            font.letterSpacing: 0.6
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            Layout.preferredWidth: hostBadge.implicitWidth + 18
                            Layout.preferredHeight: 22
                            radius: 7
                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.12)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.4)

                            Text {
                                id: hostBadge
                                anchors.centerIn: parent
                                text: powerWindow.userHostLabel
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 14
                            color: Theme.borderDefault
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: powerWindow.isGraceActive
                                  ? (powerWindow.graceReasonText + " → " + powerWindow.gracePendingAction.toUpperCase() + " IN " + powerWindow.graceRemainingSec + "S")
                                  : (powerWindow.isConfirming
                                     ? ("CONFIRM " + powerWindow.selectedAction.title + "? (" + (powerWindow.confirmRemainingMs / 1000).toFixed(1) + "S)")
                                     : (powerWindow.statusFlashText !== ""
                                        ? powerWindow.statusFlashText
                                        : (powerWindow.clockTimeStr + " · " + powerWindow.clockDateStr + " · " + powerWindow.uptimeLabel)))
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: powerWindow.isGraceActive || powerWindow.isConfirming || powerWindow.statusFlashText !== ""
                            color: (powerWindow.isConfirming || powerWindow.isGraceActive)
                                   ? "#F43F5E"
                                   : (powerWindow.statusFlashText !== "" ? Theme.accentPrimary : Theme.textSecondary)
                        }

                        Rectangle {
                            visible: powerWindow.isGraceActive || powerWindow.isConfirming
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: escTxt.implicitWidth + 16
                            radius: 13
                            color: "#F43F5E"

                            Text {
                                id: escTxt
                                anchors.centerIn: parent
                                text: "CANCEL [ESC]"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: "#090D16"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: powerWindow.handleEscape()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: peekMouse.containsMouse ? Theme.bgElevated : "transparent"
                            border.width: 1
                            border.color: peekMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                            Text {
                                anchors.centerIn: parent
                                text: "󰈈"
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: peekMouse.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                id: peekMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: powerWindow.peekMode = true
                                onReleased: powerWindow.peekMode = false
                                onCanceled: powerWindow.peekMode = false
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: closeBtnMouse.containsMouse ? Theme.bgElevated : "transparent"
                            border.width: 1
                            border.color: closeBtnMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: closeBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.powerMenuOpen = false
                            }
                        }
                    }

                    Rectangle {
                        visible: powerWindow.isConfirming || powerWindow.isGraceActive
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        height: 2
                        radius: 1
                        color: "transparent"

                        Rectangle {
                            width: parent.width * (powerWindow.isGraceActive ? powerWindow.graceProgress : powerWindow.confirmProgress)
                            height: parent.height
                            radius: 1
                            color: "#F43F5E"
                        }
                    }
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
                    Rectangle {
                        Layout.preferredWidth: 296
                        Layout.minimumWidth: 280
                        Layout.fillHeight: true
                        radius: 18
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 9

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Text {
                                    text: "SESSION CONTROL"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Theme.textSecondary
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: powerWindow.requireConfirm ? "SAFE 3.5S" : "INSTANT"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: powerWindow.requireConfirm ? Theme.accentPrimary : "#FACC15"
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                columns: 2
                                rowSpacing: 7
                                columnSpacing: 7

                                Repeater {
                                    model: powerWindow.actions

                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index

                                        readonly property bool isSelected: powerWindow.currentIndex === index
                                        readonly property bool isCardConfirming: powerWindow.confirmActionId === modelData.id

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 13
                                        color: isCardConfirming
                                               ? Qt.rgba(0.96, 0.25, 0.37, 0.16)
                                               : (isSelected ? Qt.rgba(1, 1, 1, 0.04) : Theme.bgElevated)
                                        border.width: 1
                                        border.color: isCardConfirming
                                                      ? "#F43F5E"
                                                      : (isSelected ? modelData.tint : (cardMouse.containsMouse ? Theme.borderActive : Theme.borderDefault))

                                        scale: cardMouse.pressed ? 0.95 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on border.color { ColorAnimation { duration: 160 } }
                                        Behavior on color { ColorAnimation { duration: 160 } }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false

                                                Text {
                                                    text: modelData.icon
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 16
                                                    color: isCardConfirming ? "#F43F5E" : (isSelected ? modelData.tint : Theme.textPrimary)
                                                    Behavior on color { ColorAnimation { duration: 160 } }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredWidth: hkTxt.implicitWidth + 8
                                                    Layout.preferredHeight: 16
                                                    radius: 5
                                                    color: isSelected ? modelData.tint : Theme.bgCard
                                                    border.width: 1
                                                    border.color: isSelected ? modelData.tint : Theme.borderDefault
                                                    Behavior on color { ColorAnimation { duration: 160 } }
                                                    Behavior on border.color { ColorAnimation { duration: 160 } }

                                                    Text {
                                                        id: hkTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.hotkey
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 8
                                                        font.bold: true
                                                        color: isSelected ? "#090D16" : Theme.textSecondary
                                                        Behavior on color { ColorAnimation { duration: 160 } }
                                                    }
                                                }
                                            }

                                            Item { Layout.fillHeight: true }

                                            Text {
                                                Layout.fillWidth: true
                                                text: isCardConfirming ? "CONFIRM?" : modelData.title
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: isCardConfirming ? "#F43F5E" : Theme.textPrimary
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.desc
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                color: isCardConfirming ? "#F43F5E" : Theme.textSecondary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: cardMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: powerWindow.triggerAction(modelData)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                readonly property bool confirmingCurrent: powerWindow.isConfirming && powerWindow.confirmActionId === powerWindow.selectedAction.id
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 34
                                Layout.maximumHeight: 34
                                radius: 11
                                color: confirmingCurrent ? "#F43F5E" : powerWindow.selectedAction.tint
                                scale: execMouse.pressed ? 0.96 : 1.0
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                Behavior on color { ColorAnimation { duration: 200 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.confirmingCurrent
                                          ? ("CONFIRM " + powerWindow.selectedAction.title + " [↵]")
                                          : ("EXECUTE " + powerWindow.selectedAction.title + " [↵]")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#090D16"
                                }

                                MouseArea {
                                    id: execMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: powerWindow.triggerAction(powerWindow.selectedAction)
                                }
                            }
                        }
                    }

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
                            ColumnLayout {
                                visible: powerWindow.automationTab === 0
                                opacity: visible ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 7

                                LiquidPillTrack {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 26
                                    Layout.maximumHeight: 26
                                    equalWidth: true
                                    showTrackBorder: false
                                    showSlotBorders: true
                                    trackRadius: 7
                                    padding: 0
                                    spacing: 4
                                    fontSize: 8
                                    defaultTint: Theme.accentPrimary
                                    currentId: powerWindow.timerTargetAction
                                    items: powerWindow.automationActions
                                    onSelected: (itemId) => powerWindow.timerTargetAction = itemId
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 13
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: powerWindow.timerRunning ? Theme.accentPrimary : Theme.borderDefault
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 24
                                        spacing: 5

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: powerWindow.timerRunning
                                                  ? ("RUNNING · " + powerWindow.timerTargetAction.toUpperCase() + " AT " + powerWindow.formatEta(powerWindow.timerRemainingSec))
                                                  : ("READY · " + powerWindow.timerTargetAction.toUpperCase() + " AT " + powerWindow.formatEta(powerWindow.timerRemainingSec))
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: powerWindow.timerRunning ? Theme.accentPrimary : Theme.textSecondary
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: powerWindow.formatDuration(powerWindow.timerRemainingSec)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 34
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 4
                                            radius: 2
                                            color: Theme.bgCard

                                            Rectangle {
                                                width: parent.width * powerWindow.timerProgress
                                                height: parent.height
                                                radius: 2
                                                color: Theme.accentPrimary
                                                Behavior on width { NumberAnimation { duration: 240 } }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.preferredHeight: 22
                                            Layout.maximumHeight: 22
                                            spacing: 5

                                            Repeater {
                                                model: [
                                                    { "label": "-5M", "delta": -300 },
                                                    { "label": "-1M", "delta": -60 },
                                                    { "label": "+1M", "delta": 60 },
                                                    { "label": "+5M", "delta": 300 }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: stepMouse.containsMouse ? Theme.bgCard : Theme.bgBase
                                                    border.width: 1
                                                    border.color: stepMouse.containsMouse ? Theme.borderActive : Theme.borderDefault
                                                    scale: stepMouse.pressed ? 0.93 : 1.0
                                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                                                    Behavior on color { ColorAnimation { duration: 140 } }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 8
                                                        font.bold: true
                                                        color: Theme.textPrimary
                                                    }

                                                    MouseArea {
                                                        id: stepMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            let next = Math.max(60, powerWindow.timerRemainingSec + modelData.delta);
                                                            powerWindow.timerRemainingSec = next;
                                                            if (!powerWindow.timerRunning) powerWindow.timerDurationSec = next;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                LiquidPillTrack {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 24
                                    Layout.maximumHeight: 24
                                    equalWidth: true
                                    showTrackBorder: false
                                    showSlotBorders: true
                                    trackRadius: 6
                                    padding: 0
                                    spacing: 4
                                    fontSize: 8
                                    defaultTint: Theme.accentPrimary
                                    currentId: !powerWindow.timerRunning ? String(powerWindow.timerDurationSec) : ""
                                    items: [
                                        { "id": "900",   "label": "15M", "tint": Theme.accentPrimary },
                                        { "id": "1800",  "label": "30M", "tint": Theme.accentPrimary },
                                        { "id": "2700",  "label": "45M", "tint": Theme.accentPrimary },
                                        { "id": "3600",  "label": "1H",  "tint": Theme.accentPrimary },
                                        { "id": "7200",  "label": "2H",  "tint": Theme.accentPrimary },
                                        { "id": "10800", "label": "3H",  "tint": Theme.accentPrimary }
                                    ]
                                    onSelected: (itemId) => {
                                        let sec = parseInt(itemId);
                                        powerWindow.timerRunning = false;
                                        powerWindow.timerDurationSec = sec;
                                        powerWindow.timerRemainingSec = sec;
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 34
                                    Layout.maximumHeight: 34
                                    spacing: 6

                                    Rectangle {
                                        Layout.preferredWidth: 74
                                        Layout.fillHeight: true
                                        radius: 10
                                        color: resetMouse.containsMouse ? Theme.bgElevated : Theme.bgBase
                                        border.width: 1
                                        border.color: resetMouse.containsMouse ? Theme.borderActive : Theme.borderDefault
                                        scale: resetMouse.pressed ? 0.95 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "RESET"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: resetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                powerWindow.timerRunning = false;
                                                powerWindow.timerRemainingSec = powerWindow.timerDurationSec;
                                                powerWindow.flashStatus("TIMER RESET");
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 10
                                        color: powerWindow.timerRunning ? "#FACC15" : Theme.accentPrimary
                                        scale: startTmrMouse.pressed ? 0.96 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 200 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: powerWindow.timerRunning ? "PAUSE TIMER" : "START TIMER"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: "#090D16"
                                        }

                                        MouseArea {
                                            id: startTmrMouse
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (powerWindow.timerRemainingSec <= 0)
                                                    powerWindow.timerRemainingSec = powerWindow.timerDurationSec;
                                                powerWindow.timerRunning = !powerWindow.timerRunning;
                                                powerWindow.flashStatus(powerWindow.timerRunning ? "TIMER ARMED" : "TIMER PAUSED");
                                            }
                                        }
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // РЕЖИМ B: УМНЫЕ ТРИГГЕРЫ (WATCHER)
                            // -------------------------------------------------
                            ColumnLayout {
                                visible: powerWindow.automationTab === 1
                                opacity: visible ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 7

                                LiquidPillTrack {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 26
                                    Layout.maximumHeight: 26
                                    equalWidth: true
                                    showTrackBorder: false
                                    showSlotBorders: true
                                    trackRadius: 7
                                    padding: 0
                                    spacing: 4
                                    fontSize: 8
                                    defaultTint: Theme.accentPrimary
                                    currentId: powerWindow.watcherTargetAction
                                    items: powerWindow.automationActions
                                    onSelected: (itemId) => powerWindow.watcherTargetAction = itemId
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 54
                                    Layout.maximumHeight: 54
                                    radius: 11
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: powerWindow.watcherArmed ? "#38BDF8" : Theme.borderDefault
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: "↓" + powerWindow.formatSpeed(powerWindow.currentRxKBs) + "  ↑" + powerWindow.formatSpeed(powerWindow.currentTxKBs)
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: "#38BDF8"
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: powerWindow.torrentClientBusy ? "TORRENT BUSY" : "TORRENT IDLE"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: powerWindow.torrentClientBusy ? "#FACC15" : "#22C55E"
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: powerWindow.watcherArmed
                                                  ? powerWindow.watcherStatusText
                                                  : ("PROCS: " + (powerWindow.activeDownloadsList !== "" ? powerWindow.activeDownloadsList : "NONE"))
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: powerWindow.watcherArmed
                                            color: powerWindow.watcherArmed ? Theme.accentPrimary : Theme.textSecondary
                                        }
                                    }
                                }

                                Rectangle {
                                    readonly property bool sel: powerWindow.watcherMode === "download"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 11
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: sel ? "#38BDF8" : Theme.borderDefault
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: "DOWNLOADS & TORRENTS IDLE"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: powerWindow.watcherMode === "download" ? "#38BDF8" : Theme.textPrimary
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: powerWindow.idleHoldRequiredSec + "S HOLD"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                color: Theme.textSecondary
                                            }
                                        }

                                        LiquidPillTrack {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.preferredHeight: 22
                                            Layout.maximumHeight: 22
                                            equalWidth: true
                                            showTrackBorder: false
                                            showSlotBorders: true
                                            trackRadius: 7
                                            padding: 0
                                            spacing: 4
                                            fontSize: 8
                                            defaultTint: "#38BDF8"
                                            currentId: String(powerWindow.rxThresholdKBs)
                                            items: [
                                                { "id": "100",  "label": "100K", "tint": "#38BDF8" },
                                                { "id": "250",  "label": "250K", "tint": "#38BDF8" },
                                                { "id": "500",  "label": "500K", "tint": "#38BDF8" },
                                                { "id": "1024", "label": "1M/s", "tint": "#38BDF8" }
                                            ]
                                            onSelected: (itemId) => {
                                                powerWindow.watcherMode = "download";
                                                powerWindow.rxThresholdKBs = parseInt(itemId);
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: powerWindow.watcherMode = "download"
                                    }
                                }

                                Rectangle {
                                    readonly property bool sel: powerWindow.watcherMode === "process"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 11
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: sel ? "#FACC15" : Theme.borderDefault
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 4

                                        Text {
                                            text: "ON PROCESS EXIT"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: powerWindow.watcherMode === "process" ? "#FACC15" : Theme.textPrimary
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }

                                        LiquidPillTrack {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.preferredHeight: 22
                                            Layout.maximumHeight: 22
                                            equalWidth: true
                                            showTrackBorder: false
                                            showSlotBorders: true
                                            trackRadius: 7
                                            padding: 0
                                            spacing: 4
                                            fontSize: 7
                                            defaultTint: "#FACC15"
                                            currentId: powerWindow.watchedProcessName
                                            items: [
                                                { "id": "pacman", "label": "PACMAN", "tint": "#FACC15" },
                                                { "id": "yay",    "label": "YAY",    "tint": "#FACC15" },
                                                { "id": "ffmpeg", "label": "FFMPEG", "tint": "#FACC15" },
                                                { "id": "steam",  "label": "STEAM",  "tint": "#FACC15" },
                                                { "id": "rsync",  "label": "RSYNC",  "tint": "#FACC15" }
                                            ]
                                            onSelected: (itemId) => {
                                                powerWindow.watcherMode = "process";
                                                powerWindow.watchedProcessName = itemId;
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: powerWindow.watcherMode = "process"
                                    }
                                }

                                Rectangle {
                                    readonly property bool sel: powerWindow.watcherMode === "battery"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 36
                                    Layout.maximumHeight: 36
                                    radius: 11
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: sel ? "#22C55E" : Theme.borderDefault
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            text: "BATTERY <="
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: powerWindow.watcherMode === "battery" ? "#22C55E" : Theme.textPrimary
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }

                                        Item { Layout.fillWidth: true }

                                        LiquidPillTrack {
                                            Layout.preferredWidth: 116
                                            Layout.preferredHeight: 22
                                            equalWidth: true
                                            showTrackBorder: false
                                            showSlotBorders: true
                                            trackRadius: 7
                                            padding: 0
                                            spacing: 3
                                            fontSize: 8
                                            defaultTint: "#22C55E"
                                            currentId: String(powerWindow.batteryThresholdPct)
                                            items: [
                                                { "id": "10", "label": "10%", "tint": "#22C55E" },
                                                { "id": "15", "label": "15%", "tint": "#22C55E" },
                                                { "id": "20", "label": "20%", "tint": "#22C55E" }
                                            ]
                                            onSelected: (itemId) => {
                                                powerWindow.watcherMode = "battery";
                                                powerWindow.batteryThresholdPct = parseInt(itemId);
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: powerWindow.watcherMode = "battery"
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 34
                                    Layout.maximumHeight: 34
                                    radius: 10
                                    color: powerWindow.watcherArmed ? "#F43F5E" : Theme.accentPrimary
                                    scale: armMouse.pressed ? 0.96 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                    Behavior on color { ColorAnimation { duration: 200 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: powerWindow.watcherArmed ? "DISARM WATCHER" : ("ARM WATCHER → " + powerWindow.watcherTargetAction.toUpperCase())
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "#090D16"
                                    }

                                    MouseArea {
                                        id: armMouse
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            powerWindow.idleHoldElapsedSec = 0;
                                            powerWindow.watcherArmed = !powerWindow.watcherArmed;
                                            powerWindow.flashStatus(powerWindow.watcherArmed ? "WATCHER ARMED" : "WATCHER DISARMED");
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ПРАВОЕ КРЫЛО (256px): TUNING & TELEMETRY
                    // =========================================================
                    ColumnLayout {
                        Layout.preferredWidth: 256
                        Layout.minimumWidth: 244
                        Layout.fillHeight: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: 92
                            Layout.maximumHeight: 92
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            readonly property bool onBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "POWER STATE"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        color: Theme.textSecondary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: SystemState.hasBattery ? (SystemState.batteryPercent + "%") : "AC"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                        font.bold: true
                                        color: parent.parent.parent.onBattery ? "#FACC15" : "#22C55E"
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 5
                                    radius: 2.5
                                    color: Theme.bgElevated

                                    Rectangle {
                                        width: Math.max(5, parent.width * Math.min(1.0, Math.max(0.0, (SystemState.hasBattery ? SystemState.batteryPercent : 100) / 100.0)))
                                        height: parent.height
                                        radius: 2.5
                                        color: parent.parent.parent.onBattery ? "#FACC15" : "#22C55E"
                                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: SystemState.hasBattery ? SystemState.batteryStatus.toUpperCase() : "EXTERNAL POWER"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: powerWindow.kernelLabel
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.accentPrimary
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 7

                                Text {
                                    text: "SYSTEM TUNING"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Theme.textSecondary
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 2
                                    rowSpacing: 6
                                    columnSpacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 11
                                        color: profToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                                        border.width: 1
                                        border.color: SystemState.powerProfile === "performance" ? Theme.accentPrimary : Theme.borderDefault
                                        scale: profToggleMouse.pressed ? 0.94 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            spacing: 3
                                            Text {
                                                text: "PROFILE"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 7
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                            Text {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: SystemState.powerProfile === "power-saver" ? "LOW" : SystemState.powerProfile.toUpperCase()
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: SystemState.powerProfile === "performance"
                                                       ? Theme.accentPrimary
                                                       : (SystemState.powerProfile === "power-saver" ? "#22C55E" : Theme.textPrimary)
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        MouseArea {
                                            id: profToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: powerWindow.cyclePowerProfile()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 11
                                        color: ecoToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                                        border.width: 1
                                        border.color: powerWindow.hyprEcoMode ? "#22C55E" : Theme.borderDefault
                                        scale: ecoToggleMouse.pressed ? 0.94 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            spacing: 3
                                            Text {
                                                text: "HYPR ECO"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 7
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                            Text {
                                                text: powerWindow.hyprEcoMode ? "ON" : "OFF"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: powerWindow.hyprEcoMode ? "#22C55E" : Theme.textPrimary
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        MouseArea {
                                            id: ecoToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: powerWindow.toggleHyprEcoMode()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 11
                                        color: guardToggleMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                                        border.width: 1
                                        border.color: !powerWindow.requireConfirm ? "#FACC15" : Theme.borderDefault
                                        scale: guardToggleMouse.pressed ? 0.94 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            spacing: 3
                                            Text {
                                                text: "GUARD"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 7
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                            Text {
                                                text: powerWindow.requireConfirm ? "3.5S" : "INSTANT"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: powerWindow.requireConfirm ? Theme.textPrimary : "#FACC15"
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        MouseArea {
                                            id: guardToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                powerWindow.requireConfirm = !powerWindow.requireConfirm;
                                                powerWindow.cancelConfirmation();
                                                powerWindow.flashStatus(powerWindow.requireConfirm ? "GUARD // 3.5S" : "GUARD // INSTANT");
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 11
                                        color: lockSuspMouse.containsMouse ? Theme.bgBase : Theme.bgElevated
                                        border.width: 1
                                        border.color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.borderDefault
                                        scale: lockSuspMouse.pressed ? 0.94 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            spacing: 3
                                            Text {
                                                text: "SLEEP LOCK"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 7
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                            Text {
                                                text: SystemState.lockOnSuspend ? "ON" : "OFF"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.textSecondary
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        MouseArea {
                                            id: lockSuspMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                SystemState.lockOnSuspend = !SystemState.lockOnSuspend;
                                                powerWindow.flashStatus("SUSPEND LOCK // " + (SystemState.lockOnSuspend ? "ON" : "OFF"));
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: 68
                            Layout.maximumHeight: 68
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6

                                Text {
                                    text: "AUTO-ACTION GRACE"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    font.letterSpacing: 0.6
                                    color: Theme.textSecondary
                                }

                                LiquidPillTrack {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 26
                                    Layout.maximumHeight: 26
                                    equalWidth: true
                                    showTrackBorder: false
                                    showSlotBorders: true
                                    trackRadius: 7
                                    padding: 0
                                    spacing: 5
                                    fontSize: 8
                                    defaultTint: Theme.accentPrimary
                                    currentId: String(powerWindow.graceDurationSec)
                                    items: [
                                        { "id": "15", "label": "15S", "tint": Theme.accentPrimary },
                                        { "id": "30", "label": "30S", "tint": Theme.accentPrimary },
                                        { "id": "60", "label": "60S", "tint": Theme.accentPrimary }
                                    ]
                                    onSelected: (itemId) => powerWindow.graceDurationSec = parseInt(itemId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
