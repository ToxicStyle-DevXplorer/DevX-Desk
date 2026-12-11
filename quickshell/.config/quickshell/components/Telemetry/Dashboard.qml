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

    // =====================================================================
    // ===  ДВИЖОК СТИЛЯ И АНИМАЦИЙ (синхронизируется с Settings devx-ui.json)
    // =====================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property string stylePreset: "oneui"
    property string colorMode: "dark"
    property int autoDarkFrom: 19
    property int autoDarkTo: 7
    property string accentMode: "preset"
    property color customAccent: "#3e91ff"
    property bool dynamicColor: false
    property real radiusOverride: -1
    property real opacityOverride: -1
    property real fontScale: 1.0
    property string density: "normal"
    property string iconStyle: "preset"
    property string selStyle: "preset"
    property string fontOverride: ""
    property real winScale: 1.0
    property bool solidSurfaces: false

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animTabs: true
    property bool animHover: true
    property string tabAnimOverride: "auto"
    property bool perfMode: false

    property real nowMs: Date.now()
    property color sysBgBase: Theme.bgBase
    property color sysBgCard: Theme.bgCard
    property color sysBgElevated: Theme.bgElevated
    property color sysAccent: Theme.accentPrimary
    property color sysText: Theme.textPrimary
    property color sysSubtext: Theme.textSecondary
    property color sysBorder: Theme.borderDefault
    property color sysBorderActive: Theme.borderActive

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: null, light: null },
        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.90, openY: 0 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.70, openY: 0 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    ]

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1)
        if (sty.id === "system" && accentMode !== "custom") return c
        if (!isDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1)
        if (isDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1)
        return c
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue)
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) }
        }
        if (sty.id === "system" || !sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: sty.id === "system" ? sysBgElevated : Qt.lighter(pal.surface, isDark ? 1.18 : 0.95)
    readonly property color cAccent: accent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: sty.id === "system" ? sysBorder : glass(pal.text, 0.14)
    readonly property color cBorderActive: sty.id === "system" ? sysBorderActive : Qt.alpha(accent, 0.48)
    readonly property color onAccent: onColor(accent)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    function findById(list, id, fallbackIdx) {
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
        return list[fallbackIdx]
    }
    function inRange(h, from, to) {
        if (from === to) return false
        return from < to ? (h >= from && h < to) : (h >= from || h < to)
    }
    function onColor(c) {
        const col = Qt.lighter(c, 1.0)
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#101114" : "#ffffff"
    }
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)))
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)) }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms) { return Math.round(ms * durMul) }
    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) dashWindow[k] = d[k]
        }
    }

    FileView {
        id: uiCfgFile
        path: dashWindow.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { dashWindow.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {}
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload()
        nowMs = Date.now()
    }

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
        return dashWindow.cAccent;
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
        telemetryCenterWingInst.scopeCanvas.requestPaint();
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
        interval: dashWindow.perfMode ? 120 : 33
        running: dashWindow.visible && !dashWindow.reduceMotion
        repeat: true
        onTriggered: {
            let loadFactor = Math.max(SystemState.cpuUsage, Math.max(0, dashWindow.gpuBusyPct)) / 100.0;
            let rpmFactor = dashWindow.fanRpm > 0 ? Math.min(1.5, dashWindow.fanRpm / 3500.0) : loadFactor;
            let step = dashWindow.fanBoostActive ? 0.28 : (0.035 + Math.max(loadFactor, rpmFactor) * 0.14);
            dashWindow.turbineAngle = (dashWindow.turbineAngle + step) % (Math.PI * 2);
            telemetryHeaderInst.logoCanvas.requestPaint();
        }
    }

    onScopeFilterChanged: telemetryCenterWingInst.scopeCanvas.requestPaint()

    onIsOpenChanged: {
        if (isOpen) {
            hoveredCore = -1;
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            _prevRxBytes = -1;
            _prevTxBytes = -1;
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            dashScope.forceActiveFocus();
            telemetryCenterWingInst.scopeCanvas.requestPaint();
            telemetryHeaderInst.logoCanvas.requestPaint();
        }
    }

    Connections {
        target: SystemState
        function onCpuHistoryChanged() { if (dashWindow.visible) telemetryCenterWingInst.scopeCanvas.requestPaint(); }
        function onRamHistoryChanged() { if (dashWindow.visible) telemetryCenterWingInst.scopeCanvas.requestPaint(); }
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
                        if (dashWindow.visible) telemetryCenterWingInst.scopeCanvas.requestPaint();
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
            width: Math.min(parent.width - 32, Math.round(1020 * dashWindow.winScale))
            height: Math.min(parent.height - 32, Math.round(478 * dashWindow.winScale))
            radius: dashWindow.r(24)
            color: Qt.alpha(dashWindow.cBgBase, dashWindow.panelAlpha)
            border.width: 1
            border.color: dashWindow.cBorderActive
            antialiasing: true

            opacity: dashWindow.isOpen ? 1.0 : 0.0
            scale: (dashWindow.animWindow && !dashWindow.isOpen) ? dashWindow.mot.openScale : 1.0

            Behavior on color { ColorAnimation { duration: dashWindow.dur(220) } }
            Behavior on opacity { NumberAnimation { duration: dashWindow.dur(180); easing.type: dashWindow.easeStd } }
            Behavior on scale { NumberAnimation { duration: dashWindow.dur(260); easing.type: dashWindow.easeEmph; easing.overshoot: dashWindow.overshoot } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: dashWindow.r(23)
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(12 * dashWindow.densK)
                spacing: Math.round(10 * dashWindow.densK)

                // =============================================================
                // ВЕРХНЯЯ ТЕЛЕМЕТРИЧЕСКАЯ ШИНА: ТУРБИНА GPU/CPU + DEVX-DESK
                // =============================================================
                TelemetryHeader {
                    id: telemetryHeaderInst
                    dash: dashWindow 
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
                    TelemetryLeftWing { dash: dashWindow }

                    // =========================================================
                    // ЦЕНТРАЛЬНОЕ КРЫЛО (426px): SCOPE + GPU + MEM/DISK
                    // =========================================================
                    TelemetryCenterWing {
                        id: telemetryCenterWingInst
                        dash: dashWindow 
                    }

                    // =========================================================
                    // ПРАВОЕ КРЫЛО (284px): WI-FI + BATTERY & LIMIT + RAM + PAD
                    // =========================================================
                    TelemetryRightWing { dash: dashWindow }
                }
            }
        }
    }
}
