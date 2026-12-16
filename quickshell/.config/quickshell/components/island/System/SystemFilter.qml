import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

Item {
    id: root
    property alias fastTelemetryProc: fastTelemetryProc
    property string filterId: "system"
    property string icon: "󰍛"
    property string label: "SYSTEM"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    property double _ignorePollUntilMs: 0
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Геометрия и анимации ---
    readonly property int gridGap: 6
    readonly property int animFast: Theme.uiDur(120)
    readonly property int animSmooth: Theme.uiDur(220)
    readonly property real baseExpandedHeight: 66
    readonly property real drawerContentHeight: activeDrawer === "scope" ? 76 : (activeDrawer === "tools" ? 56 : 0)
    readonly property real expandedHeight: baseExpandedHeight + (activeDrawer !== "" ? (drawerContentHeight + gridGap) : 0)

    // Состояние дровера ("", "scope", "tools") и вкладки телеметрии (0..3)
    property string activeDrawer: ""
    property int scopeTab: 0
    property real logoSpinAngle: 0

    // --- Безопасные пороги батареи ---
    readonly property int saveThresholdPct: (typeof Config !== "undefined" && Config && typeof Config.batteryConservationThreshold === "number")
                                            ? Config.batteryConservationThreshold : 80
    readonly property int lowAlertPct: (typeof Config !== "undefined" && Config && typeof Config.batteryLowAlertPercent === "number")
                                       ? Config.batteryLowAlertPercent : 20

    // --- История 32 точек для осциллографа CPU и RAM ---
    property var cpuHistory: [18,20,24,22,26,30,28,25,22,20,24,29,34,31,27,23,21,20,22,25,28,26,23,21,20,22,24,23,21,20,22,21]
    property var ramHistory: [46,46,47,47,48,48,49,49,50,50,50,51,51,51,52,52,52,52,53,53,53,53,54,54,54,54,54,55,55,55,55,55]

    // --- Поядерная матрица, частота CPU и iGPU ---
    property var coreLoads: []
    property var _prevCoreTotals: []
    property var _prevCoreIdles: []
    property string cpuFreqGhz: "-- GHz"
    property int igpuTemp: -1

    // --- RAM, ZRAM и Топ-3 процесса ---
    property real zramRatio: 0.0
    property string zramText: "0G"
    property var topRamProcs: []

    // --- Disk I/O, NVMe Temp и разделы / и /home ---
    property string diskReadRate: "0.0M/s"
    property string diskWriteRate: "0.0M/s"
    property real diskReadActivity: 0.0
    property real diskWriteActivity: 0.0
    property real diskActivity: 0.0
    property int nvmeTemp: -1
    property string rootSpace: "--"
    property string homeSpace: "--"
    property real _prevReadSectors: -1
    property real _prevWriteSectors: -1
    property double _lastIoSampleMs: 0

    // --- Батарея ---
    property string powerWattsText: "0.0W"
    property string batTimeLeft: "--"
    property bool conservationMode: false
    property int batHealthPct: -1
    property int batCycles: -1
    property bool _lowBatAlerted: false

    // --- Профили питания & Кулеры ---
    property string powerProfile: "balanced"
    property int fanRpm: 0
    property bool fanPwmWritable: false
    property double fanBoostEndMs: 0
    property int fanBoostLeftSec: 0
    readonly property bool fanBoostActive: fanBoostEndMs > 0

    // --- Система ---
    property string kernelShort: "linux"
    property bool kernelRebootNeeded: false
    property int pkgUpdatesCount: 0
    property int zombieCount: 0
    property var failedUnits: []

    // --- USB-накопители ---
    property string _knownBlockDevs: ""
    property string lastUsbDev: ""
    property string lastUsbLabel: ""

    // --- Переключатель утилит мониторинга ---
    readonly property var monitorTools: ["BTOP", "HTOP", "NVTOP", "LOGS"]
    property int monitorToolIdx: 0

    readonly property bool isCharging: {
        let st = (SystemState.batteryStatus || "").toLowerCase();
        return st.indexOf("charg") !== -1 && st.indexOf("discharg") === -1;
    }

    readonly property bool hasCriticalDeviation: failedUnits.length > 0 || zombieCount > 0 || kernelRebootNeeded
                                                 || SystemState.cpuTemp >= 85 || SystemState.cpuUsage >= 90

    onExpandedChanged: {
        if (expanded) {
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
            if (!slowPollProc.running) slowPollProc.running = true;
        } else {
            activeDrawer = "";
        }
    }

    Connections {
        target: SystemState
        function onBatteryPercentChanged() {
            let pct = SystemState.batteryPercent;
            let lowThresh = root.lowAlertPct;
            if (pct > 0 && pct < lowThresh && !root.isCharging) {
                if (!root._lowBatAlerted) {
                    root._lowBatAlerted = true;
                    root.requestBurst("󰂃", pct + "% LEFT", "#F43F5E", 5000, "");
                }
            } else if (pct >= lowThresh + 3 || root.isCharging) {
                root._lowBatAlerted = false;
            }
        }
    }

    function thermalColor(val) {
        if (val >= 85) return "#F43F5E";
        if (val >= 60) return "#F59E0B";
        return Theme.uiAccent;
    }

    function toggleDrawer(name) {
        activeDrawer = (activeDrawer === name) ? "" : name;
    }

    function spinReactorLogo() {
        glyphSpinAnim.from = root.logoSpinAngle;
        glyphSpinAnim.to = root.logoSpinAngle + 360;
        glyphSpinAnim.restart();
    }

    function triggerManualRefresh() {
        spinReactorLogo();
        _prevReadSectors = -1;
        _prevWriteSectors = -1;
        if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
        if (!slowPollProc.running) slowPollProc.running = true;
    }

    NumberAnimation {
        id: glyphSpinAnim
        target: root
        property: "logoSpinAngle"
        duration: 420
        easing.type: Easing.OutBack
    }

    // --- Системные действия ---
    function onMiddleAction() {
        launchMonitorTool();
    }

    function launchMonitorTool() {
        let tool = monitorTools[monitorToolIdx];
        root.requestCollapse();
        if (tool === "BTOP") {
            SystemState.openTaskManager();
        } else {
            let cmd = tool === "HTOP" ? "htop" : (tool === "NVTOP" ? "nvtop" : "journalctl -f");
            Quickshell.execDetached(["sh", "-c", "kitty -e $1 || foot $1 || alacritty -e $1", "sh", cmd]);
        }
    }

    function cyclePowerProfile() {
        let next = powerProfile === "power-saver" ? "balanced" : (powerProfile === "balanced" ? "performance" : "power-saver");
        powerProfile = next;
        Quickshell.execDetached(["powerprofilesctl", "set", next]);
        let col = next === "power-saver" ? "#38BDF8" : (next === "performance" ? "#F43F5E" : Theme.uiAccent);
        let lbl = next === "power-saver" ? "SAVER" : (next === "performance" ? "PERF" : "BALANCED");
        root.requestBurst("󱐋", lbl, col, 3000, "");
    }

    function toggleConservationMode() {
        let nextState = !conservationMode;
        let targetVal = nextState ? "1" : "0";
        let threshVal = nextState ? String(root.saveThresholdPct) : "100";
        root._ignorePollUntilMs = Date.now() + 3000;
        conservationMode = nextState;

        let script =
            "FOUND=0; " +
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/class/power_supply/BAT*/charge_control_end_threshold /sys/class/power_supply/BAT*/charge_stop_threshold; do " +
            "  [ -e \"$f\" ] || continue; FOUND=1; " +
            "  case \"$f\" in *threshold) VAL=\"$1\";; *) VAL=\"$2\";; esac; " +
            "  if [ -w \"$f\" ]; then echo \"$VAL\" > \"$f\"; " +
            "  else pkexec sh -c 'echo \"$1\" > \"$2\"' _ \"$VAL\" \"$f\"; fi; " +
            "done; " +
            "[ \"$FOUND\" = '0' ] && exit 1 || exit 0";

        Quickshell.execDetached(["sh", "-c", script, "sh", threshVal, targetVal]);
        batVerifyTimer.restart();
        root.requestBurst("󰂄", nextState ? ("SAVE " + root.saveThresholdPct + "%") : "LIMIT 100%", "#22C55E", 3000, "");
    }

    Timer {
        id: batVerifyTimer
        interval: 3100
        onTriggered: {
            if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
        }
    }

    function triggerFanBoost() {
        if (!fanPwmWritable && !fanBoostActive) {
            root.requestBurst("󰈐", "FAN EC LOCKED", "#F59E0B", 2800, "");
            return;
        }
        root._ignorePollUntilMs = Date.now() + 2500;
        if (fanBoostActive) {
            fanBoostEndMs = 0;
            fanBoostLeftSec = 0;
            Quickshell.execDetached(["sh", "-c", "for f in /sys/class/hwmon/hwmon*/pwm1_enable; do [ -w \"$f\" ] && echo 2 > \"$f\"; done"]);
            return;
        }
        fanBoostEndMs = Date.now() + 120000;
        fanBoostLeftSec = 120;
        Quickshell.execDetached(["sh", "-c", "for f in /sys/class/hwmon/hwmon*/pwm1_enable; do [ -w \"$f\" ] && echo 0 > \"$f\"; done"]);
        root.requestBurst("󰈐", "FAN MAX 2M", "#38BDF8", 3500, "");
    }

    function trimRamCaches() {
        Quickshell.execDetached(["sh", "-c", "sync; echo 3 | pkexec tee /proc/sys/vm/drop_caches >/dev/null 2>&1 || true"]);
        root.requestBurst("󰃢", "RAM TRIMMED", Theme.uiAccent, 3000, "");
    }

    function copyFastfetchSummary() {
        Quickshell.execDetached(["sh", "-c",
            "OUT=$(command -v fastfetch >/dev/null && fastfetch --logo none || uname -a); " +
            "printf '%s' \"$OUT\" | wl-copy"
        ]);
        root.requestBurst("󰆏", "SPECS COPIED", "#22C55E", 3000, "");
    }

    function restartFailedUnit(unitName) {
        if (!unitName) return;
        Quickshell.execDetached(["sh", "-c", "systemctl restart \"$1\" 2>/dev/null || systemctl --user restart \"$1\" 2>/dev/null", "sh", unitName]);
        root.requestBurst("󰑐", "RESTARTING", Theme.uiAccent, 2500, "");
        if (!slowPollProc.running) slowPollProc.running = true;
    }

    function mountLastUsb() {
        if (!lastUsbDev) return;
        let cleanDev = lastUsbDev.replace(/[^a-zA-Z0-9/_-]/g, "");
        Quickshell.execDetached(["sh", "-c", "udisksctl mount -b \"$1\" && xdg-open /run/media/$USER/* 2>/dev/null || true", "sh", cleanDev]);
        root.requestBurst("󰕓", "MOUNTING USB", "#38BDF8", 3000, "");
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (ТОЛЬКО КОГДА ВИДЖЕТ РАСКРЫТ)
    // =========================================================================
    QtObject {
        id: fastTelemetryProc
        property bool running: false
        property real _batPower: 0
        property real _batCurr: 0
        property real _batVolt: 0
        property real _batEn: 0
        property real _batFull: 1
        property string _batSt: ""

        function _updateBatCalc() {
            let pw = _batPower > 0 ? _batPower : ((_batCurr * _batVolt) / 1000000);
            let enNow = _batEn > 0 ? _batEn : (fastTelemetryProc._batCharge > 0 && _batVolt > 0 ? (fastTelemetryProc._batCharge * _batVolt) / 1000000 : 0);
            let enFull = _batFull > 1 ? _batFull : (fastTelemetryProc._batChargeFull > 0 && _batVolt > 0 ? (fastTelemetryProc._batChargeFull * _batVolt) / 1000000 : 1);
            if (pw > 0) {
                let wInt = Math.floor(pw / 100000);
                let wVal = Math.floor(wInt / 10) + "." + (wInt % 10);
                let mins = 0;
                if (_batSt === "Charging") {
                    root.powerWattsText = "+" + wVal + "W";
                    let diff = enFull > enNow ? (enFull - enNow) : 0;
                    mins = Math.floor((diff * 60) / pw);
                } else {
                    root.powerWattsText = "-" + wVal + "W";
                    mins = Math.floor((enNow * 60) / pw);
                }
                let h = Math.floor(mins / 60);
                let m = mins % 60;
                root.batTimeLeft = h > 0 ? (h + "h" + m + "m") : (m + "m");
            } else {
                root.powerWattsText = "0.0W";
                root.batTimeLeft = "--";
            }
        }

        property real _batCharge: 0
        property real _batChargeFull: 0

        function trigger() {
            if (!root.isCurrentTab) return;
            sysStatView.reload();
            sysCpuInfoView.reload();
            sysMemView.reload();
            sysDiskView.reload();
            if (sysBatPowerView.path !== "") sysBatPowerView.reload();
            if (sysBatCurrView.path !== "") sysBatCurrView.reload();
            if (sysBatVoltView.path !== "") sysBatVoltView.reload();
            if (sysBatEnView.path !== "") sysBatEnView.reload();
            if (sysBatFullView.path !== "") sysBatFullView.reload();
            if (sysBatChgView.path !== "") sysBatChgView.reload();
            if (sysBatChgFullView.path !== "") sysBatChgFullView.reload();
            if (sysBatStView.path !== "") sysBatStView.reload();
            if (sysConsView.path !== "") sysConsView.reload();
            if (sysIgpuView.path !== "") sysIgpuView.reload();
            if (sysNvmeView.path !== "") sysNvmeView.reload();

            let cHist = root.cpuHistory.slice(1);
            cHist.push(SystemState.cpuUsage);
            root.cpuHistory = cHist;

            let rHist = root.ramHistory.slice(1);
            rHist.push(SystemState.ramPercent);
            root.ramHistory = rHist;
        }

        onRunningChanged: {
            if (running) {
                trigger();
                running = false;
            }
        }
    }

    FileView {
        id: sysStatView
        path: "/proc/stat"
        blockLoading: false
        onLoaded: {
            let corePairs = [];
            for (let line of text().split("\n")) {
                if (/^cpu\d+\s/.test(line)) {
                    let cols = line.trim().split(/\s+/).slice(1).map(Number);
                    let tot = cols.reduce((a, b) => a + b, 0);
                    let idl = cols[3] || 0;
                    corePairs.push([tot, idl]);
                }
            }
            let count = corePairs.length;
            if (count > 0) {
                let newLoads = new Array(count);
                let newTotals = new Array(count);
                let newIdles = new Array(count);
                for (let i = 0; i < count; i++) {
                    let tot = corePairs[i][0];
                    let idl = corePairs[i][1];
                    newTotals[i] = tot;
                    newIdles[i] = idl;
                    if (root._prevCoreTotals.length > i) {
                        let dTot = tot - root._prevCoreTotals[i];
                        let dIdl = idl - root._prevCoreIdles[i];
                        newLoads[i] = dTot > 0 ? Math.max(0.06, Math.min(1.0, (dTot - dIdl) / dTot)) : 0.06;
                    } else {
                        newLoads[i] = 0.1;
                    }
                }
                root.coreLoads = newLoads;
                root._prevCoreTotals = newTotals;
                root._prevCoreIdles = newIdles;
            }
        }
    }

    FileView {
        id: sysCpuInfoView
        path: "/proc/cpuinfo"
        blockLoading: false
        onLoaded: {
            let fsum = 0;
            let fn = 0;
            for (let line of text().split("\n")) {
                if (line.startsWith("cpu MHz")) {
                    let idx = line.indexOf(":");
                    if (idx !== -1) {
                        fsum += parseFloat(line.slice(idx + 1)) || 0;
                        fn++;
                    }
                }
            }
            root.cpuFreqGhz = fn > 0 ? ((fsum / fn) / 1000).toFixed(2) + "GHz" : "--GHz";
        }
    }

    FileView {
        id: sysMemView
        path: "/proc/meminfo"
        blockLoading: false
        onLoaded: {
            let st = 0;
            let sf = 0;
            for (let line of text().split("\n")) {
                if (line.startsWith("SwapTotal:")) st = parseInt(line.split(/\s+/)[1]) || 0;
                else if (line.startsWith("SwapFree:")) sf = parseInt(line.split(/\s+/)[1]) || 0;
            }
            if (st > 0) {
                root.zramRatio = (st - sf) / st;
                root.zramText = ((st - sf) / 1048576).toFixed(1) + "G";
            } else {
                root.zramRatio = 0;
                root.zramText = "0G";
            }
        }
    }

    FileView {
        id: sysDiskView
        path: "/proc/diskstats"
        blockLoading: false
        onLoaded: {
            let rSec = 0;
            let wSec = 0;
            for (let line of text().split("\n")) {
                let cols = line.trim().split(/\s+/);
                if (cols.length >= 10 && /^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|mmcblk\d+)$/.test(cols[2])) {
                    rSec += Number(cols[5]) || 0;
                    wSec += Number(cols[9]) || 0;
                }
            }
            let nowMs = Date.now();
            if (root._prevReadSectors >= 0 && root._lastIoSampleMs > 0) {
                let dtSec = Math.max(0.5, (nowMs - root._lastIoSampleMs) / 1000.0);
                let rMb = Math.max(0, ((rSec - root._prevReadSectors) * 512) / (dtSec * 1048576));
                let wMb = Math.max(0, ((wSec - root._prevWriteSectors) * 512) / (dtSec * 1048576));
                root.diskReadRate = rMb.toFixed(1) + "M/s";
                root.diskWriteRate = wMb.toFixed(1) + "M/s";
                root.diskReadActivity = Math.min(1.0, rMb / 60.0);
                root.diskWriteActivity = Math.min(1.0, wMb / 60.0);
                root.diskActivity = Math.min(1.0, (rMb + wMb) / 120.0);
            }
            root._prevReadSectors = rSec;
            root._prevWriteSectors = wSec;
            root._lastIoSampleMs = nowMs;
        }
    }

    property string _batPowerPath: ""
    property string _batCurrPath: ""
    property string _batVoltPath: ""
    property string _batEnPath: ""
    property string _batFullPath: ""
    property string _batChgPath: ""
    property string _batChgFullPath: ""
    property string _batStPath: ""
    property string _consPath: ""
    property string _igpuTempPath: ""
    property string _nvmeTempPath: ""

    Process {
        id: sensorDetectProc
        running: true
        command: ["sh", "-c",
            "for d in /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* /sys/class/power_supply/BATT* /sys/class/power_supply/macsmc-battery; do " +
            "  if [ -d \"$d\" ] && [ -r \"$d/status\" ]; then " +
            "    echo \"BST:$d/status\"; " +
            "    [ -r \"$d/power_now\" ] && echo \"BPW:$d/power_now\"; " +
            "    [ -r \"$d/current_now\" ] && echo \"BCU:$d/current_now\"; " +
            "    [ -r \"$d/voltage_now\" ] && echo \"BVO:$d/voltage_now\"; " +
            "    [ -r \"$d/energy_now\" ] && echo \"BEN:$d/energy_now\"; " +
            "    [ -r \"$d/energy_full\" ] && echo \"BEF:$d/energy_full\"; " +
            "    [ -r \"$d/charge_now\" ] && echo \"BCN:$d/charge_now\"; " +
            "    [ -r \"$d/charge_full\" ] && echo \"BCF:$d/charge_full\"; " +
            "    break; " +
            "  fi; " +
            "done; " +
            "for c in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode /sys/class/power_supply/*/charge_control_end_threshold /sys/class/power_supply/*/charge_stop_threshold; do " +
            "  [ -r \"$c\" ] && { echo \"CNS:$c\"; break; }; " +
            "done; " +
            "for h in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$h/name\" ] && [ -r \"$h/temp1_input\" ] || continue; " +
            "  read -r hn < \"$h/name\"; " +
            "  case \"$hn\" in " +
            "    amdgpu|radeon|i915|xe|nouveau) [ -z \"$GOT_GPU\" ] && { echo \"GPU:$h/temp1_input\"; GOT_GPU=1; } ;; " +
            "    nvme|drivetemp) [ -z \"$GOT_NVM\" ] && { echo \"NVM:$h/temp1_input\"; GOT_NVM=1; } ;; " +
            "  esac; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                for (let line of text.trim().split("\n")) {
                    let s = line.trim();
                    if (s.startsWith("BST:")) root._batStPath = s.slice(4);
                    else if (s.startsWith("BPW:")) root._batPowerPath = s.slice(4);
                    else if (s.startsWith("BCU:")) root._batCurrPath = s.slice(4);
                    else if (s.startsWith("BVO:")) root._batVoltPath = s.slice(4);
                    else if (s.startsWith("BEN:")) root._batEnPath = s.slice(4);
                    else if (s.startsWith("BEF:")) root._batFullPath = s.slice(4);
                    else if (s.startsWith("BCN:")) root._batChgPath = s.slice(4);
                    else if (s.startsWith("BCF:")) root._batChgFullPath = s.slice(4);
                    else if (s.startsWith("CNS:")) root._consPath = s.slice(4);
                    else if (s.startsWith("GPU:")) root._igpuTempPath = s.slice(4);
                    else if (s.startsWith("NVM:")) root._nvmeTempPath = s.slice(4);
                }
            }
        }
    }

    FileView { id: sysBatPowerView; path: root._batPowerPath; blockLoading: false; onLoaded: { fastTelemetryProc._batPower = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatCurrView; path: root._batCurrPath; blockLoading: false; onLoaded: { fastTelemetryProc._batCurr = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatVoltView; path: root._batVoltPath; blockLoading: false; onLoaded: { fastTelemetryProc._batVolt = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatEnView; path: root._batEnPath; blockLoading: false; onLoaded: { fastTelemetryProc._batEn = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatFullView; path: root._batFullPath; blockLoading: false; onLoaded: { fastTelemetryProc._batFull = Number(text().trim()) || 1; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatChgView; path: root._batChgPath; blockLoading: false; onLoaded: { fastTelemetryProc._batCharge = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatChgFullView; path: root._batChgFullPath; blockLoading: false; onLoaded: { fastTelemetryProc._batChargeFull = Number(text().trim()) || 0; fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatStView; path: root._batStPath; blockLoading: false; onLoaded: { fastTelemetryProc._batSt = text().trim(); fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysConsView; path: root._consPath; blockLoading: false; onLoaded: { if (Date.now() > root._ignorePollUntilMs) { let v = parseInt(text().trim(), 10); root.conservationMode = (v === 1 || (v > 1 && v < 100)); } } }
    FileView { id: sysIgpuView; path: root._igpuTempPath; blockLoading: false; onLoaded: { let v = parseInt(text().trim(), 10); root.igpuTemp = v > 0 ? Math.round(v / 1000) : -1; } }
    FileView { id: sysNvmeView; path: root._nvmeTempPath; blockLoading: false; onLoaded: { let v = parseInt(text().trim(), 10); root.nvmeTemp = v > 0 ? Math.round(v / 1000) : -1; } }
    

    // =========================================================================
    // 2. ФОНОВЫЙ ОПРОС (12 СЕК): USB, SYSTEMD, ЯДРО, РАЗДЕЛЫ, ТОП RAM
    // =========================================================================
    Process {
        id: slowPollProc
        command: ["sh", "-c",
            "USBS=$(lsblk -rn -o NAME,TRAN,SIZE 2>/dev/null | awk '$2==\"usb\" {printf \"%s:%s,\", $1, $3}'); " +
            "read -r _ _ KVER _ < /proc/version; " +
            "REBOOT=0; [ ! -d \"/lib/modules/$KVER\" ] && REBOOT=1; " +
            "ZOMB=$(awk '$3==\"Z\"{c++} END{print c+0}' /proc/[0-9]*/stat 2>/dev/null); " +
            "FAIL=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | head -n 3 | tr '\\n' ','); " +
            "PROF=$(powerprofilesctl get 2>/dev/null || echo balanced); " +
            "BAT_DIR=$(echo /sys/class/power_supply/BAT* | awk '{print $1}'); " +
            "HEALTH=-1; CYCLES=-1; " +
            "if [ -d \"$BAT_DIR\" ]; then " +
            "  read -r EF < \"$BAT_DIR/energy_full\" 2>/dev/null || read -r EF < \"$BAT_DIR/charge_full\" 2>/dev/null || EF=0; " +
            "  read -r ED < \"$BAT_DIR/energy_full_design\" 2>/dev/null || read -r ED < \"$BAT_DIR/charge_full_design\" 2>/dev/null || ED=0; " +
            "  [ \"${EF:-0}\" -gt 0 ] && [ \"${ED:-0}\" -gt 0 ] 2>/dev/null && HEALTH=$((EF * 100 / ED)); " +
            "  [ -r \"$BAT_DIR/cycle_count\" ] && read -r CYCLES < \"$BAT_DIR/cycle_count\" 2>/dev/null; " +
            "fi; " +
            "if [ \"$1\" = '1' ]; then " +
            "  TOP=$(ps -eo comm,%mem --sort=-%mem --no-headers | head -n 3 | awk '{printf \"%s:%s%%|\", $1, $2}'); " +
            "  DF_R=$(df -h / | awk 'NR==2 {print $4}'); " +
            "  DF_H=$(df -h /home | awk 'NR==2 {print $4}'); " +
            "else " +
            "  TOP=''; DF_R='--'; DF_H='--'; " +
            "fi; " +
            "printf \"%s\\n%s|%s\\n%s|%s\\n%s|%s|%s\\n%s\\n%s|%s\\n\" \"$USBS\" \"$KVER\" \"$REBOOT\" \"$ZOMB\" \"$FAIL\" \"$PROF\" \"$HEALTH\" \"$CYCLES\" \"$TOP\" \"$DF_R\" \"$DF_H\"",
            "sh", root.expanded ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 6) return;

                let usbStr = lines[0].trim();
                if (root._knownBlockDevs !== "" && usbStr !== "" && usbStr !== root._knownBlockDevs) {
                    let items = usbStr.split(",").filter(s => s.length > 0);
                    for (let j = 0; j < items.length; j++) {
                        let up = items[j].split(":");
                        let devName = up[0].replace(/[^a-zA-Z0-9_-]/g, "");
                        if (devName !== "" && root._knownBlockDevs.indexOf(devName) === -1) {
                            root.lastUsbDev = "/dev/" + devName;
                            root.lastUsbLabel = up[1] || "DRIVE";
                            let cmd = "udisksctl mount -b /dev/" + devName + " && xdg-open /run/media/$USER/* 2>/dev/null || true";
                            root.requestBurst("󰕓", "USB " + root.lastUsbLabel, "#38BDF8", 6000, cmd);
                        }
                    }
                } else if (usbStr === "") {
                    root.lastUsbDev = "";
                    root.lastUsbLabel = "";
                }
                root._knownBlockDevs = usbStr;

                let kv = lines[1].split("|");
                if (kv.length >= 2) {
                    let fullK = kv[0];
                    root.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    root.kernelRebootNeeded = (kv[1].trim() === "1");
                }

                let sys = lines[2].split("|");
                if (sys.length >= 2) {
                    root.zombieCount = parseInt(sys[0], 10) || 0;
                    root.failedUnits = sys[1].trim().split(",").filter(s => s.length > 0);
                }

                let pr = lines[3].split("|");
                if (pr.length >= 3) {
                    root.powerProfile = pr[0].trim();
                    let hVal = parseInt(pr[1], 10);
                    let cVal = parseInt(pr[2], 10);
                    root.batHealthPct = !isNaN(hVal) ? hVal : -1;
                    root.batCycles = !isNaN(cVal) ? cVal : -1;
                }

                if (lines[4].trim().length > 0) {
                    let tList = [];
                    let tRaw = lines[4].trim().split("|").filter(s => s.length > 0);
                    for (let i = 0; i < tRaw.length; i++) {
                        let p = tRaw[i].split(":");
                        tList.push({ name: p[0], mem: p[1] || "" });
                    }
                    root.topRamProcs = tList;
                }

                let dfs = lines[5].split("|");
                if (dfs.length >= 2 && dfs[0] !== "--") {
                    root.rootSpace = dfs[0];
                    root.homeSpace = dfs[1];
                }
            }
        }
    }

    // =========================================================================
    // 3. РЕДКИЙ ОПРОС ОБНОВЛЕНИЙ ПАКЕТОВ (РАЗ В 45 МИНУТ)
    // =========================================================================
    Process {
        id: pkgUpdatesProc
        command: ["sh", "-c", "checkupdates 2>/dev/null | wc -l || pacman -Qu 2>/dev/null | wc -l || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.pkgUpdatesCount = parseInt(text.trim(), 10) || 0;
            }
        }
    }

    Timer {
        interval: 1500
        running: root.isCurrentTab || root.fanBoostActive
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.isCurrentTab && !fastTelemetryProc.running) {
                fastTelemetryProc.running = true;
            }
            if (root.fanBoostEndMs > 0) {
                let rem = Math.ceil((root.fanBoostEndMs - Date.now()) / 1000);
                if (rem > 0) {
                    root.fanBoostLeftSec = rem;
                } else {
                    root.triggerFanBoost();
                }
            }
        }
    }

    Timer {
        interval: root.expanded ? 12000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!slowPollProc.running) slowPollProc.running = true;
        }
    }

    Timer {
        interval: 2700000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pkgUpdatesProc.running) pkgUpdatesProc.running = true;
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД В БАРЕ (ТОЛЬКО КЛЮЧЕВЫЕ МЕТРИКИ + ТРЕВОГА ПРИ ОТКЛОНЕНИИ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 5

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasCriticalDeviation || root.pkgUpdatesCount > 40
            width: 5
            height: 5
            radius: 2.5
            color: root.hasCriticalDeviation ? "#F43F5E" : "#38BDF8"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "CPU " + SystemState.cpuUsage + "%"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            color: Theme.uiTextDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.cpuTemp + "°C"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(SystemState.cpuTemp)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            color: Theme.uiTextDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "RAM " + SystemState.ramPercent + "%"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            color: "#38BDF8"
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД: МИНИМАЛИСТИЧНЫЙ РЕАКТОР + ТАКТИЛЬНЫЕ ЧИПЫ + ВЫДВИЖНОЙ ДРОВЕР
    // =========================================================================
    property Component expandedView: Item {
        id: deckRoot
        implicitHeight: root.expandedHeight
        focus: root.isCurrentTab

        Keys.onDigit1Pressed: { root.activeDrawer = "scope"; root.scopeTab = 0; }
        Keys.onDigit2Pressed: { root.activeDrawer = "scope"; root.scopeTab = 1; }
        Keys.onDigit3Pressed: { root.activeDrawer = "scope"; root.scopeTab = 2; }
        Keys.onDigit4Pressed: { root.activeDrawer = "scope"; root.scopeTab = 3; }
        Keys.onEscapePressed: {
            if (root.activeDrawer !== "") root.activeDrawer = "";
            else root.requestCollapse();
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // =================================================================
            // ВЕРХНИЙ БАЗОВЫЙ БЛОК (54px + отступы = 66px)
            // =================================================================
            SystemHeaderBar {
                sysRoot: root
            }

            // =================================================================
            // ВЫДВИЖНАЯ ПАНЕЛЬ 1: SCOPE (ОСЦИЛЛОГРАФ, ПРОЦЕССЫ, ДИСКИ, АКБ)
            // =================================================================
            SystemScopeDrawer {
                sysRoot: root
            }

            // =================================================================
            // ВЫДВИЖНАЯ ПАНЕЛЬ 2: TOOLS (КУЛЕР, TRIM, МОНИТОРЫ, FASTFETCH)
            // =================================================================
            SystemToolsDrawer {
                sysRoot: root
            }
        }
    }
}
