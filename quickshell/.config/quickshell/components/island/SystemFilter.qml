import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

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
    readonly property int animFast: 120
    readonly property int animSmooth: 220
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
        return Theme.accentPrimary;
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
        let col = next === "power-saver" ? "#38BDF8" : (next === "performance" ? "#F43F5E" : Theme.accentPrimary);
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
        root.requestBurst("󰃢", "RAM TRIMMED", Theme.accentPrimary, 3000, "");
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
        root.requestBurst("󰑐", "RESTARTING", Theme.accentPrimary, 2500, "");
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
    Process {
        id: fastTelemetryProc
        command: ["sh", "-c",
            "awk '" +
            "  FILENAME==\"/proc/stat\" && $1 ~ /^cpu[0-9]+$/ { tot=0; for(i=2;i<=NF;i++) tot+=$i; cores=cores tot \":\" $5 \" \" } " +
            "  FILENAME==\"/proc/cpuinfo\" && /^cpu MHz/ { fsum+=$4; fn++ } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapTotal:\" { st=$2 } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapFree:\" { sf=$2 } " +
            "  FILENAME==\"/proc/diskstats\" && $3 ~ /^(nvme0n1|sda|vda)$/ { dr+=$6; dw+=$10 } " +
            "  END { " +
            "    printf \"%s\\n\", cores; " +
            "    if(fn>0) printf \"%.2fGHz\\n\", (fsum/fn)/1000; else print \"--GHz\"; " +
            "    if(st>0) printf \"%.2f|%.1fG\\n\", (st-sf)/st, (st-sf)/1048576; else print \"0.00|0G\"; " +
            "    printf \"%s|%s\\n\", dr+0, dw+0; " +
            "  }' /proc/stat /proc/cpuinfo /proc/meminfo /proc/diskstats; " +
            "BAT_DIR=$(echo /sys/class/power_supply/BAT* | awk '{print $1}'); " +
            "WATTS='0.0W'; BTIME='--'; " +
            "if [ -d \"$BAT_DIR\" ]; then " +
            "  read -r PW < \"$BAT_DIR/power_now\" 2>/dev/null || PW=0; " +
            "  if [ \"${PW:-0}\" -le 0 ] 2>/dev/null; then " +
            "    read -r CUR < \"$BAT_DIR/current_now\" 2>/dev/null || CUR=0; " +
            "    read -r VOL < \"$BAT_DIR/voltage_now\" 2>/dev/null || VOL=0; " +
            "    PW=$(( (CUR * VOL) / 1000000 )); " +
            "  fi; " +
            "  read -r EN < \"$BAT_DIR/energy_now\" 2>/dev/null || read -r EN < \"$BAT_DIR/charge_now\" 2>/dev/null || EN=0; " +
            "  read -r EF < \"$BAT_DIR/energy_full\" 2>/dev/null || read -r EF < \"$BAT_DIR/charge_full\" 2>/dev/null || EF=1; " +
            "  read -r ST < \"$BAT_DIR/status\" 2>/dev/null || ST=''; " +
            "  if [ \"${PW:-0}\" -gt 0 ] 2>/dev/null; then " +
            "    W_INT=$(( PW / 100000 )); " +
            "    W_VAL=\"$((W_INT / 10)).$((W_INT % 10))\"; " +
            "    if [ \"$ST\" = 'Charging' ]; then " +
            "      WATTS=\"+${W_VAL}W\"; " +
            "      DIFF=$(( EF > EN ? EF - EN : 0 )); " +
            "      MINS=$(( (DIFF * 60) / PW )); " +
            "    else " +
            "      WATTS=\"-${W_VAL}W\"; " +
            "      MINS=$(( (EN * 60) / PW )); " +
            "    fi; " +
            "    H=$((MINS/60)); M=$((MINS%60)); " +
            "    [ $H -gt 0 ] && BTIME=\"${H}h${M}m\" || BTIME=\"${M}m\"; " +
            "  fi; " +
            "fi; " +
            "CONS=0; " +
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do [ -r \"$f\" ] && read -r CONS < \"$f\" && break; done; " +
            "if [ \"$CONS\" = '0' ]; then " +
            "  for f in /sys/class/power_supply/BAT*/charge_control_end_threshold /sys/class/power_supply/BAT*/charge_stop_threshold; do " +
            "    if [ -r \"$f\" ]; then read -r TH < \"$f\"; [ \"${TH:-100}\" -lt 100 ] 2>/dev/null && CONS=1; break; fi; " +
            "  done; " +
            "fi; " +
            "IGPU=-1; NVME=-1; FAN=0; PWM_W=0; " +
            "for d in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$d/name\" ] || continue; " +
            "  read -r HNAME < \"$d/name\"; " +
            "  [ \"$HNAME\" = 'amdgpu' ] && [ -r \"$d/temp1_input\" ] && read -r IGPU < \"$d/temp1_input\"; " +
            "  [ \"$HNAME\" = 'nvme' ] && [ -r \"$d/temp1_input\" ] && read -r NVME < \"$d/temp1_input\"; " +
            "  [ -r \"$d/fan1_input\" ] && read -r FAN < \"$d/fan1_input\"; " +
            "  [ -w \"$d/pwm1_enable\" ] && PWM_W=1; " +
            "done; " +
            "printf \"%s|%s|%s\\n%s|%s|%s|%s\\n\" \"$WATTS\" \"$BTIME\" \"$CONS\" \"$IGPU\" \"$NVME\" \"$FAN\" \"$PWM_W\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 6) return;

                let corePairs = lines[0].trim().split(" ").filter(s => s.indexOf(":") !== -1);
                let count = corePairs.length;
                let newLoads = new Array(count);
                let newTotals = new Array(count);
                let newIdles = new Array(count);

                for (let i = 0; i < count; i++) {
                    let sep = corePairs[i].indexOf(":");
                    let tot = Number(corePairs[i].slice(0, sep)) || 0;
                    let idl = Number(corePairs[i].slice(sep + 1)) || 0;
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
                if (count > 0) {
                    root.coreLoads = newLoads;
                    root._prevCoreTotals = newTotals;
                    root._prevCoreIdles = newIdles;
                }

                root.cpuFreqGhz = lines[1].trim();

                let zr = lines[2].split("|");
                if (zr.length >= 2) {
                    root.zramRatio = parseFloat(zr[0]) || 0;
                    root.zramText = zr[1];
                }

                let nowMs = Date.now();
                let dk = lines[3].split("|");
                if (dk.length >= 2) {
                    let rSec = Number(dk[0]) || 0;
                    let wSec = Number(dk[1]) || 0;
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

                let bt = lines[4].split("|");
                if (bt.length >= 3) {
                    root.powerWattsText = bt[0];
                    root.batTimeLeft = bt[1];
                    if (Date.now() > root._ignorePollUntilMs) {
                        root.conservationMode = (bt[2].trim() === "1");
                    }
                }

                let th = lines[5].split("|");
                if (th.length >= 4) {
                    let rawIgpu = parseInt(th[0], 10);
                    let rawNvme = parseInt(th[1], 10);
                    root.igpuTemp = rawIgpu > 0 ? Math.round(rawIgpu / 1000) : -1;
                    root.nvmeTemp = rawNvme > 0 ? Math.round(rawNvme / 1000) : -1;
                    root.fanRpm = parseInt(th[2], 10) || 0;
                    root.fanPwmWritable = (th[3].trim() === "1");
                }

                let cHist = root.cpuHistory.slice(1);
                cHist.push(SystemState.cpuUsage);
                root.cpuHistory = cHist;

                let rHist = root.ramHistory.slice(1);
                rHist.push(SystemState.ramPercent);
                root.ramHistory = rHist;
            }
        }
    }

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
        interval: root.expanded ? 12000 : 25000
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
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Theme.textSecondary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.cpuTemp + "°C"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(SystemState.cpuTemp)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Theme.textSecondary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "RAM " + SystemState.ramPercent + "%"
            font.family: Theme.fontMono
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
