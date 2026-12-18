import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: ccWindow

    visible: SystemState.controlCenterOpen || openProg > 0.005
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.controlCenterOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // =========================================================================
    // ДВИЖОК СТИЛЕЙ APPEARANCE (~/.config/quickshell/devx-ui.json)
    // =========================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    property string _lastCfgMtime: ""

    property string stylePreset: "system"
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
    property bool solidSurfaces: false

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animHover: true
    property bool perfMode: false

    property int nowHour: new Date().getHours()

    readonly property var stylePresets: [
        { id: "system",   accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.12 },
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.65 },
        { id: "coloros", mul: 1.15, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00 },
        { id: "ios",     mul: 1.05, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.25 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        { id: "playful", mul: 1.25, std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.00 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00 }
    ]

    function findById(list, id, fallbackIdx) {
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
        return list[fallbackIdx];
    }

    function inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function onColor(c) {
        const col = Qt.lighter(c, 1.0);
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#0e0f12" : "#f5f5f7";
    }

    readonly property var uiSty: findById(stylePresets, stylePreset, 0)
    readonly property var uiMot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? uiSty.anim : animProfile), 0)
    readonly property bool uiIsDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property bool uiIsManga: stylePreset === "system" || iconStyle === "manga" || selStyle === "manga"
    readonly property bool uiUseTheme: stylePreset === "system" && uiIsDark && !dynamicColor

    readonly property color uiBaseAccent: (accentMode === "system" || (accentMode === "preset" && uiSty.id === "system"))
                                          ? Theme.accentPrimary
                                          : (accentMode === "custom" ? customAccent : uiSty.accent)

    readonly property color uiAccent: {
        const c = uiBaseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), uiIsDark ? 0.78 : 0.40, 1);
        if (uiSty.id === "system" && accentMode !== "custom") return c;
        if (!uiIsDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1);
        if (uiIsDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }

    readonly property var uiPal: {
        if (dynamicColor) {
            const h = Math.max(0, uiBaseAccent.hslHue);
            return uiIsDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) };
        }
        return uiIsDark ? uiSty.dark : uiSty.light;
    }

    readonly property color uiBg: uiUseTheme ? Theme.bgBase : uiPal.bg
    readonly property color uiCard: uiUseTheme ? Theme.bgCard : uiPal.surface
    readonly property color uiElevated: uiUseTheme ? Theme.bgElevated : (uiIsDark ? Qt.lighter(uiPal.surface, 1.18) : Qt.darker(uiPal.surface, 1.06))
    readonly property color uiText: uiUseTheme ? Theme.textPrimary : uiPal.text
    readonly property color uiTextDim: uiUseTheme ? Theme.textSecondary : uiPal.dim
    readonly property color uiMatrixOff: uiUseTheme ? Theme.matrixOff : Qt.alpha(uiTextDim, 0.35)
    readonly property color uiOnAccent: uiUseTheme ? Theme.bgBase : onColor(uiAccent)
    readonly property color uiBorderActive: uiUseTheme ? Theme.borderActive : Qt.alpha(uiAccent, uiIsDark ? 0.55 : 0.65)
    readonly property color uiBorderDefault: uiUseTheme ? Theme.borderDefault : Qt.alpha(uiText, uiIsDark ? 0.14 : 0.16)

    readonly property real uiRMul: radiusOverride >= 0 ? radiusOverride : uiSty.r
    readonly property bool uiSolid: solidSurfaces || perfMode
    readonly property real uiPanelAlpha: uiSolid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : uiSty.op)
    readonly property string uiFontDisplay: fontOverride !== "" ? fontOverride : (stylePreset === "system" ? Theme.fontDisplay : uiSty.font)
    readonly property string uiFontMono: Theme.fontMono
    readonly property real uiDurMul: uiMot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int uiEaseStd: uiMot.std
    readonly property int uiEaseEmph: perfMode ? uiMot.std : uiMot.emph
    readonly property real uiOvershoot: Math.max(0.0, uiMot.ov * overshootMul)
    readonly property bool uiFxEnabled: !perfMode && !reduceMotion && uiDurMul > 0

    readonly property real uiRadOuter: uiUseTheme && radiusOverride < 0 ? Theme.radiusOuter : Math.max(4, Math.round(20 * Math.min(1.3, uiRMul)))
    readonly property real uiRadInner: uiUseTheme && radiusOverride < 0 ? Theme.radiusInner : Math.max(3, Math.round(13 * Math.min(1.3, uiRMul)))

    function uiRad(px) {
        return Math.max(2, Math.round(px * Math.max(0.25, Math.min(1.35, uiRMul))));
    }

    function uiFs(px) {
        return Math.max(7, Math.round(px * Math.max(0.85, Math.min(1.22, fontScale))));
    }

    function uiDur(ms) {
        if (uiDurMul <= 0) return 1;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    function applyCfg(d) {
        if (!d) return;
        const keys = [
            "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode",
            "customAccent", "dynamicColor", "radiusOverride", "opacityOverride",
            "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
            "fontOverride", "solidSurfaces", "animProfile", "animSpeed",
            "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"
        ];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (d[k] !== undefined && d[k] !== null) ccWindow[k] = d[k];
        }
    }

    function reloadStyleConfig() {
        cfgFileView.reload();
    }

    IpcHandler {
        target: "cc"
        function reloadStyle(): void { ccWindow.reloadStyleConfig(); }
    }

    FileView {
        id: cfgFileView
        path: ccWindow.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { ccWindow.applyCfg(JSON.parse(text() || "{}")); } catch (e) {}
        }
    }

    Timer {
        interval: 60000
        running: SystemState.controlCenterOpen
        repeat: true
        onTriggered: ccWindow.nowHour = new Date().getHours()
    }

    // =========================================================================
    // ЕДИНЫЙ ДРАЙВЕР ПЛАВНОЙ СБОРКИ + TIKTOK EDIT VELOCITY / CHROMATIC FX
    // =========================================================================
    property real openProg: 0.0
    property real chromaSplit: 0.0
    property real openSweep: -1.0
    property real impactGlow: 0.0

    function shardT(delayFrac) {
        if (!animWindow || uiDurMul <= 0) return openProg;
        if (openProg <= delayFrac) return 0.0;
        return Math.min(1.0, (openProg - delayFrac) / (1.0 - delayFrac));
    }

    function triggerChromaHit() {
        if (!uiFxEnabled || perfMode) return;
        chromaHitAnim.restart();
    }

    function startOpenAnim() {
        if (!SystemState.controlCenterOpen) return;
        openProgAnim.stop();
        openProgAnim.from = ccWindow.openProg;
        openProgAnim.to = 1.0;
        openProgAnim.duration = ccWindow.animWindow ? ccWindow.uiDur(230) : 1;
        openProgAnim.easing.type = ccWindow.animWindow ? Easing.OutExpo : Easing.Linear;
        openProgAnim.start();
        if (ccWindow.uiFxEnabled && !ccWindow.perfMode) {
            chromaHitAnim.restart();
            openSweepAnim.restart();
            impactGlowAnim.restart();
        }
        ccKeyScope.forceActiveFocus();
    }

    function startCloseAnim() {
        ccWindow.copyHudVisible = false;
        openProgAnim.stop();
        openProgAnim.from = ccWindow.openProg;
        openProgAnim.to = 0.0;
        openProgAnim.duration = ccWindow.animWindow ? ccWindow.uiDur(135) : 1;
        openProgAnim.easing.type = Easing.InCubic;
        openProgAnim.start();
    }

    NumberAnimation {
        id: openProgAnim
        target: ccWindow
        property: "openProg"
        duration: ccWindow.animWindow ? ccWindow.uiDur(230) : 1
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: chromaHitAnim
        NumberAnimation { target: ccWindow; property: "chromaSplit"; from: 0.0; to: 1.0; duration: 48; easing.type: Easing.OutQuad }
        NumberAnimation { target: ccWindow; property: "chromaSplit"; to: 0.0; duration: ccWindow.uiDur(185); easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: impactGlowAnim
        NumberAnimation { target: ccWindow; property: "impactGlow"; from: 0.0; to: 1.0; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: ccWindow; property: "impactGlow"; to: 0.0; duration: ccWindow.uiDur(340); easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: openSweepAnim
        target: ccWindow
        property: "openSweep"
        from: 0.0
        to: 1.0
        duration: ccWindow.uiDur(340)
        easing.type: Easing.OutExpo
        onStopped: ccWindow.openSweep = -1.0
    }

    // =========================================================================
    // СОСТОЯНИЕ CONTROL CENTER
    // =========================================================================
    property string activePopover: "" // "", "wifi", "bt"
    property string rightTab: "media" // "media", "notifs"
    property int clockStyleIndex: 0   // 0: MODERN, 1: DIGITAL, 2: PIXEL, 3: DEFAULT
    readonly property var clockStyles: ["MODERN", "DIGITAL", "PIXEL", "DEFAULT"]

    property string pendingWifiSsid: ""
    property date now: new Date()
    property int viewYear: now.getFullYear()
    property int viewMonth: now.getMonth()
    property string _calKey: ""
    property var calDays: []

    property string copyHudLabel: ""
    property bool copyHudVisible: false
    property real rightEdgePulse: -1.0
    property real rightFractureFlash: 0.0

    signal clipboardResonance(string sourceId)
    signal calendarTodayPulse()

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var dayNames: [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    function pad2(n) { return (n < 10 ? "0" : "") + n; }

    function rebuildCalendar(force) {
        const today = new Date();
        const key = viewYear + "-" + viewMonth + "-" + today.getFullYear() + "-" + today.getMonth() + "-" + today.getDate();
        if (!force && key === _calKey && calDays.length === 35) return;
        _calKey = key;

        const first = new Date(viewYear, viewMonth, 1);
        const startOffset = (first.getDay() + 6) % 7;
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const prevDate = new Date(viewYear, viewMonth, 0);
        const prevMonthDays = prevDate.getDate();
        const prevYear = prevDate.getFullYear();
        const prevMonth = prevDate.getMonth();
        const nextDate = new Date(viewYear, viewMonth + 1, 1);
        const nextYear = nextDate.getFullYear();
        const nextMonth = nextDate.getMonth();
        let arr = [];

        for (let i = startOffset - 1; i >= 0; i--) {
            const d = prevMonthDays - i;
            arr.push({
                "day": d, "current": false, "today": false,
                "iso": prevYear + "-" + pad2(prevMonth + 1) + "-" + pad2(d)
            });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            const isToday = (d === today.getDate() && viewMonth === today.getMonth() && viewYear === today.getFullYear());
            arr.push({
                "day": d, "current": true, "today": isToday,
                "iso": viewYear + "-" + pad2(viewMonth + 1) + "-" + pad2(d)
            });
        }
        while (arr.length < 35) {
            const d = arr.length - (startOffset + daysInMonth) + 1;
            arr.push({
                "day": d, "current": false, "today": false,
                "iso": nextYear + "-" + pad2(nextMonth + 1) + "-" + pad2(d)
            });
        }
        calDays = arr.slice(0, 35);
    }

    function prevMonth() {
        if (viewMonth === 0) { viewMonth = 11; viewYear--; }
        else viewMonth--;
        rebuildCalendar(true);
    }

    function nextMonth() {
        if (viewMonth === 11) { viewMonth = 0; viewYear++; }
        else viewMonth++;
        rebuildCalendar(true);
    }

    function goToday() {
        const t = new Date();
        viewYear = t.getFullYear();
        viewMonth = t.getMonth();
        rebuildCalendar(true);
        calendarTodayPulse();
    }

    function dayOfYear(d) {
        const start = new Date(d.getFullYear(), 0, 0);
        return Math.floor((d - start) / 86400000);
    }

    function weekNumber(d) {
        const onejan = new Date(d.getFullYear(), 0, 1);
        return Math.ceil((((d - onejan) / 86400000) + onejan.getDay() + 1) / 7);
    }

    // Безопасное копирование через массив аргументов
    Process { id: copyProc }

    Timer {
        id: copyHudTimer
        interval: 1450
        onTriggered: ccWindow.copyHudVisible = false
    }

    function copyText(text, label, sourceId) {
        const payload = String(text || "").trim();
        if (payload === "") return;
        copyProc.running = false;
        copyProc.command = ["wl-copy", payload];
        copyProc.running = true;

        copyHudLabel = label ? String(label).toUpperCase() : "COPIED";
        copyHudVisible = true;
        copyHudTimer.restart();
        clipboardResonance(sourceId || "global");
        if (sourceId === "right") triggerRightEdgePulse();
    }

    function triggerRightEdgePulse() {
        if (!uiFxEnabled) return;
        rightEdgePulseAnim.restart();
        rightFractureAnim.restart();
    }

    NumberAnimation {
        id: rightEdgePulseAnim
        target: ccWindow
        property: "rightEdgePulse"
        from: 0.0
        to: 1.0
        duration: ccWindow.uiDur(260)
        easing.type: Easing.OutExpo
        onStopped: ccWindow.rightEdgePulse = -1.0
    }

    SequentialAnimation {
        id: rightFractureAnim
        NumberAnimation { target: ccWindow; property: "rightFractureFlash"; to: 1.0; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: ccWindow; property: "rightFractureFlash"; to: 0.0; duration: 180; easing.type: Easing.InQuad }
    }

    Timer {
        interval: 1000
        running: SystemState.controlCenterOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            ccWindow.now = new Date();
            SystemState.tickPlayerPosition();
        }
    }

    // Единый блок Connections для SystemState
    Connections {
        target: SystemState
        function onControlCenterOpenChanged() {
            ccWindow.activePopover = "";
            ccWindow.pendingWifiSsid = "";
            if (SystemState.controlCenterOpen) {
                if (SystemState.ccTargetTab !== "") {
                    ccWindow.rightTab = SystemState.ccTargetTab;
                }
                const d = new Date();
                ccWindow.now = d;
                ccWindow.nowHour = d.getHours();
                ccWindow.viewYear = d.getFullYear();
                ccWindow.viewMonth = d.getMonth();
                ccWindow.rebuildCalendar(false);

                // Моментальный старт на следующем тике цикла событий (без 16ms простоя)
                Qt.callLater(ccWindow.startOpenAnim);
            } else {
                ccWindow.startCloseAnim();
            }
        }
        function onCcTargetTabChanged() {
            if (SystemState.ccTargetTab !== "") {
                ccWindow.rightTab = SystemState.ccTargetTab;
            }
        }
    }

    Component.onCompleted: {
        rebuildCalendar(true);
        if (SystemState.controlCenterOpen) {
            Qt.callLater(ccWindow.startOpenAnim);
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: SystemState.controlCenterOpen
        onClicked: {
            if (ccWindow.activePopover !== "") {
                ccWindow.activePopover = "";
                ccWindow.pendingWifiSsid = "";
            } else {
                SystemState.controlCenterOpen = false;
            }
        }
    }

    FocusScope {
        id: ccKeyScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (ccWindow.activePopover !== "") {
                ccWindow.activePopover = "";
                ccWindow.pendingWifiSsid = "";
            } else {
                SystemState.controlCenterOpen = false;
            }
        }

        readonly property real ccFitScale: Math.max(0.50, Math.min(1.0, (width - 70) / 492, (height - 30) / Math.max(1, ccCard.height)))

        // RGB Chromatic Split ghost borders (TikTok-edit beat hit при открытии и переключении)
        Rectangle {
            visible: ccWindow.chromaSplit > 0.02 && !ccWindow.perfMode
            x: ccCard.x - ccWindow.chromaSplit * 4.5
            y: ccCard.y - ccWindow.chromaSplit * 1.2
            width: ccCard.width
            height: ccCard.height
            radius: ccWindow.uiRadOuter
            color: "transparent"
            border.width: 1.8
            border.color: "#ff2a6d"
            opacity: ccWindow.chromaSplit * 0.72 * ccWindow.openProg
            scale: ccCard.scale
            transformOrigin: Item.BottomLeft
            transform: Translate { x: (ccWindow.openProg - 1.0) * 38 }
            antialiasing: true
        }
        Rectangle {
            visible: ccWindow.chromaSplit > 0.02 && !ccWindow.perfMode
            x: ccCard.x + ccWindow.chromaSplit * 4.5
            y: ccCard.y + ccWindow.chromaSplit * 1.2
            width: ccCard.width
            height: ccCard.height
            radius: ccWindow.uiRadOuter
            color: "transparent"
            border.width: 1.8
            border.color: "#05d9e8"
            opacity: ccWindow.chromaSplit * 0.72 * ccWindow.openProg
            scale: ccCard.scale
            transformOrigin: Item.BottomLeft
            transform: Translate { x: (ccWindow.openProg - 1.0) * 38 }
            antialiasing: true
        }

        // Мягкий неоновый ореол вокруг панели (без тяжёлого blur)
        Rectangle {
            visible: !ccWindow.perfMode
            x: ccCard.x - 4
            y: ccCard.y - 4
            width: ccCard.width + 8
            height: ccCard.height + 8
            radius: ccWindow.uiRadOuter + 4
            color: "transparent"
            border.width: 2.5
            border.color: ccWindow.uiAccent
            opacity: (0.16 + ccWindow.impactGlow * 0.34) * ccWindow.openProg
            scale: ccCard.scale
            transformOrigin: Item.BottomLeft
            transform: Translate { x: (ccWindow.openProg - 1.0) * 38 }
            antialiasing: true
        }

        Rectangle {
            id: ccCard
            x: 55
            opacity: ccWindow.openProg
            scale: (0.93 + 0.07 * ccWindow.openProg + ccWindow.chromaSplit * 0.014) * ccKeyScope.ccFitScale
            transformOrigin: Item.BottomLeft
            transform: Translate { x: (ccWindow.openProg - 1.0) * 38 }
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15
            width: 492
            height: mainCol.implicitHeight + 28
            radius: ccWindow.uiRadOuter
            color: Qt.alpha(ccWindow.uiBg, ccWindow.uiPanelAlpha)
            border.width: 1.2
            border.color: ccWindow.impactGlow > 0.15 ? ccWindow.uiAccent : ccWindow.uiBorderActive
            clip: true
            antialiasing: true

            // Двухтоновый неоновый градиент подложки (Edit Ambient Bloom)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                visible: !ccWindow.perfMode
                z: 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.alpha(ccWindow.uiAccent, ccWindow.uiIsDark ? 0.11 : 0.07) }
                    GradientStop { position: 0.45; color: "transparent" }
                    GradientStop { position: 0.85; color: Qt.alpha("#05d9e8", ccWindow.uiIsDark ? 0.05 : 0.03) }
                    GradientStop { position: 1.0; color: Qt.alpha("#ff2a6d", ccWindow.uiIsDark ? 0.09 : 0.04) }
                }
            }

            // Верхний RGB-edit акцентный луч
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                z: 2
                opacity: 0.72 + ccWindow.impactGlow * 0.28
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.18; color: "#ff2a6d" }
                    GradientStop { position: 0.50; color: ccWindow.uiAccent }
                    GradientStop { position: 0.82; color: "#05d9e8" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Нижний тонкий неоновый луч
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1.5
                z: 2
                opacity: 0.48 + ccWindow.impactGlow * 0.40
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.30; color: ccWindow.uiAccent }
                    GradientStop { position: 0.70; color: "#ffffff" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Призматический внутренний контур
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, ccWindow.uiRadOuter - 1)
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(ccWindow.uiAccent, 0.28 + ccWindow.impactGlow * 0.35)
                z: 1
            }

            // Монтажные угловые видоискатели (TikTok Edit Crop-Brackets)
            Item {
                anchors.fill: parent
                anchors.margins: 6
                visible: !ccWindow.perfMode
                z: 2
                readonly property real brOp: 0.38 + ccWindow.impactGlow * 0.62
                // Top-Left
                Rectangle { x: 0; y: 0; width: 10; height: 1.5; color: "#ffffff"; opacity: parent.brOp }
                Rectangle { x: 0; y: 0; width: 1.5; height: 10; color: ccWindow.uiAccent; opacity: parent.brOp }
                // Top-Right
                Rectangle { anchors.right: parent.right; y: 0; width: 10; height: 1.5; color: "#05d9e8"; opacity: parent.brOp }
                Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 10; color: "#ffffff"; opacity: parent.brOp }
                // Bottom-Left
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: "#ff2a6d"; opacity: parent.brOp }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 10; color: "#ffffff"; opacity: parent.brOp }
                // Bottom-Right
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: ccWindow.uiAccent; opacity: parent.brOp }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 10; color: "#ffffff"; opacity: parent.brOp }
            }

            // Манга-штамп модуля (единая система с FM / OV / TELEM / LOCK)
            Text {
                visible: !ccWindow.perfMode
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 20
                anchors.bottomMargin: 4
                text: "DEVX // CC"
                font.family: ccWindow.uiFontMono
                font.pixelSize: 8
                font.bold: true
                font.letterSpacing: 1.4
                color: ccWindow.uiIsDark ? "#ffffff" : "#111116"
                opacity: 0.24 + ccWindow.impactGlow * 0.45
                z: 4
            }

            // Диагональный Katana-Edit световой срез при открытии
            Rectangle {
                visible: ccWindow.openSweep >= 0.0 && !ccWindow.perfMode
                x: -140 + ccWindow.openSweep * (parent.width + 280)
                y: -60
                width: 64
                height: parent.height + 120
                rotation: 22
                z: 25
                opacity: (1.0 - ccWindow.openSweep) * 0.85
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.35; color: Qt.alpha("#05d9e8", 0.32) }
                    GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.55) }
                    GradientStop { position: 0.65; color: Qt.alpha("#ff2a6d", 0.32) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    ccWindow.activePopover = "";
                    ccWindow.pendingWifiSsid = "";
                }
            }

            ColumnLayout {
                id: mainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10
                z: 3

                // 1. ВЕРХНИЙ РЯД
                CcConnectivityRow_UI { cc: ccWindow }

                // 2. СРЕДНИЙ BENTO-БЛОК (2 КОЛОНКИ ПО 227px)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.preferredWidth: 227
                        Layout.maximumWidth: 227
                        spacing: 10

                        CcClockCard_UI { cc: ccWindow }
                        CcWeatherCard_UI { cc: ccWindow }
                        CcCalendarCard_UI { cc: ccWindow }
                    }

                    // ПРАВАЯ КОЛОНКА (366px)
                    Rectangle {
                        id: rightTabCard
                        readonly property real t: ccWindow.shardT(0.18)
                        Layout.preferredWidth: 227
                        Layout.maximumWidth: 227
                        Layout.preferredHeight: 366
                        radius: ccWindow.uiRadInner
                        color: ccWindow.uiCard
                        border.width: 1
                        border.color: (rightHover.hovered || ccWindow.rightFractureFlash > 0.1)
                                      ? ccWindow.uiAccent
                                      : ccWindow.uiBorderDefault
                        clip: true
                        antialiasing: true

                        opacity: t
                        scale: 0.96 + 0.04 * t
                        transform: Translate { x: (1.0 - rightTabCard.t) * 10 }
                        Behavior on border.color { ColorAnimation { duration: ccWindow.uiDur(140) } }

                        HoverHandler { id: rightHover }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: Math.max(0, ccWindow.uiRadInner - 1)
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, (ccWindow.uiIsDark ? 0.06 : 0.25) + ccWindow.rightFractureFlash * 0.25)
                            z: 1
                        }
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            width: 64
                            height: 1
                            z: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        // Corner Fracture Etching
                        Item {
                            anchors.fill: parent
                            visible: !ccWindow.perfMode
                            z: 2
                            readonly property real fOp: Math.min(1.0, (rightHover.hovered ? 0.85 : 0.26) + ccWindow.rightFractureFlash * 0.74)
                            Rectangle { x: 3; y: 7; width: 11; height: 1; rotation: -45; color: ccWindow.uiAccent; opacity: parent.fOp }
                            Rectangle { x: 8; y: 4; width: 6; height: 1; rotation: -45; color: "#ffffff"; opacity: parent.fOp * 0.65 }
                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 11; height: 1; rotation: -45; color: ccWindow.uiAccent; opacity: parent.fOp }
                        }

                        // Edge Light Pulse
                        Rectangle {
                            visible: ccWindow.rightEdgePulse >= 0.0
                            x: -40 + ccWindow.rightEdgePulse * (parent.width + 80)
                            y: -40 + ccWindow.rightEdgePulse * (parent.height + 80)
                            width: parent.width * 1.4
                            height: 3
                            rotation: -35
                            color: "#ffffff"
                            opacity: 1.0 - ccWindow.rightEdgePulse
                            z: 20

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                color: ccWindow.uiAccent
                                opacity: 0.55
                            }
                        }

                        // Призматический слайдер вкладок
                        Rectangle {
                            id: tabBarContainer
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 10
                            height: 26
                            radius: ccWindow.uiRad(8)
                            color: ccWindow.uiElevated
                            border.width: 1
                            border.color: ccWindow.uiBorderDefault
                            z: 5

                            Rectangle {
                                id: tabSliderPill
                                readonly property real slotW: (parent.width - 6) / 2
                                x: ccWindow.rightTab === "media" ? 3 : (3 + slotW)
                                y: 3
                                width: slotW
                                height: parent.height - 6
                                radius: Math.max(2, ccWindow.uiRad(6))
                                color: ccWindow.uiAccent
                                clip: true
                                antialiasing: true

                                Rectangle {
                                    x: parent.width - 20
                                    y: -6
                                    width: 10
                                    height: parent.height + 12
                                    rotation: 24
                                    color: Qt.rgba(1, 1, 1, 0.28)
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -2
                                    radius: Math.max(3, parent.radius + 2)
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: ccWindow.uiAccent
                                    opacity: 0.40
                                }

                                Behavior on x {
                                    NumberAnimation {
                                        duration: ccWindow.uiDur(260)
                                        easing.type: ccWindow.uiEaseEmph
                                        easing.overshoot: Math.max(1.1, ccWindow.uiOvershoot)
                                    }
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.margins: 3

                                Item {
                                    width: parent.width / 2
                                    height: parent.height

                                    Text {
                                        anchors.centerIn: parent
                                        text: "MEDIA"
                                        font.family: ccWindow.uiFontMono
                                        font.pixelSize: ccWindow.uiFs(8)
                                        font.bold: true
                                        color: ccWindow.rightTab === "media" ? ccWindow.uiOnAccent : ccWindow.uiTextDim
                                        Behavior on color { ColorAnimation { duration: ccWindow.uiDur(140) } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ccWindow.rightTab !== "media") {
                                                ccWindow.rightTab = "media";
                                                ccWindow.triggerChromaHit();
                                                ccWindow.triggerRightEdgePulse();
                                            }
                                        }
                                    }
                                }

                                Item {
                                    width: parent.width / 2
                                    height: parent.height

                                    Text {
                                        anchors.centerIn: parent
                                        text: "NOTIFS (" + NotifService.history.count + ")"
                                        font.family: ccWindow.uiFontMono
                                        font.pixelSize: ccWindow.uiFs(8)
                                        font.bold: true
                                        color: ccWindow.rightTab === "notifs" ? ccWindow.uiOnAccent : ccWindow.uiTextDim
                                        Behavior on color { ColorAnimation { duration: ccWindow.uiDur(140) } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ccWindow.rightTab !== "notifs") {
                                                ccWindow.rightTab = "notifs";
                                                ccWindow.triggerChromaHit();
                                                ccWindow.triggerRightEdgePulse();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: tabContentArea
                            anchors.top: tabBarContainer.bottom
                            anchors.topMargin: 8
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.bottomMargin: 15
                            clip: true
                            z: 4

                            CcMediaTab_UI { cc: ccWindow }
                            CcNotifsTab_UI { cc: ccWindow }
                        }
                    }
                }

                // 3. НИЖНЯЯ ПОЛОСА (56px)
                CcSystemStrip_UI { cc: ccWindow }
            }

            // 4. ПОПОВЕР WI-FI / BLUETOOTH
            CcNetworkPopover_UX { cc: ccWindow }
        }
    }
}