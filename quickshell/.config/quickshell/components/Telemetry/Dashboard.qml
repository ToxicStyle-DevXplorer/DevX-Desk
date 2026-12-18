import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: dashWindow

    readonly property bool isOpen: SystemState.dashboardOpen

    visible: isOpen || consoleShell.opacity > 0.01 || artbookShellInst.opacity > 0.01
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
    property string switchStyle: "preset"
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
    property string zramUsed: "--"
    property string uptimeText: "--"
    Timer { interval: 1000; repeat: true; running: dashWindow.isOpen; onTriggered: dashWindow.nowMs = Date.now() }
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
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, title: 24, dyn: false,
          dark:  { bg: "#0f1014", surface: "#16171d", text: "#f3f3f6", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf8", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.94, openY: 0 },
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
    readonly property bool isManga: true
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
        if (!sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: isManga ? (isDark ? "#1e2028" : "#f0ede6") : (sty.id === "system" ? sysBgElevated : Qt.lighter(pal.surface, isDark ? 1.18 : 0.95))
    readonly property color cAccent: accent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color inkBorder: isManga ? Qt.alpha(pal.text, 0.22) : sysBorder
    readonly property color cBorder: isManga ? Qt.alpha(pal.text, 0.22) : (sty.id === "system" ? sysBorder : glass(pal.text, 0.14))
    readonly property color cBorderActive: isManga ? Qt.alpha(accent, 0.65) : (sty.id === "system" ? sysBorderActive : Qt.alpha(accent, 0.48))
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
    readonly property real cpuValue: SystemState.cpuUsage
    readonly property real cpuHeat: SystemState.cpuTemp
    readonly property real freeRam: SystemState.ramTotalGb - SystemState.ramUsedGb
    property var cpuSamples: []
    property var ramSamples: []
    function closePanel() { SystemState.dashboardOpen = false }
    function quick(i) { SystemState.runQuickAction(["screenshot","record","wallpapers","colorpicker","clearclip","reload"][i]) }
    function restoreFocus() {
        dashScope.forceActiveFocus();
    }

    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) {
                if (k === "stylePreset" && d[k] === "devx-system") dashWindow[k] = "system"
                else dashWindow[k] = d[k]
            }
        }
    }

    Timer {
        id: uiReloadRetryTimer
        interval: 150
        repeat: false
        onTriggered: if (dashWindow.isOpen) uiCfgFile.reload()
    }

    Timer {
        id: uiSyncPollTimer
        interval: 600
        repeat: true
        running: dashWindow.isOpen
        onTriggered: if (dashWindow.isOpen) uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: dashWindow.uiCfgPath
        watchChanges: true
        property bool retryUsed: false
        property string previousJson: ""
        function retryOnce() {
            if (dashWindow.isOpen && !retryUsed) {
                retryUsed = true
                uiReloadRetryTimer.restart()
            }
        }
        onFileChanged: {
            retryUsed = false
            uiCfgFile.reload()
        }
        onLoadFailed: retryOnce()
        onLoaded: {
            try {
                const raw = text().trim()
                if (!raw.length) throw new Error("Empty UI configuration")
                if (raw !== previousJson) {
                    const config = JSON.parse(raw)
                    if (!config || typeof config !== "object" || Array.isArray(config))
                        throw new Error("Invalid UI configuration")
                    dashWindow.applyUiCfg(config)
                    previousJson = raw
                }
                retryUsed = false
                uiReloadRetryTimer.stop()
            } catch (e) {
                retryOnce()
            }
            watchChanges = false;
            watchChanges = true;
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
    property var netHistory: []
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

    Process { id: profileProc; onExited: batRefreshTimer.restart() }
    function setPowerProfile(prof) {
        if (profileProc.running) return
        if (!["power-saver","balanced","performance"].includes(prof)) return
        batRefreshTimer.restart()
        powerProfileName = prof;
        if (typeof SystemState.setPowerProfile === "function") {
            SystemState.setPowerProfile(prof);
        }
        let asusProf = prof === "performance" ? "Performance" : (prof === "power-saver" ? "Quiet" : "Balanced");
        let gov = prof === "performance" ? "performance" : "powersave";
        profileProc.command = ["sh", "-c",
            "command -v powerprofilesctl >/dev/null && powerprofilesctl set " + prof + " 2>/dev/null; " +
            "command -v asusctl >/dev/null && asusctl profile set " + asusProf + " 2>/dev/null; " +
            "for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do [ -w \"$g\" ] && echo " + gov + " > \"$g\" 2>/dev/null; done; true"
        ];
        profileProc.running = true;
        if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true;
    }

    function setChargeLimit(pct) {
        if (pct !== 80 && pct !== 100) return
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
            if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true;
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
            if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true;
        if (!dashWindow.isManga) telemetryCenterWingInst.scopeCanvas.requestPaint();
        else artbookShellInst.repaintActiveCanvases();
    }

    NumberAnimation {
        id: syncAnim
        target: dashWindow
        property: "syncSpin"
        duration: 440
        easing.type: Easing.OutBack
        easing.overshoot: 1.08
    }

    // Вращение турбины логотипа
    Timer {
        interval: dashWindow.perfMode ? 120 : 33
        running: dashWindow.visible && !dashWindow.reduceMotion && (!dashWindow.isManga || artbookShellInst.currentPage === 1)
        repeat: true
        onTriggered: {
            let loadFactor = Math.max(SystemState.cpuUsage, Math.max(0, dashWindow.gpuBusyPct)) / 100.0;
            let rpmFactor = dashWindow.fanRpm > 0 ? Math.min(1.5, dashWindow.fanRpm / 3500.0) : loadFactor;
            let step = dashWindow.fanBoostActive ? 0.28 : (0.035 + Math.max(loadFactor, rpmFactor) * 0.14);
            dashWindow.turbineAngle = (dashWindow.turbineAngle + step) % (Math.PI * 2);
            if (!dashWindow.isManga) telemetryHeaderInst.logoCanvas.requestPaint();
        }
    }

    onScopeFilterChanged: if (!dashWindow.isManga) telemetryCenterWingInst.scopeCanvas.requestPaint()

    onIsMangaChanged: Qt.callLater(syncShell)
    function syncShell() {
        artbookShellInst.resetFlipState();
        if (isManga) {
            artbookShellInst.repaintActiveCanvases();
            dashScope.forceActiveFocus();
        } else {
            telemetryCenterWingInst.scopeCanvas.requestPaint();
            telemetryHeaderInst.logoCanvas.requestPaint();
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            uiCfgFile.retryUsed = false
            uiCfgFile.reload()
            _prevCoreTotals = []
            _prevCoreIdles = []
            hoveredCore = -1;
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            _prevRxBytes = -1;
            _prevTxBytes = -1;
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true;
            dashScope.forceActiveFocus();
            if (!dashWindow.isManga) {
                telemetryCenterWingInst.scopeCanvas.requestPaint();
                telemetryHeaderInst.logoCanvas.requestPaint();
            } else {
                artbookShellInst.repaintActiveCanvases();
            }
        }
    }

    Connections {
        target: SystemState
        function onCpuHistoryChanged() { if (dashWindow.visible && !dashWindow.isManga) telemetryCenterWingInst.scopeCanvas.requestPaint(); }
        function onRamHistoryChanged() { if (dashWindow.visible && !dashWindow.isManga) telemetryCenterWingInst.scopeCanvas.requestPaint(); }
    }

    Process { id: fanControlProc; onExited: batRefreshTimer.restart() }

    Process {
        id: batLimitProc
        onExited: (exitCode, exitStatus) => {
            batRefreshTimer.restart();
        }
    }

    Timer {
        interval: 450
        id: batRefreshTimer
        repeat: false
        onTriggered: {
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true;
            else batRefreshTimer.restart();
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
            "export LC_ALL=C\n" +
            "ps -eo %mem,rss,comm --sort=-rss --no-headers | awk '\n" +
            "function readval(path, fallback, v) {\n" +
            "    if ((getline v < path) <= 0) v=fallback\n" +
            "    close(path)\n" +
            "    return v\n" +
            "}\n" +
            "function clockval(path, v) {\n" +
            "    while ((getline v < path)>0) if(index(v,\"*\")) {\n" +
            "        sub(/^[^:]*: */, \"\",v)\n" +
            "        close(path)\n" +
            "        return int(v)\n" +
            "    }\n" +
            "    close(path)\n" +
            "    return 0\n" +
            "}\n" +
            "BEGIN {\n" +
            "    gpu=nv=-1\n" +
            "    for(i=1;i<ARGC;i++){\n" +
            "        p=ARGV[i]\n" +
            "        if(p !~ /^\\/sys/) continue\n" +
            "        delete ARGV[i]\n" +
            "        if(p ~ /hwmon/){\n" +
            "            name=readval(p \"/name\",\"\")\n" +
            "            if(name==\"amdgpu\") {gpu=readval(p \"/temp1_input\",-1); draw=readval(p \"/power1_average\",0)}\n" +
            "            if(name==\"nvme\") nv=readval(p \"/temp1_input\",-1)\n" +
            "            fan=readval(p \"/fan1_input\",0)\n" +
            "            if(fan>rpm) rpm=fan\n" +
            "        } else if(p ~ /BAT/ && !bat && readval(p \"/capacity\",-1)>=0) bat=p\n" +
            "        else if(p ~ /drm/ && !card && readval(p \"/gpu_busy_percent\",-1)>=0) card=p\n" +
            "    }\n" +
            "}\n" +
            "FILENAME==\"/proc/stat\" && /^cpu[0-9]/ {\n" +
            "    total=0\n" +
            "    for(i=2;i<=9;i++) total+=$i\n" +
            "    cores=cores sprintf(\"%.0f:%.0f \",total,$5+$6)\n" +
            "}\n" +
            "FILENAME==\"/proc/cpuinfo\" && /^cpu MHz/ {freq+=$4; n++}\n" +
            "$1==\"SwapTotal:\" {swap=$2}\n" +
            "$1==\"SwapFree:\" {swap-=$2}\n" +
            "FILENAME==\"/proc/diskstats\" && $3~/^(nvme[0-9]+n[0-9]+|sd[a-z]+|vd[a-z]+|mmcblk[0-9]+)$/ {r+=$6;w+=$10}\n" +
            "FILENAME==\"/proc/net/dev\" && FNR>2 && $1!=\"lo:\" {rx+=$2;tx+=$10}\n" +
            "FILENAME==\"/proc/loadavg\" {load=$1 \" \" $2 \" \" $3; split($4,a,\"/\")}\n" +
            "FILENAME==\"-\" && FNR<=3 {\n" +
            "    percent=$1; rss=$2; $1=$2=\"\"\n" +
            "    sub(/^ +/,\"\"); gsub(/[:|]/,\"\")\n" +
            "    top=top sprintf(\"%s:%s%%:%.0fM|\",$0,percent,rss/1024)\n" +
            "}\n" +
            "END {\n" +
            "    print cores\n" +
            "    if(n) printf \"%.2f GHz\\n\",freq/n/1000; else print \"-- GHz\"\n" +
            "    printf \"%.1fG\\n%.0f|%.0f\\n%.0f|%.0f\\n\",swap/1048576,r,w,rx,tx\n" +
            "    print readval(\"/proc/sys/kernel/osrelease\",\"--\") \"|\" load \"|\" a[2] \"|\" readval(\"/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor\",\"--\") \"|\" int(readval(\"/proc/uptime\",0)/60) \"|\" readval(\"/sys/block/zram0/mm_stat\",\"-1\")\n" +
            "    print gpu \"|\" nv \"|\" (rpm+0)\n" +
            "    if(!bat) print \"--|--|-1|--|--|--\"\n" +
            "    else {\n" +
            "        v=readval(bat \"/voltage_now\",0)/1e6\n" +
            "        watts=readval(bat \"/power_now\",readval(bat \"/current_now\",0)*v)/1e6\n" +
            "        wh=readval(bat \"/energy_now\",readval(bat \"/charge_now\",0)*v)/1e6\n" +
            "        full=readval(bat \"/energy_full\",readval(bat \"/charge_full\",0)*v)/1e6\n" +
            "        status=readval(bat \"/status\",\"--\")\n" +
            "        remain=status==\"Charging\"?full-wh:(status==\"Discharging\"?wh:0)\n" +
            "        minutes=watts>0?int(60*remain/watts):0\n" +
            "        eta=minutes>0?sprintf(\"%dh%02dm\",minutes/60,minutes%60):\"--\"\n" +
            "        printf \"%s|%s|%s|%s|%.2fV|%.1fWh\\n\",watts?sprintf(\"%.1fW\",watts):\"--\",eta,readval(bat \"/capacity\",-1),status,v,wh\n" +
            "    }\n" +
            "    if(!card) print \"-1|0|0|0|0|0|--\"\n" +
            "    else print readval(card \"/gpu_busy_percent\",-1) \"|\" clockval(card \"/pp_dpm_sclk\") \"|\" clockval(card \"/pp_dpm_mclk\") \"|\" readval(card \"/mem_info_vram_used\",0) \"|\" readval(card \"/mem_info_vram_total\",0) \"|\" readval(card \"/mem_info_gtt_used\",0) \"|\" (draw?sprintf(\"%.1fW\",draw/1e6):\"--\")\n" +
            "    sig=-1; dbm=\"--\"\n" +
            "    while((getline < \"/proc/net/wireless\")>0) if($1~/:$/ && NF>=4){sig=int($3*100/70);dbm=int($4) \"dBm\";break}\n" +
            "    print (sig>100?100:sig) \"|\" dbm\n" +
            "    print top\n" +
            "}' /sys/class/hwmon/hwmon* /sys/class/drm/card[0-9]*/device /sys/class/power_supply/BAT* /proc/stat /proc/cpuinfo /proc/meminfo /proc/diskstats /proc/net/dev /proc/loadavg -\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 10) return;

                dashWindow.cpuSamples = dashWindow.cpuSamples.slice(-35).concat(dashWindow.cpuValue)
                dashWindow.ramSamples = dashWindow.ramSamples.slice(-35).concat(dashWindow.ramPercentSafe)
                let corePairs = lines[0].trim().split(" ").filter(s => s.indexOf(":") !== -1);
                let count = corePairs.length;
                let newLoads = new Array(count), newPeaks = new Array(count), newTotals = new Array(count), newIdles = new Array(count);
                for (let i = 0; i < count; i++) {
                    let sep = corePairs[i].indexOf(":");
                    let tot = Number(corePairs[i].slice(0, sep)) || 0, idl = Number(corePairs[i].slice(sep + 1)) || 0;
                    newTotals[i] = tot; newIdles[i] = idl;
                    if (dashWindow._prevCoreTotals.length > i) {
                        let dTot = tot - dashWindow._prevCoreTotals[i], dIdl = idl - dashWindow._prevCoreIdles[i];
                        newLoads[i] = dTot > 0 ? Math.max(0, Math.min(1.0, (dTot - dIdl) / dTot)) : 0.05;
                    } else newLoads[i] = 0.08;
                    let prevP = (dashWindow.corePeaks && dashWindow.corePeaks.length > i) ? dashWindow.corePeaks[i] : 0;
                    newPeaks[i] = Math.max(newLoads[i], Math.max(0.06, prevP - 0.05));
                }
                if (count > 0) { dashWindow.coreLoads = newLoads; dashWindow.corePeaks = newPeaks; dashWindow._prevCoreTotals = newTotals; dashWindow._prevCoreIdles = newIdles; }

                dashWindow.cpuFreqGhz = lines[1].trim();
                dashWindow.zramText = lines[2].trim();
                let nowMs = Date.now();

                let dk = lines[3].split("|");
                if (dk.length >= 2) {
                    let rSec = Number(dk[0]) || 0, wSec = Number(dk[1]) || 0;
                    if (dashWindow._prevReadSectors >= 0 && dashWindow._lastIoSampleMs > 0) {
                        let dtSec = Math.max(0.5, (nowMs - dashWindow._lastIoSampleMs) / 1000.0);
                        dashWindow.diskReadRate = Math.max(0, ((rSec - dashWindow._prevReadSectors) * 512) / (dtSec * 1048576)).toFixed(1) + "M/s";
                        dashWindow.diskWriteRate = Math.max(0, ((wSec - dashWindow._prevWriteSectors) * 512) / (dtSec * 1048576)).toFixed(1) + "M/s";
                    }
                    dashWindow._prevReadSectors = rSec; dashWindow._prevWriteSectors = wSec; dashWindow._lastIoSampleMs = nowMs;
                }

                let nt = lines[4].split("|");
                if (nt.length >= 2) {
                    let rxB = Number(nt[0]) || 0, txB = Number(nt[1]) || 0;
                    dashWindow.netRxTotal = dashWindow.formatBytesCompact(rxB);
                    dashWindow.netTxTotal = dashWindow.formatBytesCompact(txB);
                    if (dashWindow._prevRxBytes >= 0 && dashWindow._lastNetSampleMs > 0) {
                        let dtNet = Math.max(0.5, (nowMs - dashWindow._lastNetSampleMs) / 1000.0);
                        let rxSpd = Math.max(0, (rxB - dashWindow._prevRxBytes) / dtNet);
                        let txSpd = Math.max(0, (txB - dashWindow._prevTxBytes) / dtNet);
                        dashWindow.netRxRate = dashWindow.formatRate(rxSpd);
                        dashWindow.netTxRate = dashWindow.formatRate(txSpd);
                        let nHist = dashWindow.netHistory.slice();
                        nHist.push({ rx: rxSpd / 1024.0, tx: txSpd / 1024.0 });
                        if (nHist.length > 36) nHist.shift();
                        dashWindow.netHistory = nHist;
                    }
                    dashWindow._prevRxBytes = rxB; dashWindow._prevTxBytes = txB; dashWindow._lastNetSampleMs = nowMs;
                }

                let sysInfo = lines[5].split("|");
                if (sysInfo.length >= 4) {
                    let fullK = sysInfo[0].trim();
                    dashWindow.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    dashWindow.loadAvgText = sysInfo[1].trim();
                    dashWindow.procsCountText = sysInfo[2].trim();
                    dashWindow.cpuGovernor = sysInfo[3].trim();
                    const minutes=Number(sysInfo[4])
                    dashWindow.uptimeText=Math.floor(minutes/60)+"h "+minutes%60+"m"
                    const zram=parseInt(sysInfo[5],10)
                    dashWindow.zramUsed=zram>=0?dashWindow.formatBytesCompact(zram):"—"
                }

                let hwInfo = lines[6].split("|");
                if (hwInfo.length >= 3) {
                    let rawIgpu = parseInt(hwInfo[0], 10), rawNvme = parseInt(hwInfo[1], 10);
                    dashWindow.igpuTemp = rawIgpu > 0 ? Math.round(rawIgpu / 1000) : -1;
                    dashWindow.nvmeTemp = rawNvme > 0 ? Math.round(rawNvme / 1000) : -1;
                    dashWindow.fanRpm = parseInt(hwInfo[2], 10) || 0;
                }

                let pwrInfo = lines[7].split("|");
                if (pwrInfo.length >= 6) {
                    dashWindow.powerWattsText = pwrInfo[0].trim();
                    dashWindow.batTimeLeft = pwrInfo[1].trim();
                    let cVal = parseInt(pwrInfo[2], 10); dashWindow.batCapacityPct = !isNaN(cVal) ? cVal : -1;
                    dashWindow.batStatus = pwrInfo[3].trim().toUpperCase();
                    dashWindow.batVoltage = pwrInfo[4].trim();
                    dashWindow.batEnergyWh = pwrInfo[5].trim();
                }

                let gpuInfo = lines[8].split("|");
                if (gpuInfo.length >= 7) {
                    let gBusy = parseInt(gpuInfo[0], 10);
                    dashWindow.gpuBusyPct = !isNaN(gBusy) ? gBusy : -1;
                    dashWindow.gpuClockMhz = parseInt(gpuInfo[1], 10) || 0;
                    dashWindow.gpuMemClockMhz = parseInt(gpuInfo[2], 10) || 0;
                    dashWindow.vramUsedGb = (Number(gpuInfo[3]) || 0) / 1073741824.0;
                    dashWindow.vramTotalGb = (Number(gpuInfo[4]) || 0) / 1073741824.0;
                    dashWindow.gttUsedGb = (Number(gpuInfo[5]) || 0) / 1073741824.0;
                    dashWindow.gpuPowerWatts = gpuInfo[6].trim();
                    if (gBusy >= 0) {
                        let gHist = dashWindow.gpuHistory.slice();
                        gHist.push(Math.min(100, Math.max(0, gBusy)));
                        if (gHist.length > 36) gHist.shift();
                        dashWindow.gpuHistory = gHist;
                        if (dashWindow.visible && !dashWindow.isManga) telemetryCenterWingInst.scopeCanvas.requestPaint();
                    }
                }

                let wifiFast = lines[9].split("|");
                if (wifiFast.length >= 2) {
                    let wSig = parseInt(wifiFast[0], 10);
                    dashWindow.wifiSignalPct = !isNaN(wSig) ? wSig : -1;
                    dashWindow.wifiDbm = wifiFast[1].trim() || "--";
                }

                if (lines.length >= 11 && lines[10].trim().length > 0) {
                    let tList = [];
                    let tRaw = lines[10].trim().split("|").filter(s => s.length > 0);
                    for (let j = 0; j < tRaw.length; j++) {
                        let p = tRaw[j].split(":");
                        tList.push({ name: p[0], pct: p[1] || "0%", pctNum: parseFloat(p[1]) || 0, rss: p[2] || "0M" });
                    }
                    dashWindow.topRamProcs = tList;
                }
            }
        }
    }

    Process {
        id: dashSlowTelemetryProc
        command: ["sh", "-c",
            "PPROF=$(powerprofilesctl get 2>/dev/null || echo ''); " +
            "DF_H=$(df -h /home 2>/dev/null | awk 'NR==2 {print $4}'); " +
            "FAIL=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l); " +
            "BAT_DIR=$(echo /sys/class/power_supply/BAT* | awk '{print $1}'); " +
            "HEALTH=-1; BCYC=-1; BLIM=-1; " +
            "if [ -d \"$BAT_DIR\" ]; then " +
            "  read -r BCYC < \"$BAT_DIR/cycle_count\" 2>/dev/null || BCYC=-1; " +
            "  for lf in \"$BAT_DIR/charge_control_end_threshold\" \"$BAT_DIR/charge_stop_threshold\"; do " +
            "    [ -r \"$lf\" ] && { read -r BLIM < \"$lf\" 2>/dev/null || BLIM=-1; [ \"${BLIM:- -1}\" -ge 0 ] 2>/dev/null && break; }; " +
            "  done; " +
            "  if [ \"${BLIM:- -1}\" -lt 0 ] 2>/dev/null && command -v asusctl >/dev/null 2>&1; then " +
            "    BLIM=$(asusctl battery info 2>/dev/null | awk '/limit:/ {gsub(/[^0-9]/,\"\", $NF); print $NF; exit}'); [ -z \"$BLIM\" ] && BLIM=-1; " +
            "  fi; " +
            "  read -r EF < \"$BAT_DIR/energy_full\" 2>/dev/null || read -r EF < \"$BAT_DIR/charge_full\" 2>/dev/null || EF=1; " +
            "  read -r ED < \"$BAT_DIR/energy_full_design\" 2>/dev/null || read -r ED < \"$BAT_DIR/charge_full_design\" 2>/dev/null || ED=0; " +
            "  [ \"${EF:-0}\" -gt 0 ] && [ \"${ED:-0}\" -gt 0 ] 2>/dev/null && HEALTH=$((EF * 100 / ED)); " +
            "fi; " +
            "W_IF=$(awk 'NR>2 {gsub(/:/,\"\", $1); print $1; exit}' /proc/net/wireless 2>/dev/null); " +
            "W_SSID='Offline'; W_RATE='--'; W_BAND=''; " +
            "if [ -n \"$W_IF\" ] && command -v iw >/dev/null 2>&1; then " +
            "  IW_OUT=$(iw dev \"$W_IF\" link 2>/dev/null); " +
            "  S_TMP=$(printf \"%s\n\" \"$IW_OUT\" | awk -F'SSID: ' '/SSID:/ {print $2; exit}'); [ -n \"$S_TMP\" ] && W_SSID=\"$S_TMP\"; " +
            "  R_TMP=$(printf \"%s\n\" \"$IW_OUT\" | awk '/tx bitrate:/ {print $3 \" \" $4; exit}'); [ -n \"$R_TMP\" ] && W_RATE=\"$R_TMP\"; " +
            "  FREQ=$(printf \"%s\n\" \"$IW_OUT\" | awk '/freq:/ {print int($2); exit}'); " +
            "  if [ \"${FREQ:-0}\" -ge 5900 ] 2>/dev/null; then W_BAND='6G'; elif [ \"${FREQ:-0}\" -ge 4900 ] 2>/dev/null; then W_BAND='5G'; elif [ \"${FREQ:-0}\" -gt 0 ] 2>/dev/null; then W_BAND='2.4G'; fi; " +
            "fi; " +
            "IP_ADDR=$(ip -4 -o addr show scope global 2>/dev/null | awk '{split($4,a,\"/\"); print a[1]; exit}'); " +
            "printf \"%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n\" \"$PPROF\" \"${DF_H:---}\" \"$FAIL\" \"$HEALTH\" \"$BCYC\" \"$BLIM\" \"$W_SSID\" \"$W_RATE\" \"$W_BAND\" \"${IP_ADDR:---}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length < 10) return;
                let pRaw = p[0].trim();
                if (pRaw === "power-saver" || pRaw === "balanced" || pRaw === "performance") dashWindow.powerProfileName = pRaw;
                dashWindow.homeFreeSpace = p[1].trim();
                dashWindow.failedUnitsCount = parseInt(p[2], 10) || 0;
                let hVal = parseInt(p[3], 10); dashWindow.batHealthPct = !isNaN(hVal) ? hVal : -1;
                let cycVal = parseInt(p[4], 10); dashWindow.batCycles = !isNaN(cycVal) ? cycVal : -1;
                let limVal = parseInt(p[5], 10); dashWindow.batChargeLimit = !isNaN(limVal) ? limVal : -1;
                dashWindow.wifiSsid = p.slice(6,-3).join("|").trim() || "Offline";
                dashWindow.wifiBitrate = p[p.length-3].trim() || "--";
                dashWindow.wifiBand = p[p.length-2].trim();
                dashWindow.localIpAddr = p[p.length-1].trim() || "--";
            }
        }
    }

    Timer {
        interval: 1500
        running: dashWindow.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!dashTelemetryProc.running) dashTelemetryProc.running = true; }
    }

    Timer {
        interval: 10000
        running: dashWindow.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!dashSlowTelemetryProc.running) dashSlowTelemetryProc.running = true; }
    }

    // =========================================================================
    // ЗАТЕМНЕНИЕ ФОНА
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: "#B4030508"
        opacity: dashWindow.isManga ? artbookShellInst.opacity : consoleShell.opacity

        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.dashboardOpen = false
        }
    }

    Shortcut {
        sequence: "Left"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.prevPage()
    }
    Shortcut {
        sequence: "Right"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.nextPage()
    }
    Shortcut {
        sequence: "A"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.prevPage()
    }
    Shortcut {
        sequence: "D"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.nextPage()
    }
    Shortcut {
        sequence: "PgUp"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.prevPage()
    }
    Shortcut {
        sequence: "PgDown"
        enabled: dashWindow.isOpen && dashWindow.isManga
        context: Qt.ApplicationShortcut
        onActivated: artbookShellInst.nextPage()
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: dashWindow.isOpen

        Keys.onEscapePressed: SystemState.dashboardOpen = false
        Keys.onTabPressed: {
            if (dashWindow.isManga) artbookShellInst.nextPage();
            else dashWindow.scopeFilter = (dashWindow.scopeFilter + 1) % 4;
        }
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
            } else if (dashWindow.isManga) {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_PageUp) {
                    artbookShellInst.prevPage();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_PageDown) {
                    artbookShellInst.nextPage();
                    event.accepted = true;
                } else if (event.key === Qt.Key_F1) {
                    artbookShellInst.goToPage(0); event.accepted = true;
                } else if (event.key === Qt.Key_F2) {
                    artbookShellInst.goToPage(1); event.accepted = true;
                } else if (event.key === Qt.Key_F3) {
                    artbookShellInst.goToPage(2); event.accepted = true;
                } else if (event.key === Qt.Key_F4) {
                    artbookShellInst.goToPage(3); event.accepted = true;
                }
            }
        }

        // =====================================================================
        // SPIDER-VERSE ARTBOOK SHELL (ТОЛЬКО ДЛЯ stylePreset === "system")
        // =====================================================================
        TelemetryArtbookShell_UI {
            id: artbookShellInst
            anchors.centerIn: parent
            visible: dashWindow.isManga
            dash: dashWindow
        }

        // =====================================================================
        // СТАНДАРТНАЯ ТРЁХКРЫЛАЯ КОНСОЛЬ (ДЛЯ ВСЕХ ОСТАЛЬНЫХ 11 ПРЕСЕТОВ)
        // =====================================================================
        Rectangle {
            id: consoleShell
            visible: !dashWindow.isManga
            readonly property real designW: 1020
            readonly property real designH: 478
            readonly property real fitScale: Math.max(0.45, Math.min((parent.width - 32) / designW, (parent.height - 32) / designH, dashWindow.winScale))
            anchors.centerIn: parent
            width: designW
            height: designH
            radius: dashWindow.r(24)
            color: Qt.alpha(dashWindow.cBgBase, dashWindow.panelAlpha)
            border.width: 1
            border.color: dashWindow.cBorderActive
            antialiasing: true
            clip: true

            opacity: dashWindow.isOpen ? 1.0 : 0.0
            scale: ((dashWindow.animWindow && !dashWindow.isOpen) ? dashWindow.mot.openScale : 1.0) * fitScale
            transformOrigin: Item.Center

            Behavior on color { ColorAnimation { duration: dashWindow.dur(220) } }
            Behavior on border.color { ColorAnimation { duration: dashWindow.dur(180) } }
            Behavior on opacity { NumberAnimation { duration: dashWindow.dur(180); easing.type: dashWindow.easeStd } }
            Behavior on scale { NumberAnimation { duration: dashWindow.dur(260); easing.type: dashWindow.easeEmph; easing.overshoot: dashWindow.overshoot } }

            // Единый слой TikTok Edit × Manga (RGB лучи, видоискатели, полутона, катана-блик)
            MangaEditChrome_UI {
                id: dashEditChrome
                accent: dashWindow.cAccent
                radius: consoleShell.radius
                isDark: dashWindow.isDark
                perfMode: dashWindow.perfMode
                fxEnabled: dashWindow.animWindow
                durMul: dashWindow.durMul
                tagText: "DEVX // TELEMETRY"
                z: 88
                Connections {
                    target: dashWindow
                    function onIsOpenChanged() {
                        if (dashWindow.isOpen && !dashWindow.isManga) dashEditChrome.triggerImpact();
                    }
                }
            }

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

                TelemetryHeader_UI {
                    id: telemetryHeaderInst
                    dash: dashWindow
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    TelemetryLeftWing_UI { dash: dashWindow }

                    TelemetryCenterWing_UI {
                        id: telemetryCenterWingInst
                        dash: dashWindow
                    }

                    TelemetryRightWing_UI { dash: dashWindow }
                }
            }
        }
    }
}