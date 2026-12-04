import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "system"
    property string icon: "󰍛"
    property string label: "SYSTEM"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Геометрия HUD-деки (фиксированная высота без прыжков) ---
    readonly property int gridGap: 6
    readonly property int animFast: 120
    readonly property int animSmooth: 220
    readonly property real expandedHeight: 122

    // Активный режим левого экрана HUD:
    // 0 = Осциллограф CPU/RAM, 1 = Top-3 RAM, 2 = Диски / и /home + NVMe, 3 = Здоровье АКБ и циклы
    property int activeScreen: 0

    // --- Безопасные пороги батареи ---
    readonly property int saveThresholdPct: (typeof Config !== "undefined" && Config && typeof Config.batteryConservationThreshold === "number")
                                            ? Config.batteryConservationThreshold : 80
    readonly property int lowAlertPct: (typeof Config !== "undefined" && Config && typeof Config.batteryLowAlertPercent === "number")
                                       ? Config.batteryLowAlertPercent : 20

    // --- 1. История 32 точек для двухслойного осциллографа CPU и RAM ---
    property var cpuHistory: [18,20,24,22,26,30,28,25,22,20,24,29,34,31,27,23,21,20,22,25,28,26,23,21,20,22,24,23,21,20,22,21]
    property var ramHistory: [46,46,47,47,48,48,49,49,50,50,50,51,51,51,52,52,52,52,53,53,53,53,54,54,54,54,54,55,55,55,55,55]

    // --- 2. Поядерная матрица, частота CPU и iGPU ---
    property var coreLoads: []
    property var _prevCoreTotals: []
    property var _prevCoreIdles: []
    property string cpuFreqGhz: "-- GHz"
    property int igpuTemp: -1

    // --- 3. RAM, ZRAM и Топ-3 процесса ---
    property real zramRatio: 0.0
    property string zramText: "0G"
    property var topRamProcs: []

    // --- 4. Disk I/O, NVMe Temp и разделы / и /home ---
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

    // --- 5. Батарея ---
    property string powerWattsText: "0.0W"
    property string batTimeLeft: "--"
    property bool conservationMode: false
    property int batHealthPct: -1
    property int batCycles: -1
    property bool _lowBatAlerted: false

    // --- 6. Профили питания & Кулеры ---
    property string powerProfile: "balanced"
    property int fanRpm: 0
    property bool fanPwmWritable: false
    property double fanBoostEndMs: 0
    property int fanBoostLeftSec: 0
    readonly property bool fanBoostActive: fanBoostEndMs > 0

    // --- 7. Система ---
    property string kernelShort: "linux"
    property bool kernelRebootNeeded: false
    property int pkgUpdatesCount: 0
    property int zombieCount: 0
    property var failedUnits: []

    // --- 8. USB-накопители ---
    property string _knownBlockDevs: ""
    property string lastUsbDev: ""
    property string lastUsbLabel: ""

    // --- 9. Переключатель утилит мониторинга ---
    readonly property var monitorTools: ["BTOP", "HTOP", "NVTOP", "LOGS"]
    property int monitorToolIdx: 0

    readonly property bool isCharging: {
        let st = (SystemState.batteryStatus || "").toLowerCase();
        return st.indexOf("charg") !== -1 && st.indexOf("discharg") === -1;
    }

    onExpandedChanged: {
        if (expanded) {
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
            if (!slowPollProc.running) slowPollProc.running = true;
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
        interval: 750
        onTriggered: {
            if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
        }
    }

    function triggerFanBoost() {
        if (!fanPwmWritable && !fanBoostActive) {
            root.requestBurst("󰈐", "FAN EC LOCKED", "#F59E0B", 2800, "");
            return;
        }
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
                    root.conservationMode = (bt[2].trim() === "1");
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
        running: root.expanded || root.fanBoostActive
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.expanded && !fastTelemetryProc.running) {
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
    // КОМПАКТНЫЙ ВИД В БАРЕ
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.pkgUpdatesCount > 20 || root.failedUnits.length > 0 || root.zombieCount > 0
            width: 5
            height: 5
            radius: 2
            color: (root.failedUnits.length > 0 || root.zombieCount > 0) ? "#F43F5E" : "#38BDF8"

            SequentialAnimation on opacity {
                running: root.failedUnits.length > 0 || root.zombieCount > 0
                loops: Animation.Infinite
                NumberAnimation { to: 0.25; duration: 450 }
                NumberAnimation { to: 1.0; duration: 450 }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
                text: "CPU " + SystemState.cpuUsage + "%"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
            }
            Text {
                text: "·"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textSecondary
            }
            Text {
                text: SystemState.cpuTemp + "°C"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: root.thermalColor(SystemState.cpuTemp)
            }
            Text {
                text: "·"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textSecondary
            }
            Text {
                text: "RAM " + SystemState.ramPercent + "%"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: "#38BDF8"
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД: АВИАЦИОННЫЙ HUD / ОСЦИЛЛОГРАФ (SPLIT TELEMETRY DECK 60/40)
    // =========================================================================
    property Component expandedView: Item {
        id: hudRoot
        implicitHeight: root.expandedHeight
        focus: root.expanded

        Keys.onDigit1Pressed: root.activeScreen = 0
        Keys.onDigit2Pressed: root.activeScreen = 1
        Keys.onDigit3Pressed: root.activeScreen = 2
        Keys.onDigit4Pressed: root.activeScreen = 3
        Keys.onLeftPressed: root.activeScreen = (root.activeScreen + 3) % 4
        Keys.onRightPressed: root.activeScreen = (root.activeScreen + 1) % 4

        // Фоновые действия: двойной клик копирует fastfetch, ПКМ меняет профиль питания
        MouseArea {
            anchors.fill: parent
            z: 0
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) root.cyclePowerProfile();
            }
            onDoubleClicked: root.copyFastfetchSummary()
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.gridGap
            spacing: 6
            z: 5

            // =================================================================
            // ЛЕВАЯ ЗОНА (60%): ЕДИНЫЙ МНОГОСЛОЙНЫЙ ОСЦИЛЛОГРАФ + 4 ЭКРАНА HUD
            // =================================================================
            Rectangle {
                id: leftDeck
                Layout.fillWidth: true
                Layout.preferredWidth: 6
                Layout.fillHeight: true
                radius: 4
                color: Qt.rgba(0.03, 0.05, 0.08, 0.62)
                border.width: 1
                border.color: deckHover.hovered ? Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.45)
                                                : Qt.rgba(1, 1, 1, 0.12)
                clip: true

                Behavior on border.color { ColorAnimation { duration: root.animFast } }

                HoverHandler { id: deckHover }

                // Прокрутка колеса мыши циклически меняет 4 экрана осциллографа
                WheelHandler {
                    onWheel: (event) => {
                        let dir = event.angleDelta.y > 0 ? -1 : 1;
                        root.activeScreen = (root.activeScreen + dir + 4) % 4;
                    }
                }

                // Клик по левому экрану переключает режим без изменения высоты
                MouseArea {
                    anchors.fill: parent
                    z: 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeScreen = (root.activeScreen + 1) % 4
                }

                // Угловые авиационные видоискатели HUD
                Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 7; height: 1; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 1; height: 7; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 7; height: 1; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 1; height: 7; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 7; height: 1; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; height: 7; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 7; height: 1; color: Theme.accentPrimary; opacity: 0.7 }
                Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; height: 7; color: Theme.accentPrimary; opacity: 0.7 }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 3
                    z: 2

                    // ---------------------------------------------------------
                    // ВЕРХНЯЯ ПАНЕЛЬ ТЕЛЕМЕТРИИ HUD (ИНДИКАТОР РЕЖИМА + ДАННЫЕ)
                    // ---------------------------------------------------------
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 15
                        spacing: 5

                        readonly property var modeTitles: ["01·SCOPE", "02·PROCS", "03·DISKS", "04·POWER"]

                        Rectangle {
                            radius: 2
                            implicitWidth: modeBadgeTxt.implicitWidth + 8
                            implicitHeight: 14
                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.4)

                            Text {
                                id: modeBadgeTxt
                                anchors.centerIn: parent
                                text: parent.parent.modeTitles[root.activeScreen]
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                        }

                        // Сводка справа в шапке в зависимости от выбранного экрана
                        Row {
                            visible: root.activeScreen === 0
                            spacing: 6
                            Text {
                                text: "CPU " + SystemState.cpuUsage + "%"
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                            }
                            Text {
                                text: root.cpuFreqGhz
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                            Text {
                                text: "RAM " + SystemState.ramPercent + "%"
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: "#38BDF8"
                            }
                        }

                        Row {
                            visible: root.activeScreen === 1
                            spacing: 6
                            Text {
                                text: "TOP-3 MEM"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: "#38BDF8"
                            }
                            Text {
                                text: "ZRAM " + root.zramText
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: Theme.accentPrimary
                            }
                        }

                        Row {
                            visible: root.activeScreen === 2
                            spacing: 6
                            Text {
                                text: "DISK " + SystemState.diskPercent + "%"
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary
                            }
                            Text {
                                text: "NVMe " + (root.nvmeTemp >= 0 ? (root.nvmeTemp + "°C") : "N/A")
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.nvmeTemp >= 70 ? "#F43F5E" : (root.nvmeTemp >= 55 ? "#F59E0B" : Theme.textPrimary)
                            }
                        }

                        Row {
                            visible: root.activeScreen === 3
                            spacing: 6
                            Text {
                                text: "HEALTH " + (root.batHealthPct >= 0 ? (root.batHealthPct + "%") : "N/A")
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: root.batHealthPct >= 80 ? "#22C55E" : (root.batHealthPct >= 0 ? "#F59E0B" : Theme.textSecondary)
                            }
                            Text {
                                text: root.batCycles >= 0 ? (root.batCycles + " CYCLES") : ""
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // 4 индикаторные точки экранов
                        Row {
                            spacing: 3
                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    width: root.activeScreen === index ? 9 : 4
                                    height: 4
                                    radius: 1
                                    color: root.activeScreen === index ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.22)
                                    Behavior on width { NumberAnimation { duration: root.animFast } }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ЦЕНТРАЛЬНАЯ ОБЛАСТЬ ЭКРАНА HUD (4 РЕЖИМА БЕЗ ИЗМЕНЕНИЯ ВЫСОТЫ)
                    // ---------------------------------------------------------
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // === ЭКРАН 0: МНОГОСЛОЙНЫЙ ОСЦИЛЛОГРАФ (CPU + RAM) ===
                        Item {
                            anchors.fill: parent
                            visible: root.activeScreen === 0

                            Canvas {
                                id: dualScopeCanvas
                                anchors.fill: parent
                                antialiasing: true

                                readonly property color cpuCol: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                                readonly property color ramCol: "#38BDF8"

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()

                                Connections {
                                    target: root
                                    function onCpuHistoryChanged() { if (root.expanded && root.activeScreen === 0) dualScopeCanvas.requestPaint(); }
                                    function onRamHistoryChanged() { if (root.expanded && root.activeScreen === 0) dualScopeCanvas.requestPaint(); }
                                    function onActiveScreenChanged() { if (root.activeScreen === 0) dualScopeCanvas.requestPaint(); }
                                    function onExpandedChanged() { if (root.expanded && root.activeScreen === 0) dualScopeCanvas.requestPaint(); }
                                }

                                onPaint: {
                                    var w = width;
                                    var h = height;
                                    if (w <= 4 || h <= 4) return;
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, w, h);

                                    // 1. Координатная сетка HUD
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.06)";
                                    ctx.lineWidth = 1;
                                    var rows = 4;
                                    for (var r = 1; r < rows; r++) {
                                        var gy = Math.round((h / rows) * r) + 0.5;
                                        ctx.beginPath();
                                        ctx.moveTo(0, gy);
                                        ctx.lineTo(w, gy);
                                        ctx.stroke();
                                    }
                                    var cols = 8;
                                    for (var c = 1; c < cols; c++) {
                                        var gx = Math.round((w / cols) * c) + 0.5;
                                        ctx.beginPath();
                                        ctx.moveTo(gx, 0);
                                        ctx.lineTo(gx, h);
                                        ctx.stroke();
                                    }

                                    // Центральная ось прицела
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.12)";
                                    ctx.beginPath();
                                    ctx.moveTo(0, Math.round(h * 0.5) + 0.5);
                                    ctx.lineTo(w, Math.round(h * 0.5) + 0.5);
                                    ctx.stroke();

                                    function drawTrace(pts, col, lineWidth, fillAlpha) {
                                        if (!pts || pts.length < 2) return;
                                        var count = pts.length;
                                        var stepX = w / (count - 1);

                                        // Заливка под кривой
                                        ctx.beginPath();
                                        ctx.moveTo(0, h);
                                        for (var i = 0; i < count; i++) {
                                            var val = Math.max(0, Math.min(100, pts[i] || 0));
                                            var px = i * stepX;
                                            var py = h - (val / 100.0) * (h - 6) - 3;
                                            ctx.lineTo(px, py);
                                        }
                                        ctx.lineTo(w, h);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, fillAlpha);
                                        ctx.fill();

                                        // Основная линия осциллографа
                                        ctx.beginPath();
                                        var lastX = 0;
                                        var lastY = h;
                                        for (var j = 0; j < count; j++) {
                                            var v = Math.max(0, Math.min(100, pts[j] || 0));
                                            var x = j * stepX;
                                            var y = h - (v / 100.0) * (h - 6) - 3;
                                            if (j === 0) ctx.moveTo(x, y);
                                            else ctx.lineTo(x, y);
                                            lastX = x;
                                            lastY = y;
                                        }
                                        ctx.strokeStyle = col;
                                        ctx.lineWidth = lineWidth;
                                        ctx.lineJoin = "round";
                                        ctx.stroke();

                                        // Светящаяся точка луча на правом крае
                                        ctx.beginPath();
                                        ctx.arc(lastX - 1.5, lastY, 2.5, 0, Math.PI * 2);
                                        ctx.fillStyle = col;
                                        ctx.fill();
                                    }

                                    // Сначала рисуем RAM (голубой фон), поверх — CPU (акцентный луч)
                                    drawTrace(root.ramHistory, ramCol, 1.4, 0.12);
                                    drawTrace(root.cpuHistory, cpuCol, 1.8, 0.18);
                                }
                            }

                            // Метки шкалы HUD поверх сетки
                            Text {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: 2
                                text: "100%"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Qt.rgba(1, 1, 1, 0.32)
                            }
                            Text {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.margins: 2
                                text: "0%"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Qt.rgba(1, 1, 1, 0.32)
                            }
                        }

                        // === ЭКРАН 1: TOP-3 ПРОЦЕССА ПО ПОТРЕБЛЕНИЮ RAM ===
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 2
                            visible: root.activeScreen === 1

                            Repeater {
                                model: root.topRamProcs
                                delegate: Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    readonly property real memVal: parseFloat(modelData.mem) || 0

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 2
                                        color: Qt.rgba(1, 1, 1, 0.04)
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(4, parent.width * Math.min(1.0, memVal / 35.0))
                                        radius: 2
                                        color: index === 0 ? Qt.rgba(0.22, 0.74, 0.97, 0.24) : Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.14)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 5
                                        anchors.rightMargin: 5
                                        Text {
                                            text: "0" + (index + 1) + "  " + modelData.name
                                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: index === 0
                                            color: index === 0 ? Theme.textPrimary : Theme.textSecondary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: modelData.mem
                                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                            color: index === 0 ? "#38BDF8" : Theme.textPrimary
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.topRamProcs.length === 0
                                text: "SCANNING MEMORY TABLE..."
                                font.family: Theme.fontMono; font.pixelSize: 9
                                color: Theme.textSecondary
                                Layout.alignment: Qt.AlignCenter
                            }
                        }

                        // === ЭКРАН 2: ДИСКИ / И /home + NVMe °C + USB ===
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 4
                            visible: root.activeScreen === 2

                            // Полоса заполнения основного раздела
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 16

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * Math.max(0.02, Math.min(1.0, SystemState.diskPercent / 100.0))
                                    radius: 2
                                    color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary
                                    opacity: 0.35
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Text {
                                        text: "ROOT FREE: " + root.rootSpace
                                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "HOME FREE: " + root.homeSpace
                                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                        color: Theme.accentPrimary
                                    }
                                }
                            }

                            // Статус USB накопителя с кнопкой монтирования
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 6

                                Text {
                                    text: root.lastUsbDev !== ""
                                          ? ("USB: " + root.lastUsbDev.replace("/dev/", "") + " [" + root.lastUsbLabel + "]")
                                          : "USB BUS: NO EXTERNAL MEDIA"
                                    font.family: Theme.fontMono; font.pixelSize: 9
                                    color: root.lastUsbDev !== "" ? "#38BDF8" : Theme.textSecondary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    visible: root.lastUsbDev !== ""
                                    z: 10
                                    radius: 2
                                    implicitWidth: usbBtnTxt.implicitWidth + 8
                                    implicitHeight: 16
                                    color: usbBtnHover.hovered ? "#38BDF8" : Qt.rgba(0.22, 0.74, 0.97, 0.2)
                                    border.width: 1
                                    border.color: "#38BDF8"
                                    Text {
                                        id: usbBtnTxt
                                        anchors.centerIn: parent
                                        text: "MOUNT"
                                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                        color: usbBtnHover.hovered ? Theme.bgBase : "#38BDF8"
                                    }
                                    HoverHandler { id: usbBtnHover }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.mountLastUsb()
                                    }
                                }
                            }
                        }

                        // === ЭКРАН 3: ЗДОРОВЬЕ АКБ, ЦИКЛЫ И АВТОНОМНОСТЬ ===
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 4
                            visible: root.activeScreen === 3

                            // Полоса износа / здоровья аккумулятора
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 16

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * Math.max(0.05, Math.min(1.0, (root.batHealthPct >= 0 ? root.batHealthPct : 100) / 100.0))
                                    radius: 2
                                    color: root.batHealthPct >= 80 ? "#22C55E" : "#F59E0B"
                                    opacity: 0.35
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Text {
                                        text: "CELL CAPACITY: " + (root.batHealthPct >= 0 ? (root.batHealthPct + "%") : "N/A")
                                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                        color: root.batHealthPct >= 80 ? "#22C55E" : "#F59E0B"
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: root.batCycles >= 0 ? ("CYCLES: " + root.batCycles) : "CYCLES: --"
                                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 8

                                Text {
                                    text: (root.isCharging ? "CHG ETA: " : "REM TIME: ") + root.batTimeLeft
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: root.isCharging ? "#22C55E" : Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "DRAW: " + root.powerWattsText
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: root.isCharging ? "#22C55E" : "#38BDF8"
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // НИЖНЯЯ ПОЛОСА HUD: ДВУХСТОРОННИЙ ЭКВАЛАЙЗЕР DISK R/W + МАТРИЦА ПОТОКОВ CPU
                    // ---------------------------------------------------------
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                        spacing: 6

                        // Скорость чтения R:
                        Text {
                            text: "R:" + root.diskReadRate
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: root.diskReadActivity > 0.03 ? "#38BDF8" : Theme.textSecondary
                        }

                        // Двухсторонний эквалайзер Disk R/W (от центра влево = Read, вправо = Write)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8

                            Rectangle {
                                anchors.fill: parent
                                radius: 1
                                color: Qt.rgba(1, 1, 1, 0.06)
                            }
                            // Центральная разделительная риска
                            Rectangle {
                                anchors.centerIn: parent
                                width: 1
                                height: 10
                                color: Qt.rgba(1, 1, 1, 0.35)
                            }
                            // Левое плечо (Read)
                            Rectangle {
                                anchors.right: parent.horizontalCenter
                                anchors.rightMargin: 1
                                anchors.verticalCenter: parent.verticalCenter
                                height: 5
                                width: Math.max(2, (parent.width * 0.5 - 2) * root.diskReadActivity)
                                color: "#38BDF8"
                                Behavior on width { NumberAnimation { duration: 180 } }
                            }
                            // Правое плечо (Write)
                            Rectangle {
                                anchors.left: parent.horizontalCenter
                                anchors.leftMargin: 1
                                anchors.verticalCenter: parent.verticalCenter
                                height: 5
                                width: Math.max(2, (parent.width * 0.5 - 2) * root.diskWriteActivity)
                                color: "#22C55E"
                                Behavior on width { NumberAnimation { duration: 180 } }
                            }
                        }

                        // Скорость записи W:
                        Text {
                            text: "W:" + root.diskWriteRate
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: root.diskWriteActivity > 0.03 ? "#22C55E" : Theme.textSecondary
                        }

                        Rectangle { width: 1; height: 10; color: Qt.rgba(1, 1, 1, 0.16) }

                        // Матрица потоков CPU (живые вертикальные микро-столбики для каждого потока)
                        Row {
                            spacing: 2
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: root.coreLoads
                                delegate: Item {
                                    width: 3
                                    height: 12

                                    Rectangle {
                                        anchors.fill: parent
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                    }
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: Math.max(2, Math.round(parent.height * Math.max(0.08, Math.min(1.0, modelData))))
                                        color: modelData >= 0.85 ? "#F43F5E" : (modelData >= 0.6 ? "#F59E0B" : Theme.accentPrimary)
                                        Behavior on height { NumberAnimation { duration: 160 } }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ПРАВАЯ ЗОНА (40%): ТАКТИЧЕСКИЙ ПУЛЬТ (СТЕК ИЗ 3 ТУМБЛЕРОВ)
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 4
                Layout.fillHeight: true
                spacing: 4

                // -------------------------------------------------------------
                // ТУМБЛЕР 1: ПИТАНИЕ (BAT %, ВАТТЫ, SAVE 80%, ПРОФИЛЬ BAL/PERF/SAVER)
                // -------------------------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.10)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 6
                        spacing: 4

                        Column {
                            spacing: 1
                            Layout.fillWidth: true
                            Text {
                                text: "BAT " + SystemState.batteryPercent + "%"
                                font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                color: root.isCharging ? "#22C55E" : (SystemState.batteryPercent < root.lowAlertPct ? "#F43F5E" : Theme.textPrimary)
                            }
                            Text {
                                text: root.powerWattsText + " · " + root.batTimeLeft
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                        }

                        // Тумблер SAVE 80%
                        Rectangle {
                            radius: 3
                            implicitWidth: saveBtnTxt.implicitWidth + 8
                            implicitHeight: 20
                            color: root.conservationMode ? "#22C55E" : (saveHover.hovered ? Qt.rgba(0.13, 0.77, 0.37, 0.25) : Qt.rgba(1, 1, 1, 0.06))
                            border.width: 1
                            border.color: root.conservationMode ? "#22C55E" : Qt.rgba(1, 1, 1, 0.16)
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            Text {
                                id: saveBtnTxt
                                anchors.centerIn: parent
                                text: root.conservationMode ? ("SAVE " + root.saveThresholdPct + "%") : "100%"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.conservationMode ? Theme.bgBase : Theme.textPrimary
                            }
                            HoverHandler { id: saveHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleConservationMode()
                            }
                        }

                        // Тумблер профиля питания BAL / PERF / SAVER
                        Rectangle {
                            readonly property color pCol: root.powerProfile === "power-saver" ? "#38BDF8" : (root.powerProfile === "performance" ? "#F43F5E" : Theme.accentPrimary)
                            radius: 3
                            implicitWidth: profBtnTxt.implicitWidth + 8
                            implicitHeight: 20
                            color: profHover.hovered ? pCol : Qt.rgba(pCol.r, pCol.g, pCol.b, 0.16)
                            border.width: 1
                            border.color: pCol
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            Text {
                                id: profBtnTxt
                                anchors.centerIn: parent
                                text: root.powerProfile === "power-saver" ? "SAVER" : (root.powerProfile === "performance" ? "PERF" : "BAL")
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: profHover.hovered ? Theme.bgBase : parent.pCol
                            }
                            HoverHandler { id: profHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cyclePowerProfile()
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // ТУМБЛЕР 2: ОХЛАЖДЕНИЕ (CPU/iGPU °C, КРЫЛЬЧАТКА RPM, FAN MAX 2M)
                // -------------------------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: root.fanBoostActive ? "#38BDF8" : Qt.rgba(1, 1, 1, 0.10)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 6
                        spacing: 5

                        Column {
                            spacing: 1
                            Layout.fillWidth: true
                            Row {
                                spacing: 5
                                Text {
                                    text: "CPU " + SystemState.cpuTemp + "°"
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: root.thermalColor(SystemState.cpuTemp)
                                }
                                Text {
                                    text: "GPU " + (root.igpuTemp >= 0 ? (root.igpuTemp + "°") : "--")
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: root.igpuTemp >= 0 ? root.thermalColor(root.igpuTemp) : Theme.textSecondary
                                }
                            }
                            Row {
                                spacing: 4
                                Text {
                                    id: fanBladeIcon
                                    text: "󰈐"
                                    font.family: Theme.fontMono; font.pixelSize: 9
                                    color: root.fanBoostActive ? "#38BDF8" : Theme.textSecondary

                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: root.fanBoostActive ? 450 : 1600
                                        loops: Animation.Infinite
                                        running: root.expanded && (root.fanRpm > 0 || root.fanBoostActive)
                                    }
                                }
                                Text {
                                    text: root.fanRpm > 0 ? (root.fanRpm + " RPM") : "AUTO"
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                    color: root.fanBoostActive ? "#38BDF8" : Theme.textSecondary
                                }
                            }
                        }

                        // Тумблер FAN MAX 2M
                        Rectangle {
                            radius: 3
                            implicitWidth: fanBtnTxt.implicitWidth + 8
                            implicitHeight: 20
                            color: root.fanBoostActive ? "#38BDF8" : (fanHover.hovered ? Qt.rgba(0.22, 0.74, 0.97, 0.25) : Qt.rgba(1, 1, 1, 0.06))
                            border.width: 1
                            border.color: root.fanBoostActive ? "#38BDF8" : Qt.rgba(1, 1, 1, 0.16)
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            Text {
                                id: fanBtnTxt
                                anchors.centerIn: parent
                                text: root.fanBoostActive ? ("MAX " + root.fanBoostLeftSec + "s") : "FAN MAX"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.fanBoostActive ? Theme.bgBase : "#38BDF8"
                            }
                            HoverHandler { id: fanHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.triggerFanBoost()
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // ТУМБЛЕР 3: УТИЛИТЫ (BTOP/HTOP/NVTOP/LOGS, TRIM, ЯДРО, SYSTEMD)
                // -------------------------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: root.failedUnits.length > 0 ? "#F43F5E" : Qt.rgba(1, 1, 1, 0.10)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 6
                        spacing: 4

                        // Левая часть: Ядро + статус systemd (кликабельно для фикса упавшего юнита)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    text: (root.kernelRebootNeeded ? "REBOOT " : "") + root.kernelShort
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                    color: root.kernelRebootNeeded ? "#F59E0B" : Theme.textPrimary
                                }
                                Text {
                                    text: root.failedUnits.length > 0
                                          ? ("FIX: " + root.failedUnits[0])
                                          : (root.zombieCount > 0 ? ("ZOMB: " + root.zombieCount) : ("UPD:" + root.pkgUpdatesCount + " · OK"))
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: root.failedUnits.length > 0
                                    color: root.failedUnits.length > 0 ? "#F43F5E" : (root.zombieCount > 0 ? "#F59E0B" : "#22C55E")
                                    elide: Text.ElideRight
                                    width: parent.parent.width
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.failedUnits.length > 0
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.restartFailedUnit(root.failedUnits[0])
                            }
                        }

                        // Тумблер TRIM (сброс кэшей RAM)
                        Rectangle {
                            radius: 3
                            implicitWidth: trimBtnTxt.implicitWidth + 8
                            implicitHeight: 20
                            color: trimHover.hovered ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.06)
                            border.width: 1
                            border.color: trimHover.hovered ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.16)
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            Text {
                                id: trimBtnTxt
                                anchors.centerIn: parent
                                text: "TRIM"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: trimHover.hovered ? Theme.bgBase : Theme.textPrimary
                            }
                            HoverHandler { id: trimHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.trimRamCaches()
                            }
                        }

                        // Тумблер BTOP / HTOP / NVTOP / LOGS (колесо меняет утилиту)
                        Rectangle {
                            radius: 3
                            implicitWidth: toolBtnTxt.implicitWidth + 8
                            implicitHeight: 20
                            color: toolHover.hovered ? Theme.accentPrimary : Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                            border.width: 1
                            border.color: Theme.accentPrimary
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            Text {
                                id: toolBtnTxt
                                anchors.centerIn: parent
                                text: root.monitorTools[root.monitorToolIdx] + " ↻"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: toolHover.hovered ? Theme.bgBase : Theme.accentPrimary
                            }
                            HoverHandler { id: toolHover }
                            WheelHandler {
                                onWheel: (event) => {
                                    let dir = event.angleDelta.y > 0 ? -1 : 1;
                                    root.monitorToolIdx = (root.monitorToolIdx + dir + root.monitorTools.length) % root.monitorTools.length;
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.launchMonitorTool()
                            }
                        }
                    }
                }
            }
        }
    }
}