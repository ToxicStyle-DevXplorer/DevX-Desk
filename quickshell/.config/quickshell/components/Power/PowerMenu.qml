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
    property bool animShown: false

    visible: isOpen || animShown || consoleShell.opacity > 0.01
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
    // ЖИВЫЕ ТОКЕНЫ СТИЛЯ (100% СИНХРОНИЗАЦИЯ С Theme.ui* И Settings)
    // =========================================================================
    readonly property bool isDark: Theme.uiIsDark
    readonly property bool isManga: Theme.uiIsManga
    readonly property bool solid: Theme.uiSolid
    readonly property real panelAlpha: Theme.uiAlpha
    readonly property color cBg: Theme.uiBg
    readonly property color cCard: solid ? Theme.uiCard : Qt.alpha(Theme.uiCard, Math.max(0.22, Math.min(0.96, panelAlpha * 0.94)))
    readonly property color cElevated: solid ? Theme.uiElevated : Qt.alpha(Theme.uiElevated, Math.max(0.18, Math.min(0.92, panelAlpha * 0.86)))
    readonly property color cText: Theme.uiText
    readonly property color cTextDim: Theme.uiTextDim
    readonly property color cAccent: Theme.uiAccent
    readonly property color onAccent: Theme.uiOnAccent
    readonly property color cBorder: Theme.uiBorder
    readonly property color cBorderActive: Theme.uiBorderActive
    readonly property color cDanger: Theme.uiDangerSolid
    readonly property color cSuccess: Theme.uiSuccessSolid
    readonly property color cWarning: Theme.uiWarningSolid
    readonly property color cInfo: Theme.uiInfo
    readonly property string fontUi: Theme.uiFontDisplay
    readonly property string fontMono: Theme.uiFontMono
    readonly property string switchKind: Theme.uiSwitchStyle
    readonly property string iconKind: Theme.uiIconStyle
    readonly property string selKind: Theme.uiSelStyle

    // Профили анимаций из Settings
    readonly property bool animWindow: Theme.uiAnimWindow
    readonly property bool animTabs: Theme.uiAnimTabs
    readonly property bool hoverFx: Theme.uiAnimHover && Theme.uiAllowAnims
    readonly property string tabAnim: Theme.uiTabAnim
    readonly property int easeStd: Theme.uiEaseStd
    readonly property int easeEmph: Theme.uiEaseEmph
    readonly property real overshoot: Theme.uiOvershoot
    readonly property real openScale: Theme.uiOpenScale
    readonly property real openY: Theme.uiOpenY

    function r(n) { return Theme.uiRad(n); }
    function dur(ms) { return Theme.uiDur(ms); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    // =========================================================================
    // КОНФИГУРАЦИЯ И СОХРАНЕНИЕ (devx-power.json)
    // =========================================================================
    readonly property string statusScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/power_status.py"
    readonly property string powerCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-power.json"
    readonly property string legacyUiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    readonly property var powerProfiles: ["performance", "balanced", "power-saver"]

    readonly property var actions: [
        { "id": "lock",     "title": "Блокировка",   "hotkey": "L", "icon": "\uDB80\uDF3E", "desc": "Экран блокировки", "destructive": false, "tint": Theme.uiAccent },
        { "id": "suspend",  "title": "Сон",          "hotkey": "S", "icon": "\uDB81\uDD94", "desc": "Спящий режим",     "destructive": false, "tint": Theme.uiInfo },
        { "id": "logout",   "title": "Выход",        "hotkey": "E", "icon": "\uDB80\uDF43", "desc": "Завершить сессию", "destructive": true,  "tint": Theme.uiWarningSolid },
        { "id": "reboot",   "title": "Перезагрузка", "hotkey": "R", "icon": "\uDB81\uDF09", "desc": "Перезапустить ПК", "destructive": true,  "tint": Theme.uiWarningSolid },
        { "id": "uefi",     "title": "BIOS / UEFI",  "hotkey": "B", "icon": "\uDB80\uDF5B", "desc": "Вход в прошивку",  "destructive": true,  "tint": Theme.uiWarningSolid },
        { "id": "poweroff", "title": "Выключение",   "hotkey": "P", "icon": "\uDB81\uDC25", "desc": "Отключить питание","destructive": true,  "tint": Theme.uiDangerSolid }
    ]

    readonly property var automationActions: [
        { "id": "poweroff", "label": "Выключить",    "tint": Theme.uiDangerSolid },
        { "id": "suspend",  "label": "В сон",        "tint": Theme.uiInfo },
        { "id": "reboot",   "label": "Перезагрузка", "tint": Theme.uiWarningSolid },
        { "id": "lock",     "label": "Блокировка",   "tint": Theme.uiAccent }
    ]

    // =========================================================================
    // НАСТРОЙКИ IDLE, SCHEDULE И CAFFEINE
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

    readonly property var screenPresets: [0, 30, 60, 120, 300, 600, 900, 1800, 3600]
    readonly property var lockPresets:   [0, 60, 300, 600, 900, 1800, 3600]
    readonly property var sleepPresets:  [0, 900, 1800, 3600, 7200, 10800]

    property real nowMs: Date.now()
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isNight: inRange(nowHour, nightFrom, nightTo)
    readonly property int effScreenOff: (adaptiveIdle && isNight) ? nightScreenOffSec : screenOffSec
    readonly property bool idleActive: idleEnabled && !keepAwake

    // =========================================================================
    // СОСТОЯНИЕ ИНТЕРФЕЙСА (0 = УМНЫЕ ТРИГГЕРЫ, 1 = ЭКРАН И СОН, 2 = ТАЙМЕР)
    // =========================================================================
    property int centerTab: 0
    property int tabDir: 1
    property real tabReveal: 1.0
    property int currentIndex: 0
    property bool peekMode: false
    property bool requireConfirm: confirmSec > 0
    property real corePulseAngle: 0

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
    // СОСТОЯНИЕ ТАЙМЕРА (IN / AT TIME)
    // =========================================================================
    property string timerMode: "in"            // "in" | "at"
    property int timerAtH: 23
    property int timerAtM: 30
    property int timerDurationSec: 1800
    property int timerRemainingSec: 1800
    property bool timerRunning: false
    property string timerTargetAction: "poweroff"
    readonly property real timerProgress: timerDurationSec > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (timerRemainingSec / timerDurationSec))) : 0.0

    // =========================================================================
    // УМНЫЕ ТРИГГЕРЫ (ТОРРЕНТ ЗАВЕРШЁН / ПОЛНАЯ ОСТАНОВКА WI-FI / ПРОЦЕСС / БАТАРЕЯ)
    // =========================================================================
    property bool watcherArmed: false
    // "torrent" | "wifi_stop" | "process" | "battery"
    property string watcherMode: "torrent"
    property string watcherTargetAction: "poweroff"

    // Торрент / загрузчик завершил скачивание
    property int torrentHoldSec: 60            // сколько секунд тишины после завершения торрента (30 / 60 / 180)
    property bool torrentWasBusy: false        // видели ли активную загрузку до остановки
    property int torrentActiveCount: 0

    // Полная остановка Wi-Fi / сетевого трафика (именно 0 трафика или обрыв Wi-Fi!)
    property int wifiStopMinutes: 10           // 5 / 10 / 15 / 30 минут полной остановки
    property bool wifiConnected: true
    property string wifiSsid: ""
    property int zeroTrafficElapsedSec: 0      // сколько секунд подряд трафик = 0 (или Wi-Fi отключён)

    // Процесс и батарея
    property string watchedProcessName: "pacman"
    property int batteryThresholdPct: 15
    property int idleHoldElapsedSec: 0

    // Живые метрики сети и процессов
    property real currentRxKBs: 0.0
    property real currentTxKBs: 0.0
    property int prevRxBytes: -1
    property int prevTxBytes: -1
    property real prevNetStampMs: 0
    property string activeDownloadsList: ""
    property bool torrentClientBusy: false
    property bool watchedProcessRunning: false
    property string watcherStatusText: "Готов к запуску"

    readonly property real watcherProgress: {
        if (!watcherArmed) return 0.0;
        if (watcherMode === "wifi_stop") return Math.min(1.0, zeroTrafficElapsedSec / Math.max(1, wifiStopMinutes * 60));
        if (watcherMode === "torrent") return Math.min(1.0, idleHoldElapsedSec / Math.max(1, torrentHoldSec));
        if (watcherMode === "process") return Math.min(1.0, idleHoldElapsedSec / 9.0);
        return 0.0;
    }

    property int graceDurationSec: 15
    property int graceRemainingSec: 0
    property string gracePendingAction: ""
    property string graceReasonText: ""
    readonly property bool isGraceActive: gracePendingAction !== ""
    readonly property real graceProgress: (isGraceActive && graceDurationSec > 0)
                                          ? Math.max(0.0, Math.min(1.0, graceRemainingSec / graceDurationSec))
                                          : 0.0

    // =========================================================================
    // ФУНКЦИИ ФОРМАТИРОВАНИЯ И КОМАНД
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
        if (sec <= 0) return "Никогда";
        if (sec < 60) return sec + " с";
        if (sec < 3600) return Math.round(sec / 60) + " мин";
        let h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60);
        return m > 0 ? (h + "ч " + m + "м") : (h + " ч");
    }

    function fmtClock(ms) {
        let d = new Date(ms);
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function fmtLeft(ms) {
        let s = Math.max(0, Math.ceil(ms / 1000));
        let h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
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
        if (kbs >= 1024) return (kbs / 1024.0).toFixed(1) + " МБ/с";
        if (kbs < 1.5) return "0 КБ/с";
        return Math.round(kbs) + " КБ/с";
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
            flashStatus("Caffeine выключен");
        } else if (mins === 0) {
            keepAwake = true;
            keepAwakeUntil = 0;
            keepAwakeMins = 0;
            flashStatus("Экран не уснёт (до отключения)");
        } else {
            keepAwake = true;
            keepAwakeUntil = Date.now() + mins * 60000;
            keepAwakeMins = mins;
            flashStatus("Caffeine на " + fmtDur(mins * 60));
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
        flashStatus("Таймер установлен на " + fmtClock(target.getTime()));
    }

    // =========================================================================
    // СОХРАНЕНИЕ И ЗАГРУЗКА devx-power.json
    // =========================================================================
    readonly property var powerCfgKeys: [
        "idleEnabled", "screenOffSec", "lockSec", "suspendSec", "respectInhibit",
        "adaptiveIdle", "nightFrom", "nightTo", "nightScreenOffSec",
        "keepAwake", "keepAwakeUntil", "confirmSec", "cmdScreenOff", "cmdScreenOn", "cmdLock",
        "wifiStopMinutes", "torrentHoldSec"
    ]

    function applyPowerCfg(d) {
        if (!d) return;
        for (let i = 0; i < powerCfgKeys.length; i++) {
            let k = powerCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null) powerWindow[k] = d[k];
        }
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
    // ЖИВЫЕ IDLE-МОНИТОРЫ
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
    // ПРОЦЕССЫ ТЕЛЕМЕТРИИ И УМНОГО НАБЛЮДАТЕЛЯ (WI-FI + ТОРРЕНТЫ + ПРОЦЕССЫ)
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
                    let plist = d.procs || [];
                    powerWindow.activeDownloadsList = plist.length > 0 ? plist.join(", ") : "нет активных";
                    powerWindow.torrentActiveCount = d.torCount || 0;
                    // Считаем торрент/загрузку активной, если API видит качающиеся торренты ИЛИ запущен загрузчик с трафиком > 30 КБ/с
                    let hasDownloaderProc = plist.some(p => ["qbittorrent", "transmission-daemon", "transmission-gtk", "deluge", "deluged", "aria2c", "steam", "wget", "curl"].indexOf(p) >= 0);
                    powerWindow.torrentClientBusy = (powerWindow.torrentActiveCount > 0) || (hasDownloaderProc && powerWindow.currentRxKBs >= 30);
                    powerWindow.watchedProcessRunning = plist.indexOf(powerWindow.watchedProcessName) >= 0;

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
        let days = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"];
        let months = ["янв", "фев", "мар", "апр", "мая", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"];
        powerWindow.clockDateStr = days[now.getDay()] + ", " + now.getDate() + " " + months[now.getMonth()];
        if (keepAwake && keepAwakeUntil > 0 && nowMs >= keepAwakeUntil) {
            keepAwake = false;
            keepAwakeUntil = 0;
            keepAwakeMins = -1;
            savePowerCfg();
            flashStatus("Caffeine завершён");
        }
    }

    function refreshStatus() {
        updateClock();
        if (!statusProc.running) statusProc.running = true;
    }

    function evaluateWatcher() {
        if (watcherMode === "torrent") {
            // Торрент / загрузка завершена: ждём пока качается, затем отсчитываем контрольную тишину
            if (torrentClientBusy) {
                torrentWasBusy = true;
                idleHoldElapsedSec = 0;
                watcherStatusText = (torrentActiveCount > 0
                    ? ("Качается торрентов: " + torrentActiveCount)
                    : "Идёт загрузка") + " · ↓ " + formatSpeed(currentRxKBs);
            } else {
                idleHoldElapsedSec += 3;
                watcherStatusText = (torrentWasBusy ? "Загрузка завершена! Проверка: " : "Ожидание тишины: ")
                                    + idleHoldElapsedSec + "с / " + torrentHoldSec + "с";
                if (idleHoldElapsedSec >= torrentHoldSec) {
                    watcherArmed = false;
                    idleHoldElapsedSec = 0;
                    torrentWasBusy = false;
                    beginGraceCountdown(watcherTargetAction, "Торрент / загрузка завершена");
                }
            }
        } else if (watcherMode === "wifi_stop") {
            // ИМЕННО ПОЛНАЯ ОСТАНОВКА WI-FI / СЕТИ (RX <= 2 KB/s и TX <= 2 KB/s — ноль передачи, либо Wi-Fi отключён!)
            let trafficStopped = (!wifiConnected) || (currentRxKBs <= 2.0 && currentTxKBs <= 2.0);
            let targetSec = wifiStopMinutes * 60;
            if (trafficStopped) {
                zeroTrafficElapsedSec += 3;
                watcherStatusText = (!wifiConnected ? "Wi-Fi отключён: " : "Сеть стоит на нуле: ")
                                    + fmtLeft(zeroTrafficElapsedSec * 1000) + " / " + fmtLeft(targetSec * 1000);
                if (zeroTrafficElapsedSec >= targetSec) {
                    watcherArmed = false;
                    zeroTrafficElapsedSec = 0;
                    beginGraceCountdown(watcherTargetAction, "Wi-Fi / сеть остановлена " + wifiStopMinutes + " мин");
                }
            } else {
                zeroTrafficElapsedSec = 0;
                watcherStatusText = "Сеть активна (↓ " + formatSpeed(currentRxKBs) + " · ↑ " + formatSpeed(currentTxKBs) + ")";
            }
        } else if (watcherMode === "process") {
            if (!watchedProcessRunning) {
                idleHoldElapsedSec += 3;
                watcherStatusText = watchedProcessName + " завершён (" + idleHoldElapsedSec + "с / 9с)";
                if (idleHoldElapsedSec >= 9) {
                    watcherArmed = false;
                    idleHoldElapsedSec = 0;
                    beginGraceCountdown(watcherTargetAction, "Процесс " + watchedProcessName + " завершён");
                }
            } else {
                idleHoldElapsedSec = 0;
                watcherStatusText = "Ждём завершения " + watchedProcessName + "…";
            }
        } else if (watcherMode === "battery") {
            let discharging = SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging";
            if (discharging && SystemState.batteryPercent <= batteryThresholdPct) {
                watcherArmed = false;
                beginGraceCountdown(watcherTargetAction, "Заряд батареи <= " + batteryThresholdPct + "%");
            } else {
                watcherStatusText = SystemState.hasBattery
                    ? ("Батарея " + SystemState.batteryPercent + "% (порог " + batteryThresholdPct + "%)")
                    : "Батарея не обнаружена";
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
        flashStatus("Автодействие отменено");
    }

    Timer {
        interval: 40
        running: powerWindow.visible && Theme.uiAllowAnims
        repeat: true
        onTriggered: {
            let step = (powerWindow.isConfirming || powerWindow.isGraceActive) ? 0.16 : 0.045;
            powerWindow.corePulseAngle = (powerWindow.corePulseAngle + step) % (Math.PI * 2);
            powerHeaderInst.powerLogoCanvas.requestPaint();
        }
    }

    Timer {
        interval: (powerWindow.visible || powerWindow.keepAwakeUntil > 0) ? 1000 : 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: powerWindow.updateClock()
    }

    Timer {
        interval: 10000
        running: powerWindow.visible
        repeat: true
        onTriggered: if (!statusProc.running) statusProc.running = true
    }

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
                powerWindow.beginGraceCountdown(powerWindow.timerTargetAction, "Таймер завершён");
            }
        }
    }

    Timer {
        interval: 3000
        running: powerWindow.watcherArmed || (powerWindow.visible && powerWindow.centerTab === 0)
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!watcherProbeProc.running) watcherProbeProc.running = true
    }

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
        flashStatus("Профиль: " + next);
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
            flashStatus("Ночной Eco-режим включён");
        } else {
            Quickshell.execDetached([
                "sh", "-c",
                "mkdir -p \"$HOME/.cache\" && echo 0 > \"$HOME/.cache/devx-on-battery\"; " +
                "hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; " +
                "hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"
            ]);
            flashStatus("Ночной Eco-режим выключен");
        }
    }

    function switchCenterTab(idx) {
        let clamped = Math.max(0, Math.min(2, idx));
        if (centerTab === clamped) return;
        tabDir = clamped > centerTab ? 1 : -1;
        centerTab = clamped;
        if (tabAnim === "none" || dur(260) <= 0) {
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
        duration: powerWindow.dur(260)
        easing.type: powerWindow.easeStd
    }

    function selectIndex(idx) {
        if (idx < 0 || idx >= actions.length) return;
        if (currentIndex !== idx) {
            currentIndex = idx;
            if (confirmActionId !== "" && confirmActionId !== actions[idx].id) cancelConfirmation();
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
        if (idx >= 0) triggerAction(actions[idx]);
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
            powerHeaderInst.powerLogoCanvas.requestPaint();
            Qt.callLater(() => { if (powerWindow.isOpen) powerWindow.animShown = true; });
        } else {
            animShown = false;
            cancelConfirmation();
            peekMode = false;
        }
    }

    // =========================================================================
    // ЗАТЕМНЕНИЕ ФОНА (ПРОЗРАЧНОСТЬ ИЗ SETTINGS + PEEK)
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: powerWindow.peekMode
               ? Qt.alpha(powerWindow.cBg, 0.08)
               : Qt.alpha(powerWindow.cBg, powerWindow.solid ? 0.92 : (powerWindow.isDark ? 0.68 : 0.45))
        opacity: consoleShell.opacity
        Behavior on color { ColorAnimation { duration: powerWindow.dur(180) } }
        MouseArea { anchors.fill: parent; onClicked: SystemState.powerMenuOpen = false }
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: powerWindow.isOpen

        Keys.onEscapePressed: powerWindow.handleEscape()
        Keys.onReturnPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onEnterPressed: powerWindow.triggerAction(powerWindow.selectedAction)
        Keys.onLeftPressed: if (powerWindow.currentIndex % 2 === 1) powerWindow.selectIndex(powerWindow.currentIndex - 1)
        Keys.onRightPressed: if (powerWindow.currentIndex % 2 === 0 && powerWindow.currentIndex + 1 < powerWindow.actions.length) powerWindow.selectIndex(powerWindow.currentIndex + 1)
        Keys.onUpPressed: if (powerWindow.currentIndex >= 2) powerWindow.selectIndex(powerWindow.currentIndex - 2)
        Keys.onDownPressed: if (powerWindow.currentIndex + 2 < powerWindow.actions.length) powerWindow.selectIndex(powerWindow.currentIndex + 2)
        Keys.onTabPressed: powerWindow.selectIndex((powerWindow.currentIndex + 1) % powerWindow.actions.length)
        Keys.onBacktabPressed: powerWindow.switchCenterTab((powerWindow.centerTab + 1) % 3)

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) { powerWindow.peekMode = true; event.accepted = true; }
            else if (event.key === Qt.Key_1) { powerWindow.switchCenterTab(0); event.accepted = true; }
            else if (event.key === Qt.Key_2) { powerWindow.switchCenterTab(1); event.accepted = true; }
            else if (event.key === Qt.Key_3) { powerWindow.switchCenterTab(2); event.accepted = true; }
            else if (event.key === Qt.Key_L) { powerWindow.triggerActionByHotkey("lock"); event.accepted = true; }
            else if (event.key === Qt.Key_S) { powerWindow.triggerActionByHotkey("suspend"); event.accepted = true; }
            else if (event.key === Qt.Key_E) { powerWindow.triggerActionByHotkey("logout"); event.accepted = true; }
            else if (event.key === Qt.Key_R) { powerWindow.triggerActionByHotkey("reboot"); event.accepted = true; }
            else if (event.key === Qt.Key_B) { powerWindow.triggerActionByHotkey("uefi"); event.accepted = true; }
            else if (event.key === Qt.Key_P || event.key === Qt.Key_X) { powerWindow.triggerActionByHotkey("poweroff"); event.accepted = true; }
        }
        Keys.onReleased: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) { powerWindow.peekMode = false; event.accepted = true; }
        }

        // =====================================================================
        // СБАЛАНСИРОВАННАЯ БЕНТО-КОНСОЛЬ (НЕ ГИГАНТСКАЯ, БЕЗ ПЕРЕКРЫТИЙ)
        // =====================================================================
        Item {
            id: viewportHost
            readonly property real targetW: Math.min(Math.max(1080, parent.width - 64), 1320)
            readonly property real targetH: Math.min(Math.max(660, parent.height - 64), 780)
            readonly property real fitScale: Math.max(0.45, Math.min((parent.width - 24) / targetW, (parent.height - 24) / targetH, 1.0))
            anchors.centerIn: parent
            width: targetW
            height: targetH
            scale: fitScale
            transformOrigin: Item.Center

            Rectangle {
                id: consoleShell
                anchors.fill: parent
                radius: powerWindow.r(24)
                color: Qt.alpha(powerWindow.cBg, powerWindow.solid ? 1.0 : Math.max(0.24, powerWindow.panelAlpha * 0.94))
                border.width: (powerWindow.isConfirming || powerWindow.isGraceActive) ? 2 : 1
                border.color: (powerWindow.isConfirming || powerWindow.isGraceActive) ? powerWindow.cDanger : powerWindow.cBorder
                antialiasing: true
                clip: true

                opacity: powerWindow.animShown ? (powerWindow.peekMode ? 0.12 : 1.0) : 0.0
                scale: (powerWindow.animShown || !powerWindow.animWindow)
                       ? (powerWindow.peekMode ? 0.985 : 1.0)
                       : powerWindow.openScale
                transformOrigin: Item.Center

                transform: Translate {
                    y: (powerWindow.animShown || !powerWindow.animWindow) ? 0 : powerWindow.openY
                    Behavior on y {
                        NumberAnimation {
                            duration: powerWindow.animWindow ? powerWindow.dur(220) : 0
                            easing.type: powerWindow.easeEmph
                            easing.overshoot: powerWindow.overshoot
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: powerWindow.animWindow ? powerWindow.dur(145) : 0
                        easing.type: powerWindow.easeStd
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: powerWindow.animWindow ? powerWindow.dur(215) : 0
                        easing.type: powerWindow.easeEmph
                        easing.overshoot: powerWindow.overshoot
                    }
                }
                Behavior on border.color { ColorAnimation { duration: powerWindow.dur(160) } }
                Behavior on color { ColorAnimation { duration: powerWindow.dur(240) } }

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    // 1. ВЕРХНЯЯ ПАНЕЛЬ
                    PowerHeader {
                        id: powerHeaderInst
                        power: powerWindow
                    }

                    // 2. СТРОГАЯ 3-КОЛОНОЧНАЯ БЕНТО-СЕТКА (БЕЗ НАЛОЖЕНИЙ!)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        // ЛЕВАЯ КОЛОНКА (строго 296px): Питание + Caffeine
                        PowerActionsWing {
                            power: powerWindow
                            Layout.preferredWidth: 296
                            Layout.minimumWidth: 296
                            Layout.maximumWidth: 296
                            Layout.fillHeight: true
                        }

                        // ЦЕНТРАЛЬНАЯ КОЛОНКА (всё оставшееся место): Триггеры / Экран и сон / Таймер
                        Rectangle {
                            id: centerDeck
                            Layout.fillWidth: true
                            Layout.minimumWidth: 460
                            Layout.fillHeight: true
                            radius: powerWindow.r(20)
                            color: powerWindow.cCard
                            border.width: 1
                            border.color: (powerWindow.watcherArmed || powerWindow.timerRunning)
                                          ? Qt.alpha(powerWindow.cAccent, 0.55)
                                          : powerWindow.cBorder
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12

                                // Переключатель 3 разделов
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    ColumnLayout {
                                        spacing: 1
                                        Text {
                                            text: powerWindow.centerTab === 0 ? "Умная автоматика"
                                                : (powerWindow.centerTab === 1 ? "Экран и расписание" : "Таймер питания")
                                            font.family: powerWindow.fontUi
                                            font.pixelSize: powerWindow.fs(15)
                                            font.bold: true
                                            color: powerWindow.cText
                                        }
                                        Text {
                                            text: powerWindow.centerTab === 0
                                                  ? "Выключение по завершению торрента, остановке Wi-Fi или процесса"
                                                  : (powerWindow.centerTab === 1
                                                     ? "Автоотключение экрана, блокировка, сон и ночной режим"
                                                     : "Обратный отсчёт или срабатывание в точное время")
                                            font.family: powerWindow.fontUi
                                            font.pixelSize: powerWindow.fs(11)
                                            color: powerWindow.cTextDim
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        height: 36
                                        width: segRow.implicitWidth + 8
                                        radius: powerWindow.r(12)
                                        color: powerWindow.cElevated
                                        border.width: 1
                                        border.color: powerWindow.cBorder

                                        // Скользящий индикатор выбранной вкладки (реактивный под стиль ОС)
                                        Rectangle {
                                            readonly property Item activeBtn: segRep.count > powerWindow.centerTab ? segRep.itemAt(powerWindow.centerTab) : null
                                            visible: activeBtn !== null
                                            x: activeBtn ? (4 + activeBtn.x) : 4
                                            y: 4
                                            width: activeBtn ? activeBtn.width : 0
                                            height: 28
                                            radius: powerWindow.r(9)
                                            color: powerWindow.cAccent
                                            Behavior on x {
                                                enabled: powerWindow.animTabs && powerWindow.dur(220) > 0
                                                NumberAnimation {
                                                    duration: powerWindow.dur(240)
                                                    easing.type: powerWindow.easeEmph
                                                    easing.overshoot: powerWindow.overshoot * 0.75
                                                }
                                            }
                                            Behavior on width {
                                                enabled: powerWindow.animTabs && powerWindow.dur(220) > 0
                                                NumberAnimation {
                                                    duration: powerWindow.dur(220)
                                                    easing.type: powerWindow.easeStd
                                                }
                                            }
                                        }

                                        Row {
                                            id: segRow
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater {
                                                id: segRep
                                                model: [
                                                    { idx: 0, label: "Триггеры", dot: powerWindow.watcherArmed },
                                                    { idx: 1, label: "Экран",    dot: powerWindow.idleActive },
                                                    { idx: 2, label: "Таймер",   dot: powerWindow.timerRunning }
                                                ]
                                                delegate: Item {
                                                    required property var modelData
                                                    readonly property bool act: powerWindow.centerTab === modelData.idx
                                                    height: 28
                                                    width: segT.implicitWidth + (modelData.dot ? 28 : 20)
                                                    Row {
                                                        anchors.centerIn: parent
                                                        spacing: 5
                                                        Rectangle {
                                                            visible: modelData.dot
                                                            width: 6; height: 6; radius: 3
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            color: act ? powerWindow.onAccent : powerWindow.cSuccess
                                                        }
                                                        Text {
                                                            id: segT
                                                            text: modelData.label
                                                            font.family: powerWindow.fontUi
                                                            font.pixelSize: powerWindow.fs(11)
                                                            font.bold: act
                                                            color: act ? powerWindow.onAccent : powerWindow.cTextDim
                                                            Behavior on color { ColorAnimation { duration: powerWindow.dur(140) } }
                                                        }
                                                    }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: powerWindow.switchCenterTab(modelData.idx) }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ХОСТ ВКЛАДОК С АНИМАЦИЕЙ КАК В SETTINGS (slideX / slideUp / zoom / fade / none)
                                Item {
                                    id: centerTabHost
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    readonly property real k: 1.0 - powerWindow.tabReveal
                                    scale: powerWindow.tabAnim === "zoom" ? (1.0 - 0.05 * k) : 1.0
                                    transform: Translate {
                                        x: powerWindow.tabAnim === "slideX" ? centerTabHost.k * 44 * powerWindow.tabDir : 0
                                        y: powerWindow.tabAnim === "slideUp" ? centerTabHost.k * 26 : 0
                                    }

                                    // ВКЛАДКА 0: УМНЫЕ ТРИГГЕРЫ (ТОРРЕНТ / WI-FI STOP / ПРОЦЕСС / БАТАРЕЯ)
                                    PowerWatcherView {
                                        power: powerWindow
                                        anchors.fill: parent
                                        opacity: powerWindow.tabReveal
                                    }

                                    // ВКЛАДКА 1: ЭКРАН И РАСПИСАНИЕ (IDLE)
                                    Flickable {
                                        id: idleFlick
                                        visible: powerWindow.centerTab === 1
                                        anchors.fill: parent
                                        opacity: powerWindow.tabReveal
                                        contentHeight: idleCol.implicitHeight + 8
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                    ColumnLayout {
                                        id: idleCol
                                        width: idleFlick.width - 4
                                        spacing: 10

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: stCol.implicitHeight + 24
                                            radius: powerWindow.r(15)
                                            color: powerWindow.cElevated
                                            border.width: 1
                                            border.color: powerWindow.cBorder

                                            ColumnLayout {
                                                id: stCol
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 10

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    ColumnLayout {
                                                        Layout.fillWidth: true; spacing: 1
                                                        Text { text: "Автоматическое отключение экрана"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(13); font.bold: true }
                                                        Text { text: "Управление через ext-idle-notify (" + powerWindow.compositor + ")"; color: powerWindow.cTextDim; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(11) }
                                                    }
                                                    PowerToggle { power: powerWindow; checked: powerWindow.idleEnabled; onToggled: (v) => { powerWindow.idleEnabled = v; powerWindow.savePowerCfg(); } }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8
                                                    enabled: powerWindow.idleEnabled
                                                    opacity: enabled ? 1.0 : 0.42

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        Text { text: "Гасить экран через"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(12); font.bold: true }
                                                        Item { Layout.fillWidth: true }
                                                        Text { text: powerWindow.fmtDur(powerWindow.screenOffSec); color: powerWindow.cAccent; font.family: powerWindow.fontMono; font.pixelSize: 11; font.bold: true }
                                                    }
                                                    PowerSegmentedTrack {
                                                        power: powerWindow
                                                        currentValue: powerWindow.screenOffSec
                                                        items: [
                                                            { value: 0, label: "Нет" },
                                                            { value: 30, label: "30с" },
                                                            { value: 60, label: "1м" },
                                                            { value: 120, label: "2м" },
                                                            { value: 300, label: "5м" },
                                                            { value: 600, label: "10м" },
                                                            { value: 900, label: "15м" },
                                                            { value: 1800, label: "30м" },
                                                            { value: 3600, label: "1ч" }
                                                        ]
                                                        onSelected: (v) => { powerWindow.screenOffSec = v; powerWindow.savePowerCfg(); }
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        Text { text: "Блокировать через"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(12); font.bold: true }
                                                        Item { Layout.fillWidth: true }
                                                        Text { text: powerWindow.fmtDur(powerWindow.lockSec); color: powerWindow.cAccent; font.family: powerWindow.fontMono; font.pixelSize: 11; font.bold: true }
                                                    }
                                                    PowerSegmentedTrack {
                                                        power: powerWindow
                                                        currentValue: powerWindow.lockSec
                                                        items: [
                                                            { value: 0, label: "Нет" },
                                                            { value: 60, label: "1м" },
                                                            { value: 300, label: "5м" },
                                                            { value: 600, label: "10м" },
                                                            { value: 900, label: "15м" },
                                                            { value: 1800, label: "30м" },
                                                            { value: 3600, label: "1ч" }
                                                        ]
                                                        onSelected: (v) => { powerWindow.lockSec = v; powerWindow.savePowerCfg(); }
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        Text { text: "Уходить в сон через"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(12); font.bold: true }
                                                        Item { Layout.fillWidth: true }
                                                        Text { text: powerWindow.fmtDur(powerWindow.suspendSec); color: powerWindow.cAccent; font.family: powerWindow.fontMono; font.pixelSize: 11; font.bold: true }
                                                    }
                                                    PowerSegmentedTrack {
                                                        power: powerWindow
                                                        currentValue: powerWindow.suspendSec
                                                        items: [
                                                            { value: 0, label: "Нет" },
                                                            { value: 900, label: "15м" },
                                                            { value: 1800, label: "30м" },
                                                            { value: 3600, label: "1ч" },
                                                            { value: 7200, label: "2ч" },
                                                            { value: 10800, label: "3ч" }
                                                        ]
                                                        onSelected: (v) => { powerWindow.suspendSec = v; powerWindow.savePowerCfg(); }
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        ColumnLayout {
                                                            Layout.fillWidth: true; spacing: 1
                                                            Text { text: "Не гасить при видео и играх"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(12); font.bold: true }
                                                            Text { text: "Учитывать системные запреты сна (inhibit)"; color: powerWindow.cTextDim; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(10) }
                                                        }
                                                        PowerToggle { power: powerWindow; checked: powerWindow.respectInhibit; onToggled: (v) => { powerWindow.respectInhibit = v; powerWindow.savePowerCfg(); } }
                                                    }
                                                }
                                            }
                                        }

                                        // Ночное расписание
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: adCol.implicitHeight + 24
                                            radius: powerWindow.r(15)
                                            color: powerWindow.cElevated
                                            border.width: 1
                                            border.color: powerWindow.cBorder

                                            ColumnLayout {
                                                id: adCol
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    ColumnLayout {
                                                        Layout.fillWidth: true; spacing: 1
                                                        Text { text: "Адаптивный ночной график"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(13); font.bold: true }
                                                        Text { text: "Сейчас: " + (powerWindow.isNight && powerWindow.adaptiveIdle ? "Ночь" : "День") + " → " + powerWindow.fmtDur(powerWindow.effScreenOff); color: powerWindow.cTextDim; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(11) }
                                                    }
                                                    PowerToggle { power: powerWindow; checked: powerWindow.adaptiveIdle; onToggled: (v) => { powerWindow.adaptiveIdle = v; powerWindow.savePowerCfg(); } }
                                                }

                                                ColumnLayout {
                                                    visible: powerWindow.adaptiveIdle
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    RowLayout {
                                                        Layout.fillWidth: true; spacing: 8
                                                        Text { text: "Ночные часы"; color: powerWindow.cText; font.family: powerWindow.fontUi; font.pixelSize: powerWindow.fs(12); font.bold: true }
                                                        Item { Layout.fillWidth: true }
                                                        Rectangle {
                                                            height: 26; width: 74; radius: powerWindow.r(8); color: powerWindow.cCard; border.width: 1; border.color: powerWindow.cBorder
                                                            RowLayout {
                                                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                                                Text { text: "-"; color: powerWindow.cTextDim; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { powerWindow.nightFrom = (powerWindow.nightFrom + 23) % 24; powerWindow.savePowerCfg(); } } }
                                                                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: powerWindow.pad2(powerWindow.nightFrom) + ":00"; color: powerWindow.cText; font.family: powerWindow.fontMono; font.pixelSize: 10; font.bold: true }
                                                                Text { text: "+"; color: powerWindow.cTextDim; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { powerWindow.nightFrom = (powerWindow.nightFrom + 1) % 24; powerWindow.savePowerCfg(); } } }
                                                            }
                                                        }
                                                        Text { text: "→"; color: powerWindow.cTextDim }
                                                        Rectangle {
                                                            height: 26; width: 74; radius: powerWindow.r(8); color: powerWindow.cCard; border.width: 1; border.color: powerWindow.cBorder
                                                            RowLayout {
                                                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                                                Text { text: "-"; color: powerWindow.cTextDim; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { powerWindow.nightTo = (powerWindow.nightTo + 23) % 24; powerWindow.savePowerCfg(); } } }
                                                                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: powerWindow.pad2(powerWindow.nightTo) + ":00"; color: powerWindow.cText; font.family: powerWindow.fontMono; font.pixelSize: 10; font.bold: true }
                                                                Text { text: "+"; color: powerWindow.cTextDim; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { powerWindow.nightTo = (powerWindow.nightTo + 1) % 24; powerWindow.savePowerCfg(); } } }
                                                            }
                                                        }
                                                    }

                                                    PowerSegmentedTrack {
                                                        power: powerWindow
                                                        trackHeight: 28
                                                        currentValue: powerWindow.nightScreenOffSec
                                                        items: [
                                                            { value: 15, label: "15с" },
                                                            { value: 30, label: "30с" },
                                                            { value: 60, label: "1м" },
                                                            { value: 120, label: "2м" },
                                                            { value: 300, label: "5м" },
                                                            { value: 600, label: "10м" }
                                                        ]
                                                        onSelected: (v) => { powerWindow.nightScreenOffSec = v; powerWindow.savePowerCfg(); }
                                                    }

                                                    Item {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 26
                                                        Row {
                                                            id: timelineRow
                                                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                            height: 12; spacing: 2
                                                            Repeater {
                                                                model: 24
                                                                delegate: Rectangle {
                                                                    required property int index
                                                                    width: Math.max(4, (timelineRow.width - 46) / 24)
                                                                    height: 12; radius: 3
                                                                    color: powerWindow.inRange(index, powerWindow.nightFrom, powerWindow.nightTo)
                                                                           ? Qt.alpha(powerWindow.cAccent, 0.78)
                                                                           : Qt.alpha(powerWindow.cText, 0.12)
                                                                    border.width: index === powerWindow.nowHour ? 2 : 0
                                                                    border.color: powerWindow.cText
                                                                }
                                                            }
                                                        }
                                                        Text { anchors.left: parent.left; anchors.bottom: parent.bottom; text: "00:00"; color: powerWindow.cTextDim; font.family: powerWindow.fontMono; font.pixelSize: 9 }
                                                        Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: "12:00"; color: powerWindow.cTextDim; font.family: powerWindow.fontMono; font.pixelSize: 9 }
                                                        Text { anchors.right: parent.right; anchors.bottom: parent.bottom; text: "24:00"; color: powerWindow.cTextDim; font.family: powerWindow.fontMono; font.pixelSize: 9 }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                    // ВКЛАДКА 2: ТАЙМЕР
                                    PowerTimerView {
                                        power: powerWindow
                                        anchors.fill: parent
                                        opacity: powerWindow.tabReveal
                                    }
                                }
                            }
                        }

                        // ПРАВАЯ КОЛОНКА (строго 276px — НИКОГДА не перекрывает центр!)
                        PowerTelemetryWing {
                            power: powerWindow
                            Layout.preferredWidth: 276
                            Layout.minimumWidth: 276
                            Layout.maximumWidth: 276
                            Layout.fillHeight: true
                        }
                    }
                }
            }
        }
    }
}
