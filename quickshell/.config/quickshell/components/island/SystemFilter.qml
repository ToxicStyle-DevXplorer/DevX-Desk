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

    // --- Динамическая высота (118 базовый -> 166 при открытии детальных панелей) ---
    property string activeDrawer: "" // "", "cpu", "ram", "disk", "bat", "health"
    readonly property real expandedHeight: activeDrawer !== "" ? 166 : 118

    // --- 1. Спарклайны (история 30 точек для CPU и RAM) ---
    property var cpuHistory: [20,22,25,21,24,28,30,27,25,23,22,26,29,31,28,25,24,22,20,23,25,27,24,22,21,23,25,24,22,20]
    property var ramHistory: [45,45,46,46,47,47,48,48,48,49,49,50,50,50,51,51,51,52,52,52,52,53,53,53,53,54,54,54,54,54]

    // --- 2. Поядерная матрица (16 потоков для Ryzen 7 8840HS) & Частота ---
    property var coreLoads: [0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1,0.1]
    property var _prevCoreTotals: []
    property var _prevCoreIdles: []
    property string cpuFreqGhz: "2.4 GHz"
    property int igpuTemp: 44

    // --- 3. RAM, ZRAM и Топ-3 процесса ---
    property real zramRatio: 0.18
    property string zramText: "1.4G"
    property var topRamProcs: []

    // --- 4. Disk I/O, NVMe Temp и разделы / и /home ---
    property string diskReadRate: "0.0M/s"
    property string diskWriteRate: "0.0M/s"
    property int nvmeTemp: 38
    property string rootSpace: "--"
    property string homeSpace: "--"
    property real _prevReadSectors: -1
    property real _prevWriteSectors: -1

    // --- 5. Батарея (Ватты, Прогноз, Conservation Mode 75%, Здоровье) ---
    property string powerWattsText: "0.0W"
    property string batTimeLeft: "--"
    property bool conservationMode: false
    property int batHealthPct: 96
    property int batCycles: 142
    property bool _lowBat25Alerted: false

    // --- 6. Профили питания & Кулеры (Fan RPM + 2m Turbo Boost) ---
    property string powerProfile: "balanced" // "power-saver", "balanced", "performance"
    property int fanRpm: 0
    property bool fanPwmWritable: false
    property bool fanBoostActive: false
    property int fanBoostLeftSec: 0

    // --- 7. Система (Ядро CachyOS/Zen, Reboot required, Pacman updates, Zombies, Failed units) ---
    property string kernelShort: "cachyos"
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

    // --- Цветовая градация нагрева и нагрузки ---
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
        } else if (tool === "HTOP") {
            Quickshell.execDetached(["sh", "-c", "kitty -e htop || foot htop || alacritty -e htop"]);
        } else if (tool === "NVTOP") {
            Quickshell.execDetached(["sh", "-c", "kitty -e nvtop || foot nvtop || alacritty -e nvtop"]);
        } else {
            Quickshell.execDetached(["sh", "-c", "kitty -e journalctl -f || foot journalctl -f || alacritty -e journalctl -f"]);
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
        let threshVal = conservationMode ? "100" : "75";
        conservationMode = !conservationMode;
        Quickshell.execDetached(["sh", "-c",
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/class/power_supply/BAT*/charge_control_end_threshold; do " +
            "  if [ -w \"$f\" ]; then " +
            "    case \"$f\" in *threshold) echo \"$1\" > \"$f\";; *) echo \"$2\" > \"$f\";; esac; " +
            "  fi; " +
            "done",
            "sh", threshVal, targetVal
        ]);
        root.requestBurst("󰂄", conservationMode ? "LIMIT 75%" : "LIMIT 100%", "#22C55E", 3000, "");
    }

    function triggerFanBoost() {
        if (!fanPwmWritable && !fanBoostActive) {
            root.requestBurst("󰈐", "FAN EC LOCKED", "#F59E0B", 2800, "");
            return;
        }
        if (fanBoostActive) {
            fanBoostActive = false;
            fanBoostLeftSec = 0;
            Quickshell.execDetached(["sh", "-c", "for f in /sys/class/hwmon/hwmon*/pwm1_enable; do [ -w \"$f\" ] && echo 2 > \"$f\"; done"]);
            return;
        }
        fanBoostActive = true;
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
            "OUT=$(command -v fastfetch >/dev/null && fastfetch --logo none --pipe || uname -a); " +
            "printf '%s' \"$OUT\" | wl-copy"
        ]);
        root.requestBurst("󰆏", "SPECS COPIED", "#22C55E", 3000, "");
    }

    function restartFailedUnit(unitName) {
        if (!unitName) return;
        Quickshell.execDetached(["systemctl", "restart", unitName]);
        Quickshell.execDetached(["systemctl", "--user", "restart", unitName]);
        root.requestBurst("󰑐", "RESTARTING", Theme.accentPrimary, 2500, "");
        if (!slowPollProc.running) slowPollProc.running = true;
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (1.5 СЕК): ЯДРА, ЧАСТОТА, DISK I/O, ZRAM, БАТАРЕЯ, USB
    // =========================================================================
    Process {
        id: fastTelemetryProc
        command: ["sh", "-c",
            // 1. Поядерная статистика /proc/stat
            "CORES=$(awk '/^cpu[0-9]+/ {tot=0; for(i=2;i<=NF;i++) tot+=$i; printf \"%s:%s \", tot, $5}' /proc/stat); " +
            // 2. Средняя частота CPU в GHz
            "FREQ=$(awk '/cpu MHz/ {sum+=$4; n++} END {if(n>0) printf \"%.2f GHz\", (sum/n)/1000; else print \"-- GHz\"}' /proc/cpuinfo); " +
            // 3. ZRAM / Swap
            "ZRAM=$(awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {if(t>0) printf \"%.2f|%.1fG\", (t-f)/t, (t-f)/1048576; else print \"0.00|0G\"}' /proc/meminfo); " +
            // 4. Сектора чтения/записи NVMe
            "DISK=$(awk '$3 ~ /^(nvme0n1|sda|vda)$/ {r+=$6; w+=$10} END {printf \"%s|%s\", r+0, w+0}' /proc/diskstats); " +
            // 5. Батарея (Ватты через power_now или current_now*voltage_now, минуты, Conservation mode)
            "BAT_DIR=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); " +
            "WATTS='0.0W'; BTIME='--'; " +
            "if [ -n \"$BAT_DIR\" ]; then " +
            "  PW=$(cat \"$BAT_DIR/power_now\" 2>/dev/null || echo 0); " +
            "  if [ \"$PW\" -le 0 ] 2>/dev/null; then " +
            "    CUR=$(cat \"$BAT_DIR/current_now\" 2>/dev/null || echo 0); " +
            "    VOL=$(cat \"$BAT_DIR/voltage_now\" 2>/dev/null || echo 0); " +
            "    PW=$(awk -v c=\"$CUR\" -v v=\"$VOL\" 'BEGIN {printf \"%.0f\", (c*v)/1000000}'); " +
            "  fi; " +
            "  EN=$(cat \"$BAT_DIR/energy_now\" 2>/dev/null || cat \"$BAT_DIR/charge_now\" 2>/dev/null || echo 0); " +
            "  EF=$(cat \"$BAT_DIR/energy_full\" 2>/dev/null || cat \"$BAT_DIR/charge_full\" 2>/dev/null || echo 1); " +
            "  ST=$(cat \"$BAT_DIR/status\" 2>/dev/null); " +
            "  if [ \"$PW\" -gt 0 ] 2>/dev/null; then " +
            "    W_VAL=$(awk -v p=\"$PW\" 'BEGIN {printf \"%.1f\", p/1000000}'); " +
            "    if [ \"$ST\" = 'Charging' ]; then " +
            "      WATTS=\"+${W_VAL}W\"; " +
            "      MINS=$(awk -v ef=\"$EF\" -v en=\"$EN\" -v p=\"$PW\" 'BEGIN {d=ef-en; if(d<0) d=0; printf \"%d\", (d/p)*60}'); " +
            "    else " +
            "      WATTS=\"-${W_VAL}W\"; " +
            "      MINS=$(awk -v en=\"$EN\" -v p=\"$PW\" 'BEGIN {printf \"%d\", (en/p)*60}'); " +
            "    fi; " +
            "    H=$((MINS/60)); M=$((MINS%60)); " +
            "    [ $H -gt 0 ] && BTIME=\"${H}h ${M}m\" || BTIME=\"${M}m\"; " +
            "  fi; " +
            "fi; " +
            "CONS=$(cat /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode 2>/dev/null | head -n1); " +
            // 6. Температуры iGPU (amdgpu), NVMe, обороты кулера (Fan RPM) и доступность PWM
            "IGPU=$(for d in /sys/class/hwmon/hwmon*; do [ \"$(cat $d/name 2>/dev/null)\" = 'amdgpu' ] && cat $d/temp1_input 2>/dev/null; done | head -n1); " +
            "NVME=$(for d in /sys/class/hwmon/hwmon*; do [ \"$(cat $d/name 2>/dev/null)\" = 'nvme' ] && cat $d/temp1_input 2>/dev/null; done | head -n1); " +
            "FAN=$(cat /sys/class/hwmon/hwmon*/fan1_input 2>/dev/null | head -n1); " +
            "PWM_W=0; for f in /sys/class/hwmon/hwmon*/pwm1_enable; do [ -w \"$f\" ] && PWM_W=1; done; " +
            // 7. Список блочных USB-устройств
            "USBS=$(lsblk -rn -o NAME,TRAN,SIZE,MOUNTPOINT 2>/dev/null | awk '$2==\"usb\" {print $1 \":\" $3 \":\" $4}' | tr '\\n' ','); " +
            "printf \"%s\\n%s\\n%s\\n%s\\n%s|%s|%s\\n%s|%s|%s|%s\\n%s\\n\" \"$CORES\" \"$FREQ\" \"$ZRAM\" \"$DISK\" \"$WATTS\" \"$BTIME\" \"${CONS:-0}\" \"${IGPU:-44000}\" \"${NVME:-38000}\" \"${FAN:-0}\" \"$PWM_W\" \"$USBS\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 7) return;

                // 1. Поядерная загрузка
                let corePairs = lines[0].trim().split(" ").filter(s => s.length > 0);
                let newLoads = [];
                let newTotals = [];
                let newIdles = [];
                for (let i = 0; i < Math.min(16, corePairs.length); i++) {
                    let p = corePairs[i].split(":");
                    let tot = parseFloat(p[0]) || 0;
                    let idl = parseFloat(p[1]) || 0;
                    newTotals.push(tot);
                    newIdles.push(idl);
                    if (root._prevCoreTotals.length > i) {
                        let dTot = tot - root._prevCoreTotals[i];
                        let dIdl = idl - root._prevCoreIdles[i];
                        let load = dTot > 0 ? Math.max(0.05, Math.min(1.0, (dTot - dIdl) / dTot)) : 0.05;
                        newLoads.push(load);
                    } else {
                        newLoads.push(0.1);
                    }
                }
                if (newLoads.length > 0) {
                    root.coreLoads = newLoads;
                    root._prevCoreTotals = newTotals;
                    root._prevCoreIdles = newIdles;
                }

                // 2. Частота CPU
                root.cpuFreqGhz = lines[1].trim();

                // 3. ZRAM
                let zr = lines[2].trim().split("|");
                if (zr.length >= 2) {
                    root.zramRatio = parseFloat(zr[0]) || 0;
                    root.zramText = zr[1];
                }

                // 4. Disk I/O (сектора по 512 байт за 1.5 сек)
                let dk = lines[3].trim().split("|");
                if (dk.length >= 2) {
                    let rSec = parseFloat(dk[0]) || 0;
                    let wSec = parseFloat(dk[1]) || 0;
                    if (root._prevReadSectors >= 0) {
                        let rMb = Math.max(0, ((rSec - root._prevReadSectors) * 512) / (1.5 * 1048576));
                        let wMb = Math.max(0, ((wSec - root._prevWriteSectors) * 512) / (1.5 * 1048576));
                        root.diskReadRate = rMb.toFixed(1) + "M/s";
                        root.diskWriteRate = wMb.toFixed(1) + "M/s";
                    }
                    root._prevReadSectors = rSec;
                    root._prevWriteSectors = wSec;
                }

                // 5. Батарея
                let bt = lines[4].trim().split("|");
                if (bt.length >= 3) {
                    root.powerWattsText = bt[0];
                    root.batTimeLeft = bt[1];
                    root.conservationMode = (bt[2].trim() === "1");
                }

                // 6. Температуры и кулер
                let th = lines[5].trim().split("|");
                if (th.length >= 4) {
                    root.igpuTemp = Math.round((parseInt(th[0], 10) || 44000) / 1000);
                    root.nvmeTemp = Math.round((parseInt(th[1], 10) || 38000) / 1000);
                    root.fanRpm = parseInt(th[2], 10) || 0;
                    root.fanPwmWritable = (th[3].trim() === "1");
                }

                // 7. USB накопители (детект нового подключения -> DetachedPill)
                let usbStr = lines[6].trim();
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

                // Обновление спарклайнов CPU и RAM
                let cHist = root.cpuHistory.slice(1);
                cHist.push(SystemState.cpuUsage);
                root.cpuHistory = cHist;

                let rHist = root.ramHistory.slice(1);
                rHist.push(SystemState.ramPercent);
                root.ramHistory = rHist;

                // Предупреждение при разряде ниже 25%
                let st = (SystemState.batteryStatus || "").toLowerCase();
                let charging = (st.indexOf("charg") !== -1 && st.indexOf("discharg") === -1);
                if (SystemState.batteryPercent > 0 && SystemState.batteryPercent < 25 && !charging) {
                    if (!root._lowBat25Alerted) {
                        root._lowBat25Alerted = true;
                        root.requestBurst("󰂃", SystemState.batteryPercent + "% LEFT", "#F43F5E", 5000, "");
                    }
                } else if (SystemState.batteryPercent >= 28 || charging) {
                    root._lowBat25Alerted = false;
                }
            }
        }
    }

    // =========================================================================
    // 2. МЕДЛЕННЫЙ ОПРОС (20 СЕК): ТОП RAM, РАЗДЕЛЫ, ЯДРО, SYSTEMD (БЕЗ СЕТИ)
    // =========================================================================
    Process {
        id: slowPollProc
        command: ["sh", "-c",
            // 1. Топ-3 процесса по RAM
            "TOP=$(ps -eo comm,%mem --sort=-%mem --no-headers | head -n 3 | awk '{printf \"%s:%s%%|\", $1, $2}'); " +
            // 2. Свободное место / и /home
            "DF_R=$(df -h / | awk 'NR==2 {print $4 \" free\"}'); " +
            "DF_H=$(df -h /home | awk 'NR==2 {print $4 \" free\"}'); " +
            // 3. Ядро и проверка необходимости перезагрузки (Arch / CachyOS)
            "KVER=$(uname -r); " +
            "REBOOT=0; [ ! -d \"/lib/modules/$KVER\" ] && REBOOT=1; " +
            // 4. Профиль питания и здоровье батареи
            "PROF=$(powerprofilesctl get 2>/dev/null || echo balanced); " +
            "BAT_DIR=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); " +
            "HEALTH=96; CYCLES=142; " +
            "if [ -n \"$BAT_DIR\" ]; then " +
            "  EF=$(cat \"$BAT_DIR/energy_full\" 2>/dev/null || cat \"$BAT_DIR/charge_full\" 2>/dev/null || echo 96); " +
            "  ED=$(cat \"$BAT_DIR/energy_full_design\" 2>/dev/null || cat \"$BAT_DIR/charge_full_design\" 2>/dev/null || echo 100); " +
            "  [ \"$ED\" -gt 0 ] 2>/dev/null && HEALTH=$((EF * 100 / ED)); " +
            "  CYCLES=$(cat \"$BAT_DIR/cycle_count\" 2>/dev/null || echo 0); " +
            "fi; " +
            // 5. Зомби-процессы и упавшие systemd-юниты
            "ZOMB=$(ps -eo stat --no-headers | grep -c '^Z' || true); " +
            "FAIL=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | head -n 3 | tr '\\n' ','); " +
            "printf \"%s\\n%s|%s\\n%s|%s\\n%s|%s|%s\\n%s|%s\\n\" \"$TOP\" \"$DF_R\" \"$DF_H\" \"$KVER\" \"$REBOOT\" \"$PROF\" \"$HEALTH\" \"$CYCLES\" \"$ZOMB\" \"$FAIL\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 5) return;

                // 1. Топ-3 процесса RAM
                let tList = [];
                let tRaw = lines[0].trim().split("|").filter(s => s.length > 0);
                for (let i = 0; i < tRaw.length; i++) {
                    let p = tRaw[i].split(":");
                    tList.push({ name: p[0], mem: p[1] || "" });
                }
                root.topRamProcs = tList;

                // 2. Разделы / и /home
                let dfs = lines[1].trim().split("|");
                if (dfs.length >= 2) {
                    root.rootSpace = dfs[0];
                    root.homeSpace = dfs[1];
                }

                // 3. Ядро
                let kv = lines[2].trim().split("|");
                if (kv.length >= 2) {
                    let fullK = kv[0];
                    root.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    root.kernelRebootNeeded = (kv[1].trim() === "1");
                }

                // 4. Профиль и здоровье батареи
                let pr = lines[3].trim().split("|");
                if (pr.length >= 3) {
                    root.powerProfile = pr[0].trim();
                    root.batHealthPct = parseInt(pr[1], 10) || 96;
                    root.batCycles = parseInt(pr[2], 10) || 0;
                }

                // 5. Зомби и упавшие сервисы
                let sys = lines[4].trim().split("|");
                if (sys.length >= 2) {
                    root.zombieCount = parseInt(sys[0], 10) || 0;
                    root.failedUnits = sys[1].trim().split(",").filter(s => s.length > 0);
                }
            }
        }
    }

    // =========================================================================
    // 3. РЕДКИЙ ОПРОС ОБНОВЛЕНИЙ ПАКЕТОВ (РАЗ В 45 МИНУТ, БЕЗ СПАМА ЗЕРКАЛ)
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
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fastTelemetryProc.running) fastTelemetryProc.running = true;
            if (root.fanBoostActive) {
                if (root.fanBoostLeftSec > 1) {
                    root.fanBoostLeftSec -= 1;
                } else {
                    root.triggerFanBoost(); // Автоотключение через 2 минуты
                }
            }
        }
    }

    Timer {
        interval: 20000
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
    // КОМПАКТНЫЙ ВИД (С ТОЧКОЙ ОБНОВЛЕНИЙ И ГРАДАЦИЕЙ НАГРЕВА)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        // Точка уведомления об обновлениях (> 20 пакетов) или упавших сервисах
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.pkgUpdatesCount > 20 || root.failedUnits.length > 0 || root.zombieCount > 0
            width: 6
            height: 6
            radius: 3
            color: (root.failedUnits.length > 0 || root.zombieCount > 0) ? "#F43F5E" : "#38BDF8"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "CPU " + SystemState.cpuUsage + "% · " + SystemState.cpuTemp + "°C · RAM " + SystemState.ramPercent + "%"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (СПАРКЛАЙНЫ, 16-CORE GRID, ZRAM, I/O, POWER & COOLING)
    // =========================================================================
    property Component expandedView: Item {
        id: sysExpContainer

        // Двойной клик по фону -> копирование Fastfetch в буфер обмена
        MouseArea {
            anchors.fill: parent
            z: 0
            onDoubleClicked: root.copyFastfetchSummary()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 6
            z: 5

            // =================================================================
            // ВЕРХНИЙ РЯД: 4 ИНТЕРАКТИВНЫЕ КАРТОЧКИ + КНОПКА МОНИТОРИНГА
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // -------------------------------------------------------------
                // КАРТОЧКА 1: CPU (Спарклайн + Частота + 16 потоков + iGPU hover)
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

                    // Пульсация рамки при перегреве > 85°C
                    SequentialAnimation on border.color {
                        running: SystemState.cpuTemp >= 85
                        loops: Animation.Infinite
                        ColorAnimation { to: "#F43F5E"; duration: 500 }
                        ColorAnimation { to: Theme.borderDefault; duration: 500 }
                    }

                    // Спарклайн нагрузки CPU на фоне
                    Canvas {
                        id: cpuSpark
                        anchors.fill: parent
                        anchors.margins: 2
                        property var data: root.cpuHistory
                        onDataChanged: requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (!data || data.length < 2) return;
                            ctx.strokeStyle = Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.25);
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            for (let i = 0; i < data.length; i++) {
                                let x = (i / (data.length - 1)) * width;
                                let y = height - (Math.min(100, data[i]) / 100.0) * (height - 6) - 2;
                                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                            }
                            ctx.stroke();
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
                                text: cpuHover.hovered ? ("iGPU " + root.igpuTemp + "°") : (SystemState.cpuTemp + "°C")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: cpuCard.stateCol
                            }
                        }

                        Text {
                            text: SystemState.cpuUsage + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: cpuCard.stateCol
                        }

                        Text {
                            text: root.cpuFreqGhz
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                        }

                        // Поядерная матрица CPU (16 точек для 8 ядер / 16 потоков)
                        Row {
                            spacing: 1.5
                            Repeater {
                                model: 16
                                delegate: Rectangle {
                                    width: 3.2
                                    height: 3.2
                                    radius: 1
                                    property real ld: root.coreLoads[index] || 0.1
                                    color: ld > 0.75 ? "#F43F5E" : (ld > 0.4 ? Theme.accentPrimary : Theme.matrixOff)
                                    opacity: 0.35 + 0.65 * ld
                                }
                            }
                        }
                    }

                    HoverHandler { id: cpuHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cyclePowerProfile()
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 2: RAM (Спарклайн + ZRAM полоса + Клик -> Топ-3 процесса)
                // -------------------------------------------------------------
                Rectangle {
                    id: ramCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    property color stateCol: root.thermalColor(SystemState.ramPercent)
                    border.width: 1
                    border.color: root.activeDrawer === "ram" ? Theme.accentPrimary : Theme.borderDefault

                    Canvas {
                        id: ramSpark
                        anchors.fill: parent
                        anchors.margins: 2
                        property var data: root.ramHistory
                        onDataChanged: requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (!data || data.length < 2) return;
                            ctx.strokeStyle = Qt.rgba(0.22, 0.74, 0.97, 0.25);
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            for (let i = 0; i < data.length; i++) {
                                let x = (i / (data.length - 1)) * width;
                                let y = height - (Math.min(100, data[i]) / 100.0) * (height - 6) - 2;
                                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                            }
                            ctx.stroke();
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
                        }

                        Text {
                            text: SystemState.ramUsedGb + " GB"
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                        }

                        // Тонкая полоса ZRAM под значением RAM
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3
                            radius: 1.5
                            color: Theme.bgBase
                            Rectangle {
                                width: parent.width * Math.min(1, root.zramRatio)
                                height: parent.height
                                radius: 1.5
                                color: "#38BDF8"
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "ram" ? "" : "ram")
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 3: DISK (R/W I/O + NVMe Temp при наведении + / & /home)
                // -------------------------------------------------------------
                Rectangle {
                    id: diskCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: (diskHover.hovered || root.activeDrawer === "disk") ? Theme.accentPrimary : Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "DISK"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: diskHover.hovered ? ("NVMe " + root.nvmeTemp + "°") : "NVMe"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: diskHover.hovered ? "#F59E0B" : Theme.textSecondary
                            }
                        }

                        Text {
                            text: SystemState.diskPercent + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: Theme.accentPrimary
                        }

                        Text {
                            text: "R:" + root.diskReadRate
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary
                        }
                        Text {
                            text: "W:" + root.diskWriteRate
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                        }
                    }

                    HoverHandler { id: diskHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "disk" ? "" : "disk")
                        onDoubleClicked: root.copyFastfetchSummary()
                    }
                }

                // -------------------------------------------------------------
                // КАРТОЧКА 4: BAT (Ватты + Прогноз времени + Клик/Долгий клик Health)
                // -------------------------------------------------------------
                Rectangle {
                    id: batCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: 8
                    color: Theme.bgElevated
                    property bool isCharging: (SystemState.batteryStatus || "").toLowerCase().indexOf("charg") !== -1 && (SystemState.batteryStatus || "").toLowerCase().indexOf("discharg") === -1
                    border.width: 1
                    border.color: SystemState.batteryPercent < 20 && !isCharging ? "#F43F5E" : (root.activeDrawer === "health" ? Theme.accentPrimary : Theme.borderDefault)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "BAT"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.conservationMode ? "75%" : "100%"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.conservationMode ? "#22C55E" : Theme.textSecondary
                            }
                        }

                        Text {
                            text: SystemState.batteryPercent + "%"
                            font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                            color: batCard.isCharging ? "#22C55E" : (SystemState.batteryPercent < 20 ? "#F43F5E" : Theme.accentPrimary)
                        }

                        Text {
                            text: root.powerWattsText
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: batCard.isCharging ? "#4ADE80" : Theme.textPrimary
                        }
                        Text {
                            text: root.batTimeLeft
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "bat" ? "" : "bat")
                        onPressAndHold: root.activeDrawer = "health"
                    }
                }

                // -------------------------------------------------------------
                // КНОПКА МОНИТОРИНГА (BTOP / HTOP / NVTOP / LOGS по скроллу)
                // -------------------------------------------------------------
                Rectangle {
                    Layout.preferredHeight: 62
                    Layout.preferredWidth: 46
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Column {
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.monitorTools[root.monitorToolIdx]
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                        // Точки индикатора выбора утилиты
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2
                            Repeater {
                                model: root.monitorTools.length
                                delegate: Rectangle {
                                    width: 3; height: 3; radius: 1.5
                                    color: index === root.monitorToolIdx ? Theme.accentPrimary : Theme.matrixOff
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

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchMonitorTool()
                    }
                }
            }

            // =================================================================
            // НИЖНЯЯ ПАНЕЛЬ ИНСТРУМЕНТОВ: ПРОФИЛЬ, КУЛЕР, TRIM RAM, ЯДРО, АЛЕРТЫ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                // Переключатель профиля питания (Power Saver / Balanced / Performance)
                Rectangle {
                    id: profBtn
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: profTxt.implicitWidth + 10
                    radius: 5
                    property color profCol: root.powerProfile === "power-saver" ? "#38BDF8" : (root.powerProfile === "performance" ? "#F43F5E" : Theme.accentPrimary)
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: profCol

                    Text {
                        id: profTxt
                        anchors.centerIn: parent
                        text: root.powerProfile === "power-saver" ? "󰌪 SAVER" : (root.powerProfile === "performance" ? "󱐋 PERF" : "󰗑 BAL")
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: profBtn.profCol
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePowerProfile() }
                }

                // Обороты кулера + Ручной буст на 2 минуты
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: fanTxt.implicitWidth + 10
                    radius: 5
                    color: root.fanBoostActive ? "#0284C7" : Theme.bgElevated
                    border.width: 1
                    border.color: root.fanBoostActive ? "#38BDF8" : Theme.borderDefault

                    Text {
                        id: fanTxt
                        anchors.centerIn: parent
                        text: root.fanBoostActive ? ("󰈐 MAX " + root.fanBoostLeftSec + "s") : ("󰈐 " + (root.fanRpm > 0 ? root.fanRpm : "AUTO"))
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.fanBoostActive ? "#FFFFFF" : Theme.textPrimary
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.triggerFanBoost() }
                }

                // Кнопка TRIM RAM (очистка кэша страниц и сжатие ZRAM)
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: trimTxt.implicitWidth + 10
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: trimTxt
                        anchors.centerIn: parent
                        text: "󰃢 TRIM"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.trimRamCaches() }
                }

                // Индикатор зомби-процессов или упавших systemd-сервисов
                Rectangle {
                    visible: root.zombieCount > 0 || root.failedUnits.length > 0
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: errTxt.implicitWidth + 10
                    radius: 5
                    color: Qt.rgba(0.96, 0.25, 0.37, 0.22)
                    border.width: 1
                    border.color: "#F43F5E"

                    Text {
                        id: errTxt
                        anchors.centerIn: parent
                        text: root.failedUnits.length > 0 ? ("󰀦 UNIT:" + root.failedUnits.length) : ("󰮣 ZOMB:" + root.zombieCount)
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: "#FCA5A5"
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.failedUnits.length > 0) root.restartFailedUnit(root.failedUnits[0]);
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Счётчик обновлений пакетов (pacman)
                Rectangle {
                    visible: root.pkgUpdatesCount > 0
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: updTxt.implicitWidth + 8
                    radius: 5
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

                // Бейдж ядра Linux (CachyOS / Zen + предупреждение о перезагрузке)
                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: kernTxt.implicitWidth + 8
                    radius: 5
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
            // ВЫДВИЖНОЙ ДЕТАЛЬНЫЙ БЛОК (ОТКРЫВАЕТСЯ ПО КЛИКУ НА КАРТОЧКУ)
            // =================================================================
            Rectangle {
                visible: root.activeDrawer !== ""
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                // 1. Топ-3 процесса RAM (клик по RAM)
                RowLayout {
                    visible: root.activeDrawer === "ram"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 8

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

                // 2. Разделы / и /home (клик по DISK)
                RowLayout {
                    visible: root.activeDrawer === "disk"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 12

                    Text { text: "󰋊 ROOT (/): " + root.rootSpace; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary }
                    Text { text: "󰋜 HOME (/home): " + root.homeSpace; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.accentPrimary }
                    Item { Layout.fillWidth: true }
                }

                // 3. Управление порогом зарядки 75% / 100% (клик по BAT)
                RowLayout {
                    visible: root.activeDrawer === "bat"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 8

                    Text {
                        text: "CONSERVATION MODE (75% LIMIT):"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                    }
                    Rectangle {
                        height: 20; width: 78; radius: 5
                        color: root.conservationMode ? "#22C55E" : Theme.bgCard
                        border.width: 1; border.color: root.conservationMode ? "#22C55E" : Theme.borderDefault
                        Text {
                            anchors.centerIn: parent
                            text: root.conservationMode ? "75% ACTIVE" : "100% FULL"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: root.conservationMode ? "#FFFFFF" : Theme.textPrimary
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleConservationMode() }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "HOLD BAT FOR HEALTH"
                        font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                    }
                }

                // 4. Здоровье аккумулятора (долгий клик по BAT)
                RowLayout {
                    visible: root.activeDrawer === "health"
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 10

                    Text {
                        text: "󱟢 BATTERY HEALTH: " + root.batHealthPct + "%  •  " + root.batCycles + " CYCLES"
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: "#22C55E"
                    }
                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}