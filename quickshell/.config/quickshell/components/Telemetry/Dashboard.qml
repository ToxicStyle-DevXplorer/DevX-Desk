import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: dashWindow

    readonly property bool isOpen: SystemState.dashboardOpen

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

    // --- Состояния интерфейса ---
    property int scopeFilter: 0 // 0 = ALL, 1 = CPU, 2 = GPU, 3 = RAM
    property int hoveredCore: -1
    property real syncSpin: 0
    property real turbineAngle: 0

    // --- Временный турбо-режим вентиляторов ---
    property int fanBoostSecondsLeft: 0
    property int fanBoostDuration: 0
    readonly property bool fanBoostActive: fanBoostSecondsLeft > 0

    // --- CPU / RAM / Disk ---
    property var coreLoads: []
    property var corePeaks: []
    property var _prevCoreTotals: []
    property var _prevCoreIdles: []
    property string cpuFreqGhz: "-- GHz"
    property string cpuGovernor: "sched"
    property string powerProfileName: "balanced"
    property string zramText: "0G"

    property string kernelShort: "cachyos"
    property string loadAvgText: "0.00 0.00 0.00"
    property string procsCountText: "--"

    property string diskReadRate: "0.0M/s"
    property string diskWriteRate: "0.0M/s"
    property real _prevReadSectors: -1
    property real _prevWriteSectors: -1
    property double _lastIoSampleMs: 0
    property string homeFreeSpace: "--"

    // --- Расширенная GPU телеметрия ---
    property int gpuBusyPct: -1
    property int gpuClockMhz: 0
    property int gpuMemClockMhz: 0
    property real vramUsedGb: 0
    property real vramTotalGb: 0
    property real gttUsedGb: 0
    property string gpuPowerWatts: "--"
    property var gpuHistory: []

    // --- Расширенная Wi-Fi & Сеть ---
    property string wifiSsid: "Offline"
    property int wifiSignalPct: -1
    property string wifiDbm: "--"
    property string wifiBitrate: "--"
    property string wifiBand: ""
    property string localIpAddr: "--"
    property string netRxRate: "0K/s"
    property string netTxRate: "0K/s"
    property string netRxTotal: "0M"
    property string netTxTotal: "0M"
    property real _prevRxBytes: -1
    property real _prevTxBytes: -1
    property double _lastNetSampleMs: 0

    // --- Температуры, кулеры, батарея и процессы ---
    property int igpuTemp: -1
    property int nvmeTemp: -1
    property int fanRpm: 0

    property string powerWattsText: "--"
    property string batTimeLeft: "--"
    property int batHealthPct: -1
    property int batCapacityPct: -1
    property string batStatus: "BAT"
    property string batVoltage: "--"
    property string batEnergyWh: "--"
    property int batCycles: -1
    property int batChargeLimit: -1
    property int failedUnitsCount: 0
    property var topRamProcs: []

    readonly property int ramPercentSafe: SystemState.ramTotalGb > 0
                                          ? Math.min(100, Math.max(0, Math.round((SystemState.ramUsedGb / SystemState.ramTotalGb) * 100)))
                                          : 0
    readonly property int vramPercentSafe: vramTotalGb > 0
                                           ? Math.min(100, Math.max(0, Math.round((vramUsedGb / vramTotalGb) * 100)))
                                           : 0
    readonly property color cpuAccent: thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
    readonly property color ramAccent: "#38BDF8"
    readonly property color gpuAccent: "#A78BFA"

    function thermalColor(val) {
        if (val >= 85) return "#F43F5E";
        if (val >= 62) return "#F59E0B";
        return Theme.accentPrimary;
    }

    function formatRate(bytesPerSec) {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + "M/s";
        return Math.round(bytesPerSec / 1024) + "K/s";
    }

    function formatBytesCompact(bytesVal) {
        if (bytesVal >= 1073741824) return (bytesVal / 1073741824).toFixed(1) + "G";
        return Math.round(bytesVal / 1048576) + "M";
    }

    function formatCountdown(sec) {
        if (sec <= 0) return "";
        let m = Math.floor(sec / 60);
        let s = sec % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    function setPowerProfile(prof) {
        powerProfileName = prof;
        if (typeof SystemState.setPowerProfile === "function") {
            SystemState.setPowerProfile(prof);
        }
        let asusProf = prof === "performance" ? "Performance" : (prof === "power-saver" ? "Quiet" : "Balanced");
        let gov = prof === "performance" ? "performance" : "powersave";
        Quickshell.execDetached(["sh", "-c",
            "command -v powerprofilesctl >/dev/null && powerprofilesctl set " + prof + " 2>/dev/null; " +
            "command -v asusctl >/dev/null && asusctl profile set " + asusProf + " 2>/dev/null; " +
            "for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do [ -w \"$g\" ] && echo " + gov + " > \"$g\" 2>/dev/null; done; true"
        ]);
        if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
    }

    function setChargeLimit(pct) {
        batChargeLimit = pct;
        if (batLimitProc.running) batLimitProc.running = false;

        let consVal = pct < 100 ? "1" : "0";
        let startPct = Math.max(20, pct - 5);

        let rootInner =
            'for f in /sys/class/power_supply/BAT*/charge_control_end_threshold /sys/class/power_supply/BAT*/charge_stop_threshold; do ' +
            '  [ -e "$f" ] || continue; ' +
            '  DIR=$(dirname "$f"); ' +
            '  if [ -e "$DIR/charge_control_start_threshold" ]; then ' +
            '    CUR_S=$(cat "$DIR/charge_control_start_threshold" 2>/dev/null || echo 0); ' +
            '    [ "${CUR_S:-0}" -ge ' + pct + ' ] 2>/dev/null && echo ' + startPct + ' > "$DIR/charge_control_start_threshold" 2>/dev/null; ' +
            '  fi; ' +
            '  echo ' + pct + ' > "$f" 2>/dev/null; ' +
            'done; ' +
            'for cm in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode; do ' +
            '  [ -e "$cm" ] && echo ' + consVal + ' > "$cm" 2>/dev/null; ' +
            'done';

        let script =
            "OK=0; " +
            "if command -v asusctl >/dev/null 2>&1; then " +
            "  asusctl battery limit " + pct + " 2>/dev/null && OK=1; " +
            "fi; " +
            "NEED_ROOT=''; " +
            "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold /sys/class/power_supply/BAT*/charge_stop_threshold; do " +
            "  [ -e \"$f\" ] || continue; " +
            "  DIR=$(dirname \"$f\"); " +
            "  if [ -w \"$f\" ]; then " +
            "    if [ -w \"$DIR/charge_control_start_threshold\" ]; then " +
            "      CUR_S=$(cat \"$DIR/charge_control_start_threshold\" 2>/dev/null || echo 0); " +
            "      [ \"${CUR_S:-0}\" -ge " + pct + " ] 2>/dev/null && echo " + startPct + " > \"$DIR/charge_control_start_threshold\" 2>/dev/null; " +
            "    fi; " +
            "    echo " + pct + " > \"$f\" 2>/dev/null && OK=1; " +
            "  else " +
            "    NEED_ROOT=\"$NEED_ROOT $f\"; " +
            "  fi; " +
            "done; " +
            "for cm in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode; do " +
            "  [ -e \"$cm\" ] || continue; " +
            "  if [ -w \"$cm\" ]; then " +
            "    echo " + consVal + " > \"$cm\" 2>/dev/null && OK=1; " +
            "  else " +
            "    NEED_ROOT=\"$NEED_ROOT $cm\"; " +
            "  fi; " +
            "done; " +
            "if [ \"$OK\" -eq 0 ] && [ -n \"$NEED_ROOT\" ] && command -v pkexec >/dev/null 2>&1; then " +
            "  pkexec sh -c '" + rootInner + "' 2>/dev/null; " +
            "fi; true";

        batLimitProc.command = ["sh", "-c", script];
        batLimitProc.running = true;
    }

    function setFanMode(seconds) {
        if (seconds > 0) {
            fanBoostDuration = seconds;
            fanBoostSecondsLeft = seconds;
            applyFanHardware("max");
        } else {
            fanBoostDuration = 0;
            fanBoostSecondsLeft = 0;
            applyFanHardware("auto");
        }
        if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
    }

    function applyFanHardware(mode) {
        if (fanControlProc.running) fanControlProc.running = false;
        if (mode === "max") {
            fanControlProc.command = ["sh", "-c",
                "for f in /sys/class/hwmon/hwmon*/pwm1_enable /sys/devices/platform/asus-nb-wmi/hwmon/hwmon*/pwm1_enable; do " +
                "  [ -e \"$f\" ] && (echo 0 > \"$f\" 2>/dev/null || pkexec sh -c 'echo 0 > \"$1\"' _ \"$f\" 2>/dev/null); " +
                "done; " +
                "[ -w /proc/acpi/ibm/fan ] && echo 'level full-speed' > /proc/acpi/ibm/fan 2>/dev/null; " +
                "command -v asusctl >/dev/null && asusctl profile set Performance 2>/dev/null; " +
                "command -v nbfc >/dev/null && nbfc set -s 100 2>/dev/null; " +
                "command -v ectool >/dev/null && ectool fanduty 100 2>/dev/null; " +
                "command -v powerprofilesctl >/dev/null && powerprofilesctl set performance 2>/dev/null; true"
            ];
        } else {
            fanControlProc.command = ["sh", "-c",
                "for f in /sys/class/hwmon/hwmon*/pwm1_enable /sys/devices/platform/asus-nb-wmi/hwmon/hwmon*/pwm1_enable; do " +
                "  [ -e \"$f\" ] && (echo 2 > \"$f\" 2>/dev/null || pkexec sh -c 'echo 2 > \"$1\"' _ \"$f\" 2>/dev/null); " +
                "done; " +
                "[ -w /proc/acpi/ibm/fan ] && echo 'level auto' > /proc/acpi/ibm/fan 2>/dev/null; " +
                "command -v asusctl >/dev/null && asusctl profile set Balanced 2>/dev/null; " +
                "command -v nbfc >/dev/null && nbfc set -a 2>/dev/null; " +
                "command -v ectool >/dev/null && ectool autofanctrl 2>/dev/null; " +
                "command -v powerprofilesctl >/dev/null && powerprofilesctl set balanced 2>/dev/null; true"
            ];
        }
        fanControlProc.running = true;
    }

    function triggerRefresh() {
        syncAnim.from = dashWindow.syncSpin;
        syncAnim.to = dashWindow.syncSpin + 360;
        syncAnim.restart();

        _prevReadSectors = -1;
        _prevWriteSectors = -1;
        _prevRxBytes = -1;
        _prevTxBytes = -1;
        if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
        scopeCanvas.requestPaint();
    }

    NumberAnimation {
        id: syncAnim
        target: dashWindow
        property: "syncSpin"
        duration: 440
        easing.type: Easing.OutBack
        easing.overshoot: 1.2
    }

    // Вращение турбины логотипа
    Timer {
        interval: 33
        running: dashWindow.visible
        repeat: true
        onTriggered: {
            let loadFactor = Math.max(SystemState.cpuUsage, Math.max(0, dashWindow.gpuBusyPct)) / 100.0;
            let rpmFactor = dashWindow.fanRpm > 0 ? Math.min(1.5, dashWindow.fanRpm / 3500.0) : loadFactor;
            let step = dashWindow.fanBoostActive ? 0.28 : (0.035 + Math.max(loadFactor, rpmFactor) * 0.14);
            dashWindow.turbineAngle = (dashWindow.turbineAngle + step) % (Math.PI * 2);
            logoCanvas.requestPaint();
        }
    }

    onScopeFilterChanged: scopeCanvas.requestPaint()

    onIsOpenChanged: {
        if (isOpen) {
            hoveredCore = -1;
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            _prevRxBytes = -1;
            _prevTxBytes = -1;
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            dashScope.forceActiveFocus();
            scopeCanvas.requestPaint();
            logoCanvas.requestPaint();
        }
    }

    Connections {
        target: SystemState
        function onCpuHistoryChanged() { if (dashWindow.visible) scopeCanvas.requestPaint(); }
        function onRamHistoryChanged() { if (dashWindow.visible) scopeCanvas.requestPaint(); }
    }

    Process { id: fanControlProc }

    Process {
        id: batLimitProc
        onExited: (exitCode, exitStatus) => {
            batRefreshTimer.restart();
        }
    }

    Timer {
        id: batRefreshTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
        }
    }

    Timer {
        interval: 1000
        running: dashWindow.fanBoostSecondsLeft > 0
        repeat: true
        onTriggered: {
            if (dashWindow.fanBoostSecondsLeft > 1) {
                dashWindow.fanBoostSecondsLeft -= 1;
            } else {
                dashWindow.setFanMode(0);
            }
        }
    }

    // =========================================================================
    // РАСШИРЕННЫЙ СБОР ТЕЛЕМЕТРИИ (CPU, GPU, WI-FI, NET, NVME, BAT, PROCS)
    // =========================================================================
    Process {
        id: dashTelemetryProc
        command: ["sh", "-c",
            "awk '" +
            "  FILENAME==\"/proc/stat\" && $1 ~ /^cpu[0-9]+$/ { tot=0; for(i=2;i<=NF;i++) tot+=$i; cores=cores tot \":\" $5 \" \" } " +
            "  FILENAME==\"/proc/cpuinfo\" && /^cpu MHz/ { fsum+=$4; fn++ } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapTotal:\" { st=$2 } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapFree:\" { sf=$2 } " +
            "  FILENAME==\"/proc/diskstats\" && $3 ~ /^(nvme0n1|sda|vda)$/ { dr+=$6; dw+=$10 } " +
            "  FILENAME==\"/proc/net/dev\" && FNR>2 && $1 !~ /^lo:/ { rx+=$2; tx+=$10 } " +
            "  END { " +
            "    printf \"%s\\n\", cores; " +
            "    if(fn>0) printf \"%.2f GHz\\n\", (fsum/fn)/1000; else print \"-- GHz\"; " +
            "    if(st>0) printf \"%.1fG\\n\", (st-sf)/1048576; else print \"0G\"; " +
            "    printf \"%s|%s\\n\", dr+0, dw+0; " +
            "    printf \"%s|%s\\n\", rx+0, tx+0; " +
            "  }' /proc/stat /proc/cpuinfo /proc/meminfo /proc/diskstats /proc/net/dev; " +
            "read -r L1 L2 L3 PRCS _ < /proc/loadavg; " +
            "read -r _ _ KVER _ < /proc/version; " +
            "GOV=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo sched); " +
            "PPROF=$(powerprofilesctl get 2>/dev/null || echo \"$GOV\"); " +
            "DF_H=$(df -h /home 2>/dev/null | awk 'NR==2 {print $4}'); " +
            "IGPU=-1; NVME=-1; FAN=0; GPWR='--'; " +
            "for d in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$d/name\" ] || continue; " +
            "  read -r HNAME < \"$d/name\"; " +
            "  if [ \"$HNAME\" = 'amdgpu' ]; then " +
            "    [ -r \"$d/temp1_input\" ] && read -r IGPU < \"$d/temp1_input\"; " +
            "    P_RAW=0; " +
            "    [ -r \"$d/power1_average\" ] && read -r P_RAW < \"$d/power1_average\"; " +
            "    [ \"${P_RAW:-0}\" -le 0 ] && [ -r \"$d/power1_input\" ] && read -r P_RAW < \"$d/power1_input\"; " +
            "    if [ \"${P_RAW:-0}\" -gt 0 ] 2>/dev/null; then " +
            "      GP_I=$(( P_RAW / 100000 )); " +
            "      GPWR=\"$((GP_I / 10)).$((GP_I % 10))W\"; " +
            "    fi; " +
            "  fi; " +
            "  [ \"$HNAME\" = 'nvme' ] && [ -r \"$d/temp1_input\" ] && read -r NVME < \"$d/temp1_input\"; " +
            "  [ \"$FAN\" -eq 0 ] && [ -r \"$d/fan1_input\" ] && read -r FAN < \"$d/fan1_input\"; " +
            "done; " +
            "BAT_DIR=$(echo /sys/class/power_supply/BAT* | awk '{print $1}'); " +
            "WATTS='--'; BTIME='--'; HEALTH=-1; BCAP=-1; BSTAT='AC'; BVOLT='--'; BWH='--'; BCYC=-1; BLIM=-1; " +
            "if [ -d \"$BAT_DIR\" ]; then " +
            "  read -r BCAP < \"$BAT_DIR/capacity\" 2>/dev/null || BCAP=-1; " +
            "  read -r BSTAT < \"$BAT_DIR/status\" 2>/dev/null || BSTAT='BAT'; " +
            "  read -r BCYC < \"$BAT_DIR/cycle_count\" 2>/dev/null || BCYC=-1; " +
            "  for lf in \"$BAT_DIR/charge_control_end_threshold\" \"$BAT_DIR/charge_stop_threshold\"; do " +
            "    if [ -r \"$lf\" ]; then " +
            "      read -r BLIM < \"$lf\" 2>/dev/null || BLIM=-1; " +
            "      [ \"${BLIM:- -1}\" -ge 0 ] 2>/dev/null && break; " +
            "    fi; " +
            "  done; " +
            "  if [ \"${BLIM:- -1}\" -lt 0 ] 2>/dev/null && command -v asusctl >/dev/null 2>&1; then " +
            "    BLIM=$(asusctl battery info 2>/dev/null | awk '/limit:/ {gsub(/[^0-9]/,\"\",$NF); print $NF; exit}'); " +
            "    [ -z \"$BLIM\" ] && BLIM=-1; " +
            "  fi; " +
            "  if [ \"${BLIM:- -1}\" -lt 0 ] 2>/dev/null; then " +
            "    for cm in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode; do " +
            "      if [ -r \"$cm\" ]; then " +
            "        read -r CM_V < \"$cm\" 2>/dev/null || CM_V=-1; " +
            "        if [ \"$CM_V\" = '1' ]; then BLIM=80; break; " +
            "        elif [ \"$CM_V\" = '0' ]; then BLIM=100; break; fi; " +
            "      fi; " +
            "    done; " +
            "  fi; " +
            "  read -r VOL < \"$BAT_DIR/voltage_now\" 2>/dev/null || VOL=0; " +
            "  if [ \"${VOL:-0}\" -gt 0 ] 2>/dev/null; then " +
            "    VI=$(( VOL / 100000 )); BVOLT=\"$((VI / 10)).$((VI % 10))V\"; " +
            "  fi; " +
            "  read -r PW < \"$BAT_DIR/power_now\" 2>/dev/null || PW=0; " +
            "  if [ \"${PW:-0}\" -le 0 ] 2>/dev/null; then " +
            "    read -r CUR < \"$BAT_DIR/current_now\" 2>/dev/null || CUR=0; " +
            "    PW=$(( (CUR * VOL) / 1000000 )); " +
            "  fi; " +
            "  read -r EN < \"$BAT_DIR/energy_now\" 2>/dev/null || read -r EN < \"$BAT_DIR/charge_now\" 2>/dev/null || EN=0; " +
            "  read -r EF < \"$BAT_DIR/energy_full\" 2>/dev/null || read -r EF < \"$BAT_DIR/charge_full\" 2>/dev/null || EF=1; " +
            "  read -r ED < \"$BAT_DIR/energy_full_design\" 2>/dev/null || read -r ED < \"$BAT_DIR/charge_full_design\" 2>/dev/null || ED=0; " +
            "  [ \"${EF:-0}\" -gt 0 ] && [ \"${ED:-0}\" -gt 0 ] 2>/dev/null && HEALTH=$((EF * 100 / ED)); " +
            "  if [ \"${EN:-0}\" -gt 100000 ] && [ \"${EF:-0}\" -gt 100000 ] 2>/dev/null; then " +
            "    ENI=$(( EN / 100000 )); EFI=$(( EF / 100000 )); " +
            "    BWH=\"$((ENI/10)).$((ENI%10))/$((EFI/10)).$((EFI%10))Wh\"; " +
            "  fi; " +
            "  if [ \"${PW:-0}\" -gt 0 ] 2>/dev/null; then " +
            "    W_INT=$(( PW / 100000 )); " +
            "    W_VAL=\"$((W_INT / 10)).$((W_INT % 10))\"; " +
            "    if [ \"$BSTAT\" = 'Charging' ]; then " +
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
            "GPU_BUSY=-1; GPU_MHZ=0; GPU_MCLK=0; VRAM_U=0; VRAM_T=0; GTT_U=0; " +
            "for g in /sys/class/drm/card*/device; do " +
            "  [ -r \"$g/gpu_busy_percent\" ] && read -r GPU_BUSY < \"$g/gpu_busy_percent\"; " +
            "  if [ -r \"$g/pp_dpm_sclk\" ]; then " +
            "    MHZ=$(awk '/\\*/ {gsub(/[^0-9]/,\"\",$2); print $2; exit}' \"$g/pp_dpm_sclk\"); " +
            "    [ -n \"$MHZ\" ] && GPU_MHZ=$MHZ; " +
            "  fi; " +
            "  if [ -r \"$g/pp_dpm_mclk\" ]; then " +
            "    MMHZ=$(awk '/\\*/ {gsub(/[^0-9]/,\"\",$2); print $2; exit}' \"$g/pp_dpm_mclk\"); " +
            "    [ -n \"$MMHZ\" ] && GPU_MCLK=$MMHZ; " +
            "  fi; " +
            "  [ -r \"$g/mem_info_vram_used\" ] && read -r VRAM_U < \"$g/mem_info_vram_used\"; " +
            "  [ -r \"$g/mem_info_vram_total\" ] && read -r VRAM_T < \"$g/mem_info_vram_total\"; " +
            "  [ -r \"$g/mem_info_gtt_used\" ] && read -r GTT_U < \"$g/mem_info_gtt_used\"; " +
            "  [ \"${GPU_BUSY:- -1}\" -ge 0 ] 2>/dev/null && break; " +
            "done; " +
            "W_IF=$(awk 'NR>2 {gsub(/:/,\"\",$1); print $1; exit}' /proc/net/wireless 2>/dev/null); " +
            "W_SSID='Offline'; W_SIG=-1; W_DBM='--'; W_RATE='--'; W_BAND=''; " +
            "if [ -n \"$W_IF\" ]; then " +
            "  W_SIG=$(awk -v iface=\"$W_IF\" 'NR>2 && $1 ~ iface {gsub(/\\./,\"\",$3); q=int($3*100/70); if(q>100)q=100; print q; exit}' /proc/net/wireless 2>/dev/null); " +
            "  W_DBM=$(awk -v iface=\"$W_IF\" 'NR>2 && $1 ~ iface {gsub(/\\./,\"\",$4); print $4 \"dBm\"; exit}' /proc/net/wireless 2>/dev/null); " +
            "  if command -v iw >/dev/null 2>&1; then " +
            "    IW_OUT=$(iw dev \"$W_IF\" link 2>/dev/null); " +
            "    S_TMP=$(printf \"%s\\n\" \"$IW_OUT\" | awk -F'SSID: ' '/SSID:/ {print $2; exit}'); " +
            "    [ -n \"$S_TMP\" ] && W_SSID=\"$S_TMP\"; " +
            "    R_TMP=$(printf \"%s\\n\" \"$IW_OUT\" | awk '/tx bitrate:/ {print $3 \" \" $4; exit}'); " +
            "    [ -n \"$R_TMP\" ] && W_RATE=\"$R_TMP\"; " +
            "    FREQ=$(printf \"%s\\n\" \"$IW_OUT\" | awk '/freq:/ {print int($2); exit}'); " +
            "    if [ \"${FREQ:-0}\" -ge 5900 ] 2>/dev/null; then W_BAND='6G'; " +
            "    elif [ \"${FREQ:-0}\" -ge 4900 ] 2>/dev/null; then W_BAND='5G'; " +
            "    elif [ \"${FREQ:-0}\" -gt 0 ] 2>/dev/null; then W_BAND='2.4G'; fi; " +
            "  fi; " +
            "  if [ \"$W_SSID\" = 'Offline' ] && command -v nmcli >/dev/null 2>&1; then " +
            "    S_TMP=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\" {print $2; exit}'); " +
            "    [ -n \"$S_TMP\" ] && W_SSID=\"$S_TMP\"; " +
            "  fi; " +
            "fi; " +
            "IP_ADDR=$(ip -4 -o addr show scope global 2>/dev/null | awk '{split($4,a,\"/\"); print a[1]; exit}'); " +
            "TOP=$(ps -eo %mem,rss,comm --sort=-rss --no-headers | head -n 3 | awk '{mem=$1; rss=$2; $1=\"\"; $2=\"\"; sub(/^ +/, \"\"); gsub(/:/, \"\"); printf \"%s:%s%%:%.0fM|\", $0, mem, rss/1024}'); " +
            "FAIL=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l); " +
            "printf \"%s|%s %s %s|%s|%s|%s\\n%s|%s|%s|%s\\n%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\\n%s|%s|%s|%s|%s|%s|%s\\n%s|%s|%s|%s|%s|%s\\n%s\\n\" \"$KVER\" \"$L1\" \"$L2\" \"$L3\" \"$PRCS\" \"$GOV\" \"$PPROF\" \"${DF_H:---}\" \"$IGPU\" \"$NVME\" \"$FAN\" \"$WATTS\" \"$BTIME\" \"$HEALTH\" \"$BCAP\" \"$BSTAT\" \"$BVOLT\" \"$BWH\" \"$BCYC\" \"$BLIM\" \"$FAIL\" \"$GPU_BUSY\" \"$GPU_MHZ\" \"$GPU_MCLK\" \"$VRAM_U\" \"$VRAM_T\" \"$GTT_U\" \"$GPWR\" \"$W_SSID\" \"${W_SIG:- -1}\" \"${W_DBM:---}\" \"$W_RATE\" \"$W_BAND\" \"${IP_ADDR:---}\" \"$TOP\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 10) return;

                // 0: Ядра CPU
                let corePairs = lines[0].trim().split(" ").filter(s => s.indexOf(":") !== -1);
                let count = corePairs.length;
                let newLoads = new Array(count);
                let newPeaks = new Array(count);
                let newTotals = new Array(count);
                let newIdles = new Array(count);

                for (let i = 0; i < count; i++) {
                    let sep = corePairs[i].indexOf(":");
                    let tot = Number(corePairs[i].slice(0, sep)) || 0;
                    let idl = Number(corePairs[i].slice(sep + 1)) || 0;
                    newTotals[i] = tot;
                    newIdles[i] = idl;
                    if (dashWindow._prevCoreTotals.length > i) {
                        let dTot = tot - dashWindow._prevCoreTotals[i];
                        let dIdl = idl - dashWindow._prevCoreIdles[i];
                        newLoads[i] = dTot > 0 ? Math.max(0.05, Math.min(1.0, (dTot - dIdl) / dTot)) : 0.05;
                    } else {
                        newLoads[i] = 0.08;
                    }
                    let prevP = (dashWindow.corePeaks && dashWindow.corePeaks.length > i) ? dashWindow.corePeaks[i] : 0;
                    newPeaks[i] = Math.max(newLoads[i], Math.max(0.06, prevP - 0.05));
                }
                if (count > 0) {
                    dashWindow.coreLoads = newLoads;
                    dashWindow.corePeaks = newPeaks;
                    dashWindow._prevCoreTotals = newTotals;
                    dashWindow._prevCoreIdles = newIdles;
                }

                // 1 & 2: Частота CPU и ZRAM
                dashWindow.cpuFreqGhz = lines[1].trim();
                dashWindow.zramText = lines[2].trim();

                let nowMs = Date.now();

                // 3: Скорость диска R/W
                let dk = lines[3].split("|");
                if (dk.length >= 2) {
                    let rSec = Number(dk[0]) || 0;
                    let wSec = Number(dk[1]) || 0;
                    if (dashWindow._prevReadSectors >= 0 && dashWindow._lastIoSampleMs > 0) {
                        let dtSec = Math.max(0.5, (nowMs - dashWindow._lastIoSampleMs) / 1000.0);
                        let rMb = Math.max(0, ((rSec - dashWindow._prevReadSectors) * 512) / (dtSec * 1048576));
                        let wMb = Math.max(0, ((wSec - dashWindow._prevWriteSectors) * 512) / (dtSec * 1048576));
                        dashWindow.diskReadRate = rMb.toFixed(1) + "M/s";
                        dashWindow.diskWriteRate = wMb.toFixed(1) + "M/s";
                    }
                    dashWindow._prevReadSectors = rSec;
                    dashWindow._prevWriteSectors = wSec;
                    dashWindow._lastIoSampleMs = nowMs;
                }

                // 4: Сетевой трафик RX/TX
                let nt = lines[4].split("|");
                if (nt.length >= 2) {
                    let rxB = Number(nt[0]) || 0;
                    let txB = Number(nt[1]) || 0;
                    dashWindow.netRxTotal = dashWindow.formatBytesCompact(rxB);
                    dashWindow.netTxTotal = dashWindow.formatBytesCompact(txB);
                    if (dashWindow._prevRxBytes >= 0 && dashWindow._lastNetSampleMs > 0) {
                        let dtNet = Math.max(0.5, (nowMs - dashWindow._lastNetSampleMs) / 1000.0);
                        let rxSpd = Math.max(0, (rxB - dashWindow._prevRxBytes) / dtNet);
                        let txSpd = Math.max(0, (txB - dashWindow._prevTxBytes) / dtNet);
                        dashWindow.netRxRate = dashWindow.formatRate(rxSpd);
                        dashWindow.netTxRate = dashWindow.formatRate(txSpd);
                    }
                    dashWindow._prevRxBytes = rxB;
                    dashWindow._prevTxBytes = txB;
                    dashWindow._lastNetSampleMs = nowMs;
                }

                // 5: Ядро, Load Avg, Процессы, Governor, Power Profile
                let sysInfo = lines[5].split("|");
                if (sysInfo.length >= 5) {
                    let fullK = sysInfo[0].trim();
                    dashWindow.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    dashWindow.loadAvgText = sysInfo[1].trim();
                    dashWindow.procsCountText = sysInfo[2].trim();
                    dashWindow.cpuGovernor = sysInfo[3].trim();
                    let pRaw = sysInfo[4].trim();
                    if (pRaw === "power-saver" || pRaw === "balanced" || pRaw === "performance") {
                        dashWindow.powerProfileName = pRaw;
                    }
                }

                // 6: /home, iGPU, NVMe, Fan RPM
                let hwInfo = lines[6].split("|");
                if (hwInfo.length >= 4) {
                    dashWindow.homeFreeSpace = hwInfo[0].trim();
                    let rawIgpu = parseInt(hwInfo[1], 10);
                    let rawNvme = parseInt(hwInfo[2], 10);
                    dashWindow.igpuTemp = rawIgpu > 0 ? Math.round(rawIgpu / 1000) : -1;
                    dashWindow.nvmeTemp = rawNvme > 0 ? Math.round(rawNvme / 1000) : -1;
                    dashWindow.fanRpm = parseInt(hwInfo[3], 10) || 0;
                }

                // 7: Расширенная батарея, порог заряда и systemd
                let pwrInfo = lines[7].split("|");
                if (pwrInfo.length >= 10) {
                    dashWindow.powerWattsText = pwrInfo[0].trim();
                    dashWindow.batTimeLeft = pwrInfo[1].trim();
                    let hVal = parseInt(pwrInfo[2], 10);
                    dashWindow.batHealthPct = !isNaN(hVal) ? hVal : -1;
                    let cVal = parseInt(pwrInfo[3], 10);
                    dashWindow.batCapacityPct = !isNaN(cVal) ? cVal : -1;
                    dashWindow.batStatus = pwrInfo[4].trim().toUpperCase();
                    dashWindow.batVoltage = pwrInfo[5].trim();
                    dashWindow.batEnergyWh = pwrInfo[6].trim();
                    let cycVal = parseInt(pwrInfo[7], 10);
                    dashWindow.batCycles = !isNaN(cycVal) ? cycVal : -1;
                    let limVal = parseInt(pwrInfo[8], 10);
                    dashWindow.batChargeLimit = !isNaN(limVal) ? limVal : -1;
                    dashWindow.failedUnitsCount = parseInt(pwrInfo[9], 10) || 0;
                }

                // 8: Расширенная GPU телеметрия
                let gpuInfo = lines[8].split("|");
                if (gpuInfo.length >= 7) {
                    let gBusy = parseInt(gpuInfo[0], 10);
                    dashWindow.gpuBusyPct = !isNaN(gBusy) ? gBusy : -1;
                    dashWindow.gpuClockMhz = parseInt(gpuInfo[1], 10) || 0;
                    dashWindow.gpuMemClockMhz = parseInt(gpuInfo[2], 10) || 0;
                    let vUsed = Number(gpuInfo[3]) || 0;
                    let vTot = Number(gpuInfo[4]) || 0;
                    let gttU = Number(gpuInfo[5]) || 0;
                    dashWindow.vramUsedGb = vUsed / 1073741824.0;
                    dashWindow.vramTotalGb = vTot / 1073741824.0;
                    dashWindow.gttUsedGb = gttU / 1073741824.0;
                    dashWindow.gpuPowerWatts = gpuInfo[6].trim();

                    if (gBusy >= 0) {
                        let gHist = dashWindow.gpuHistory.slice();
                        gHist.push(Math.min(100, Math.max(0, gBusy)));
                        if (gHist.length > 36) gHist.shift();
                        dashWindow.gpuHistory = gHist;
                        if (dashWindow.visible) scopeCanvas.requestPaint();
                    }
                }

                // 9: Расширенный Wi-Fi и IP
                let wifiInfo = lines[9].split("|");
                if (wifiInfo.length >= 6) {
                    dashWindow.wifiSsid = wifiInfo[0].trim() || "Offline";
                    let wSig = parseInt(wifiInfo[1], 10);
                    dashWindow.wifiSignalPct = !isNaN(wSig) ? wSig : -1;
                    dashWindow.wifiDbm = wifiInfo[2].trim() || "--";
                    dashWindow.wifiBitrate = wifiInfo[3].trim() || "--";
                    dashWindow.wifiBand = wifiInfo[4].trim();
                    dashWindow.localIpAddr = wifiInfo[5].trim() || "--";
                }

                // 10: Топ-3 RAM процесса
                if (lines.length >= 11 && lines[10].trim().length > 0) {
                    let tList = [];
                    let tRaw = lines[10].trim().split("|").filter(s => s.length > 0);
                    for (let j = 0; j < tRaw.length; j++) {
                        let p = tRaw[j].split(":");
                        tList.push({
                            name: p[0],
                            pct: p[1] || "0%",
                            pctNum: parseFloat(p[1]) || 0,
                            rss: p[2] || "0M"
                        });
                    }
                    dashWindow.topRamProcs = tList;
                }
            }
        }
    }

    Timer {
        interval: 1500
        running: dashWindow.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
        }
    }

    // =========================================================================
    // ЗАТЕМНЕНИЕ ФОНА
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: "#B4030508"
        opacity: consoleShell.opacity

        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.dashboardOpen = false
        }
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: dashWindow.isOpen

        Keys.onEscapePressed: SystemState.dashboardOpen = false
        Keys.onTabPressed: dashWindow.scopeFilter = (dashWindow.scopeFilter + 1) % 4
        Keys.onDigit1Pressed: SystemState.runQuickAction("screenshot")
        Keys.onDigit2Pressed: SystemState.runQuickAction("record")
        Keys.onDigit3Pressed: SystemState.runQuickAction("wallpapers")
        Keys.onDigit4Pressed: SystemState.runQuickAction("colorpicker")
        Keys.onDigit5Pressed: SystemState.runQuickAction("clearclip")
        Keys.onDigit6Pressed: SystemState.runQuickAction("reload")
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_R) {
                dashWindow.triggerRefresh();
                event.accepted = true;
            }
        }

        // =====================================================================
        // ГЛАВНЫЙ КОРПУС: DEVX-DESK TELEMETRY CONSOLE
        // =====================================================================
        Rectangle {
            id: consoleShell
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, 1020)
            height: 478
            radius: 24
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive
            antialiasing: true

            opacity: dashWindow.isOpen ? 1.0 : 0.0
            scale: dashWindow.isOpen ? 1.0 : 0.95

            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }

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
                // ВЕРХНЯЯ ТЕЛЕМЕТРИЧЕСКАЯ ШИНА: ТУРБИНА GPU/CPU + DEVX-DESK
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 14
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 7
                        spacing: 10

                        // Анимированный логотип-турбина GPU/CPU
                        Item {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32

                            Canvas {
                                id: logoCanvas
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
                                    let col = dashWindow.fanBoostActive ? "#38BDF8" : dashWindow.cpuAccent;
                                    let ang = dashWindow.turbineAngle;

                                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, dashWindow.fanBoostActive ? 0.85 : 0.45);
                                    ctx.lineWidth = 1.3;
                                    ctx.lineCap = "round";
                                    for (let p = -1; p <= 1; p++) {
                                        let off = p * 5.0;
                                        ctx.beginPath(); ctx.moveTo(cx + off, 1.5); ctx.lineTo(cx + off, 4.0); ctx.stroke();
                                        ctx.beginPath(); ctx.moveTo(cx + off, h - 1.5); ctx.lineTo(cx + off, h - 4.0); ctx.stroke();
                                        ctx.beginPath(); ctx.moveTo(1.5, cy + off); ctx.lineTo(4.0, cy + off); ctx.stroke();
                                        ctx.beginPath(); ctx.moveTo(w - 1.5, cy + off); ctx.lineTo(w - 4.0, cy + off); ctx.stroke();
                                    }

                                    ctx.beginPath();
                                    ctx.roundedRect(4.5, 4.5, w - 9.0, h - 9.0, 5.5, 5.5);
                                    ctx.fillStyle = "rgba(255, 255, 255, 0.04)";
                                    ctx.fill();
                                    ctx.lineWidth = 1.3;
                                    ctx.strokeStyle = col;
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 8.6, 0, Math.PI * 2);
                                    ctx.lineWidth = 1.0;
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.16)";
                                    ctx.stroke();

                                    let blades = 7;
                                    ctx.lineWidth = 1.6;
                                    ctx.lineCap = "round";
                                    for (let b = 0; b < blades; b++) {
                                        let a = ang + (b * Math.PI * 2) / blades;
                                        let r1 = 2.6;
                                        let r2 = 7.8;
                                        let x1 = cx + Math.cos(a) * r1;
                                        let y1 = cy + Math.sin(a) * r1;
                                        let xc = cx + Math.cos(a + 0.38) * ((r1 + r2) * 0.55);
                                        let yc = cy + Math.sin(a + 0.38) * ((r1 + r2) * 0.55);
                                        let x2 = cx + Math.cos(a + 0.62) * r2;
                                        let y2 = cy + Math.sin(a + 0.62) * r2;

                                        ctx.beginPath();
                                        ctx.moveTo(x1, y1);
                                        ctx.quadraticCurveTo(xc, yc, x2, y2);
                                        ctx.strokeStyle = (b % 2 === 0) ? col : "rgba(255, 255, 255, 0.72)";
                                        ctx.stroke();
                                    }

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 2.5, 0, Math.PI * 2);
                                    ctx.fillStyle = col;
                                    ctx.fill();
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWindow.setFanMode(dashWindow.fanBoostActive ? 0 : 60)
                            }
                        }

                        Text {
                            text: "DevX-Desk"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.bold: true
                            font.letterSpacing: 0.6
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            Layout.preferredWidth: Math.max(82, kBadge.implicitWidth + 26)
                            Layout.preferredHeight: 22
                            radius: 7
                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.12)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.45)

                            Text {
                                id: kBadge
                                anchors.centerIn: parent
                                text: dashWindow.kernelShort
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: Theme.accentPrimary
                            }
                        }

                        Rectangle {
                            visible: dashWindow.failedUnitsCount > 0
                            Layout.preferredWidth: fBadge.implicitWidth + 16
                            Layout.preferredHeight: 22
                            radius: 7
                            color: Qt.rgba(0.96, 0.25, 0.37, 0.16)
                            border.width: 1
                            border.color: "#F43F5E"

                            Text {
                                id: fBadge
                                anchors.centerIn: parent
                                text: dashWindow.failedUnitsCount + " FAILED"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: "#F43F5E"
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 14
                            color: Theme.borderDefault
                        }

                        Text {
                            text: "UP " + (SystemState.uptimeStr || "0m")
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "·"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "LOAD " + dashWindow.loadAvgText
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "·"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "TASKS " + dashWindow.procsCountText
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            visible: typeof SystemState.openTaskManager === "function"
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: tmTxt.implicitWidth + 16
                            radius: 14
                            color: tmMouse.containsMouse ? Theme.bgElevated : "transparent"
                            border.width: 1
                            border.color: tmMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                            Text {
                                id: tmTxt
                                anchors.centerIn: parent
                                text: "Tasks ↗"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: tmMouse.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                id: tmMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SystemState.dashboardOpen = false;
                                    SystemState.openTaskManager();
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: syncMouse.containsMouse ? Theme.bgElevated : "transparent"
                            border.width: 1
                            border.color: syncMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                            Text {
                                anchors.centerIn: parent
                                text: "↻"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                font.bold: true
                                rotation: dashWindow.syncSpin
                                color: syncMouse.containsMouse ? Theme.accentPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                id: syncMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWindow.triggerRefresh()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: closeBtnMouse.containsMouse ? Theme.bgElevated : "transparent"
                            border.width: 1
                            border.color: closeBtnMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                            scale: closeBtnMouse.pressed ? 0.9 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                rotation: closeBtnMouse.containsMouse ? 90 : 0
                                color: closeBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.dashboardOpen = false
                            }
                        }
                    }
                }

                // =============================================================
                // ТРЁХКРЫЛАЯ РАБОЧАЯ ПАНЕЛЬ
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // =========================================================
                    // ЛЕВОЕ КРЫЛО (274px): CPU, POWER PROFILE, EQUALIZER & FAN
                    // =========================================================
                    Rectangle {
                        Layout.preferredWidth: 274
                        Layout.minimumWidth: 260
                        Layout.fillHeight: true
                        radius: 18
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Column {
                                    spacing: 2
                                    Text {
                                        text: "COMPUTE UNIT · " + dashWindow.cpuGovernor.toUpperCase()
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        font.letterSpacing: 0.6
                                        color: Theme.textSecondary
                                    }
                                    Text {
                                        text: dashWindow.cpuFreqGhz + (SystemState.cpuTemp > 0 ? (" · " + SystemState.cpuTemp + "°C") : "")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: dashWindow.cpuAccent
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                RowLayout {
                                    spacing: 1
                                    Text {
                                        Layout.alignment: Qt.AlignBaseline
                                        text: String(SystemState.cpuUsage)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 25
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignBaseline
                                        text: "%"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: dashWindow.cpuAccent
                                    }
                                }
                            }

                            // Компактный переключатель профилей питания: LOW / BAL / PERF
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 24
                                Layout.maximumHeight: 24
                                spacing: 5

                                Repeater {
                                    model: [
                                        { "id": "power-saver", "label": "LOW",  "tint": "#22C55E" },
                                        { "id": "balanced",    "label": "BAL",  "tint": "#38BDF8" },
                                        { "id": "performance", "label": "PERF", "tint": "#F59E0B" }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isAct: dashWindow.powerProfileName === modelData.id

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 7
                                        color: isAct ? modelData.tint : Theme.bgElevated
                                        border.width: 1
                                        border.color: isAct ? modelData.tint : (profBtnMouse.containsMouse ? modelData.tint : Theme.borderDefault)

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: isAct ? "#090D16" : Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: profBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashWindow.setPowerProfile(modelData.id)
                                        }
                                    }
                                }
                            }

                            // Большой эквалайзер потоков
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 145
                                radius: 13
                                color: Theme.bgElevated
                                border.width: 1
                                border.color: Theme.borderDefault

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Text {
                                            text: dashWindow.hoveredCore >= 0 && dashWindow.hoveredCore < dashWindow.coreLoads.length
                                                  ? ("CORE " + dashWindow.hoveredCore + " · " + Math.round(dashWindow.coreLoads[dashWindow.hoveredCore] * 100) + "%")
                                                  : "THREAD EQUALIZER"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            color: dashWindow.hoveredCore >= 0 ? Theme.accentPrimary : Theme.textSecondary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: dashWindow.coreLoads.length + "T"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.accentPrimary
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Column {
                                            anchors.fill: parent
                                            spacing: Math.max(1, (height - 3) / 4)
                                            Item { width: parent.width; height: 1 }
                                            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.04) }
                                            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                                            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.04) }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            spacing: 3

                                            Repeater {
                                                model: dashWindow.coreLoads
                                                delegate: Item {
                                                    required property real modelData
                                                    required property int index
                                                    readonly property real peakVal: (dashWindow.corePeaks && dashWindow.corePeaks.length > index) ? dashWindow.corePeaks[index] : modelData
                                                    readonly property color barCol: modelData >= 0.85 ? "#F43F5E" : (modelData >= 0.6 ? "#F59E0B" : Theme.accentPrimary)
                                                    readonly property bool isHov: dashWindow.hoveredCore === index

                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: 3
                                                        color: isHov ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.03)
                                                    }

                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        radius: 3
                                                        height: Math.max(4, Math.round(parent.height * Math.max(0.05, Math.min(1.0, modelData))))
                                                        color: barCol
                                                        opacity: isHov ? 1.0 : 0.9
                                                        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        anchors.bottomMargin: Math.max(5, Math.round(parent.height * Math.max(0.06, Math.min(0.98, peakVal))))
                                                        height: 2
                                                        radius: 1
                                                        color: isHov ? Theme.textPrimary : barCol
                                                        opacity: 0.75
                                                        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        onEntered: dashWindow.hoveredCore = index
                                                        onExited: if (dashWindow.hoveredCore === index) dashWindow.hoveredCore = -1
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Термоблок и 3 контрастные кнопки форсажа вентиляторов
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 74
                                Layout.maximumHeight: 74
                                radius: 13
                                color: Theme.bgElevated
                                border.width: 1
                                border.color: dashWindow.fanBoostActive ? "#38BDF8" : Theme.borderDefault

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Text {
                                            text: "iGPU " + (dashWindow.igpuTemp >= 0 ? dashWindow.igpuTemp + "°" : "--") + " · NVMe " + (dashWindow.nvmeTemp >= 0 ? dashWindow.nvmeTemp + "°" : "--")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: dashWindow.fanRpm > 0
                                                  ? (dashWindow.fanRpm + " RPM")
                                                  : (dashWindow.fanBoostActive ? "TURBO MAX" : "FAN AUTO")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: dashWindow.fanBoostActive ? "#38BDF8" : Theme.accentPrimary
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Layout.preferredHeight: 28
                                        Layout.maximumHeight: 28
                                        spacing: 6

                                        // Кнопка AUTO
                                        Rectangle {
                                            readonly property bool isAct: !dashWindow.fanBoostActive
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8
                                            color: isAct ? Theme.accentPrimary : Theme.bgCard
                                            border.width: 1
                                            border.color: isAct ? Theme.accentPrimary : Theme.borderActive

                                            Text {
                                                anchors.centerIn: parent
                                                text: "AUTO"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: isAct ? "#090D16" : Theme.textPrimary
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dashWindow.setFanMode(0)
                                            }
                                        }

                                        // Кнопка MAX 1M (60 сек)
                                        Rectangle {
                                            readonly property bool isAct: dashWindow.fanBoostActive && dashWindow.fanBoostDuration === 60
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8
                                            color: isAct ? "#38BDF8" : Theme.bgCard
                                            border.width: 1
                                            border.color: isAct ? "#38BDF8" : (fan1mMouse.containsMouse ? "#38BDF8" : Theme.borderActive)

                                            Text {
                                                anchors.centerIn: parent
                                                text: isAct ? dashWindow.formatCountdown(dashWindow.fanBoostSecondsLeft) : "MAX 1M"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: isAct ? "#090D16" : Theme.textPrimary
                                            }

                                            MouseArea {
                                                id: fan1mMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dashWindow.setFanMode(60)
                                            }
                                        }

                                        // Кнопка MAX 3M (180 сек)
                                        Rectangle {
                                            readonly property bool isAct: dashWindow.fanBoostActive && dashWindow.fanBoostDuration === 180
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8
                                            color: isAct ? "#38BDF8" : Theme.bgCard
                                            border.width: 1
                                            border.color: isAct ? "#38BDF8" : (fan3mMouse.containsMouse ? "#38BDF8" : Theme.borderActive)

                                            Text {
                                                anchors.centerIn: parent
                                                text: isAct ? dashWindow.formatCountdown(dashWindow.fanBoostSecondsLeft) : "MAX 3M"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: isAct ? "#090D16" : Theme.textPrimary
                                            }

                                            MouseArea {
                                                id: fan3mMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dashWindow.setFanMode(180)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ЦЕНТРАЛЬНОЕ КРЫЛО (426px): SCOPE + GPU + MEM/DISK
                    // =========================================================
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 380
                        Layout.preferredWidth: 426
                        Layout.fillHeight: true
                        spacing: 8

                        // 1. 3-канальный осциллограф SIGNAL SCOPE
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 18
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 7

                                    Text {
                                        text: "SCOPE"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 0.8
                                        color: Theme.textSecondary
                                    }

                                    Row {
                                        spacing: 3
                                        visible: dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 1
                                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dashWindow.cpuAccent }
                                        Text { text: "CPU " + SystemState.cpuUsage + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dashWindow.cpuAccent }
                                    }

                                    Row {
                                        spacing: 3
                                        visible: (dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 2) && dashWindow.gpuBusyPct >= 0
                                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dashWindow.gpuAccent }
                                        Text { text: "GPU " + dashWindow.gpuBusyPct + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dashWindow.gpuAccent }
                                    }

                                    Row {
                                        spacing: 3
                                        visible: dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 3
                                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dashWindow.ramAccent }
                                        Text { text: "RAM " + dashWindow.ramPercentSafe + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dashWindow.ramAccent }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: modeRow.implicitWidth + 6
                                        radius: 9.5
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Row {
                                            id: modeRow
                                            anchors.centerIn: parent
                                            spacing: 2

                                            Repeater {
                                                model: ["ALL", "CPU", "GPU", "RAM"]
                                                delegate: Rectangle {
                                                    required property string modelData
                                                    required property int index
                                                    readonly property bool act: dashWindow.scopeFilter === index
                                                    width: mTxt.implicitWidth + 8
                                                    height: 14
                                                    radius: 7
                                                    color: act ? Theme.accentPrimary : "transparent"

                                                    Text {
                                                        id: mTxt
                                                        anchors.centerIn: parent
                                                        text: modelData
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 7
                                                        font.bold: true
                                                        color: act ? "#090D16" : Theme.textSecondary
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: dashWindow.scopeFilter = index
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 11
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: Theme.borderDefault

                                    Canvas {
                                        id: scopeCanvas
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        antialiasing: true

                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()

                                        function drawTrace(ctx, data, w, h, col, fillAlpha) {
                                            if (!data || data.length < 2) return;
                                            let step = w / (data.length - 1);

                                            let grad = ctx.createLinearGradient(0, 0, 0, h);
                                            grad.addColorStop(0, Qt.rgba(col.r, col.g, col.b, fillAlpha));
                                            grad.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.0));

                                            ctx.beginPath();
                                            ctx.moveTo(0, h);
                                            for (let i = 0; i < data.length; i++) {
                                                let x = i * step;
                                                let y = h - (Math.min(100, Math.max(0, data[i])) / 100) * (h - 8) - 4;
                                                ctx.lineTo(x, y);
                                            }
                                            ctx.lineTo(w, h);
                                            ctx.closePath();
                                            ctx.fillStyle = grad;
                                            ctx.fill();

                                            ctx.strokeStyle = col;
                                            ctx.lineWidth = 1.8;
                                            ctx.lineJoin = "round";
                                            ctx.beginPath();
                                            let lx = 0;
                                            let ly = h;
                                            for (let j = 0; j < data.length; j++) {
                                                let x = j * step;
                                                let y = h - (Math.min(100, Math.max(0, data[j])) / 100) * (h - 8) - 4;
                                                if (j === 0) ctx.moveTo(x, y);
                                                else ctx.lineTo(x, y);
                                                lx = x;
                                                ly = y;
                                            }
                                            ctx.stroke();

                                            ctx.beginPath();
                                            ctx.arc(lx - 2, ly, 2.3, 0, Math.PI * 2);
                                            ctx.fillStyle = col;
                                            ctx.fill();
                                        }

                                        onPaint: {
                                            let w = width;
                                            let h = height;
                                            if (w <= 4 || h <= 4) return;
                                            let ctx = getContext("2d");
                                            ctx.clearRect(0, 0, w, h);

                                            ctx.strokeStyle = "rgba(255, 255, 255, 0.05)";
                                            ctx.lineWidth = 1;
                                            for (let r = 1; r <= 2; r++) {
                                                let gy = Math.round((h / 3) * r) + 0.5;
                                                ctx.beginPath();
                                                ctx.moveTo(0, gy);
                                                ctx.lineTo(w, gy);
                                                ctx.stroke();
                                            }
                                            for (let c = 1; c <= 5; c++) {
                                                let gx = Math.round((w / 6) * c) + 0.5;
                                                ctx.beginPath();
                                                ctx.moveTo(gx, 0);
                                                ctx.lineTo(gx, h);
                                                ctx.stroke();
                                            }

                                            if (dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 3) {
                                                drawTrace(ctx, SystemState.ramHistory, w, h, dashWindow.ramAccent, 0.14);
                                            }
                                            if (dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 2) {
                                                drawTrace(ctx, dashWindow.gpuHistory, w, h, dashWindow.gpuAccent, 0.18);
                                            }
                                            if (dashWindow.scopeFilter === 0 || dashWindow.scopeFilter === 1) {
                                                drawTrace(ctx, SystemState.cpuHistory, w, h, dashWindow.cpuAccent, 0.22);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 2. Расширенный блок GRAPHICS GPU
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 150
                            radius: 18
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "GRAPHICS GPU"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        color: Theme.textSecondary
                                    }

                                    Rectangle {
                                        visible: dashWindow.gpuClockMhz > 0
                                        Layout.preferredWidth: sClkTxt.implicitWidth + 10
                                        Layout.preferredHeight: 17
                                        radius: 5
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Text {
                                            id: sClkTxt
                                            anchors.centerIn: parent
                                            text: "SCLK " + dashWindow.gpuClockMhz + "MHz"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: dashWindow.gpuAccent
                                        }
                                    }

                                    Rectangle {
                                        visible: dashWindow.gpuMemClockMhz > 0
                                        Layout.preferredWidth: mClkTxt.implicitWidth + 10
                                        Layout.preferredHeight: 17
                                        radius: 5
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Text {
                                            id: mClkTxt
                                            anchors.centerIn: parent
                                            text: "MCLK " + dashWindow.gpuMemClockMhz + "MHz"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: dashWindow.gpuBusyPct >= 0 ? (dashWindow.gpuBusyPct + "%") : "--"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 18
                                        font.bold: true
                                        color: dashWindow.gpuAccent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "SHADER / CORE LOAD"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: (dashWindow.igpuTemp >= 0 ? ("EDGE " + dashWindow.igpuTemp + "°C") : "") +
                                                  (dashWindow.gpuPowerWatts !== "--" ? (" · PWR " + dashWindow.gpuPowerWatts) : "")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: Theme.bgElevated

                                        Rectangle {
                                            width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, (dashWindow.gpuBusyPct >= 0 ? dashWindow.gpuBusyPct : 0) / 100.0)))
                                            height: parent.height
                                            radius: 3
                                            color: dashWindow.gpuAccent
                                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: dashWindow.vramTotalGb > 0
                                                  ? ("VRAM " + dashWindow.vramUsedGb.toFixed(2) + " / " + dashWindow.vramTotalGb.toFixed(1) + " GB (" + dashWindow.vramPercentSafe + "%)")
                                                  : "DEDICATED VRAM"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: dashWindow.gttUsedGb > 0 ? ("GTT " + dashWindow.gttUsedGb.toFixed(1) + "G") : ""
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: Theme.bgElevated

                                        Rectangle {
                                            width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, dashWindow.vramPercentSafe / 100.0)))
                                            height: parent.height
                                            radius: 3
                                            color: "#38BDF8"
                                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }
                            }
                        }

                        // 3. Нижний ряд: MEMORY & STORAGE
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8

                            // MEMORY
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 200
                                Layout.fillHeight: true
                                radius: 16
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderDefault

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "MEMORY"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            color: Theme.textSecondary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: dashWindow.ramPercentSafe + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 16
                                            font.bold: true
                                            color: dashWindow.ramAccent
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: Theme.bgElevated

                                        Rectangle {
                                            width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, dashWindow.ramPercentSafe / 100.0)))
                                            height: parent.height
                                            radius: 3
                                            color: dashWindow.ramAccent
                                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: SystemState.ramUsedGb.toFixed(1) + "/" + SystemState.ramTotalGb.toFixed(1) + "G"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "ZRAM " + dashWindow.zramText
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                    }
                                }
                            }

                            // STORAGE
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 200
                                Layout.fillHeight: true
                                radius: 16
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderDefault

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "STORAGE"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            color: Theme.textSecondary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: SystemState.diskPercent + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 16
                                            font.bold: true
                                            color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.textPrimary
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: Theme.bgElevated

                                        Rectangle {
                                            width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, SystemState.diskPercent / 100.0)))
                                            height: parent.height
                                            radius: 3
                                            color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary
                                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: dashWindow.homeFreeSpace + " free"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "▲" + dashWindow.diskReadRate + " ▼" + dashWindow.diskWriteRate
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: "#38BDF8"
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ПРАВОЕ КРЫЛО (284px): WI-FI + BATTERY & LIMIT + RAM + PAD
                    // =========================================================
                    ColumnLayout {
                        Layout.preferredWidth: 284
                        Layout.minimumWidth: 268
                        Layout.fillHeight: true
                        spacing: 7

                        // 1. Карточка WI-FI & NETWORK (88px)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 88
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: dashWindow.wifiSignalPct >= 0 ? "#22C55E" : "#F43F5E"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: dashWindow.wifiSsid
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: dashWindow.wifiBand.length > 0
                                        Layout.preferredWidth: bndTxt.implicitWidth + 8
                                        Layout.preferredHeight: 15
                                        radius: 4
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Text {
                                            id: bndTxt
                                            anchors.centerIn: parent
                                            text: dashWindow.wifiBand
                                            font.family: Theme.fontMono
                                            font.pixelSize: 7
                                            font.bold: true
                                            color: Theme.accentPrimary
                                        }
                                    }

                                    Text {
                                        text: dashWindow.wifiSignalPct >= 0
                                              ? (dashWindow.wifiSignalPct + "% · " + dashWindow.wifiDbm)
                                              : "NO LINK"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: dashWindow.wifiSignalPct >= 50 ? "#22C55E" : (dashWindow.wifiSignalPct >= 0 ? "#F59E0B" : "#F43F5E")
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4
                                    radius: 2
                                    color: Theme.bgElevated

                                    Rectangle {
                                        width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (dashWindow.wifiSignalPct >= 0 ? dashWindow.wifiSignalPct : 0) / 100.0)))
                                        height: parent.height
                                        radius: 2
                                        color: dashWindow.wifiSignalPct >= 50 ? "#22C55E" : "#F59E0B"
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "↓" + dashWindow.netRxRate + " ↑" + dashWindow.netTxRate
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#38BDF8"
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: dashWindow.wifiBitrate
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "IP " + dashWindow.localIpAddr
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "Σ ↓" + dashWindow.netRxTotal + " ↑" + dashWindow.netTxTotal
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textPrimary
                                    }
                                }
                            }
                        }

                        // 2. Карточка BATTERY, HEALTH, CYCLES & BYPASS CHARGE LIMIT (122px)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 122
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: (dashWindow.batChargeLimit > 0 && dashWindow.batChargeLimit < 100) ? "#22C55E" : Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    spacing: 6

                                    Text {
                                        text: "BAT " + (dashWindow.batCapacityPct >= 0 ? (dashWindow.batCapacityPct + "%") : "--")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: bStTxt.implicitWidth + 8
                                        Layout.preferredHeight: 15
                                        radius: 4
                                        color: dashWindow.batStatus === "CHARGING" ? Qt.rgba(0.13, 0.77, 0.37, 0.18) : Theme.bgElevated
                                        border.width: 1
                                        border.color: dashWindow.batStatus === "CHARGING" ? "#22C55E" : Theme.borderDefault

                                        Text {
                                            id: bStTxt
                                            anchors.centerIn: parent
                                            text: dashWindow.batStatus
                                            font.family: Theme.fontMono
                                            font.pixelSize: 7
                                            font.bold: true
                                            color: dashWindow.batStatus === "CHARGING" ? "#22C55E" : Theme.textSecondary
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: dashWindow.powerWattsText
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: dashWindow.powerWattsText.indexOf("+") === 0 ? "#22C55E" : "#38BDF8"
                                    }
                                }

                                // Шкала заряда с маркером лимита
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4
                                    radius: 2
                                    color: Theme.bgElevated

                                    Rectangle {
                                        width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (dashWindow.batCapacityPct >= 0 ? dashWindow.batCapacityPct : 0) / 100.0)))
                                        height: parent.height
                                        radius: 2
                                        color: dashWindow.batStatus === "CHARGING" ? "#22C55E" : (dashWindow.batCapacityPct <= 20 ? "#F43F5E" : "#38BDF8")
                                    }

                                    Rectangle {
                                        visible: dashWindow.batChargeLimit > 0 && dashWindow.batChargeLimit < 100
                                        x: Math.max(0, Math.min(parent.width - 2, parent.width * (dashWindow.batChargeLimit / 100.0)))
                                        width: 2
                                        height: parent.height + 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: "#FACC15"
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Text {
                                        text: "ETA " + dashWindow.batTimeLeft
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: dashWindow.batEnergyWh + " · " + dashWindow.batVoltage
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Text {
                                        text: dashWindow.batHealthPct >= 0 ? ("HEALTH " + dashWindow.batHealthPct + "%") : "AC DIRECT"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.accentPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: dashWindow.batCycles >= 0 ? ("CYCLES " + dashWindow.batCycles) : ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                // Переключатель безопасного порога заряда (AC Bypass / Long Life)
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 22
                                    Layout.maximumHeight: 22
                                    spacing: 4

                                    Text {
                                        text: dashWindow.batChargeLimit >= 0 ? "LIMIT" : "NO EC"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: dashWindow.batChargeLimit >= 0 ? Theme.textSecondary : "#F59E0B"
                                    }

                                    Repeater {
                                        model: [80, 100]
                                        delegate: Rectangle {
                                            required property int modelData
                                            readonly property bool isLim: dashWindow.batChargeLimit === modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 6
                                            color: isLim ? (modelData < 100 ? "#22C55E" : Theme.accentPrimary) : Theme.bgElevated
                                            border.width: 1
                                            border.color: isLim ? (modelData < 100 ? "#22C55E" : Theme.accentPrimary) : Theme.borderDefault

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData + "%"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: isLim ? "#090D16" : Theme.textPrimary
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dashWindow.setChargeLimit(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 3. Карточка TOP MEMORY (88px)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 88
                            radius: 16
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 9
                                spacing: 3

                                Text {
                                    text: "TOP MEMORY"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Theme.textSecondary
                                }

                                Repeater {
                                    model: dashWindow.topRamProcs
                                    delegate: RowLayout {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.preferredWidth: 108
                                            text: modelData.name
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: index === 0
                                            color: index === 0 ? Theme.textPrimary : Theme.textSecondary
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 4
                                            radius: 2
                                            color: Theme.bgElevated

                                            Rectangle {
                                                width: Math.max(4, parent.width * Math.min(1.0, modelData.pctNum / 35.0))
                                                height: parent.height
                                                radius: 2
                                                color: index === 0 ? dashWindow.ramAccent : Theme.accentPrimary
                                            }
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: modelData.rss
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: index === 0 ? dashWindow.ramAccent : Theme.textPrimary
                                        }
                                    }
                                }
                            }
                        }

                        // 4. Тактильная матрица кейкапов 3x2
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 3
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: [
                                    { "id": "screenshot",  "key": "1", "icon": "󰄀", "label": "Shot" },
                                    { "id": "record",      "key": "2", "icon": "󰑊", "label": SystemState.isRecording ? "Stop" : "Rec" },
                                    { "id": "wallpapers",  "key": "3", "icon": "󰸉", "label": "Walls" },
                                    { "id": "colorpicker", "key": "4", "icon": "󰈋", "label": "Pick" },
                                    { "id": "clearclip",   "key": "5", "icon": "󰃢", "label": "Wipe" },
                                    { "id": "reload",      "key": "6", "icon": "󰑐", "label": "Reload" }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isRec: modelData.id === "record" && SystemState.isRecording

                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 84
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)
                                    border.width: 1
                                    border.color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault)

                                    scale: keyMouse.pressed ? 0.91 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Text {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.topMargin: 3
                                        anchors.leftMargin: 6
                                        text: modelData.key
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: isRec ? "#090D16" : Theme.textSecondary
                                        opacity: keyMouse.containsMouse || isRec ? 0.95 : 0.5
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.icon
                                            font.family: Theme.fontMono
                                            font.pixelSize: 13
                                            color: isRec ? "#090D16" : (keyMouse.containsMouse ? Theme.accentPrimary : Theme.textPrimary)
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.label
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: isRec ? "#090D16" : Theme.textSecondary
                                        }
                                    }

                                    MouseArea {
                                        id: keyMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemState.runQuickAction(modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
