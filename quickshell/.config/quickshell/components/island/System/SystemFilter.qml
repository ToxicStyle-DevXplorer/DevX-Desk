pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
    property alias fastTelemetryProc: _fastTelemetryProc
    property string filterId: "system"
    property string icon: "󰍛"
    property string label: "SYSTEM"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    property bool hasActiveInput: false
    property double _ignorePollUntilMs: 0
    property bool _pkgCheckedOnce: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property string islandHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/island_helper"
    readonly property string telemetryHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/telemetry_helper"

    // --- Геометрия и анимации ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(120)
    readonly property int animSmooth: root.sty.dur(220)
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
        if (expanded && isCurrentTab) {
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            if (!_fastTelemetryProc.running) _fastTelemetryProc.running = true;
            if (!slowPollProc.running) slowPollProc.running = true;
            if (!_pkgCheckedOnce && !pkgUpdatesProc.running) {
                _pkgCheckedOnce = true;
                pkgUpdatesProc.running = true;
            }
        } else if (!expanded) {
            activeDrawer = "";
        }
    }

    onIsCurrentTabChanged: {
        if (isCurrentTab) {
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            if (!_fastTelemetryProc.running) _fastTelemetryProc.running = true;
            if (!slowPollProc.running) slowPollProc.running = true;
            if (!_pkgCheckedOnce && !pkgUpdatesProc.running) {
                _pkgCheckedOnce = true;
                pkgUpdatesProc.running = true;
            }
        } else {
            activeDrawer = "";
        }
    }

    onIsCompactTabChanged: {
        if (isCompactTab && !slowPollProc.running) {
            slowPollProc.running = true;
        }
    }

    Component.onCompleted: {
        if (isCurrentTab || isCompactTab) {
            if (!slowPollProc.running) slowPollProc.running = true;
        }
    }

    Component.onDestruction: {
        batVerifyTimer.stop();
        fastPollTimer.stop();
        slowPollTimer.stop();
        pkgUpdatesTimer.stop();
        if (sensorDetectProc.running) sensorDetectProc.running = false;
        if (slowPollProc.running) slowPollProc.running = false;
        if (pkgUpdatesProc.running) pkgUpdatesProc.running = false;
    }

    Connections {
        target: SystemState
        function onBatteryPercentChanged() {
            let pct = SystemState.batteryPercent;
            let lowThresh = root.lowAlertPct;
            if (pct > 0 && pct < lowThresh && !root.isCharging) {
                if (!root._lowBatAlerted) {
                    root._lowBatAlerted = true;
                    root.requestBurst("󰂃", pct + "% LEFT", root.sty.dangerSolid, 5000, "");
                }
            } else if (pct >= lowThresh + 3 || root.isCharging) {
                root._lowBatAlerted = false;
            }
        }
    }

    function thermalColor(val) {
        if (val >= 85) return root.sty.dangerSolid;
        if (val >= 60) return root.sty.warningSolid;
        return root.sty.accent;
    }

    function toggleDrawer(name) {
        activeDrawer = (activeDrawer === name) ? "" : name;
    }

    function spinReactorLogo() {
        if (!root.sty.allowAnims) return;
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
        duration: root.sty.dur(420)
        easing.type: Easing.OutBack
    }

    // --- Системные действия (нативные C++20 хелперы без sh) ---
    function onMiddleAction() {
        launchMonitorTool();
    }

    function launchMonitorTool() {
        let tool = monitorTools[monitorToolIdx];
        root.requestCollapse();
        if (tool === "BTOP") {
            SystemState.openTaskManager();
        } else {
            Quickshell.execDetached([root.islandHelperPath, "--sys-action", "launch-tool", tool]);
        }
    }

    function cyclePowerProfile() {
        let next = powerProfile === "power-saver" ? "balanced" : (powerProfile === "balanced" ? "performance" : "power-saver");
        powerProfile = next;
        Quickshell.execDetached([root.telemetryHelperPath, "set-profile", next]);
        let col = next === "power-saver" ? root.sty.info : (next === "performance" ? root.sty.dangerSolid : root.sty.accent);
        let lbl = next === "power-saver" ? "SAVER" : (next === "performance" ? "PERF" : "BALANCED");
        root.requestBurst("󱐋", lbl, col, 3000, "");
    }

    function toggleConservationMode() {
        let nextState = !conservationMode;
        let threshVal = nextState ? String(root.saveThresholdPct) : "100";
        root._ignorePollUntilMs = Date.now() + 3000;
        conservationMode = nextState;

        Quickshell.execDetached([root.telemetryHelperPath, "set-charge-limit", threshVal]);
        batVerifyTimer.restart();
        root.requestBurst("󰂄", nextState ? ("SAVE " + root.saveThresholdPct + "%") : "LIMIT 100%", root.sty.successSolid, 3000, "");
    }

    Timer {
        id: batVerifyTimer
        interval: 3100
        onTriggered: {
            if (root.isCurrentTab && !_fastTelemetryProc.running) _fastTelemetryProc.running = true;
        }
    }

    function triggerFanBoost() {
        if (!fanPwmWritable && !fanBoostActive) {
            root.requestBurst("󰈐", "FAN EC LOCKED", root.sty.warningSolid, 2800, "");
            return;
        }
        root._ignorePollUntilMs = Date.now() + 2500;
        if (fanBoostActive) {
            fanBoostEndMs = 0;
            fanBoostLeftSec = 0;
            Quickshell.execDetached([root.telemetryHelperPath, "set-fan", "auto"]);
            return;
        }
        fanBoostEndMs = Date.now() + 120000;
        fanBoostLeftSec = 120;
        Quickshell.execDetached([root.telemetryHelperPath, "set-fan", "max"]);
        root.requestBurst("󰈐", "FAN MAX 2M", root.sty.info, 3500, "");
    }

    function trimRamCaches() {
        Quickshell.execDetached([root.islandHelperPath, "--sys-action", "trim-ram"]);
        root.requestBurst("󰃢", "RAM TRIMMED", root.sty.accent, 3000, "");
    }

    function copyFastfetchSummary() {
        Quickshell.execDetached([root.islandHelperPath, "--sys-action", "copy-specs"]);
        root.requestBurst("󰆏", "SPECS COPIED", root.sty.successSolid, 3000, "");
    }

    function restartFailedUnit(unitName) {
        if (!unitName) return;
        Quickshell.execDetached([root.islandHelperPath, "--sys-action", "restart-unit", String(unitName)]);
        root.requestBurst("󰑐", "RESTARTING", root.sty.accent, 2500, "");
        if (!slowPollProc.running) slowPollProc.running = true;
    }

    function mountLastUsb() {
        if (!lastUsbDev) return;
        let cleanDev = lastUsbDev.replace(/[^a-zA-Z0-9/_-]/g, "");
        Quickshell.execDetached([root.islandHelperPath, "--sys-action", "mount-usb", cleanDev]);
        root.requestBurst("󰕓", "MOUNTING USB", root.sty.info, 3000, "");
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (ТОЛЬКО КОГДА ВИДЖЕТ РАСКРЫТ)
    // =========================================================================
    QtObject {
        id: _fastTelemetryProc
        property bool running: false
        property real _batPower: 0
        property real _batCurr: 0
        property real _batVolt: 0
        property real _batEn: 0
        property real _batFull: 1
        property real _batCharge: 0
        property real _batChargeFull: 0
        property string _batSt: ""

        function _updateBatCalc() {
            let pw = _batPower > 0 ? _batPower : ((_batCurr * _batVolt) / 1000000);
            let enNow = _batEn > 0 ? _batEn : (_fastTelemetryProc._batCharge > 0 && _batVolt > 0 ? (_fastTelemetryProc._batCharge * _batVolt) / 1000000 : 0);
            let enFull = _batFull > 1 ? _batFull : (_fastTelemetryProc._batChargeFull > 0 && _batVolt > 0 ? (_fastTelemetryProc._batChargeFull * _batVolt) / 1000000 : 1);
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
            if (sysFanView.path !== "") sysFanView.reload();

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
    property string _fanRpmPath: ""

    Process {
        id: sensorDetectProc
        running: true
        command: [root.islandHelperPath, "--sys-sensors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim());
                    if (d.bst) root._batStPath = String(d.bst);
                    if (d.bpw) root._batPowerPath = String(d.bpw);
                    if (d.bcu) root._batCurrPath = String(d.bcu);
                    if (d.bvo) root._batVoltPath = String(d.bvo);
                    if (d.ben) root._batEnPath = String(d.ben);
                    if (d.bef) root._batFullPath = String(d.bef);
                    if (d.bcn) root._batChgPath = String(d.bcn);
                    if (d.bcf) root._batChgFullPath = String(d.bcf);
                    if (d.cns) root._consPath = String(d.cns);
                    if (d.gpu) root._igpuTempPath = String(d.gpu);
                    if (d.nvm) root._nvmeTempPath = String(d.nvm);
                    if (d.fan) root._fanRpmPath = String(d.fan);
                    root.fanPwmWritable = !!d.fanPwmWritable;
                } catch (e) {}
            }
        }
    }

    FileView { id: sysBatPowerView; path: root._batPowerPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batPower = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatCurrView; path: root._batCurrPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batCurr = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatVoltView; path: root._batVoltPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batVolt = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatEnView; path: root._batEnPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batEn = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatFullView; path: root._batFullPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batFull = Number(text().trim()) || 1; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatChgView; path: root._batChgPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batCharge = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatChgFullView; path: root._batChgFullPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batChargeFull = Number(text().trim()) || 0; _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysBatStView; path: root._batStPath; blockLoading: false; onLoaded: { _fastTelemetryProc._batSt = text().trim(); _fastTelemetryProc._updateBatCalc(); } }
    FileView { id: sysConsView; path: root._consPath; blockLoading: false; onLoaded: { if (Date.now() > root._ignorePollUntilMs) { let v = parseInt(text().trim(), 10); root.conservationMode = (v === 1 || (v > 1 && v < 100)); } } }
    FileView { id: sysIgpuView; path: root._igpuTempPath; blockLoading: false; onLoaded: { let v = parseInt(text().trim(), 10); root.igpuTemp = v > 0 ? Math.round(v / 1000) : -1; } }
    FileView { id: sysNvmeView; path: root._nvmeTempPath; blockLoading: false; onLoaded: { let v = parseInt(text().trim(), 10); root.nvmeTemp = v > 0 ? Math.round(v / 1000) : -1; } }
    FileView { id: sysFanView; path: root._fanRpmPath; blockLoading: false; onLoaded: { let v = parseInt(text().trim(), 10); root.fanRpm = (!isNaN(v) && v >= 0) ? v : 0; } }

    // =========================================================================
    // 2. ФОНОВЫЙ ОПРОС (ТОЛЬКО ПРИ АКТИВНОЙ ВКЛАДКЕ / КОМПАКТНОМ РЕЖИМЕ)
    // =========================================================================
    Process {
        id: slowPollProc
        command: [root.islandHelperPath, "--sys-slow", root.isCurrentTab ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim());
                    let usbStr = String(d.usbs || "").trim();
                    if (root._knownBlockDevs !== "" && usbStr !== "" && usbStr !== root._knownBlockDevs) {
                        let items = usbStr.split(",").filter(s => s.length > 0);
                        for (let j = 0; j < items.length; j++) {
                            let up = items[j].split(":");
                            let devName = up[0].replace(/[^a-zA-Z0-9_-]/g, "");
                            if (devName !== "" && root._knownBlockDevs.indexOf(devName) === -1) {
                                root.lastUsbDev = "/dev/" + devName;
                                root.lastUsbLabel = up[1] || "DRIVE";
                                let cmd = root.islandHelperPath + " --sys-action mount-usb /dev/" + devName;
                                root.requestBurst("󰕓", "USB " + root.lastUsbLabel, root.sty.info, 6000, cmd);
                            }
                        }
                    } else if (usbStr === "") {
                        root.lastUsbDev = "";
                        root.lastUsbLabel = "";
                    }
                    root._knownBlockDevs = usbStr;

                    let fullK = String(d.kernel || "linux");
                    root.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    root.kernelRebootNeeded = !!d.reboot;

                    root.zombieCount = parseInt(d.zombies, 10) || 0;
                    root.failedUnits = Array.isArray(d.failed) ? d.failed : [];

                    if (d.profile) root.powerProfile = String(d.profile);
                    let hVal = parseInt(d.health, 10);
                    let cVal = parseInt(d.cycles, 10);
                    root.batHealthPct = !isNaN(hVal) ? hVal : -1;
                    root.batCycles = !isNaN(cVal) ? cVal : -1;

                    if (Array.isArray(d.topRam) && d.topRam.length > 0) {
                        root.topRamProcs = d.topRam;
                    }
                    if (d.rootFree && d.rootFree !== "--") {
                        root.rootSpace = String(d.rootFree);
                        root.homeSpace = String(d.homeFree || "--");
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 3. РЕДКИЙ ОПРОС ОБНОВЛЕНИЙ ПАКЕТОВ (РАЗ В 45 МИНУТ ПРИ АКТИВНОСТИ)
    // =========================================================================
    Process {
        id: pkgUpdatesProc
        command: [root.islandHelperPath, "--sys-pkg-updates"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text.trim());
                    root.pkgUpdatesCount = parseInt(d.count, 10) || 0;
                } catch (e) {}
            }
        }
    }

    Timer {
        id: fastPollTimer
        interval: 1500
        running: root.isCurrentTab || root.fanBoostActive
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.isCurrentTab && !_fastTelemetryProc.running) {
                _fastTelemetryProc.running = true;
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
        id: slowPollTimer
        interval: root.isCurrentTab ? 12000 : 60000
        running: root.isCurrentTab || root.isCompactTab
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            if (!slowPollProc.running) slowPollProc.running = true;
        }
    }

    Timer {
        id: pkgUpdatesTimer
        interval: 2700000
        running: root.isCurrentTab || root.isCompactTab
        repeat: true
        triggeredOnStart: false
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
            color: root.hasCriticalDeviation ? root.sty.dangerSolid : root.sty.info
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "CPU " + SystemState.cpuUsage + "%"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            color: root.sty.textDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.cpuTemp + "°C"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(SystemState.cpuTemp)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            color: root.sty.textDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "RAM " + SystemState.ramPercent + "%"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.sty.info
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД: МИНИМАЛИСТИЧНЫЙ РЕАКТОР + ТАКТИЛЬНЫЕ ЧИПЫ + ЛЕНИВЫЕ ДРОВЕРЫ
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

            // ВЕРХНИЙ БАЗОВЫЙ БЛОК (54px + отступы = 66px)
            SystemHeaderBar {
                sysRoot: root
            }

            // ЛЕНИВАЯ ВЫДВИЖНАЯ ПАНЕЛЬ 1: SCOPE (ОСЦИЛЛОГРАФ, ПРОЦЕССЫ, ДИСКИ, АКБ)
            Loader {
                id: scopeDrawerLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 76 : 0
                visible: active
                active: root.isCurrentTab && root.activeDrawer === "scope"
                sourceComponent: SystemScopeDrawer {
                    sysRoot: root
                }
            }

            // ЛЕНИВАЯ ВЫДВИЖНАЯ ПАНЕЛЬ 2: TOOLS (КУЛЕР, TRIM, МОНИТОРЫ, FASTFETCH)
            Loader {
                id: toolsDrawerLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 56 : 0
                visible: active
                active: root.isCurrentTab && root.activeDrawer === "tools"
                sourceComponent: SystemToolsDrawer {
                    sysRoot: root
                }
            }
        }
    }
}
