import QtQuick

import QtQuick.Layouts

import QtQuick.Effects

import Quickshell

import Quickshell.Io

import Quickshell.Wayland

import "../theme"

import "../services"



PanelWindow {

    id: powerWindow



    // Окно остаётся в памяти при закрытии, чтобы таймеры и вотчеры работали в фоне

    visible: SystemState.powerMenuOpen

    WlrLayershell.layer: WlrLayer.Overlay

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    WlrLayershell.exclusionMode: ExclusionMode.Ignore



    anchors {

        top: true

        bottom: true

        left: true

        right: true

    }



    color: peekMode ? "#14000000" : "#A604060A"

    Behavior on color { ColorAnimation { duration: 150 } }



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

            "tag": "SECURITY",

            "desc": "Lock session immediately",

            "destructive": false,

            "tint": Theme.accentPrimary

        },

        {

            "id": "suspend",

            "title": "SUSPEND",

            "hotkey": "S",

            "icon": "\uDB81\uDD94",

            "tag": "SLEEP",

            "desc": "Freeze state in RAM",

            "destructive": false,

            "tint": "#38BDF8"

        },

        {

            "id": "logout",

            "title": "LOGOUT",

            "hotkey": "E",

            "icon": "\uDB80\uDF43",

            "tag": "HYPRLAND",

            "desc": "Exit compositor session",

            "destructive": true,

            "tint": "#FACC15"

        },

        {

            "id": "reboot",

            "title": "REBOOT",

            "hotkey": "R",

            "icon": "\uDB81\uDF09",

            "tag": "RESTART",

            "desc": "Restart operating system",

            "destructive": true,

            "tint": "#FACC15"

        },

        {

            "id": "uefi",

            "title": "UEFI / BIOS",

            "hotkey": "B",

            "icon": "\uDB80\uDF5B",

            "tag": "FIRMWARE",

            "desc": "Reboot into firmware setup",

            "destructive": true,

            "tint": "#FACC15"

        },

        {

            "id": "poweroff",

            "title": "SHUTDOWN",

            "hotkey": "P",

            "icon": "\uDB81\uDC25",

            "tag": "HALT",

            "desc": "Power off hardware",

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

    property int currentIndex: 0

    property bool peekMode: false

    property bool requireConfirm: true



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

    property int timerDurationSec: 1800          // По умолчанию 30 минут

    property int timerRemainingSec: 1800

    property bool timerRunning: false

    property string timerTargetAction: "poweroff"

    readonly property real timerProgress: timerDurationSec > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (timerRemainingSec / timerDurationSec))) : 0.0



    // =========================================================================

    // СОСТОЯНИЕ УМНЫХ ТРИГГЕРОВ (ТОРРЕНТЫ / ЗАГРУЗКИ / ПРОЦЕССЫ / БАТАРЕЯ)

    // =========================================================================

    property bool watcherArmed: false

    property string watcherMode: "download"      // "download" | "process" | "battery"

    property string watcherTargetAction: "poweroff"

    property int rxThresholdKBs: 250             // Порог простоя сети (KB/s)

    property int idleHoldRequiredSec: 60         // Сколько секунд скорость должна быть ниже порога

    property int idleHoldElapsedSec: 0

    property string watchedProcessName: "pacman" // Имя процесса для режима "process"

    property int batteryThresholdPct: 15         // Порог заряда для режима "battery"



    // Живая телеметрия сети и процессов

    property real currentRxKBs: 0.0

    property real currentTxKBs: 0.0

    property int prevRxBytes: -1

    property int prevTxBytes: -1

    property real prevNetStampMs: 0

    property string activeDownloadsList: ""

    property bool torrentClientBusy: false

    property bool watchedProcessRunning: false

    property string watcherStatusText: "MONITORING STANDBY"



    // Финальный обратный отсчёт перед автодействием (Grace Period)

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



    // Лёгкий опрос сети, торрент-клиентов и активных загрузок/сборок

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

            "wp_running = False\n" +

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

        powerWindow.clockDateStr = days[now.getDay()] + ", " + pad(now.getDate()) + " " + months[now.getMonth()] + " " + now.getFullYear();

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

                                    ? ("TORRENT ACTIVE • ↓ " + formatSpeed(currentRxKBs))

                                    : ("NET ACTIVE • ↓ " + formatSpeed(currentRxKBs));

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

        // Открываем окно, чтобы пользователь увидел предупреждение и мог отменить действие

        SystemState.powerMenuOpen = true;

    }



    function cancelGraceCountdown() {

        gracePendingAction = "";

        graceReasonText = "";

        graceRemainingSec = 0;

        flashStatus("AUTO-ACTION CANCELLED");

    }



    // Таймеры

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

        running: powerWindow.watcherArmed || (powerWindow.visible && powerWindow.currentPage === 2)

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

        cardDeck.currentIndex = clamped;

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



    onVisibleChanged: {

        if (visible) {

            cancelConfirmation();

            statusFlashText = "";

            peekMode = false;

            refreshStatus();

            keyScope.forceActiveFocus();

        } else {

            cancelConfirmation();

            peekMode = false;

        }

    }



    // Клик за пределами карточки закрывает меню

    MouseArea {

        anchors.fill: parent

        onClicked: SystemState.powerMenuOpen = false

    }



    // =========================================================================

    // ОСНОВНАЯ СВАЙП-КАРТОЧКА (LIQUID GLASS CARD DECK)

    // =========================================================================

    Rectangle {

        id: cardShell

        anchors.centerIn: parent

        width: Math.min(parent.width - 40, 456)

        height: Math.min(parent.height - 64, 628)

        radius: 26

        color: Theme.bgBase

        border.width: (powerWindow.isConfirming || powerWindow.isGraceActive) ? 2 : 1

        border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderActive

        opacity: powerWindow.peekMode ? 0.12 : 1.0

        scale: powerWindow.visible ? (powerWindow.peekMode ? 0.96 : 1.0) : 0.94



        Behavior on opacity { NumberAnimation { duration: 150 } }

        Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

        Behavior on border.color { ColorAnimation { duration: 150 } }



        // Блокируем прокликивание на фон

        MouseArea { anchors.fill: parent }



        FocusScope {

            id: keyScope

            anchors.fill: parent

            focus: true



            Keys.onEscapePressed: powerWindow.handleEscape()

            Keys.onReturnPressed: {

                if (powerWindow.currentPage === 0) powerWindow.triggerAction(powerWindow.selectedAction);

            }

            Keys.onEnterPressed: {

                if (powerWindow.currentPage === 0) powerWindow.triggerAction(powerWindow.selectedAction);

            }

            Keys.onLeftPressed: (event) => {

                if ((event.modifiers & Qt.ControlModifier) || powerWindow.currentPage !== 0) {

                    powerWindow.goToPage(powerWindow.currentPage - 1);

                } else if (powerWindow.currentIndex % 2 === 1) {

                    powerWindow.selectIndex(powerWindow.currentIndex - 1);

                } else {

                    powerWindow.goToPage(powerWindow.currentPage - 1);

                }

            }

            Keys.onRightPressed: (event) => {

                if ((event.modifiers & Qt.ControlModifier) || powerWindow.currentPage !== 0) {

                    powerWindow.goToPage(powerWindow.currentPage + 1);

                } else if (powerWindow.currentIndex % 2 === 0 && powerWindow.currentIndex + 1 < powerWindow.actions.length) {

                    powerWindow.selectIndex(powerWindow.currentIndex + 1);

                } else {

                    powerWindow.goToPage(powerWindow.currentPage + 1);

                }

            }

            Keys.onUpPressed: {

                if (powerWindow.currentPage === 0 && powerWindow.currentIndex >= 2)

                    powerWindow.selectIndex(powerWindow.currentIndex - 2);

            }

            Keys.onDownPressed: {

                if (powerWindow.currentPage === 0 && powerWindow.currentIndex + 2 < powerWindow.actions.length)

                    powerWindow.selectIndex(powerWindow.currentIndex + 2);

            }

            Keys.onTabPressed: {

                if (powerWindow.currentPage === 0)

                    powerWindow.selectIndex((powerWindow.currentIndex + 1) % powerWindow.actions.length);

                else

                    powerWindow.goToPage((powerWindow.currentPage + 1) % powerWindow.pages.length);

            }

            Keys.onBacktabPressed: {

                powerWindow.goToPage((powerWindow.currentPage - 1 + powerWindow.pages.length) % powerWindow.pages.length);

            }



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

                    powerWindow.goToPage(powerWindow.currentPage - 1); event.accepted = true;

                } else if (event.key === Qt.Key_BracketRight) {

                    powerWindow.goToPage(powerWindow.currentPage + 1); event.accepted = true;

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



            ColumnLayout {

                anchors.fill: parent

                anchors.margins: 16

                spacing: 12



                // =============================================================

                // 1. ВЕРХНЯЯ ПАНЕЛЬ НАВИГАЦИИ (СВАЙП-ТАБЫ + PEEK + CLOSE)

                // =============================================================

                RowLayout {

                    Layout.fillWidth: true

                    spacing: 8



                    // Сегментированный переключатель карточек с плавным индикатором

                    Rectangle {

                        id: tabRail

                        Layout.fillWidth: true

                        Layout.preferredHeight: 34

                        radius: 17

                        color: Theme.bgCard

                        border.width: 1

                        border.color: Theme.borderDefault



                        // Скользящая акцентная капсула (Liquid Glass OutBack)

                        Rectangle {

                            readonly property real slotW: (tabRail.width - 6) / powerWindow.pages.length

                            x: 3 + powerWindow.currentPage * slotW

                            y: 3

                            width: slotW

                            height: tabRail.height - 6

                            radius: 14

                            color: Theme.accentPrimary



                            Behavior on x {

                                NumberAnimation {

                                    duration: 280

                                    easing.type: Easing.OutBack

                                    easing.overshoot: 1.1

                                }

                            }

                        }



                        Row {

                            anchors.fill: parent

                            anchors.margins: 3



                            Repeater {

                                model: powerWindow.pages



                                delegate: Item {

                                    required property var modelData

                                    required property int index

                                    width: (tabRail.width - 6) / powerWindow.pages.length

                                    height: tabRail.height - 6



                                    readonly property bool active: powerWindow.currentPage === index



                                    Row {

                                        anchors.centerIn: parent

                                        spacing: 4



                                        Text {

                                            text: modelData.icon

                                            font.family: Theme.fontMono

                                            font.pixelSize: 10

                                            color: active ? Theme.bgBase : Theme.textSecondary

                                        }

                                        Text {

                                            text: modelData.label

                                            font.family: Theme.fontMono

                                            font.pixelSize: 9

                                            font.bold: true

                                            color: active ? Theme.bgBase : Theme.textSecondary

                                        }

                                    }



                                    MouseArea {

                                        anchors.fill: parent

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: powerWindow.goToPage(index)

                                    }

                                }

                            }

                        }



                        // Скролл колесом мыши по шапке тоже листает карточки

                        WheelHandler {

                            onWheel: (event) => {

                                if (event.angleDelta.y < 0 || event.angleDelta.x < 0)

                                    powerWindow.goToPage(powerWindow.currentPage + 1);

                                else

                                    powerWindow.goToPage(powerWindow.currentPage - 1);

                            }

                        }

                    }



                    // Кнопка Peek

                    Rectangle {

                        Layout.preferredWidth: 34

                        Layout.preferredHeight: 34

                        radius: 17

                        color: peekMouse.containsMouse ? Theme.bgElevated : Theme.bgCard

                        border.width: 1

                        border.color: Theme.borderDefault



                        Text {

                            anchors.centerIn: parent

                            text: "󰈈"

                            font.family: Theme.fontMono

                            font.pixelSize: 12

                            color: Theme.textSecondary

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



                    // Кнопка закрытия

                    Rectangle {

                        Layout.preferredWidth: 34

                        Layout.preferredHeight: 34

                        radius: 17

                        color: closeMouse.containsMouse ? "#33F43F5E" : Theme.bgCard

                        border.width: 1

                        border.color: closeMouse.containsMouse ? "#F43F5E" : Theme.borderDefault



                        Text {

                            anchors.centerIn: parent

                            text: "✕"

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: closeMouse.containsMouse ? "#F43F5E" : Theme.textSecondary

                        }



                        MouseArea {

                            id: closeMouse

                            anchors.fill: parent

                            hoverEnabled: true

                            cursorShape: Qt.PointingHandCursor

                            onClicked: SystemState.powerMenuOpen = false

                        }

                    }

                }



                // =============================================================

                // 2. КОМПАКТНЫЙ HERO-БАННЕР (ОБОИ + ЧАСЫ + СТАТУС / GRACE GUARD)

                // =============================================================

                Item {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 108



                    Rectangle {

                        anchors.fill: parent

                        radius: 16

                        color: Theme.bgCard

                    }



                    Item {

                        id: heroSource

                        anchors.fill: parent

                        anchors.margins: 1

                        visible: false



                        Image {

                            anchors.fill: parent

                            source: powerWindow.wallBackdropPath !== ""

                                    ? ("file://" + powerWindow.wallBackdropPath)

                                    : ("file://" + powerWindow.fallbackWallPath)

                            fillMode: Image.PreserveAspectCrop

                            asynchronous: true

                            cache: false

                        }



                        Rectangle {

                            anchors.fill: parent

                            color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#C814040A" : "#AD06060A"

                            Behavior on color { ColorAnimation { duration: 160 } }

                        }

                    }



                    Rectangle {

                        id: heroMask

                        anchors.fill: heroSource

                        radius: 15

                        visible: false

                        layer.enabled: true

                    }



                    MultiEffect {

                        anchors.fill: heroSource

                        source: heroSource

                        maskEnabled: true

                        maskSource: heroMask

                        maskThresholdMin: 0.5

                        maskSpreadAtMin: 1.0

                    }



                    ColumnLayout {

                        anchors.fill: parent

                        anchors.margins: 12

                        spacing: 4

                        z: 5



                        RowLayout {

                            Layout.fillWidth: true



                            Column {

                                spacing: 1

                                Text {

                                    text: powerWindow.clockTimeStr

                                    font.family: Theme.fontMono

                                    font.pixelSize: 26

                                    font.bold: true

                                    color: Theme.textPrimary

                                }

                                Text {

                                    text: powerWindow.clockDateStr + " • " + powerWindow.uptimeLabel

                                    font.family: Theme.fontMono

                                    font.pixelSize: 8

                                    font.bold: true

                                    color: Theme.textSecondary

                                }

                            }



                            Item { Layout.fillWidth: true }



                            // Бейджи справа (батарея + активный таймер/вотчер)

                            ColumnLayout {

                                spacing: 4

                                Layout.alignment: Qt.AlignRight | Qt.AlignTop



                                Rectangle {

                                    Layout.alignment: Qt.AlignRight

                                    Layout.preferredWidth: batTxt.implicitWidth + 14

                                    Layout.preferredHeight: 20

                                    radius: 10

                                    color: "#CC060608"

                                    border.width: 1

                                    border.color: Theme.borderDefault



                                    readonly property bool onBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"



                                    Text {

                                        id: batTxt

                                        anchors.centerIn: parent

                                        text: SystemState.hasBattery

                                              ? ((parent.onBattery ? "󰁹 " : "󰂄 ") + SystemState.batteryPercent + "%")

                                              : "󰚥 AC"

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: parent.onBattery ? "#FACC15" : "#22C55E"

                                    }

                                }



                                Rectangle {

                                    visible: powerWindow.timerRunning || powerWindow.watcherArmed

                                    Layout.alignment: Qt.AlignRight

                                    Layout.preferredWidth: livePillTxt.implicitWidth + 14

                                    Layout.preferredHeight: 20

                                    radius: 10

                                    color: "#3338BDF8"

                                    border.width: 1

                                    border.color: "#38BDF8"



                                    Text {

                                        id: livePillTxt

                                        anchors.centerIn: parent

                                        text: powerWindow.timerRunning

                                              ? ("⏱ " + powerWindow.formatDuration(powerWindow.timerRemainingSec))

                                              : "󰔟 WATCHING"

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: "#38BDF8"

                                    }

                                }

                            }

                        }



                        Item { Layout.fillHeight: true }



                        // Динамическая строка состояния / Safety Guard / Grace Period

                        Rectangle {

                            Layout.fillWidth: true

                            Layout.preferredHeight: 24

                            radius: 7

                            color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#33F43F5E" : "#CC060608"

                            border.width: 1

                            border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderDefault



                            RowLayout {

                                anchors.fill: parent

                                anchors.leftMargin: 10

                                anchors.rightMargin: 8



                                Text {

                                    Layout.fillWidth: true

                                    elide: Text.ElideRight

                                    text: powerWindow.isGraceActive

                                          ? (powerWindow.graceReasonText + " → " + powerWindow.gracePendingAction.toUpperCase() + " IN " + powerWindow.graceRemainingSec + "S")

                                          : (powerWindow.isConfirming

                                             ? ("CONFIRM " + powerWindow.selectedAction.title + "? (" + (powerWindow.confirmRemainingMs / 1000).toFixed(1) + "S)")

                                             : (powerWindow.statusFlashText !== ""

                                                ? powerWindow.statusFlashText

                                                : (powerWindow.userHostLabel.toUpperCase() + " • SWIPE ‹ ›")))

                                    font.family: Theme.fontMono

                                    font.pixelSize: 9

                                    font.bold: true

                                    color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.accentPrimary

                                }



                                Text {

                                    visible: powerWindow.isGraceActive || powerWindow.isConfirming

                                    text: "CANCEL [ESC]"

                                    font.family: Theme.fontMono

                                    font.pixelSize: 8

                                    font.bold: true

                                    color: "#F43F5E"



                                    MouseArea {

                                        anchors.fill: parent

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: powerWindow.handleEscape()

                                    }

                                }

                            }

                        }



                        // Прогресс-бар подтверждения или Grace Period

                        Rectangle {

                            Layout.fillWidth: true

                            Layout.preferredHeight: 3

                            radius: 1.5

                            color: Theme.bgElevated

                            visible: powerWindow.isConfirming || powerWindow.isGraceActive



                            Rectangle {

                                width: parent.width * (powerWindow.isGraceActive ? powerWindow.graceProgress : powerWindow.confirmProgress)

                                height: parent.height

                                radius: 1.5

                                color: "#F43F5E"

                            }

                        }

                    }



                    Rectangle {

                        anchors.fill: parent

                        radius: 16

                        color: "transparent"

                        border.width: (powerWindow.isConfirming || powerWindow.isGraceActive) ? 2 : 1

                        border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? "#F43F5E" : Theme.borderDefault

                        z: 10

                    }

                }



                // =============================================================

                // 3. ГОРИЗОНТАЛЬНАЯ КАРУСЕЛЬ КАРТОЧЕК (LEFT / RIGHT SWIPE)

                // =============================================================

                ListView {

                    id: cardDeck

                    Layout.fillWidth: true

                    Layout.fillHeight: true

                    clip: true

                    orientation: ListView.Horizontal

                    snapMode: ListView.SnapOneItem

                    highlightRangeMode: ListView.StrictlyEnforceRange

                    boundsBehavior: Flickable.StopAtBounds

                    highlightMoveDuration: 280

                    flickDeceleration: 2400

                    spacing: 0



                    onCurrentIndexChanged: {

                        if (powerWindow.currentPage !== currentIndex) {

                            powerWindow.currentPage = currentIndex;

                        }

                    }



                    model: ListModel {

                        ListElement { pageId: "power" }

                        ListElement { pageId: "timer" }

                        ListElement { pageId: "watcher" }

                        ListElement { pageId: "tuning" }

                    }



                    delegate: Item {

                        required property string pageId

                        required property int index



                        width: cardDeck.width

                        height: cardDeck.height



                        // Плавная Liquid-анимация масштаба и прозрачности при свайпе

                        readonly property real distFromCenter: Math.abs(x - cardDeck.contentX) / Math.max(1, cardDeck.width)

                        scale: Math.max(0.92, 1.0 - distFromCenter * 0.08)

                        opacity: Math.max(0.35, 1.0 - distFromCenter * 0.65)



                        Loader {

                            anchors.fill: parent

                            sourceComponent: pageId === "power" ? powerPageComp

                                           : (pageId === "timer" ? timerPageComp

                                           : (pageId === "watcher" ? watcherPageComp : tuningPageComp))

                        }

                    }

                }



                // =============================================================

                // 4. НИЖНИЙ ИНДИКАТОР СТРАНИЦ + КНОПКИ СВАЙПА ‹ ›

                // =============================================================

                RowLayout {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 22



                    Rectangle {

                        Layout.preferredWidth: 26

                        Layout.preferredHeight: 22

                        radius: 11

                        color: prevPageMouse.containsMouse ? Theme.bgElevated : Theme.bgCard

                        border.width: 1

                        border.color: Theme.borderDefault

                        opacity: powerWindow.currentPage > 0 ? 1.0 : 0.35



                        Text {

                            anchors.centerIn: parent

                            text: "‹"

                            font.family: Theme.fontMono

                            font.pixelSize: 13

                            font.bold: true

                            color: Theme.textPrimary

                        }



                        MouseArea {

                            id: prevPageMouse

                            anchors.fill: parent

                            hoverEnabled: true

                            cursorShape: Qt.PointingHandCursor

                            onClicked: powerWindow.goToPage(powerWindow.currentPage - 1)

                        }

                    }



                    Item { Layout.fillWidth: true }



                    Row {

                        spacing: 6

                        Repeater {

                            model: powerWindow.pages

                            delegate: Rectangle {

                                required property int index

                                readonly property bool active: powerWindow.currentPage === index

                                width: active ? 22 : 7

                                height: 7

                                radius: 3.5

                                color: active ? Theme.accentPrimary : Theme.borderActive



                                Behavior on width {

                                    NumberAnimation { duration: 240; easing.type: Easing.OutBack }

                                }

                                Behavior on color { ColorAnimation { duration: 150 } }



                                MouseArea {

                                    anchors.fill: parent

                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: powerWindow.goToPage(index)

                                }

                            }

                        }

                    }



                    Item { Layout.fillWidth: true }



                    Rectangle {

                        Layout.preferredWidth: 26

                        Layout.preferredHeight: 22

                        radius: 11

                        color: nextPageMouse.containsMouse ? Theme.bgElevated : Theme.bgCard

                        border.width: 1

                        border.color: Theme.borderDefault

                        opacity: powerWindow.currentPage < powerWindow.pages.length - 1 ? 1.0 : 0.35



                        Text {

                            anchors.centerIn: parent

                            text: "›"

                            font.family: Theme.fontMono

                            font.pixelSize: 13

                            font.bold: true

                            color: Theme.textPrimary

                        }



                        MouseArea {

                            id: nextPageMouse

                            anchors.fill: parent

                            hoverEnabled: true

                            cursorShape: Qt.PointingHandCursor

                            onClicked: powerWindow.goToPage(powerWindow.currentPage + 1)

                        }

                    }

                }

            }

        }

    }



    // =========================================================================

    // КАРТОЧКА 0: POWER & SESSION (2x3 СЕТКА + EXECUTE)

    // =========================================================================

    Component {

        id: powerPageComp



        ColumnLayout {

            spacing: 10



            GridLayout {

                Layout.fillWidth: true

                Layout.fillHeight: true

                columns: 2

                rowSpacing: 8

                columnSpacing: 8



                Repeater {

                    model: powerWindow.actions



                    delegate: Rectangle {

                        id: actionCard

                        required property var modelData

                        required property int index



                        readonly property bool isSelected: powerWindow.currentIndex === index

                        readonly property bool isCardConfirming: powerWindow.confirmActionId === modelData.id



                        Layout.fillWidth: true

                        Layout.fillHeight: true

                        radius: 14

                        color: isCardConfirming

                               ? "#22F43F5E"

                               : (cardMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)

                        border.width: (isSelected || isCardConfirming) ? 2 : 1

                        border.color: isCardConfirming

                                      ? "#F43F5E"

                                      : (isSelected ? modelData.tint : (cardMouse.containsMouse ? Theme.borderActive : Theme.borderDefault))



                        scale: cardMouse.pressed ? 0.97 : 1.0

                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                        Behavior on border.color { ColorAnimation { duration: 140 } }



                        ColumnLayout {

                            anchors.fill: parent

                            anchors.margins: 11

                            spacing: 6



                            RowLayout {

                                Layout.fillWidth: true

                                spacing: 7



                                Rectangle {

                                    Layout.preferredWidth: 30

                                    Layout.preferredHeight: 30

                                    radius: 9

                                    color: isCardConfirming

                                           ? "#33F43F5E"

                                           : Qt.alpha(modelData.tint, isSelected ? 0.22 : 0.12)

                                    border.width: 1

                                    border.color: isCardConfirming ? "#F43F5E" : modelData.tint



                                    Text {

                                        anchors.centerIn: parent

                                        text: modelData.icon

                                        font.family: Theme.fontMono

                                        font.pixelSize: 14

                                        color: isCardConfirming ? "#F43F5E" : modelData.tint

                                    }

                                }



                                Text {

                                    Layout.fillWidth: true

                                    text: modelData.tag

                                    font.family: Theme.fontMono

                                    font.pixelSize: 8

                                    font.bold: true

                                    color: isCardConfirming ? "#F43F5E" : modelData.tint

                                    elide: Text.ElideRight

                                }



                                Rectangle {

                                    Layout.preferredWidth: hkTxt.implicitWidth + 8

                                    Layout.preferredHeight: 16

                                    radius: 4

                                    color: isSelected ? modelData.tint : Theme.bgBase

                                    border.width: 1

                                    border.color: isSelected ? modelData.tint : Theme.borderDefault



                                    Text {

                                        id: hkTxt

                                        anchors.centerIn: parent

                                        text: modelData.hotkey

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: isSelected ? Theme.bgBase : Theme.textPrimary

                                    }

                                }

                            }



                            Text {

                                Layout.fillWidth: true

                                text: isCardConfirming ? ("CONFIRM?") : modelData.title

                                font.family: Theme.fontMono

                                font.pixelSize: 12

                                font.bold: true

                                color: isCardConfirming ? "#F43F5E" : Theme.textPrimary

                            }



                            Text {

                                Layout.fillWidth: true

                                Layout.fillHeight: true

                                text: modelData.desc

                                font.family: Theme.fontMono

                                font.pixelSize: 8

                                color: isCardConfirming ? "#F43F5E" : Theme.textSecondary

                                wrapMode: Text.WordWrap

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



            // Главная кнопка выполнения

            Rectangle {

                readonly property bool confirmingCurrent: powerWindow.isConfirming && powerWindow.confirmActionId === powerWindow.selectedAction.id

                Layout.fillWidth: true

                Layout.preferredHeight: 38

                radius: 12

                color: confirmingCurrent ? "#F43F5E" : powerWindow.selectedAction.tint



                Text {

                    anchors.centerIn: parent

                    text: parent.confirmingCurrent

                          ? ("CONFIRM " + powerWindow.selectedAction.title + " [↵]")

                          : ("EXECUTE " + powerWindow.selectedAction.title + " [↵]")

                    font.family: Theme.fontMono

                    font.pixelSize: 10

                    font.bold: true

                    color: Theme.bgBase

                }



                MouseArea {

                    anchors.fill: parent

                    cursorShape: Qt.PointingHandCursor

                    onClicked: powerWindow.triggerAction(powerWindow.selectedAction)

                }

            }

        }

    }



    // =========================================================================

    // КАРТОЧКА 1: ТАЙМЕР ВЫКЛЮЧЕНИЯ / ПЕРЕЗАГРУЗКИ / СНА

    // =========================================================================

    Component {

        id: timerPageComp



        ColumnLayout {

            spacing: 10



            // Выбор целевого действия

            RowLayout {

                Layout.fillWidth: true

                spacing: 6



                Repeater {

                    model: powerWindow.automationActions

                    delegate: Rectangle {

                        required property var modelData

                        readonly property bool active: powerWindow.timerTargetAction === modelData.id

                        Layout.fillWidth: true

                        Layout.preferredHeight: 28

                        radius: 9

                        color: active ? modelData.tint : Theme.bgCard

                        border.width: 1

                        border.color: active ? modelData.tint : Theme.borderDefault



                        Text {

                            anchors.centerIn: parent

                            text: modelData.label

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: active ? Theme.bgBase : Theme.textSecondary

                        }



                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: powerWindow.timerTargetAction = modelData.id

                        }

                    }

                }

            }



            // Большой циферблат обратного отсчёта

            Rectangle {

                Layout.fillWidth: true

                Layout.fillHeight: true

                radius: 16

                color: Theme.bgCard

                border.width: 1

                border.color: powerWindow.timerRunning ? Theme.accentPrimary : Theme.borderDefault



                ColumnLayout {

                    anchors.centerIn: parent

                    width: parent.width - 28

                    spacing: 8



                    Text {

                        Layout.alignment: Qt.AlignHCenter

                        text: powerWindow.timerRunning ? "COUNTDOWN ACTIVE" : "SCHEDULED ACTION"

                        font.family: Theme.fontMono

                        font.pixelSize: 9

                        font.bold: true

                        color: powerWindow.timerRunning ? Theme.accentPrimary : Theme.textSecondary

                    }



                    Text {

                        Layout.alignment: Qt.AlignHCenter

                        text: powerWindow.formatDuration(powerWindow.timerRemainingSec)

                        font.family: Theme.fontMono

                        font.pixelSize: 42

                        font.bold: true

                        color: Theme.textPrimary

                    }



                    Text {

                        Layout.alignment: Qt.AlignHCenter

                        text: powerWindow.timerTargetAction.toUpperCase() + " AT " + powerWindow.formatEta(powerWindow.timerRemainingSec)

                        font.family: Theme.fontMono

                        font.pixelSize: 10

                        font.bold: true

                        color: Theme.textSecondary

                    }



                    // Прогресс-бар таймера

                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: 5

                        radius: 2.5

                        color: Theme.bgBase



                        Rectangle {

                            width: parent.width * powerWindow.timerProgress

                            height: parent.height

                            radius: 2.5

                            color: Theme.accentPrimary

                            Behavior on width { NumberAnimation { duration: 250 } }

                        }

                    }



                    // Тонкая настройка -5m / -1m / +1m / +5m

                    RowLayout {

                        Layout.fillWidth: true

                        spacing: 6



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

                                Layout.preferredHeight: 28

                                radius: 8

                                color: stepMouse.containsMouse ? Theme.bgElevated : Theme.bgBase

                                border.width: 1

                                border.color: Theme.borderDefault



                                Text {

                                    anchors.centerIn: parent

                                    text: modelData.label

                                    font.family: Theme.fontMono

                                    font.pixelSize: 9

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



            // Быстрые пресеты времени

            GridLayout {

                Layout.fillWidth: true

                columns: 3

                rowSpacing: 6

                columnSpacing: 6



                Repeater {

                    model: [

                        { "label": "15 MIN", "sec": 900 },

                        { "label": "30 MIN", "sec": 1800 },

                        { "label": "45 MIN", "sec": 2700 },

                        { "label": "1 HOUR", "sec": 3600 },

                        { "label": "2 HOURS", "sec": 7200 },

                        { "label": "3 HOURS", "sec": 10800 }

                    ]

                    delegate: Rectangle {

                        required property var modelData

                        readonly property bool isPreset: !powerWindow.timerRunning && powerWindow.timerDurationSec === modelData.sec

                        Layout.fillWidth: true

                        Layout.preferredHeight: 32

                        radius: 10

                        color: isPreset ? Qt.alpha(Theme.accentPrimary, 0.16) : (presetMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)

                        border.width: 1

                        border.color: isPreset ? Theme.accentPrimary : Theme.borderDefault



                        Text {

                            anchors.centerIn: parent

                            text: modelData.label

                            font.family: Theme.fontMono

                            font.pixelSize: 9

                            font.bold: true

                            color: isPreset ? Theme.accentPrimary : Theme.textPrimary

                        }



                        MouseArea {

                            id: presetMouse

                            anchors.fill: parent

                            hoverEnabled: true

                            cursorShape: Qt.PointingHandCursor

                            onClicked: {

                                powerWindow.timerRunning = false;

                                powerWindow.timerDurationSec = modelData.sec;

                                powerWindow.timerRemainingSec = modelData.sec;

                            }

                        }

                    }

                }

            }



            // Кнопки управления таймером

            RowLayout {

                Layout.fillWidth: true

                spacing: 8



                Rectangle {

                    Layout.preferredWidth: 100

                    Layout.preferredHeight: 38

                    radius: 12

                    color: resetMouse.containsMouse ? Theme.bgElevated : Theme.bgCard

                    border.width: 1

                    border.color: Theme.borderDefault



                    Text {

                        anchors.centerIn: parent

                        text: "RESET"

                        font.family: Theme.fontMono

                        font.pixelSize: 9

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

                    Layout.preferredHeight: 38

                    radius: 12

                    color: powerWindow.timerRunning ? "#FACC15" : Theme.accentPrimary



                    Text {

                        anchors.centerIn: parent

                        text: powerWindow.timerRunning ? "PAUSE TIMER" : "START TIMER"

                        font.family: Theme.fontMono

                        font.pixelSize: 10

                        font.bold: true

                        color: Theme.bgBase

                    }



                    MouseArea {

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

    }



    // =========================================================================

    // КАРТОЧКА 2: УМНЫЕ ТРИГГЕРЫ (ТОРРЕНТЫ, ЗАГРУЗКИ, ПРОЦЕССЫ, БАТАРЕЯ)

    // =========================================================================

    Component {

        id: watcherPageComp



        ColumnLayout {

            spacing: 10



            // Выбор действия при срабатывании триггера

            RowLayout {

                Layout.fillWidth: true

                spacing: 6



                Repeater {

                    model: powerWindow.automationActions

                    delegate: Rectangle {

                        required property var modelData

                        readonly property bool active: powerWindow.watcherTargetAction === modelData.id

                        Layout.fillWidth: true

                        Layout.preferredHeight: 28

                        radius: 9

                        color: active ? modelData.tint : Theme.bgCard

                        border.width: 1

                        border.color: active ? modelData.tint : Theme.borderDefault



                        Text {

                            anchors.centerIn: parent

                            text: modelData.label

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: active ? Theme.bgBase : Theme.textSecondary

                        }



                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: powerWindow.watcherTargetAction = modelData.id

                        }

                    }

                }

            }



            // Карточка живой телеметрии сети и загрузок

            Rectangle {

                Layout.fillWidth: true

                Layout.preferredHeight: 74

                radius: 14

                color: Theme.bgCard

                border.width: 1

                border.color: powerWindow.watcherArmed ? "#38BDF8" : Theme.borderDefault



                ColumnLayout {

                    anchors.fill: parent

                    anchors.margins: 10

                    spacing: 4



                    RowLayout {

                        Layout.fillWidth: true



                        Text {

                            text: "↓ " + powerWindow.formatSpeed(powerWindow.currentRxKBs)

                            font.family: Theme.fontMono

                            font.pixelSize: 13

                            font.bold: true

                            color: "#38BDF8"

                        }



                        Text {

                            text: "  ↑ " + powerWindow.formatSpeed(powerWindow.currentTxKBs)

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            color: Theme.textSecondary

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

                        text: "ACTIVE: " + (powerWindow.activeDownloadsList !== "" ? powerWindow.activeDownloadsList : "SCANNING...")

                        font.family: Theme.fontMono

                        font.pixelSize: 8

                        color: Theme.textSecondary

                    }



                    Text {

                        Layout.fillWidth: true

                        elide: Text.ElideRight

                        text: powerWindow.watcherArmed ? powerWindow.watcherStatusText : "ARM WATCHER TO MONITOR AUTOMATICALLY"

                        font.family: Theme.fontMono

                        font.pixelSize: 8

                        font.bold: true

                        color: powerWindow.watcherArmed ? Theme.accentPrimary : Theme.textSecondary

                    }

                }

            }



            // Выбор режима триггера

            ColumnLayout {

                Layout.fillWidth: true

                Layout.fillHeight: true

                spacing: 8



                // Режим 1: Торренты и загрузки (сетевой простой + API/процессы)

                Rectangle {

                    readonly property bool selected: powerWindow.watcherMode === "download"

                    Layout.fillWidth: true

                    Layout.fillHeight: true

                    radius: 13

                    color: selected ? Qt.alpha("#38BDF8", 0.12) : Theme.bgCard

                    border.width: selected ? 2 : 1

                    border.color: selected ? "#38BDF8" : Theme.borderDefault



                    ColumnLayout {

                        anchors.fill: parent

                        anchors.margins: 10

                        spacing: 4



                        RowLayout {

                            Layout.fillWidth: true

                            Text {

                                text: "󰇚 TORRENTS & DOWNLOADS IDLE"

                                font.family: Theme.fontMono

                                font.pixelSize: 10

                                font.bold: true

                                color: parent.parent.parent.selected ? "#38BDF8" : Theme.textPrimary

                            }

                            Item { Layout.fillWidth: true }

                            Text {

                                text: "< " + powerWindow.rxThresholdKBs + " KB/S • " + powerWindow.idleHoldRequiredSec + "S"

                                font.family: Theme.fontMono

                                font.pixelSize: 8

                                font.bold: true

                                color: Theme.textSecondary

                            }

                        }



                        Text {

                            Layout.fillWidth: true

                            text: "Waits for qBittorrent/Transmission & RX speed to drop below threshold."

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            color: Theme.textSecondary

                            wrapMode: Text.WordWrap

                        }



                        RowLayout {

                            Layout.fillWidth: true

                            spacing: 6

                            visible: parent.parent.selected



                            Repeater {

                                model: [100, 250, 500, 1024]

                                delegate: Rectangle {

                                    required property int modelData

                                    Layout.fillWidth: true

                                    Layout.preferredHeight: 22

                                    radius: 6

                                    color: powerWindow.rxThresholdKBs === modelData ? "#38BDF8" : Theme.bgBase

                                    border.width: 1

                                    border.color: powerWindow.rxThresholdKBs === modelData ? "#38BDF8" : Theme.borderDefault



                                    Text {

                                        anchors.centerIn: parent

                                        text: modelData >= 1024 ? "1 MB/S" : (modelData + " KB/S")

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: powerWindow.rxThresholdKBs === modelData ? Theme.bgBase : Theme.textPrimary

                                    }



                                    MouseArea {

                                        anchors.fill: parent

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: powerWindow.rxThresholdKBs = modelData

                                    }

                                }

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



                // Режим 2: Завершение процесса (pacman, ffmpeg, steam, rsync)

                Rectangle {

                    readonly property bool selected: powerWindow.watcherMode === "process"

                    Layout.fillWidth: true

                    Layout.fillHeight: true

                    radius: 13

                    color: selected ? Qt.alpha("#FACC15", 0.12) : Theme.bgCard

                    border.width: selected ? 2 : 1

                    border.color: selected ? "#FACC15" : Theme.borderDefault



                    ColumnLayout {

                        anchors.fill: parent

                        anchors.margins: 10

                        spacing: 4



                        RowLayout {

                            Layout.fillWidth: true

                            Text {

                                text: "󰆍 ON PROCESS EXIT"

                                font.family: Theme.fontMono

                                font.pixelSize: 10

                                font.bold: true

                                color: parent.parent.parent.selected ? "#FACC15" : Theme.textPrimary

                            }

                            Item { Layout.fillWidth: true }

                            Text {

                                text: powerWindow.watchedProcessName.toUpperCase()

                                font.family: Theme.fontMono

                                font.pixelSize: 8

                                font.bold: true

                                color: "#FACC15"

                            }

                        }



                        RowLayout {

                            Layout.fillWidth: true

                            spacing: 6



                            Repeater {

                                model: ["pacman", "yay", "ffmpeg", "steam", "rsync"]

                                delegate: Rectangle {

                                    required property string modelData

                                    Layout.fillWidth: true

                                    Layout.preferredHeight: 22

                                    radius: 6

                                    color: powerWindow.watchedProcessName === modelData ? "#FACC15" : Theme.bgBase

                                    border.width: 1

                                    border.color: powerWindow.watchedProcessName === modelData ? "#FACC15" : Theme.borderDefault



                                    Text {

                                        anchors.centerIn: parent

                                        text: modelData.toUpperCase()

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: powerWindow.watchedProcessName === modelData ? Theme.bgBase : Theme.textPrimary

                                    }



                                    MouseArea {

                                        anchors.fill: parent

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: {

                                            powerWindow.watcherMode = "process";

                                            powerWindow.watchedProcessName = modelData;

                                        }

                                    }

                                }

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



                // Режим 3: Порог батареи

                Rectangle {

                    readonly property bool selected: powerWindow.watcherMode === "battery"

                    Layout.fillWidth: true

                    Layout.preferredHeight: 54

                    radius: 13

                    color: selected ? Qt.alpha("#22C55E", 0.12) : Theme.bgCard

                    border.width: selected ? 2 : 1

                    border.color: selected ? "#22C55E" : Theme.borderDefault



                    RowLayout {

                        anchors.fill: parent

                        anchors.margins: 10

                        spacing: 8



                        Column {

                            Layout.fillWidth: true

                            spacing: 2

                            Text {

                                text: "󰁹 LOW BATTERY GUARD"

                                font.family: Theme.fontMono

                                font.pixelSize: 10

                                font.bold: true

                                color: parent.parent.parent.selected ? "#22C55E" : Theme.textPrimary

                            }

                            Text {

                                text: "Trigger when discharging <= " + powerWindow.batteryThresholdPct + "%"

                                font.family: Theme.fontMono

                                font.pixelSize: 8

                                color: Theme.textSecondary

                            }

                        }



                        Row {

                            spacing: 4

                            Repeater {

                                model: [10, 15, 20]

                                delegate: Rectangle {

                                    required property int modelData

                                    width: 34

                                    height: 24

                                    radius: 6

                                    color: powerWindow.batteryThresholdPct === modelData ? "#22C55E" : Theme.bgBase

                                    border.width: 1

                                    border.color: powerWindow.batteryThresholdPct === modelData ? "#22C55E" : Theme.borderDefault



                                    Text {

                                        anchors.centerIn: parent

                                        text: modelData + "%"

                                        font.family: Theme.fontMono

                                        font.pixelSize: 8

                                        font.bold: true

                                        color: powerWindow.batteryThresholdPct === modelData ? Theme.bgBase : Theme.textPrimary

                                    }



                                    MouseArea {

                                        anchors.fill: parent

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: {

                                            powerWindow.watcherMode = "battery";

                                            powerWindow.batteryThresholdPct = modelData;

                                        }

                                    }

                                }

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

            }



            // Кнопка запуска / остановки вотчера

            Rectangle {

                Layout.fillWidth: true

                Layout.preferredHeight: 38

                radius: 12

                color: powerWindow.watcherArmed ? "#F43F5E" : Theme.accentPrimary



                Text {

                    anchors.centerIn: parent

                    text: powerWindow.watcherArmed ? "DISARM WATCHER" : ("ARM WATCHER → " + powerWindow.watcherTargetAction.toUpperCase())

                    font.family: Theme.fontMono

                    font.pixelSize: 10

                    font.bold: true

                    color: Theme.bgBase

                }



                MouseArea {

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



    // =========================================================================

    // КАРТОЧКА 3: СИСТЕМНЫЕ ПЕРЕКЛЮЧАТЕЛИ И ПАРАМЕТРЫ

    // =========================================================================

    Component {

        id: tuningPageComp



        ColumnLayout {

            spacing: 10



            GridLayout {

                Layout.fillWidth: true

                columns: 2

                rowSpacing: 8

                columnSpacing: 8



                // 1. Профиль питания

                Rectangle {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 64

                    radius: 13

                    color: profToggleMouse.containsMouse ? Theme.bgElevated : Theme.bgCard

                    border.width: 1

                    border.color: SystemState.powerProfile === "performance" ? Theme.accentPrimary : Theme.borderDefault



                    Column {

                        anchors.centerIn: parent

                        width: parent.width - 18

                        spacing: 3

                        Text {

                            text: "POWER PROFILE"

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: Theme.textSecondary

                        }

                        Text {

                            text: SystemState.powerProfile.toUpperCase()

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: SystemState.powerProfile === "performance"

                                   ? Theme.accentPrimary

                                   : (SystemState.powerProfile === "power-saver" ? "#22C55E" : Theme.textPrimary)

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



                // 2. Hyprland Eco Mode

                Rectangle {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 64

                    radius: 13

                    color: powerWindow.hyprEcoMode

                           ? Qt.alpha("#22C55E", 0.14)

                           : (ecoToggleMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)

                    border.width: 1

                    border.color: powerWindow.hyprEcoMode ? "#22C55E" : Theme.borderDefault



                    Column {

                        anchors.centerIn: parent

                        width: parent.width - 18

                        spacing: 3

                        Text {

                            text: "HYPRLAND ECO"

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: Theme.textSecondary

                        }

                        Text {

                            text: powerWindow.hyprEcoMode ? "ON (NO BLUR)" : "OFF (FULL FX)"

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: powerWindow.hyprEcoMode ? "#22C55E" : Theme.textPrimary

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



                // 3. Safety Guard

                Rectangle {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 64

                    radius: 13

                    color: !powerWindow.requireConfirm

                           ? Qt.alpha("#FACC15", 0.14)

                           : (guardToggleMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)

                    border.width: 1

                    border.color: !powerWindow.requireConfirm ? "#FACC15" : Theme.borderDefault



                    Column {

                        anchors.centerIn: parent

                        width: parent.width - 18

                        spacing: 3

                        Text {

                            text: "SAFETY GUARD"

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: Theme.textSecondary

                        }

                        Text {

                            text: powerWindow.requireConfirm ? "CONFIRM 3.5S" : "INSTANT"

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: powerWindow.requireConfirm ? Theme.textPrimary : "#FACC15"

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



                // 4. Lock on Suspend

                Rectangle {

                    Layout.fillWidth: true

                    Layout.preferredHeight: 64

                    radius: 13

                    color: SystemState.lockOnSuspend

                           ? Qt.alpha("#38BDF8", 0.14)

                           : (lockSuspMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)

                    border.width: 1

                    border.color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.borderDefault



                    Column {

                        anchors.centerIn: parent

                        width: parent.width - 18

                        spacing: 3

                        Text {

                            text: "LOCK ON SUSPEND"

                            font.family: Theme.fontMono

                            font.pixelSize: 8

                            font.bold: true

                            color: Theme.textSecondary

                        }

                        Text {

                            text: SystemState.lockOnSuspend ? "ENABLED" : "DISABLED"

                            font.family: Theme.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: SystemState.lockOnSuspend ? "#38BDF8" : Theme.textSecondary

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



            // Настройка Grace Period перед автовыключением

            Rectangle {

                Layout.fillWidth: true

                Layout.preferredHeight: 62

                radius: 13

                color: Theme.bgCard

                border.width: 1

                border.color: Theme.borderDefault



                ColumnLayout {

                    anchors.fill: parent

                    anchors.margins: 10

                    spacing: 6



                    Text {

                        text: "AUTO-ACTION GRACE WARNING"

                        font.family: Theme.fontMono

                        font.pixelSize: 8

                        font.bold: true

                        color: Theme.textSecondary

                    }



                    RowLayout {

                        Layout.fillWidth: true

                        spacing: 6

                        Repeater {

                            model: [15, 30, 60]

                            delegate: Rectangle {

                                required property int modelData

                                Layout.fillWidth: true

                                Layout.preferredHeight: 24

                                radius: 7

                                color: powerWindow.graceDurationSec === modelData ? Theme.accentPrimary : Theme.bgBase

                                border.width: 1

                                border.color: powerWindow.graceDurationSec === modelData ? Theme.accentPrimary : Theme.borderDefault



                                Text {

                                    anchors.centerIn: parent

                                    text: modelData + " SEC"

                                    font.family: Theme.fontMono

                                    font.pixelSize: 9

                                    font.bold: true

                                    color: powerWindow.graceDurationSec === modelData ? Theme.bgBase : Theme.textPrimary

                                }



                                MouseArea {

                                    anchors.fill: parent

                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: powerWindow.graceDurationSec = modelData

                                }

                            }

                        }

                    }

                }

            }



            // Сводка телеметрии системы

            Rectangle {

                Layout.fillWidth: true

                Layout.fillHeight: true

                radius: 13

                color: Theme.bgCard

                border.width: 1

                border.color: Theme.borderDefault



                ColumnLayout {

                    anchors.fill: parent

                    anchors.margins: 12

                    spacing: 6



                    Text {

                        text: "SYSTEM TELEMETRY"

                        font.family: Theme.fontMono

                        font.pixelSize: 8

                        font.bold: true

                        color: Theme.textSecondary

                    }



                    RowLayout {

                        Layout.fillWidth: true

                        Text { text: "HOST"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textSecondary }

                        Item { Layout.fillWidth: true }

                        Text { text: powerWindow.userHostLabel.toUpperCase(); font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary }

                    }



                    RowLayout {

                        Layout.fillWidth: true

                        Text { text: "KERNEL"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textSecondary }

                        Item { Layout.fillWidth: true }

                        Text { text: powerWindow.kernelLabel.toUpperCase(); font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.accentPrimary }

                    }



                    RowLayout {

                        Layout.fillWidth: true

                        Text { text: "UPTIME"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textSecondary }

                        Item { Layout.fillWidth: true }

                        Text { text: powerWindow.uptimeLabel; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary }

                    }



                    Item { Layout.fillHeight: true }

                }

            }

        }

    }

}

