pragma ComponentBehavior: Bound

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
    readonly property var artbookItem: artbookLoader.item
    readonly property var consoleItem: consoleLoader.item
    readonly property real activeShellOpacity: isManga
        ? (artbookItem ? artbookItem.opacity : 0)
        : (consoleItem ? consoleItem.opacity : 0)

    visible: isOpen || activeShellOpacity > 0.01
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
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property string telemetryHelper: homeDir + "/.config/quickshell/scripts/telemetry_helper"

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

    property int nowHour: new Date().getHours()
    property string clockStr: ""
    property string zramUsed: "--"
    property string uptimeText: "--"

    function updateClock(): void {
        const d = new Date();
        const h = d.getHours();
        if (h !== dashWindow.nowHour) dashWindow.nowHour = h;
        const hh = h < 10 ? ("0" + h) : String(h);
        const mm = d.getMinutes() < 10 ? ("0" + d.getMinutes()) : String(d.getMinutes());
        const ss = d.getSeconds() < 10 ? ("0" + d.getSeconds()) : String(d.getSeconds());
        dashWindow.clockStr = hh + ":" + mm + ":" + ss;
    }

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: dashWindow.isOpen
        onTriggered: dashWindow.updateClock()
    }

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

    readonly property var quickActionIds: ["screenshot", "record", "wallpapers", "colorpicker", "clearclip", "reload"]

    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, title: 24, dyn: false,
                      dark:  { bg: "#0f1014", surface: "#16171d", text: "#f3f3f6", dim: "#8e8e9a" },
                      light: { bg: "#f6f4ef", surface: "#fcfbf8", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
        "manga":   { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.94, openY: 0 },
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.90, openY: 0 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.70, openY: 0 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    })

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["oneui"]
    readonly property bool isManga: true
    readonly property string effectiveAnimId: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[effectiveAnimId] || animProfileMap["manga"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1);
        if (isDark && l < 0.35 && (sty.id !== "system" || accentMode === "custom")) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue);
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) };
        }
        if (!sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext };
        return isDark ? sty.dark : sty.light;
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

    // Кэшированные полупрозрачные цвета, радиусы и кегли (0 повторных Qt.alpha/Math.round в делегатах)
    readonly property color cCard85: Qt.alpha(cBgCard, 0.85)
    readonly property color cElev90: Qt.alpha(cBgElevated, 0.90)
    readonly property color cAccent12: Qt.alpha(cAccent, 0.12)
    readonly property color cAccent45: Qt.alpha(cAccent, 0.45)
    readonly property color cDanger16: Qt.alpha("#F43F5E", 0.16)
    readonly property color cCharge18: Qt.alpha("#10B981", 0.18)
    readonly property color cWhite03: Qt.rgba(1, 1, 1, 0.03)
    readonly property color cWhite04: Qt.rgba(1, 1, 1, 0.04)
    readonly property color cWhite06: Qt.rgba(1, 1, 1, 0.06)
    readonly property color cWhite09: Qt.rgba(1, 1, 1, 0.09)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property int rad2: r(2)
    readonly property int rad3: r(3)
    readonly property int rad4: r(4)
    readonly property int rad5: r(5)
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad11: r(11)
    readonly property int rad12: r(12)
    readonly property int rad16: r(16)
    readonly property int rad23: r(23)
    readonly property int rad24: r(24)

    readonly property int fs7: fs(7)
    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs13: fs(13)
    readonly property int fs14: fs(14)
    readonly property int fs16: fs(16)
    readonly property int fs18: fs(18)
    readonly property int fs25: fs(25)

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff";
    }
    function glass(c: color, alpha: real): color {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: real): int { return Math.round(ms * durMul); }

    readonly property real cpuValue: SystemState.cpuUsage
    readonly property real cpuHeat: SystemState.cpuTemp
    readonly property real freeRam: SystemState.ramTotalGb - SystemState.ramUsedGb
    property var cpuSamples: []
    property var ramSamples: []
    property int historyRev: 0

    function pushHistory(arr, val) {
        if (arr.length >= 36) arr.shift();
        arr.push(val);
    }

    function closePanel(): void { SystemState.dashboardOpen = false; }
    function quick(i: int): void {
        if (i >= 0 && i < quickActionIds.length) SystemState.runQuickAction(quickActionIds[i]);
    }
    function restoreFocus(): void {
        Qt.callLater(function() {
            if (dashWindow.isOpen) dashScope.forceActiveFocus();
        });
    }

    function applyUiCfg(d): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["devx-telemetry"] && d.componentOverrides["devx-telemetry"].enabled === true)
            ? d.componentOverrides["devx-telemetry"] : null;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null) {
                const nextVal = (k === "stylePreset" && rawVal === "devx-system") ? "system" : rawVal;
                if (dashWindow[k] !== nextVal) dashWindow[k] = nextVal;
            }
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "devx-telemetry") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                dashWindow.applyUiCfg(Theme._rawUiCfg);
            }
        }
    }

    Timer {
        id: uiReloadDebounce
        interval: 40
        repeat: false
        onTriggered: uiCfgFile.reload()
    }

    Timer {
        id: uiReloadRetryTimer
        interval: 150
        repeat: false
        onTriggered: if (dashWindow.isOpen) uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: dashWindow.uiCfgPath
        watchChanges: true
        property bool retryUsed: false
        property string previousJson: ""
        function retryOnce(): void {
            if (dashWindow.isOpen && !retryUsed) {
                retryUsed = true;
                uiReloadRetryTimer.restart();
            }
        }
        onFileChanged: {
            retryUsed = false;
            uiReloadDebounce.restart();
        }
        onLoadFailed: retryOnce()
        onLoaded: {
            try {
                const raw = text().trim();
                if (!raw.length) throw new Error("Empty UI configuration");
                if (raw !== previousJson) {
                    const config = JSON.parse(raw);
                    if (!config || typeof config !== "object" || Array.isArray(config))
                        throw new Error("Invalid UI configuration");
                    dashWindow.applyUiCfg(config);
                    previousJson = raw;
                }
                retryUsed = false;
                uiReloadRetryTimer.stop();
            } catch (e) {
                retryOnce();
            }
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        updateClock();
    }

    Component.onDestruction: {
        clockTimer.stop();
        uiReloadDebounce.stop();
        uiReloadRetryTimer.stop();
        batRefreshTimer.stop();
        fanBoostTimer.stop();
        fastTickTimer.stop();
        slowTickTimer.stop();
        syncAnim.stop();
        if (telemetryDaemon.running) {
            telemetryDaemon.write("quit\n");
            telemetryDaemon.running = false;
        }
        if (profileProc.running) profileProc.running = false;
        if (batLimitProc.running) batLimitProc.running = false;
        if (fanControlProc.running) fanControlProc.running = false;
    }

    // --- Состояния интерфейса ---
    property int scopeFilter: 0 // 0 = ALL, 1 = CPU, 2 = GPU, 3 = RAM
    property int hoveredCore: -1
    property real syncSpin: 0
    property real turbineAngle: 0
    readonly property real turbineDeg: turbineAngle * 57.2957795

    // --- Временный турбо-режим вентиляторов ---
    property int fanBoostSecondsLeft: 0
    property int fanBoostDuration: 0
    readonly property bool fanBoostActive: fanBoostSecondsLeft > 0

    // --- CPU / RAM / Disk ---
    property var coreLoads: []
    property var corePeaks: []
    property string cpuFreqGhz: "-- GHz"
    property string cpuGovernor: "sched"
    property string powerProfileName: "balanced"
    property string zramText: "0G"

    property string kernelShort: "cachyos"
    property string loadAvgText: "0.00 0.00 0.00"
    property string procsCountText: "--"

    property string diskReadRate: "0.0M/s"
    property string diskWriteRate: "0.0M/s"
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

    function thermalColor(val: real): color {
        if (val >= 85) return "#F43F5E";
        if (val >= 62) return "#F59E0B";
        return dashWindow.cAccent;
    }

    function formatRate(bytesPerSec: real): string {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + "M/s";
        return Math.round(bytesPerSec / 1024) + "K/s";
    }

    function formatBytesCompact(bytesVal: real): string {
        if (bytesVal >= 1073741824) return (bytesVal / 1073741824).toFixed(1) + "G";
        return Math.round(bytesVal / 1048576) + "M";
    }

    function formatCountdown(sec: int): string {
        if (sec <= 0) return "";
        const m = Math.floor(sec / 60);
        const s = sec % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    function requestTelemetry(kind: string): void {
        if (!dashWindow.isOpen) return;
        if (telemetryDaemon.running) {
            telemetryDaemon.write(kind + "\n");
        } else {
            telemetryDaemon.running = true;
        }
    }

    function repaintConsoleScope(): void {
        if (!dashWindow.isManga && dashWindow.consoleItem) dashWindow.consoleItem.repaintScope();
    }

    function repaintConsoleLogo(): void {
        if (!dashWindow.isManga && dashWindow.consoleItem) dashWindow.consoleItem.repaintLogo();
    }

    function repaintActiveShell(): void {
        if (dashWindow.isManga) {
            if (dashWindow.artbookItem) dashWindow.artbookItem.repaintActiveCanvases();
        } else if (dashWindow.consoleItem) {
            dashWindow.consoleItem.repaintScope();
            dashWindow.consoleItem.repaintLogo();
        }
    }

    // --- Аппаратные действия через нативный C++20 telemetry_helper ---
    Process {
        id: profileProc
        onExited: batRefreshTimer.restart()
    }
    function setPowerProfile(prof: string): void {
        if (profileProc.running) return;
        if (prof !== "power-saver" && prof !== "balanced" && prof !== "performance") return;
        batRefreshTimer.restart();
        powerProfileName = prof;
        if (typeof SystemState.setPowerProfile === "function") {
            SystemState.setPowerProfile(prof);
        }
        profileProc.command = [telemetryHelper, "set-profile", prof];
        profileProc.running = true;
        requestTelemetry("fast");
        requestTelemetry("slow");
    }

    Process {
        id: batLimitProc
        onExited: batRefreshTimer.restart()
    }
    function setChargeLimit(pct: int): void {
        if (pct !== 80 && pct !== 100) return;
        batChargeLimit = pct;
        if (batLimitProc.running) batLimitProc.running = false;
        batLimitProc.command = [telemetryHelper, "set-charge-limit", String(pct)];
        batLimitProc.running = true;
    }

    Process {
        id: fanControlProc
        onExited: batRefreshTimer.restart()
    }
    function setFanMode(seconds: int): void {
        if (seconds > 0) {
            fanBoostDuration = seconds;
            fanBoostSecondsLeft = seconds;
            applyFanHardware("max");
        } else {
            fanBoostDuration = 0;
            fanBoostSecondsLeft = 0;
            applyFanHardware("auto");
        }
        requestTelemetry("fast");
        requestTelemetry("slow");
    }

    function applyFanHardware(mode: string): void {
        if (fanControlProc.running) fanControlProc.running = false;
        fanControlProc.command = [telemetryHelper, "set-fan", mode === "max" ? "max" : "auto"];
        fanControlProc.running = true;
    }

    function triggerRefresh(): void {
        if (durMul > 0 && !perfMode) {
            syncAnim.from = dashWindow.syncSpin;
            syncAnim.to = dashWindow.syncSpin + 360;
            syncAnim.restart();
        }
        requestTelemetry("reset");
        requestTelemetry("fast");
        requestTelemetry("slow");
        repaintActiveShell();
    }

    NumberAnimation {
        id: syncAnim
        target: dashWindow
        property: "syncSpin"
        duration: Math.max(120, dashWindow.dur(440))
        easing.type: Easing.OutBack
        easing.overshoot: 1.08
    }

    // Вращение турбины логотипа (VSync FrameAnimation, 0% CPU при скрытом/статичном экране)
    FrameAnimation {
        id: turbineFrameAnim
        readonly property bool artbookOnPage1: dashWindow.artbookItem ? dashWindow.artbookItem.currentPage === 1 : false
        running: dashWindow.visible && !dashWindow.reduceMotion && !dashWindow.perfMode
                 && (!dashWindow.isManga || artbookOnPage1)
        onTriggered: {
            const dt = Math.min(0.05, Math.max(0.004, frameTime));
            const loadFactor = Math.max(SystemState.cpuUsage, Math.max(0, dashWindow.gpuBusyPct)) / 100.0;
            const rpmFactor = dashWindow.fanRpm > 0 ? Math.min(1.5, dashWindow.fanRpm / 3500.0) : loadFactor;
            const speedRadPerSec = dashWindow.fanBoostActive ? 8.5 : (1.1 + Math.max(loadFactor, rpmFactor) * 4.2);
            dashWindow.turbineAngle = (dashWindow.turbineAngle + speedRadPerSec * dt) % 6.2831853;
            dashWindow.repaintConsoleLogo();
        }
    }

    onScopeFilterChanged: repaintConsoleScope()
    onIsMangaChanged: Qt.callLater(syncShell)

    function syncShell(): void {
        if (dashWindow.artbookItem) dashWindow.artbookItem.resetFlipState();
        repaintActiveShell();
        if (isOpen) restoreFocus();
    }

    onIsOpenChanged: {
        if (isOpen) {
            updateClock();
            uiCfgFile.retryUsed = false;
            uiCfgFile.reload();
            hoveredCore = -1;
            if (!telemetryDaemon.running) {
                telemetryDaemon.running = true;
            } else {
                telemetryDaemon.write("reset\n");
                telemetryDaemon.write("fast\n");
                telemetryDaemon.write("slow\n");
            }
            restoreFocus();
            Qt.callLater(repaintActiveShell);
        } else {
            batRefreshTimer.stop();
            if (telemetryDaemon.running) {
                telemetryDaemon.write("quit\n");
                telemetryDaemon.running = false;
            }
        }
    }

    Connections {
        target: SystemState
        enabled: dashWindow.visible && !dashWindow.isManga
        function onCpuHistoryChanged(): void { dashWindow.repaintConsoleScope(); }
        function onRamHistoryChanged(): void { dashWindow.repaintConsoleScope(); }
    }

    Timer {
        id: batRefreshTimer
        interval: 450
        repeat: false
        onTriggered: {
            dashWindow.requestTelemetry("fast");
            dashWindow.requestTelemetry("slow");
        }
    }

    Timer {
        id: fanBoostTimer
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
    // НАТИВНЫЙ C++20 ДЕМОН ТЕЛЕМЕТРИИ (0 спавнов на тик, NDJSON через stdin/stdout)
    // =========================================================================
    function applyFastPayload(d): void {
        pushHistory(cpuSamples, cpuValue);
        pushHistory(ramSamples, ramPercentSafe);

        if (d.coreLoads && d.coreLoads.length > 0) {
            coreLoads = d.coreLoads;
            corePeaks = d.corePeaks || d.coreLoads;
        }
        if (d.cpuFreqGhz !== undefined) cpuFreqGhz = d.cpuFreqGhz;
        if (d.zramText !== undefined) zramText = d.zramText;
        if (d.zramUsed !== undefined) zramUsed = d.zramUsed;
        if (d.diskReadRate !== undefined) diskReadRate = d.diskReadRate;
        if (d.diskWriteRate !== undefined) diskWriteRate = d.diskWriteRate;
        if (d.netRxTotal !== undefined) netRxTotal = d.netRxTotal;
        if (d.netTxTotal !== undefined) netTxTotal = d.netTxTotal;
        if (d.netRxRate !== undefined) netRxRate = d.netRxRate;
        if (d.netTxRate !== undefined) netTxRate = d.netTxRate;
        if (d.netSampleValid) {
            pushHistory(netHistory, { rx: Number(d.netRxKbs) || 0, tx: Number(d.netTxKbs) || 0 });
        }
        if (d.kernelShort !== undefined) kernelShort = d.kernelShort;
        if (d.loadAvgText !== undefined) loadAvgText = d.loadAvgText;
        if (d.procsCountText !== undefined) procsCountText = d.procsCountText;
        if (d.cpuGovernor !== undefined) cpuGovernor = d.cpuGovernor;
        if (d.uptimeText !== undefined) uptimeText = d.uptimeText;

        if (d.igpuTemp !== undefined) igpuTemp = d.igpuTemp;
        if (d.nvmeTemp !== undefined) nvmeTemp = d.nvmeTemp;
        if (d.fanRpm !== undefined) fanRpm = d.fanRpm;

        if (d.powerWattsText !== undefined) powerWattsText = d.powerWattsText;
        if (d.batTimeLeft !== undefined) batTimeLeft = d.batTimeLeft;
        if (d.batCapacityPct !== undefined) batCapacityPct = d.batCapacityPct;
        if (d.batStatus !== undefined) batStatus = d.batStatus;
        if (d.batVoltage !== undefined) batVoltage = d.batVoltage;
        if (d.batEnergyWh !== undefined) batEnergyWh = d.batEnergyWh;

        if (d.gpuBusyPct !== undefined) {
            gpuBusyPct = d.gpuBusyPct;
            if (d.gpuBusyPct >= 0) {
                pushHistory(gpuHistory, Math.min(100, Math.max(0, d.gpuBusyPct)));
            }
        }
        if (d.gpuClockMhz !== undefined) gpuClockMhz = d.gpuClockMhz;
        if (d.gpuMemClockMhz !== undefined) gpuMemClockMhz = d.gpuMemClockMhz;
        if (d.vramUsedGb !== undefined) vramUsedGb = d.vramUsedGb;
        if (d.vramTotalGb !== undefined) vramTotalGb = d.vramTotalGb;
        if (d.gttUsedGb !== undefined) gttUsedGb = d.gttUsedGb;
        if (d.gpuPowerWatts !== undefined) gpuPowerWatts = d.gpuPowerWatts;

        if (d.wifiSignalPct !== undefined) wifiSignalPct = d.wifiSignalPct;
        if (d.wifiDbm !== undefined) wifiDbm = d.wifiDbm;
        if (d.topRamProcs !== undefined) topRamProcs = d.topRamProcs;

        historyRev = (historyRev + 1) & 0x7fffffff;
        repaintConsoleScope();
    }

    function applySlowPayload(d): void {
        if (d.powerProfileName === "power-saver" || d.powerProfileName === "balanced" || d.powerProfileName === "performance") {
            powerProfileName = d.powerProfileName;
        }
        if (d.homeFreeSpace !== undefined) homeFreeSpace = d.homeFreeSpace;
        if (d.failedUnitsCount !== undefined) failedUnitsCount = d.failedUnitsCount;
        if (d.batHealthPct !== undefined) batHealthPct = d.batHealthPct;
        if (d.batCycles !== undefined) batCycles = d.batCycles;
        if (d.batChargeLimit !== undefined) batChargeLimit = d.batChargeLimit;
        if (d.wifiSsid !== undefined) wifiSsid = d.wifiSsid || "Offline";
        if (d.wifiBitrate !== undefined) wifiBitrate = d.wifiBitrate || "--";
        if (d.wifiBand !== undefined) wifiBand = d.wifiBand;
        if (d.localIpAddr !== undefined) localIpAddr = d.localIpAddr || "--";
    }

    Process {
        id: telemetryDaemon
        command: [dashWindow.telemetryHelper, "--daemon"]
        stdinEnabled: true
        running: dashWindow.isOpen
        onRunningChanged: {
            if (running && dashWindow.isOpen) {
                write("fast\n");
                write("slow\n");
            }
        }
        stdout: SplitParser {
            onRead: (line) => {
                const raw = line.trim();
                if (!raw.length) return;
                try {
                    const obj = JSON.parse(raw);
                    if (obj.type === "fast") dashWindow.applyFastPayload(obj);
                    else if (obj.type === "slow") dashWindow.applySlowPayload(obj);
                } catch (e) {}
            }
        }
    }

    Timer {
        id: fastTickTimer
        interval: 1500
        running: dashWindow.isOpen
        repeat: true
        onTriggered: dashWindow.requestTelemetry("fast")
    }

    Timer {
        id: slowTickTimer
        interval: 10000
        running: dashWindow.isOpen
        repeat: true
        onTriggered: dashWindow.requestTelemetry("slow")
    }

    // =========================================================================
    // ЗАТЕМНЕНИЕ ФОНА
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: "#B4030508"
        opacity: dashWindow.activeShellOpacity

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: SystemState.dashboardOpen = false
        }
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: dashWindow.isOpen

        Keys.onEscapePressed: SystemState.dashboardOpen = false
        Keys.onTabPressed: {
            if (dashWindow.isManga) {
                if (dashWindow.artbookItem) dashWindow.artbookItem.nextPage();
            } else {
                dashWindow.scopeFilter = (dashWindow.scopeFilter + 1) % 4;
            }
        }
        Keys.onPressed: (event) => {
            const k = event.key;
            if (k >= Qt.Key_1 && k <= Qt.Key_6) {
                dashWindow.quick(k - Qt.Key_1);
                event.accepted = true;
            } else if (k === Qt.Key_R) {
                dashWindow.triggerRefresh();
                event.accepted = true;
            } else if (dashWindow.isManga && dashWindow.artbookItem) {
                if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_PageUp) {
                    dashWindow.artbookItem.prevPage();
                    event.accepted = true;
                } else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_PageDown) {
                    dashWindow.artbookItem.nextPage();
                    event.accepted = true;
                } else if (k === Qt.Key_F1) {
                    dashWindow.artbookItem.goToPage(0);
                    event.accepted = true;
                } else if (k === Qt.Key_F2) {
                    dashWindow.artbookItem.goToPage(1);
                    event.accepted = true;
                } else if (k === Qt.Key_F3) {
                    dashWindow.artbookItem.goToPage(2);
                    event.accepted = true;
                } else if (k === Qt.Key_F4) {
                    dashWindow.artbookItem.goToPage(3);
                    event.accepted = true;
                }
            }
        }

        property bool keepShellAlive: false

        Connections {
            target: dashWindow
            function onIsOpenChanged() {
                if (dashWindow.isOpen) {
                    shellUnloadTimer.stop();
                    dashScope.keepShellAlive = true;
                } else {
                    shellUnloadTimer.interval = 450;
                    shellUnloadTimer.restart();
                }
            }
        }

        Timer {
            id: shellUnloadTimer
            interval: 450
            onTriggered: {
                if (dashWindow.isOpen) return;
                if (dashWindow.activeShellOpacity > 0.01) {
                    interval = 100;
                    restart();
                } else {
                    interval = 450;
                    dashScope.keepShellAlive = false;
                }
            }
        }

        // =====================================================================
        // SPIDER-VERSE ARTBOOK SHELL (ЛЕНИВАЯ ЗАГРУЗКА)
        // =====================================================================
        Loader {
            id: artbookLoader
            anchors.centerIn: parent
            active: dashWindow.isManga && (dashWindow.isOpen || dashScope.keepShellAlive)
            sourceComponent: Component {
                TelemetryArtbookShell_UI {
                    dash: dashWindow
                }
            }
        }

        // =====================================================================
        // СТАНДАРТНАЯ ТРЁХКРЫЛАЯ КОНСОЛЬ (ЛЕНИВАЯ ЗАГРУЗКА)
        // =====================================================================
        Loader {
            id: consoleLoader
            anchors.centerIn: parent
            active: !dashWindow.isManga && (dashWindow.isOpen || dashScope.keepShellAlive)
            sourceComponent: Component {
                Rectangle {
                    id: consoleShell
                    readonly property real availW: Math.max(960, dashScope.width - 44)
                    readonly property real availH: Math.max(540, dashScope.height - 44)

                    function repaintScope(): void { telemetryCenterWingInst.scopeCanvas.requestPaint(); }
                    function repaintLogo(): void { telemetryHeaderInst.logoCanvas.requestPaint(); }

                    width: Math.round(availW)
                    height: Math.round(availH)
                    radius: dashWindow.rad24
                    color: Qt.alpha(dashWindow.cBgBase, dashWindow.panelAlpha)
                    border.width: 1
                    border.color: dashWindow.cBorderActive
                    antialiasing: true
                    clip: true

                    opacity: dashWindow.isOpen ? 1.0 : 0.0
                    scale: (dashWindow.animWindow && !dashWindow.isOpen) ? dashWindow.mot.openScale : 1.0
                    transformOrigin: Item.Center

                    // GPU-слой только на время анимации открытия/закрытия (чёткий текст в покое)
                    layer.enabled: opacityAnim.running || scaleAnim.running
                    layer.smooth: true

                    Behavior on color { enabled: !dashWindow.perfMode && dashWindow.durMul > 0; ColorAnimation { duration: dashWindow.dur(220) } }
                    Behavior on border.color { enabled: !dashWindow.perfMode && dashWindow.durMul > 0; ColorAnimation { duration: dashWindow.dur(180) } }
                    Behavior on opacity { NumberAnimation { id: opacityAnim; duration: dashWindow.dur(180); easing.type: dashWindow.easeStd } }
                    Behavior on scale { NumberAnimation { id: scaleAnim; duration: dashWindow.dur(260); easing.type: dashWindow.easeEmph; easing.overshoot: dashWindow.overshoot } }

                    // Единый слой TikTok Edit × Manga (ленивый Loader)
                    Loader {
                        id: dashEditChromeLoader
                        anchors.fill: parent
                        z: 88
                        active: dashWindow.animWindow && !dashWindow.perfMode && dashWindow.durMul > 0
                        sourceComponent: Component {
                            MangaEditChrome_UI {
                                id: dashEditChrome
                                accent: dashWindow.cAccent
                                radius: consoleShell.radius
                                isDark: dashWindow.isDark
                                perfMode: dashWindow.perfMode
                                fxEnabled: dashWindow.animWindow
                                durMul: dashWindow.durMul
                                tagText: "DEVX // TELEMETRY"
                                Connections {
                                    target: dashWindow
                                    function onIsOpenChanged(): void {
                                        if (dashWindow.isOpen && !dashWindow.isManga) dashEditChrome.triggerImpact();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: dashWindow.rad23
                        color: "transparent"
                        border.width: 1
                        border.color: dashWindow.cWhite06
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                    }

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
    }
}
