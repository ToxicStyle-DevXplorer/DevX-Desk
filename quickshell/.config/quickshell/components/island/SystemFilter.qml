import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Динамическая высота (118 базовый -> 168 при открытии детальных панелей) ---
    property string activeDrawer: "" // "", "cpu", "ram", "disk", "bat", "health"
    property string _lastDrawer: "cpu"
    readonly property real expandedHeight: activeDrawer !== "" ? 168 : 118

    onActiveDrawerChanged: {
        if (activeDrawer !== "") _lastDrawer = activeDrawer;
    }

    // --- 1. Спарклайны (история 30 точек для CPU и RAM) ---
    property var cpuHistory: [20,22,25,21,24,28,30,27,25,23,22,26,29,31,28,25,24,22,20,23,25,27,24,22,21,23,25,24,22,20]
    property var ramHistory: [45,45,46,46,47,47,48,48,48,49,49,50,50,50,51,51,51,52,52,52,52,53,53,53,53,54,54,54,54,54]

    // --- 2. Динамическая поядерная матрица (любое число потоков CPU) & Частота ---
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

    // Реактивное отслеживание заряда батареи без лишнего поллинга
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
        } else if (activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    Connections {
        target: SystemState
        function onBatteryPercentChanged() {
            let pct = SystemState.batteryPercent;
            let lowThresh = Config.batteryLowAlertPercent;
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
        let targetVal = conservationMode ? "0" : "1";
        let threshVal = conservationMode ? "100" : String(Config.batteryConservationThreshold);
        conservationMode = !conservationMode;
        Quickshell.execDetached(["sh", "-c",
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/class/power_supply/BAT*/charge_control_end_threshold; do " +
            "  if [ -w \"$f\" ]; then " +
            "    case \"$f\" in *threshold) echo \"$1\" > \"$f\";; *) echo \"$2\" > \"$f\";; esac; " +
            "  fi; " +
            "done",
            "sh", threshVal, targetVal
        ]);
        root.requestBurst("󰂄", conservationMode ? ("LIMIT " + Config.batteryConservationThreshold + "%") : "LIMIT 100%", "#22C55E", 3000, "");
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

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (ТОЛЬКО КОГДА ВИДЖЕТ РАСКРЫТ!)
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
            "    if(fn>0) printf \"%.2f GHz\\n\", (fsum/fn)/1000; else print \"-- GHz\"; " +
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
            "    [ $H -gt 0 ] && BTIME=\"${H}h ${M}m\" || BTIME=\"${M}m\"; " +
            "  fi; " +
            "fi; " +
            "CONS=0; " +
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do [ -r \"$f\" ] && read -r CONS < \"$f\" && break; done; " +
            "if [ \"$CONS\" = '0' ]; then " +
            "  for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do " +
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

                // 1. Динамическая поядерная загрузка для любого числа потоков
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

                // 2. Частота CPU
                root.cpuFreqGhz = lines[1].trim();

                // 3. ZRAM
                let zr = lines[2].split("|");
                if (zr.length >= 2) {
                    root.zramRatio = parseFloat(zr[0]) || 0;
                    root.zramText = zr[1];
                }

                // 4. Disk I/O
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
                        root.diskActivity = Math.min(1.0, (rMb + wMb) / 120.0);
                    }
                    root._prevReadSectors = rSec;
                    root._prevWriteSectors = wSec;
                    root._lastIoSampleMs = nowMs;
                }

                // 5. Батарея
                let bt = lines[4].split("|");
                if (bt.length >= 3) {
                    root.powerWattsText = bt[0];
                    root.batTimeLeft = bt[1];
                    root.conservationMode = (bt[2].trim() === "1");
                }

                // 6. Температуры и кулер
                let th = lines[5].split("|");
                if (th.length >= 4) {
                    let rawIgpu = parseInt(th[0], 10);
                    let rawNvme = parseInt(th[1], 10);
                    root.igpuTemp = rawIgpu > 0 ? Math.round(rawIgpu / 1000) : -1;
                    root.nvmeTemp = rawNvme > 0 ? Math.round(rawNvme / 1000) : -1;
                    root.fanRpm = parseInt(th[2], 10) || 0;
                    root.fanPwmWritable = (th[3].trim() === "1");
                }

                // 7. Обновление спарклайнов CPU и RAM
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
            "  DF_R=$(df -h / | awk 'NR==2 {print $4 \" free\"}'); " +
            "  DF_H=$(df -h /home | awk 'NR==2 {print $4 \" free\"}'); " +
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

    // Таймер быстрой телеметрии активен ТОЛЬКО когда виджет раскрыт или активен Fan Boost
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

    // Фоновый таймер работает реже (12 сек при раскрытии, 25 сек в фоне)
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
        interval: 2700000 // раз в 45 минут
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pkgUpdatesProc.running) pkgUpdatesProc.running = true;
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.pkgUpdatesCount > 20 || root.failedUnits.length > 0 || root.zombieCount > 0
            width: 6
            height: 6
            radius: 3
            color: (root.failedUnits.length > 0 || root.zombieCount > 0) ? "#F43F5E" : "#38BDF8"

            SequentialAnimation on opacity {
                running: root.failedUnits.length > 0 || root.zombieCount > 0
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "CPU " + SystemState.cpuUsage + "% · " + SystemState.cpuTemp + "°C · RAM " + SystemState.ramPercent + "%"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
            Behavior on color { ColorAnimation { duration: root.animSmooth } }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        id: sysExpContainer
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)

        MouseArea {
            anchors.fill: parent
            z: 0
            onDoubleClicked: root.copyFastfetchSummary()
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap
            z: 5

            // =================================================================
            // ВЕРХНИЙ РЯД: 4 ИНТЕРАКТИВНЫЕ КАРТОЧКИ + КНОПКА МОНИТОРИНГА
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                // -------------------------------------------------------------
                // КАРТОЧКА 1: CPU (С ПЛАЗМЕННЫМ СПАРКЛАЙНОМ И ПОЯДЕРНОЙ МАТРИЦЕЙ)
                // -------------------------------------------------------------
                Rectangle {
                    id: cpuCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    property color stateCol: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                    border.width: 1
                    border.color: (cpuHover.hovered || root.activeDrawer === "cpu") ? stateCol : Theme.borderDefault
                    scale: cpuMa.pressed ? 0.96 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    SequentialAnimation on border.color {
                        running: SystemState.cpuTemp >= 85
                        loops: Animation.Infinite
                        ColorAnimation { to: "#F43F5E"; duration: 500 }
                        ColorAnimation { to: Theme.borderDefault; duration: 500 }
                    }

                    // Сглаженный плазменный спарклайн CPU
                    Canvas {
                        id: cpuSparkCanvas
                        anchors.fill: parent
                        anchors.margins: 3
                        antialiasing: true
                        opacity: 0.42

                        property var historyData: root.cpuHistory
                        property color lineCol: cpuCard.stateCol
                        onHistoryDataChanged: requestPaint()
                        onLineColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            let ctx = getContext("2d");
                            let w = width, h = height;
                            ctx.clearRect(0, 0, w, h);
                            let pts = historyData;
                            if (!pts || pts.length < 2 || w <= 4 || h <= 4) return;

                            let stepX = w / (pts.length - 1);
                            function ptY(v) {
                                return h - 2 - (Math.max(0, Math.min(100, v)) / 100.0) * (h - 6);
                            }

                            let grad = ctx.createLinearGradient(0, 0, 0, h);
                            grad.addColorStop(0.0, Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.35));
                            grad.addColorStop(1.0, Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.0));

                            ctx.beginPath();
                            ctx.moveTo(0, h);
                            ctx.lineTo(0, ptY(pts[0]));
                            for (let i = 1; i < pts.length; i++) {
                                let x0 = (i - 1) * stepX, y0 = ptY(pts[i - 1]);
                                let x1 = i * stepX, y1 = ptY(pts[i]);
                                let cx = (x0 + x1) * 0.5;
                                ctx.bezierCurveTo(cx, y0, cx, y1, x1, y1);
                            }
                            ctx.lineTo(w, h);
                            ctx.closePath();
                            ctx.fillStyle = grad;
                            ctx.fill();

                            ctx.beginPath();
                            ctx.moveTo(0, ptY(pts[0]));
                            for (let i = 1; i < pts.length; i++) {
                                let x0 = (i - 1) * stepX, y0 = ptY(pts[i - 1]);
                                let x1 = i * stepX, y1 = ptY(pts[i]);
                                let cx = (x0 + x1) * 0.5;
                                ctx.bezierCurveTo(cx, y0, cx, y1, x1, y1);
                            }
                            ctx.strokeStyle = lineCol;
                            ctx.lineWidth = 1.4;
                            ctx.stroke();

                            let lastY = ptY(pts[pts.length - 1]);
                            ctx.beginPath();
                            ctx.arc(w - 1.5, lastY, 2.0, 0, Math.PI * 2);
                            ctx.fillStyle = lineCol;
                            ctx.fill();
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "CPU"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: cpuHover.hovered
                                      ? ("iGPU " + (root.igpuTemp >= 0 ? (root.igpuTemp + "°") : "N/A"))
                                      : (SystemState.cpuTemp + "°C")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: cpuCard.stateCol
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                        }

                        Text {
                            text: SystemState.cpuUsage + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: cpuCard.stateCol
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        Text {
                            text: root.cpuFreqGhz
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                        }

                        // Динамическая поядерная матрица CPU с плавной анимацией нагрузки
                        Row {
                            id: coreMatrixRow
                            Layout.fillWidth: true
                            spacing: 1.5
                            readonly property int coreCount: root.coreLoads.length > 0 ? root.coreLoads.length : 8
                            Repeater {
                                model: coreMatrixRow.coreCount
                                delegate: Rectangle {
                                    width: Math.max(2.0, (coreMatrixRow.width - (coreMatrixRow.coreCount - 1) * 1.5) / coreMatrixRow.coreCount)
                                    height: 3.4
                                    radius: 1.0
                                    property real ld: root.coreLoads[index] !== undefined ? root.coreLoads[index] : 0.1
                                    color: ld > 0.75 ? "#F43F5E" : (ld > 0.4 ? Theme.accentPrimary : Theme.matrixOff)
                                    opacity: 0.35 + 0.65 * ld

                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
                                }
                            }
                        }
                    }

                    HoverHandler { id: cpuHover }
                    MouseArea {
                        id: cpuMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.cyclePowerProfile();
                            } else {
                                root.activeDrawer = (root.activeDrawer === "cpu" ? "" : "cpu");
                            }
                        }
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 2: RAM (С ПЛАЗМЕННЫМ СПАРКЛАЙНОМ И ШКАЛОЙ ZRAM)
                // -------------------------------------------------------------
                Rectangle {
                    id: ramCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    property color stateCol: root.thermalColor(SystemState.ramPercent)
                    border.width: 1
                    border.color: (ramHover.hovered || root.activeDrawer === "ram") ? Theme.accentPrimary : Theme.borderDefault
                    scale: ramMa.pressed ? 0.96 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    // Сглаженный плазменный спарклайн RAM
                    Canvas {
                        id: ramSparkCanvas
                        anchors.fill: parent
                        anchors.margins: 3
                        antialiasing: true
                        opacity: 0.42

                        property var historyData: root.ramHistory
                        property color lineCol: "#38BDF8"
                        onHistoryDataChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            let ctx = getContext("2d");
                            let w = width, h = height;
                            ctx.clearRect(0, 0, w, h);
                            let pts = historyData;
                            if (!pts || pts.length < 2 || w <= 4 || h <= 4) return;

                            let stepX = w / (pts.length - 1);
                            function ptY(v) {
                                return h - 2 - (Math.max(0, Math.min(100, v)) / 100.0) * (h - 6);
                            }

                            let grad = ctx.createLinearGradient(0, 0, 0, h);
                            grad.addColorStop(0.0, Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.35));
                            grad.addColorStop(1.0, Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.0));

                            ctx.beginPath();
                            ctx.moveTo(0, h);
                            ctx.lineTo(0, ptY(pts[0]));
                            for (let i = 1; i < pts.length; i++) {
                                let x0 = (i - 1) * stepX, y0 = ptY(pts[i - 1]);
                                let x1 = i * stepX, y1 = ptY(pts[i]);
                                let cx = (x0 + x1) * 0.5;
                                ctx.bezierCurveTo(cx, y0, cx, y1, x1, y1);
                            }
                            ctx.lineTo(w, h);
                            ctx.closePath();
                            ctx.fillStyle = grad;
                            ctx.fill();

                            ctx.beginPath();
                            ctx.moveTo(0, ptY(pts[0]));
                            for (let i = 1; i < pts.length; i++) {
                                let x0 = (i - 1) * stepX, y0 = ptY(pts[i - 1]);
                                let x1 = i * stepX, y1 = ptY(pts[i]);
                                let cx = (x0 + x1) * 0.5;
                                ctx.bezierCurveTo(cx, y0, cx, y1, x1, y1);
                            }
                            ctx.strokeStyle = lineCol;
                            ctx.lineWidth = 1.4;
                            ctx.stroke();

                            let lastY = ptY(pts[pts.length - 1]);
                            ctx.beginPath();
                            ctx.arc(w - 1.5, lastY, 2.0, 0, Math.PI * 2);
                            ctx.fillStyle = lineCol;
                            ctx.fill();
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "RAM"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text { text: "Z:" + root.zramText; font.family: Theme.fontMono; font.pixelSize: 7; color: "#38BDF8" }
                        }

                        Text {
                            text: SystemState.ramPercent + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: ramCard.stateCol
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        Text {
                            text: SystemState.ramUsedGb + " GB"
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3.4
                            radius: 1.7
                            color: Theme.bgBase
                            Rectangle {
                                width: parent.width * Math.min(1, root.zramRatio)
                                height: parent.height
                                radius: 1.7
                                color: "#38BDF8"
                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                            }
                        }
                    }

                    HoverHandler { id: ramHover }
                    MouseArea {
                        id: ramMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "ram" ? "" : "ram")
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 3: DISK (С ЖИВЫМ ИНДИКАТОРОМ I/O И ЗАПОЛНЕНИЯ)
                // -------------------------------------------------------------
                Rectangle {
                    id: diskCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: (diskHover.hovered || root.activeDrawer === "disk") ? Theme.accentPrimary : Theme.borderDefault
                    scale: diskMa.pressed ? 0.96 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "DISK"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: diskHover.hovered
                                      ? ("NVMe " + (root.nvmeTemp >= 0 ? (root.nvmeTemp + "°") : "N/A"))
                                      : "NVMe"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: diskHover.hovered ? "#F59E0B" : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: SystemState.diskPercent + "%"
                                font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                                color: Theme.accentPrimary
                            }
                            Item { Layout.fillWidth: true }
                            // Пульсирующий индикатор активности I/O
                            Rectangle {
                                width: 5
                                height: 5
                                radius: 2.5
                                color: root.diskActivity > 0.05 ? "#22C55E" : Theme.matrixOff
                                opacity: root.diskActivity > 0.05 ? (0.45 + root.diskActivity * 0.55) : 0.35
                                scale: root.diskActivity > 0.05 ? (0.9 + root.diskActivity * 0.3) : 0.85
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Behavior on scale { NumberAnimation { duration: 180 } }
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }
                        }

                        Text {
                            text: "R:" + root.diskReadRate + " W:" + root.diskWriteRate
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Шкала заполнения диска
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3.4
                            radius: 1.7
                            color: Theme.bgBase
                            Rectangle {
                                width: parent.width * Math.max(0.04, Math.min(1.0, SystemState.diskPercent / 100.0))
                                height: parent.height
                                radius: 1.7
                                color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary
                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                            }
                        }
                    }

                    HoverHandler { id: diskHover }
                    MouseArea {
                        id: diskMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "disk" ? "" : "disk")
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 4: BAT (С АНИМИРОВАННОЙ ШКАЛОЙ ЗАРЯДА)
                // -------------------------------------------------------------
                Rectangle {
                    id: batCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    property color batCol: root.isCharging ? "#22C55E" : (SystemState.batteryPercent < Config.batteryLowAlertPercent ? "#F43F5E" : Theme.accentPrimary)
                    border.width: 1
                    border.color: (batHover.hovered || root.activeDrawer === "bat" || root.activeDrawer === "health")
                                  ? batCol
                                  : (SystemState.batteryPercent < Config.batteryLowAlertPercent && !root.isCharging ? "#F43F5E" : Theme.borderDefault)
                    scale: batMa.pressed ? 0.96 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "BAT"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.conservationMode ? (Config.batteryConservationThreshold + "%") : "100%"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.conservationMode ? "#22C55E" : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                        }

                        Text {
                            text: SystemState.batteryPercent + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: batCard.batCol
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        Text {
                            text: root.powerWattsText + " · " + root.batTimeLeft
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.isCharging ? "#4ADE80" : Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Живая полоса заряда батареи
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3.4
                            radius: 1.7
                            color: Theme.bgBase
                            clip: true

                            Rectangle {
                                id: batFillBar
                                width: parent.width * Math.max(0.04, Math.min(1.0, SystemState.batteryPercent / 100.0))
                                height: parent.height
                                radius: 1.7
                                color: batCard.batCol
                                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                                Behavior on color { ColorAnimation { duration: root.animFast } }

                                // Бегущий блик при зарядке
                                Rectangle {
                                    visible: root.isCharging
                                    width: 14
                                    height: parent.height
                                    radius: 1.7
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                    x: -14
                                    NumberAnimation on x {
                                        running: root.isCharging && root.expanded
                                        from: -14
                                        to: Math.max(14, batFillBar.width)
                                        duration: 1400
                                        loops: Animation.Infinite
                                        easing.type: Easing.InOutQuad
                                    }
                                }
                            }
                        }
                    }

                    HoverHandler { id: batHover }
                    MouseArea {
                        id: batMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "bat" ? "" : "bat")
                        onPressAndHold: root.activeDrawer = "health"
                    }
                }

                // -------------------------------------------------------------
                // КНОПКА МОНИТОРИНГА (С МОРФИНГОМ ИНДИКАТОРОВ)
                // -------------------------------------------------------------
                Rectangle {
                    Layout.preferredHeight: 62
                    Layout.preferredWidth: 46
                    radius: 8
                    color: monHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary
                    scale: monMa.pressed ? 0.92 : (monHover.hovered ? 1.03 : 1.0)

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.monitorTools[root.monitorToolIdx]
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2.5
                            Repeater {
                                model: root.monitorTools.length
                                delegate: Rectangle {
                                    readonly property bool activeTool: index === root.monitorToolIdx
                                    width: activeTool ? 8 : 3
                                    height: 3
                                    radius: 1.5
                                    color: activeTool ? Theme.accentPrimary : Theme.matrixOff

                                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: (event) => {
                            let dir = event.angleDelta.y > 0 ? -1 : 1;
                            root.monitorToolIdx = (root.monitorToolIdx + dir + root.monitorTools.length) % root.monitorTools.length;
                        }
                    }

                    HoverHandler { id: monHover }
                    MouseArea {
                        id: monMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchMonitorTool()
                    }
                }
            }

            // =================================================================
            // НИЖНЯЯ ПАНЕЛЬ ИНСТРУМЕНТОВ (С ТАКТИЛЬНЫМИ АНИМАЦИЯМИ)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                // Профиль питания
                Rectangle {
                    id: profBtn
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: profTxt.implicitWidth + 10
                    radius: 6
                    property color profCol: root.powerProfile === "power-saver" ? "#38BDF8" : (root.powerProfile === "performance" ? "#F43F5E" : Theme.accentPrimary)
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: profCol
                    scale: profMa.pressed ? 0.92 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: profTxt
                        anchors.centerIn: parent
                        text: root.powerProfile === "power-saver" ? "󰌪 SAVER" : (root.powerProfile === "performance" ? "󱐋 PERF" : "󰗑 BAL")
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: profBtn.profCol
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }
                    MouseArea { id: profMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePowerProfile() }
                }

                // Кулер с живым вращением крыльчатки
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: fanRow.implicitWidth + 10
                    radius: 6
                    color: root.fanBoostActive ? "#0284C7" : Theme.bgElevated
                    border.width: 1
                    border.color: root.fanBoostActive ? "#38BDF8" : Theme.borderDefault
                    scale: fanMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Row {
                        id: fanRow
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            id: fanGlyph
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰈐"
                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                            color: root.fanBoostActive ? "#FFFFFF" : (root.fanRpm > 0 ? Theme.accentPrimary : Theme.textPrimary)

                            RotationAnimator on rotation {
                                running: root.expanded && (root.fanBoostActive || root.fanRpm > 0)
                                from: 0; to: 360
                                duration: root.fanBoostActive ? 650 : 2200
                                loops: Animation.Infinite
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.fanBoostActive ? ("MAX " + root.fanBoostLeftSec + "s") : (root.fanRpm > 0 ? String(root.fanRpm) : "AUTO")
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: root.fanBoostActive ? "#FFFFFF" : Theme.textPrimary
                        }
                    }
                    MouseArea { id: fanMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.triggerFanBoost() }
                }

                // Очистка кэша RAM
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: trimTxt.implicitWidth + 10
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: trimMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                    scale: trimMa.pressed ? 0.92 : 1.0

                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: trimTxt
                        anchors.centerIn: parent
                        text: "󰃢 TRIM"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea { id: trimMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.trimRamCaches() }
                }

                // Зомби / упавшие systemd-юниты
                Rectangle {
                    visible: root.zombieCount > 0 || root.failedUnits.length > 0
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: errTxt.implicitWidth + 10
                    radius: 6
                    color: Qt.rgba(0.96, 0.25, 0.37, 0.22)
                    border.width: 1
                    border.color: "#F43F5E"
                    scale: errMa.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: errTxt
                        anchors.centerIn: parent
                        text: root.failedUnits.length > 0 ? ("󰀦 UNIT:" + root.failedUnits.length) : ("󰮣 ZOMB:" + root.zombieCount)
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: "#FCA5A5"
                    }
                    MouseArea {
                        id: errMa
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.failedUnits.length > 0) root.restartFailedUnit(root.failedUnits[0]);
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Обновления пакетов
                Rectangle {
                    visible: root.pkgUpdatesCount > 0
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: updTxt.implicitWidth + 8
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.pkgUpdatesCount > 20 ? "#38BDF8" : Theme.borderDefault

                    Text {
                        id: updTxt
                        anchors.centerIn: parent
                        text: "󰏔 " + root.pkgUpdatesCount
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.pkgUpdatesCount > 20 ? "#38BDF8" : Theme.textSecondary
                    }
                }

                // Версия ядра
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: kernTxt.implicitWidth + 8
                    radius: 6
                    color: root.kernelRebootNeeded ? Qt.rgba(0.96, 0.62, 0.04, 0.22) : Theme.bgElevated
                    border.width: 1
                    border.color: root.kernelRebootNeeded ? "#F59E0B" : Theme.borderDefault

                    Text {
                        id: kernTxt
                        anchors.centerIn: parent
                        text: (root.kernelRebootNeeded ? "󰜉 " : "󰌽 ") + root.kernelShort
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.kernelRebootNeeded ? "#FCD34D" : Theme.textSecondary
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ ДЕТАЛЬНЫЙ БЛОК С ПЛАВНЫМ РАСКРЫТИЕМ И КРОССФЕЙДОМ
            // =================================================================
            Rectangle {
                id: sysDrawerBox
                readonly property bool isOpen: root.activeDrawer !== ""
                readonly property string shownDrawer: isOpen ? root.activeDrawer : root._lastDrawer

                Layout.fillWidth: true
                Layout.preferredHeight: isOpen ? 42 : 0
                visible: opacity > 0.01
                opacity: isOpen ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                // CPU детали
                RowLayout {
                    readonly property bool active: sysDrawerBox.shownDrawer === "cpu"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 8
                    visible: opacity > 0.01
                    opacity: active ? 1.0 : 0.0
                    transform: Translate { y: active ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text {
                        text: "THREADS: " + (root.coreLoads.length > 0 ? root.coreLoads.length : "N/A") +
                              "  •  iGPU: " + (root.igpuTemp >= 0 ? (root.igpuTemp + "°C") : "N/A")
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 22; width: 76; radius: 6
                        color: Theme.bgCard
                        border.width: 1; border.color: Theme.accentPrimary
                        scale: profDrawerMa.pressed ? 0.92 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }
                        Text {
                            anchors.centerIn: parent
                            text: "PROFILE ↻"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                        }
                        MouseArea { id: profDrawerMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePowerProfile() }
                    }
                }

                // RAM детали
                RowLayout {
                    readonly property bool active: sysDrawerBox.shownDrawer === "ram"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 8
                    visible: opacity > 0.01
                    opacity: active ? 1.0 : 0.0
                    transform: Translate { y: active ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text { text: "TOP RAM:"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary }
                    Repeater {
                        model: root.topRamProcs
                        delegate: Text {
                            text: modelData.name + " (" + modelData.mem + ")"
                            font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textPrimary
                        }
                    }
                    Item { Layout.fillWidth: true }
                }

                // DISK детали
                RowLayout {
                    readonly property bool active: sysDrawerBox.shownDrawer === "disk"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 12
                    visible: opacity > 0.01
                    opacity: active ? 1.0 : 0.0
                    transform: Translate { y: active ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text { text: "󰋊 ROOT (/): " + root.rootSpace; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary }
                    Text { text: "󰋜 HOME (/home): " + root.homeSpace; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.accentPrimary }
                    Item { Layout.fillWidth: true }
                }

                // BAT Conservation Mode
                RowLayout {
                    readonly property bool active: sysDrawerBox.shownDrawer === "bat"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 8
                    visible: opacity > 0.01
                    opacity: active ? 1.0 : 0.0
                    transform: Translate { y: active ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text {
                        text: "CONSERVATION MODE (" + Config.batteryConservationThreshold + "% LIMIT):"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                    }
                    Rectangle {
                        height: 22; width: 80; radius: 6
                        color: root.conservationMode ? "#22C55E" : Theme.bgCard
                        border.width: 1; border.color: root.conservationMode ? "#22C55E" : Theme.borderDefault
                        scale: consMa.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }
                        Text {
                            anchors.centerIn: parent
                            text: root.conservationMode ? (Config.batteryConservationThreshold + "% ACTIVE") : "100% FULL"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: root.conservationMode ? "#FFFFFF" : Theme.textPrimary
                        }
                        MouseArea { id: consMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleConservationMode() }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "HOLD BAT FOR HEALTH"
                        font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                    }
                }

                // BAT Health
                RowLayout {
                    readonly property bool active: sysDrawerBox.shownDrawer === "health"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 10
                    visible: opacity > 0.01
                    opacity: active ? 1.0 : 0.0
                    transform: Translate { y: active ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text {
                        text: "󱟢 BATTERY HEALTH: " + (root.batHealthPct >= 0 ? (root.batHealthPct + "%") : "N/A") +
                              "  •  " + (root.batCycles >= 0 ? (root.batCycles + " CYCLES") : "CYCLES: N/A")
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: "#22C55E"
                    }
                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}