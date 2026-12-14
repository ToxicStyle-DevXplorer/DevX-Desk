import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "charms.js" as CharmsData

ShellRoot {
    id: root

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
    property bool animShown: false
    property real viewReveal: 1.0
    property int tabDir: 1
    property int navDir: 1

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

    property color sysBgBase: "#11131A"
    property color sysBgCard: "#181B24"
    property color sysBgElevated: "#222634"
    property color sysAccent: "#CBA6F7"
    property color sysSecondary: "#89B4FA"
    property color sysText: "#CDD6F4"
    property color sysSubtext: "#9399B2"
    property color sysBorder: "#2E3244"

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color cAccent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (sty.id === "system" && accentMode !== "custom") return c;
        if (!isDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1);
        if (isDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue);
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) };
        }
        if (sty.id === "system" || !sty.dark) {
            return { bg: sysBgBase, surface: sysBgElevated, text: sysText, dim: sysSubtext };
        }
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: (sty.id === "system" && !dynamicColor) ? sysBgCard : pal.surface
    readonly property color cBgElevated: pal.surface
    readonly property color cSecondary: (sty.id === "system" && !dynamicColor) ? sysSecondary : cAccent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: (sty.id === "system" && !dynamicColor) ? sysBorder : Qt.alpha(pal.text, 0.14)
    readonly property color onAccent: onColor(cAccent)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0
    readonly property string tabKind: (!animTabs || perfMode || durMul <= 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)

    // Мастер-флаг тяжёлых визуальных эффектов VELOCITY EDIT // IMPACT FRAME
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0

    readonly property real glassCardAlpha: solid ? 0.92 : Math.max(0.10, Math.min(0.85, 0.22 * (panelAlpha / 0.92)))
    readonly property real glassSelAlpha: solid ? 0.96 : Math.max(0.18, Math.min(0.92, 0.38 * (panelAlpha / 0.92)))

    // =====================================================================
    // ===  VELOCITY EDIT // IMPACT FRAME — РЕАКТИВНЫЕ КАНАЛЫ АНИМАЦИЙ  ===
    // =====================================================================
    readonly property color cCyan: "#00F0FF"
    readonly property color cMagenta: "#FF0055"

    property real shockwaveProgress: 0.0
    property real speedlineCompression: 0.0
    property real impactFlash: 0.0
    property real rgbSplit: fxHeavy ? 1.1 : 0.0
    property real keyPulseProgress: 0.0
    property bool keyPulseEscMode: false
    property real scrollTilt: 0.0
    property real modeCascadeProgress: 1.0
    property int keyframeImpulseTick: 0
    property real watermarkOffsetY: 0.0
    property real watermarkOpacity: 0.045
    property string lastHotkey: ""

    property bool launching: false
    property real launchOverdrive: 0.0
    property bool copyingCharm: false
    property real charmShockwave: 0.0

    Behavior on rgbSplit {
        enabled: root.fxHeavy
        SpringAnimation {
            spring: 5.0
            damping: 0.35
            epsilon: 0.01
        }
    }

    Behavior on speedlineCompression {
        enabled: root.fxHeavy
        NumberAnimation {
            duration: root.dur(220)
            easing.type: Easing.OutExpo
        }
    }

    NumberAnimation {
        id: shockwaveAnim
        target: root
        property: "shockwaveProgress"
        from: 0.0
        to: 1.0
        duration: root.dur(360)
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: impactFlashAnim
        target: root
        property: "impactFlash"
        from: 0.16
        to: 0.0
        duration: 60
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: keyPulseAnim
        target: root
        property: "keyPulseProgress"
        from: 0.0
        to: 1.0
        duration: root.keyPulseEscMode ? 120 : root.dur(220)
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: scrollTiltDecayAnim
        target: root
        property: "scrollTilt"
        to: 0.0
        duration: 180
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: modeCascadeAnim
        target: root
        property: "modeCascadeProgress"
        from: 0.0
        to: 1.0
        duration: root.dur(280)
        easing.type: Easing.OutBack
        easing.overshoot: 1.15
    }

    ParallelAnimation {
        id: watermarkBeatAnim
        NumberAnimation {
            target: root
            property: "watermarkOffsetY"
            to: 0.0
            duration: root.dur(200)
            easing.type: Easing.OutExpo
        }
        NumberAnimation {
            target: root
            property: "watermarkOpacity"
            from: 0.012
            to: 0.045
            duration: root.dur(200)
            easing.type: Easing.OutExpo
        }
    }

    SequentialAnimation {
        id: launchExitAnim
        NumberAnimation {
            target: root
            property: "launchOverdrive"
            from: 0.0
            to: 1.0
            duration: 130
            easing.type: Easing.OutExpo
        }
        ScriptAction {
            script: Qt.quit()
        }
    }

    SequentialAnimation {
        id: charmCopyAnim
        NumberAnimation {
            target: root
            property: "charmShockwave"
            from: 0.0
            to: 1.0
            duration: 180
            easing.type: Easing.OutExpo
        }
        ScriptAction {
            script: Qt.quit()
        }
    }

    Timer {
        id: hotkeyFlashTimer
        interval: 180
        onTriggered: root.lastHotkey = ""
    }

    function triggerHotkeyFlash(tag) {
        lastHotkey = tag;
        hotkeyFlashTimer.restart();
    }

    function triggerImpactFrame() {
        if (!fxHeavy) return;
        impactFlash = 0.16;
        impactFlashAnim.restart();
        if (!launching) {
            rgbSplit = 3.5;
            Qt.callLater(() => {
                if (!root.launching) root.rgbSplit = root.fxHeavy ? 1.1 : 0.0;
            });
        }
    }

    function triggerKeyPulse(isEsc) {
        if (!fxHeavy) return;
        keyPulseEscMode = !!isEsc;
        keyPulseProgress = 0.0;
        keyPulseAnim.restart();
    }

    function addScrollMomentum(delta) {
        if (!fxHeavy) return;
        const step = Math.max(-1.8, Math.min(1.8, -delta / 110.0));
        scrollTilt = Math.max(-1.8, Math.min(1.8, scrollTilt * 0.45 + step));
        scrollTiltDecayAnim.restart();
    }

    function pad2(n) {
        const v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    function pad3(n) {
        const v = Math.max(0, Math.floor(n));
        if (v < 10) return "00" + v;
        if (v < 100) return "0" + v;
        return "" + v;
    }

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
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#101114" : "#ffffff";
    }
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)); }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms) { return Math.round(ms * durMul); }
    function applyUiCfg(d) {
        if (!d) return;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k];
        }
    }
    function triggerViewReveal() {
        if (tabKind === "none" && !fxHeavy) {
            viewReveal = 1.0;
        } else {
            viewReveal = 0.0;
            viewRevealAnim.restart();
        }
    }

    NumberAnimation {
        id: viewRevealAnim
        target: root
        property: "viewReveal"
        from: 0.0
        to: 1.0
        duration: root.dur(200)
        easing.type: Easing.OutExpo
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.applyUiCfg(JSON.parse(text().trim() || "{}"));
            } catch (e) {}
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ И ЛОГИКА ЛАУНЧЕРА  ===================================
    // =====================================================================
    property var allApps: []
    property string searchQuery: ""
    property int activeTab: 0
    property int appSel: 0
    property int charmSel: 0

    property string appViewMode: "list"

    readonly property var tabNames: ["apps", "cli", "kaomoji", "emoji", "symbols"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]
    readonly property var charmLists: [CharmsData.KAOMOJI, CharmsData.EMOJI, CharmsData.SYMBOLS]

    readonly property bool isCharmTab: activeTab >= 2
    readonly property int charmCols: activeTab === 2 ? 2 : 8

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var filteredApps: {
        if (isCharmTab) return [];
        const q = searchQuery.trim().toLowerCase();
        const hasQ = q !== "";
        const wantTerm = activeTab === 1;
        let out = [];
        for (let i = 0; i < allApps.length; i++) {
            const app = allApps[i];
            if (app.terminal !== wantTerm) continue;
            if (hasQ &&
                app.name.toLowerCase().indexOf(q) === -1 &&
                app.exec.toLowerCase().indexOf(q) === -1 &&
                app.comment.toLowerCase().indexOf(q) === -1) {
                continue;
            }
            out.push(app);
        }
        return out;
    }

    readonly property var filteredCharms: {
        if (!isCharmTab) return [];
        const list = charmLists[activeTab - 2];
        if (normQuery === "") return list;
        return list.filter(function(item) {
            return item[1].indexOf(normQuery) !== -1 ||
                   item[0].toLowerCase().indexOf(normQuery) !== -1;
        });
    }

    readonly property var curApp: (!isCharmTab && filteredApps.length > 0 && appSel >= 0 && appSel < filteredApps.length)
                                  ? filteredApps[appSel]
                                  : null

    readonly property var curCharm: (isCharmTab && filteredCharms.length > 0 && charmSel >= 0 && charmSel < filteredCharms.length)
                                    ? filteredCharms[charmSel]
                                    : null

    readonly property string watermarkText: {
        if (!isCharmTab && curApp && curApp.name) return curApp.name.toUpperCase();
        return tabNames[activeTab].toUpperCase();
    }

    onWatermarkTextChanged: {
        if (!fxHeavy) return;
        watermarkOffsetY = 20 * navDir;
        watermarkBeatAnim.restart();
    }

    onSearchQueryChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
        speedlineCompression = searchQuery.trim() !== "" ? 1.0 : 0.0;
        triggerKeyPulse(false);
    }

    onActiveTabChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
        triggerViewReveal();
        triggerImpactFrame();
    }

    onAppSelChanged: {
        if (isCharmTab || filteredApps.length === 0) return;
        keyframeImpulseTick++;
        triggerImpactFrame();
        if (appViewMode === "list" && listLoader.item && listLoader.item.listRef) {
            if (listLoader.item.listRef.currentIndex !== appSel) listLoader.item.listRef.currentIndex = appSel;
        } else if (appViewMode === "cards" && cardsLoader.item && cardsLoader.item.gridRef) {
            cardsLoader.item.gridRef.positionViewAtIndex(appSel, GridView.Contain);
        } else if (appViewMode === "flow" && flowLoader.item) {
            if (flowLoader.item.currentIndex !== appSel) flowLoader.item.currentIndex = appSel;
        }
    }

    onCharmSelChanged: {
        if (isCharmTab && charmLoader.item && charmLoader.item.gridRef && filteredCharms.length > 0) {
            triggerImpactFrame();
            charmLoader.item.gridRef.positionViewAtIndex(charmSel, GridView.Contain);
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        stateFile.reload();
        colorsFile.reload();
        scanAppsProc.running = true;
        Qt.callLater(() => {
            root.animShown = true;
            if (root.fxHeavy) {
                root.shockwaveProgress = 0.0;
                shockwaveAnim.restart();
            }
        });
    }

    function selectTab(idx) {
        if (idx === activeTab) return;
        tabDir = idx > activeTab ? 1 : -1;
        navDir = tabDir;
        activeTab = idx;
    }

    function setAppViewMode(mode) {
        if (mode !== "list" && mode !== "cards" && mode !== "flow") return;
        if (root.appViewMode !== mode) {
            root.appViewMode = mode;
            triggerViewReveal();
            triggerImpactFrame();
            if (root.fxHeavy) {
                root.modeCascadeProgress = 0.0;
                modeCascadeAnim.restart();
            } else {
                root.modeCascadeProgress = 1.0;
            }
        }
        const payload = JSON.stringify({ appViewMode: mode });
        try {
            stateFile.setText(payload);
        } catch (e) {}
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "sh", stateFile.path, payload
        ]);
    }

    function cycleAppViewMode() {
        if (appViewMode === "list") setAppViewMode("cards");
        else if (appViewMode === "cards") setAppViewMode("flow");
        else setAppViewMode("list");
    }

    function resetScrolls() {
        if (!isCharmTab) {
            if (listLoader.item && listLoader.item.listRef) listLoader.item.listRef.currentIndex = 0;
            if (cardsLoader.item && cardsLoader.item.gridRef) cardsLoader.item.gridRef.positionViewAtBeginning();
            if (flowLoader.item) flowLoader.item.currentIndex = 0;
        } else if (charmLoader.item && charmLoader.item.gridRef) {
            charmLoader.item.gridRef.positionViewAtBeginning();
        }
    }

    function moveAppSelection(delta) {
        if (filteredApps.length === 0) return;
        navDir = delta >= 0 ? 1 : -1;
        if (appViewMode === "list" && listLoader.item && listLoader.item.listRef) {
            if (delta < 0) listLoader.item.listRef.decrementCurrentIndex();
            else listLoader.item.listRef.incrementCurrentIndex();
            return;
        }
        if (appViewMode === "flow" && flowLoader.item) {
            if (delta < 0) flowLoader.item.decrementCurrentIndex();
            else flowLoader.item.incrementCurrentIndex();
            return;
        }
        appSel = Math.max(0, Math.min(filteredApps.length - 1, appSel + delta));
    }

    function moveCharmSelection(delta) {
        if (filteredCharms.length === 0) return;
        navDir = delta >= 0 ? 1 : -1;
        charmSel = Math.max(0, Math.min(filteredCharms.length - 1, charmSel + delta));
    }

    function launchApp(app) {
        if (!app || !app.exec || launching) return;
        launching = true;
        if (app.terminal) {
            Quickshell.execDetached([
                "sh", "-c",
                "for t in \"$TERMINAL\" kitty foot alacritty wezterm ghostty konsole gnome-terminal xfce4-terminal xterm; do " +
                "  [ -n \"$t\" ] && command -v \"$t\" >/dev/null 2>&1 || continue; " +
                "  if [ \"$t\" = \"foot\" ]; then exec foot sh -c \"$1\"; " +
                "  elif [ \"$t\" = \"wezterm\" ]; then exec wezterm start -- sh -c \"$1\"; " +
                "  elif [ \"$t\" = \"gnome-terminal\" ]; then exec gnome-terminal -- sh -c \"$1\"; " +
                "  else exec \"$t\" -e sh -c \"$1\"; fi; " +
                "done",
                "sh", app.exec
            ]);
        } else {
            Quickshell.execDetached(["sh", "-c", app.exec]);
        }
        if (fxHeavy) {
            triggerImpactFrame();
            rgbSplit = 8.0;
            launchExitAnim.restart();
        } else {
            Qt.quit();
        }
    }

    function copyCharm(item) {
        if (!item || copyingCharm) return;
        copyingCharm = true;
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v wl-copy >/dev/null 2>&1; then printf '%s' \"$1\" | wl-copy; " +
            "elif command -v xclip >/dev/null 2>&1; then printf '%s' \"$1\" | xclip -selection clipboard; " +
            "elif command -v xsel >/dev/null 2>&1; then printf '%s' \"$1\" | xsel -bi; fi",
            "sh", item[0]
        ]);
        if (fxHeavy) {
            triggerImpactFrame();
            charmCopyAnim.restart();
        } else {
            Qt.quit();
        }
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/components/Launcher/launcher_state.json"
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "{}");
                if (d.appViewMode === "list" || d.appViewMode === "cards" || d.appViewMode === "flow") {
                    root.appViewMode = d.appViewMode;
                }
            } catch (e) {}
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "{}");
                const c = d.colors || d;
                if (c.surface || c.bgBase || c.background) root.sysBgBase = c.surface || c.bgBase || c.background;
                if (c.surface_container || c.bgCard) root.sysBgCard = c.surface_container || c.bgCard;
                if (c.surface_container_high || c.bgElevated) root.sysBgElevated = c.surface_container_high || c.bgElevated;
                if (c.primary || c.accentPrimary) root.sysAccent = c.primary || c.accentPrimary;
                if (c.tertiary || c.secondary) root.sysSecondary = c.tertiary || c.secondary;
                if (c.on_surface || c.textPrimary) root.sysText = c.on_surface || c.textPrimary;
                if (c.on_surface_variant || c.textSecondary) root.sysSubtext = c.on_surface_variant || c.textSecondary;
                if (c.outline_variant || c.borderDefault) root.sysBorder = c.outline_variant || c.borderDefault;
            } catch (e) {}
        }
    }

    Process {
        id: scanAppsProc
        command: [
            "python3", "-c",
            "import json, os, pathlib, re\n" +
            "xdg_home = pathlib.Path(os.environ.get('XDG_DATA_HOME', pathlib.Path.home() / '.local/share'))\n" +
            "xdg_dirs = [pathlib.Path(p) for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p]\n" +
            "raw_dirs = [xdg_home / 'applications'] + [d / 'applications' for d in xdg_dirs] + [\n" +
            "    pathlib.Path.home() / '.local/share/flatpak/exports/share/applications',\n" +
            "    pathlib.Path('/var/lib/flatpak/exports/share/applications'),\n" +
            "]\n" +
            "dirs, seen_dirs = [], set()\n" +
            "for d in raw_dirs:\n" +
            "    try:\n" +
            "        rp = str(d.resolve())\n" +
            "        if rp not in seen_dirs and d.exists():\n" +
            "            seen_dirs.add(rp)\n" +
            "            dirs.append(d)\n" +
            "    except Exception: continue\n" +
            "seen, field_re = {}, re.compile(r'\\s+%[a-zA-Z]')\n" +
            "for d in dirs:\n" +
            "    for f in d.rglob('*.desktop'):\n" +
            "        if f.name in seen: continue\n" +
            "        try:\n" +
            "            in_de, de = False, {}\n" +
            "            with f.open('r', encoding='utf-8', errors='ignore') as fh:\n" +
            "                for line in fh:\n" +
            "                    s = line.strip()\n" +
            "                    if not s or s.startswith('#'): continue\n" +
            "                    if s.startswith('['):\n" +
            "                        if in_de: break\n" +
            "                        in_de = (s == '[Desktop Entry]')\n" +
            "                        continue\n" +
            "                    if in_de and '=' in s:\n" +
            "                        k, v = s.split('=', 1)\n" +
            "                        if k not in de: de[k.strip()] = v.strip()\n" +
            "        except Exception: continue\n" +
            "        if de.get('Type') != 'Application': continue\n" +
            "        if de.get('NoDisplay', '').lower() == 'true' or de.get('Hidden', '').lower() == 'true': continue\n" +
            "        name, raw_exec = de.get('Name', ''), de.get('Exec', '')\n" +
            "        if not name or not raw_exec: continue\n" +
            "        seen[f.name] = {\n" +
            "            'name': name,\n" +
            "            'exec': field_re.sub('', raw_exec).strip(),\n" +
            "            'icon': de.get('Icon', ''),\n" +
            "            'comment': de.get('GenericName') or de.get('Comment', ''),\n" +
            "            'terminal': de.get('Terminal', '').lower() == 'true'\n" +
            "        }\n" +
            "apps = sorted(seen.values(), key=lambda x: x['name'].lower())\n" +
            "print(json.dumps(apps, ensure_ascii=False))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.allApps = JSON.parse(text.trim() || "[]");
                } catch (e) {
                    root.allApps = [];
                }
            }
        }
    }

    // =====================================================================
    // ===  ПЕРЕИСПОЛЬЗУЕМЫЕ КОМПОНЕНТЫ МИКРО-ДЕТАЛЕЙ (СТАБИЛЬНЫЙ QML)     ===
    // =====================================================================
    Component {
        id: viewfinderComp
        Item {
            id: vfRoot
            property bool isFocused: true
            property int baseInset: 6
            property int armLen: 6
            property int inset: Math.round(baseInset + (isFocused ? 2 : 0))

            Behavior on inset {
                enabled: root.fxHeavy
                NumberAnimation { duration: root.dur(140); easing.type: Easing.OutExpo }
            }

            // Top-Left
            Rectangle { x: vfRoot.inset; y: vfRoot.inset; width: vfRoot.armLen; height: 1; color: root.cAccent }
            Rectangle { x: vfRoot.inset; y: vfRoot.inset; width: 1; height: vfRoot.armLen; color: root.cAccent }
            // Top-Right
            Rectangle { x: Math.round(vfRoot.width - vfRoot.inset - vfRoot.armLen); y: vfRoot.inset; width: vfRoot.armLen; height: 1; color: root.cAccent }
            Rectangle { x: Math.round(vfRoot.width - vfRoot.inset - 1); y: vfRoot.inset; width: 1; height: vfRoot.armLen; color: root.cAccent }
            // Bottom-Left
            Rectangle { x: vfRoot.inset; y: Math.round(vfRoot.height - vfRoot.inset - 1); width: vfRoot.armLen; height: 1; color: root.cAccent }
            Rectangle { x: vfRoot.inset; y: Math.round(vfRoot.height - vfRoot.inset - vfRoot.armLen); width: 1; height: vfRoot.armLen; color: root.cAccent }
            // Bottom-Right
            Rectangle { x: Math.round(vfRoot.width - vfRoot.inset - vfRoot.armLen); y: Math.round(vfRoot.height - vfRoot.inset - 1); width: vfRoot.armLen; height: 1; color: root.cAccent }
            Rectangle { x: Math.round(vfRoot.width - vfRoot.inset - 1); y: Math.round(vfRoot.height - vfRoot.inset - vfRoot.armLen); width: 1; height: vfRoot.armLen; color: root.cAccent }
        }
    }

    Component {
        id: chromaticComp
        Item {
            id: chrRoot
            property real cornerRadius: 16
            property real borderWidth: 1.5
            readonly property real offsetPx: Math.round(root.rgbSplit)

            visible: offsetPx > 0

            Rectangle {
                x: -chrRoot.offsetPx
                y: 0
                width: parent.width
                height: parent.height
                radius: Math.round(chrRoot.cornerRadius)
                color: "transparent"
                border.width: chrRoot.borderWidth
                border.color: Qt.alpha(root.cCyan, 0.72)
            }

            Rectangle {
                x: chrRoot.offsetPx
                y: 0
                width: parent.width
                height: parent.height
                radius: Math.round(chrRoot.cornerRadius)
                color: "transparent"
                border.width: chrRoot.borderWidth
                border.color: Qt.alpha(root.cMagenta, 0.72)
            }
        }
    }

    PanelWindow {
        id: launcherWin
        visible: true
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: Qt.alpha(root.cBgBase, root.solid ? 0.55 : 0.35)

        // =================================================================
        // ===  1 & 2. SAKUGA SPEEDLINE + BEAT-DROP SHOCKWAVE CANVAS        ===
        // =================================================================
        Canvas {
            id: fxCanvas
            anchors.fill: parent
            z: 0
            visible: root.fxHeavy

            Connections {
                target: root
                function onShockwaveProgressChanged() { fxCanvas.requestPaint(); }
                function onSpeedlineCompressionChanged() { fxCanvas.requestPaint(); }
                function onScrollTiltChanged() { fxCanvas.requestPaint(); }
                function onCTextChanged() { fxCanvas.requestPaint(); }
                function onCAccentChanged() { fxCanvas.requestPaint(); }
                function onFxHeavyChanged() { if (root.fxHeavy) fxCanvas.requestPaint(); }
            }

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                if (w <= 0 || h <= 0) return;
                ctx.clearRect(0, 0, w, h);

                const cx = Math.round(w * 0.5);
                const cy = Math.round(h * 0.52);
                const maxR = Math.hypot(w, h) * 0.62;

                // 84 радиальных луча скорости
                const rayCount = 84;
                const comp = root.speedlineCompression;
                const tiltBoost = Math.min(0.055, (Math.abs(root.scrollTilt) / 1.8) * 0.045);
                const baseAlpha = 0.055 + tiltBoost + comp * 0.025;

                const tc = root.cText;
                ctx.strokeStyle = Qt.rgba(tc.r, tc.g, tc.b, baseAlpha).toString();

                for (let i = 0; i < rayCount; i++) {
                    const seed = Math.abs(Math.sin(i * 12.9898) * 43758.5453) % 1.0;
                    const seed2 = Math.abs(Math.sin((i + 17) * 78.233) * 19341.13) % 1.0;
                    const angle = (i / rayCount) * Math.PI * 2.0 + (seed - 0.5) * 0.028;

                    const baseInner = maxR * (0.34 + seed * 0.22);
                    const compressedInner = maxR * (0.15 + seed * 0.12);
                    const innerR = baseInner * (1.0 - comp) + compressedInner * comp;
                    const outerR = maxR * (0.94 + seed2 * 0.14);

                    ctx.lineWidth = seed2 > 0.72 ? 1.6 : 0.9;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(angle) * innerR, cy + Math.sin(angle) * innerR);
                    ctx.lineTo(cx + Math.cos(angle) * outerR, cy + Math.sin(angle) * outerR);
                    ctx.stroke();
                }

                // Ударная волна-кольцо при открытии лаунчера (Beat-Drop Entrance Shockwave)
                const sw = root.shockwaveProgress;
                if (sw > 0.001 && sw < 0.999) {
                    const swOriginY = Math.round(32 * root.densK) + 24;
                    const swR = sw * maxR * 1.15;
                    const swAlpha = (1.0 - sw) * 0.42;
                    const ac = root.cAccent;

                    ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, swAlpha).toString();
                    ctx.lineWidth = Math.max(1.0, (1.0 - sw) * 4.0);
                    ctx.beginPath();
                    ctx.arc(cx, swOriginY, swR, 0, Math.PI * 2.0);
                    ctx.stroke();

                    if (sw > 0.12) {
                        const innerSwR = (sw - 0.12) * maxR * 0.95;
                        ctx.strokeStyle = Qt.rgba(0.0, 0.94, 1.0, (1.0 - sw) * 0.24).toString();
                        ctx.lineWidth = 1.2;
                        ctx.beginPath();
                        ctx.arc(cx, swOriginY, innerSwR, 0, Math.PI * 2.0);
                        ctx.stroke();
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.fill: parent
            focus: true
            z: 10
            Component.onCompleted: searchInput.forceActiveFocus()

            readonly property real entranceScale: (!root.animWindow || root.animShown)
                                                ? 1.0
                                                : (root.fxHeavy ? 1.05 : root.mot.openScale)

            opacity: (!root.animWindow || root.animShown) ? 1.0 : 0.0
            scale: entranceScale
            transform: Translate {
                y: (!root.animWindow || root.animShown) ? 0 : (root.fxHeavy ? 0 : root.mot.openY)
                Behavior on y { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutExpo } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(200); easing.type: Easing.OutExpo } }
            Behavior on scale { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutExpo } }

            // =============================================================
            // ===  5. KINETIC WATERMARK BACKDROP (Giant Typographic Beat) ===
            // =============================================================
            Text {
                id: kineticWatermark
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Math.round(24 + root.watermarkOffsetY)
                width: Math.min(parent.width - 64, Math.round(1120 * root.winScale))
                horizontalAlignment: Text.AlignHCenter
                text: root.watermarkText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(136 * root.winScale)
                font.bold: true
                color: root.cText
                opacity: root.fxHeavy ? (root.watermarkOpacity * (1.0 - root.launchOverdrive)) : 0.0
                elide: Text.ElideRight
                visible: root.fxHeavy
                z: 1
            }

            // =============================================================
            // ===  ВЕРХНЯЯ ПАНЕЛЬ ПОИСКА И ВКЛАДОК (CUT-IN HORIZON)       ===
            // =============================================================
            Item {
                id: topBar
                anchors.top: parent.top
                anchors.topMargin: Math.round(32 * root.densK)
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, Math.round(1140 * root.winScale))
                height: 48
                z: 200
                opacity: 1.0 - root.launchOverdrive * 0.85

                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.bottomMargin: 8
                    spacing: 12

                    // ЛЕВЫЕ ВКЛАДКИ (APPS, CLI) + SPRING CUT-IN PILL
                    Item {
                        id: leftTabGroup
                        Layout.preferredWidth: leftTabRow.implicitWidth
                        Layout.preferredHeight: 30

                        Rectangle {
                            id: leftSlidingPill
                            readonly property Item targetItem: leftTabRepeater.count > 0 ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, root.activeTab))) : null
                            visible: !root.isCharmTab && targetItem !== null
                            x: targetItem ? Math.round(targetItem.x) : 0
                            y: 0
                            width: targetItem ? Math.round(targetItem.width) : 0
                            height: 30
                            radius: root.r(15)
                            color: root.cAccent

                            Behavior on x {
                                enabled: root.fxHeavy && !root.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                            Behavior on width {
                                enabled: root.fxHeavy && !root.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                        }

                        Row {
                            id: leftTabRow
                            spacing: 4
                            Repeater {
                                id: leftTabRepeater
                                model: root.leftTabs
                                Item {
                                    required property int modelData
                                    readonly property int tabIdx: modelData
                                    readonly property bool active: root.activeTab === tabIdx
                                    width: Math.round(leftChipLbl.implicitWidth + 18)
                                    height: 30
                                    scale: leftChipM.pressed ? 0.94 : ((root.hoverFx && leftChipM.containsMouse && !active) ? 1.04 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: leftChipM.pressed ? 60 : root.dur(140)
                                            easing.type: leftChipM.pressed ? Easing.OutQuad : root.easeEmph
                                            easing.overshoot: root.overshoot
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.r(15)
                                        color: parent.active
                                               ? (root.fxHeavy ? "transparent" : root.cAccent)
                                               : (leftChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        border.width: parent.active ? 0 : 1
                                        border.color: parent.active ? "transparent" : (leftChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.5))
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    Text {
                                        id: leftChipLbl
                                        anchors.centerIn: parent
                                        text: root.tabNames[parent.tabIdx].toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: parent.active ? root.onAccent : (leftChipM.containsMouse ? root.cText : root.cSubtext)
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    MouseArea {
                                        id: leftChipM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectTab(parent.tabIdx);
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 22
                        color: root.cSecondary
                        opacity: 0.5
                    }

                    // ИКОНКА ПОИСКА (Nerd Font)
                    Text {
                        text: root.isCharmTab ? "\uf005" : "\uf002"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(16)
                        color: root.cAccent
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        focus: true
                        text: root.searchQuery
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(15)
                        color: root.cText
                        clip: true
                        onTextChanged: root.searchQuery = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: root.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(15)
                            color: root.cSubtext
                            visible: searchInput.text === ""
                        }

                        Keys.onPressed: {
                            if (event.key === Qt.Key_Escape) {
                                root.triggerHotkeyFlash("esc close");
                                if (root.searchQuery !== "") {
                                    root.searchQuery = "";
                                    root.triggerKeyPulse(true);
                                } else {
                                    Qt.quit();
                                }
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                root.triggerHotkeyFlash("alt+v view");
                                if (!root.isCharmTab) root.cycleAppViewMode();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.triggerHotkeyFlash(root.isCharmTab ? "↵ copy" : "↵ launch");
                                if (root.isCharmTab) {
                                    if (root.curCharm) root.copyCharm(root.curCharm);
                                } else {
                                    if (root.curApp) root.launchApp(root.curApp);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                root.triggerHotkeyFlash("tab section");
                                root.selectTab((root.activeTab + 1) % root.tabNames.length);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab) {
                                root.triggerHotkeyFlash("tab section");
                                root.selectTab((root.activeTab + root.tabNames.length - 1) % root.tabNames.length);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.triggerHotkeyFlash(root.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                if (root.isCharmTab) root.moveCharmSelection(-root.charmCols);
                                else if (root.appViewMode === "cards") root.moveAppSelection(-4);
                                else root.moveAppSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                root.triggerHotkeyFlash(root.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                if (root.isCharmTab) root.moveCharmSelection(root.charmCols);
                                else if (root.appViewMode === "cards") root.moveAppSelection(4);
                                else root.moveAppSelection(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Left) {
                                if (root.isCharmTab) {
                                    root.triggerHotkeyFlash("←↑↓→ select");
                                    root.moveCharmSelection(-1);
                                    event.accepted = true;
                                } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                    root.triggerHotkeyFlash("↑↓ select");
                                    root.moveAppSelection(-1);
                                    event.accepted = true;
                                }
                            } else if (event.key === Qt.Key_Right) {
                                if (root.isCharmTab) {
                                    root.triggerHotkeyFlash("←↑↓→ select");
                                    root.moveCharmSelection(1);
                                    event.accepted = true;
                                } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                    root.triggerHotkeyFlash("↑↓ select");
                                    root.moveAppSelection(1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    // ПРАВЫЕ ВКЛАДКИ (KAOMOJI, EMOJI, SYMBOLS) + SPRING CUT-IN PILL
                    Item {
                        id: rightTabGroup
                        Layout.preferredWidth: rightTabRow.implicitWidth
                        Layout.preferredHeight: 30

                        Rectangle {
                            id: rightSlidingPill
                            readonly property Item targetItem: rightTabRepeater.count > 0 ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, root.activeTab - 2))) : null
                            visible: root.isCharmTab && targetItem !== null
                            x: targetItem ? Math.round(targetItem.x) : 0
                            y: 0
                            width: targetItem ? Math.round(targetItem.width) : 0
                            height: 30
                            radius: root.r(15)
                            color: root.cAccent

                            Behavior on x {
                                enabled: root.fxHeavy && root.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                            Behavior on width {
                                enabled: root.fxHeavy && root.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                        }

                        Row {
                            id: rightTabRow
                            spacing: 4
                            Repeater {
                                id: rightTabRepeater
                                model: root.rightTabs
                                Item {
                                    required property int modelData
                                    readonly property int tabIdx: modelData
                                    readonly property bool active: root.activeTab === tabIdx
                                    width: Math.round(rightChipLbl.implicitWidth + 18)
                                    height: 30
                                    scale: rightChipM.pressed ? 0.94 : ((root.hoverFx && rightChipM.containsMouse && !active) ? 1.04 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: rightChipM.pressed ? 60 : root.dur(140)
                                            easing.type: rightChipM.pressed ? Easing.OutQuad : root.easeEmph
                                            easing.overshoot: root.overshoot
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.r(15)
                                        color: parent.active
                                               ? (root.fxHeavy ? "transparent" : root.cAccent)
                                               : (rightChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        border.width: parent.active ? 0 : 1
                                        border.color: parent.active ? "transparent" : (rightChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.5))
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    Text {
                                        id: rightChipLbl
                                        anchors.centerIn: parent
                                        text: root.tabNames[parent.tabIdx].toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: parent.active ? root.onAccent : (rightChipM.containsMouse ? root.cText : root.cSubtext)
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    MouseArea {
                                        id: rightChipM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectTab(parent.tabIdx);
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 6. SEARCH BAR LASER & BEAT-PULSE UNDERLINE
                Item {
                    id: horizonBar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: root.cBorder
                        opacity: 0.65
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 2
                        width: Math.round(searchInput.activeFocus ? parent.width : parent.width * 0.16)
                        color: root.cAccent
                        Behavior on width { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutExpo } }
                        Behavior on color { ColorAnimation { duration: root.dur(160) } }
                    }

                    Rectangle {
                        id: laserSweep
                        visible: root.fxHeavy && root.keyPulseProgress > 0.001 && root.keyPulseProgress < 0.999
                        height: 2
                        width: Math.round(parent.width * (root.keyPulseEscMode ? 0.36 : 0.22))
                        x: Math.round(-width + (parent.width + width) * root.keyPulseProgress)
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.35; color: root.cCyan }
                            GradientStop { position: 0.5; color: root.isDark ? "#ffffff" : root.cAccent }
                            GradientStop { position: 0.65; color: root.cMagenta }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: 1
                    color: root.cBorder
                    opacity: 0.45
                }
            }

            // =============================================================
            // ===  КОНТЕЙНЕР ПРИЛОЖЕНИЙ (APPS и CLI) С 3 РЕЖИМАМИ            ===
            // =============================================================
            ColumnLayout {
                anchors.top: topBar.bottom
                anchors.topMargin: 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, Math.round(1140 * root.winScale))
                spacing: 14
                visible: !root.isCharmTab
                z: 20

                Item {
                    id: appViewContainer
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    opacity: (root.tabKind === "none" && !root.fxHeavy) ? 1.0 : root.viewReveal
                    transform: [
                        Scale {
                            origin.x: appViewContainer.width / 2
                            origin.y: appViewContainer.height / 2
                            xScale: root.fxHeavy
                                    ? (1.0 + 0.03 * (1.0 - root.viewReveal))
                                    : (root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0)
                            yScale: root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0
                        },
                        Translate {
                            x: root.fxHeavy
                               ? Math.round((1.0 - root.viewReveal) * 34 * root.tabDir)
                               : (root.tabKind === "slideX" ? Math.round((1.0 - root.viewReveal) * 28 * root.tabDir) : 0)
                            y: (!root.fxHeavy && root.tabKind === "slideUp") ? Math.round((1.0 - root.viewReveal) * 16) : 0
                        }
                    ]

                    Loader {
                        id: listLoader
                        anchors.fill: parent
                        active: !root.isCharmTab && root.appViewMode === "list"
                        sourceComponent: listModeComp
                    }

                    Loader {
                        id: cardsLoader
                        anchors.fill: parent
                        active: !root.isCharmTab && root.appViewMode === "cards"
                        sourceComponent: cardsModeComp
                    }

                    Loader {
                        id: flowLoader
                        anchors.fill: parent
                        active: !root.isCharmTab && root.appViewMode === "flow"
                        sourceComponent: flowModeComp
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredApps.length === 0
                        text: root.allApps.length === 0 ? "Scanning .desktop entries..." : "No matches"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(14)
                        color: root.cSubtext
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    opacity: 1.0 - root.launchOverdrive * 0.9

                    Row {
                        spacing: 20
                        Repeater {
                            model: ["↑↓ select", "↵ launch", "tab section", "alt+v view", "esc close"]
                            Text {
                                required property string modelData
                                readonly property bool lit: root.lastHotkey === modelData
                                text: modelData
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: lit
                                color: lit ? root.cAccent : root.cSubtext
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 4
                        Repeater {
                            model: ["list", "cards", "flow"]
                            Rectangle {
                                required property string modelData
                                readonly property bool active: root.appViewMode === modelData
                                width: Math.round(modeLbl.implicitWidth + 16)
                                height: 24
                                radius: root.r(12)
                                color: active ? root.cAccent : (modeM.containsMouse ? root.glass(root.cText, 0.10) : Qt.alpha(root.cBgCard, root.glassCardAlpha))
                                border.width: active ? 0 : 1
                                border.color: modeM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                                scale: modeM.pressed ? 0.94 : ((root.hoverFx && modeM.containsMouse && !active) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: modeM.pressed ? 60 : root.dur(140)
                                        easing.type: modeM.pressed ? Easing.OutQuad : root.easeEmph
                                        easing.overshoot: root.overshoot
                                    }
                                }

                                Text {
                                    id: modeLbl
                                    anchors.centerIn: parent
                                    text: parent.modelData.toUpperCase()
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                    color: parent.active ? root.onAccent : root.cSubtext
                                }

                                MouseArea {
                                    id: modeM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.setAppViewMode(parent.modelData);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.leftMargin: 16
                        visible: root.filteredApps.length > 0
                        text: root.pad2(root.appSel + 1) + " / " + root.pad2(root.filteredApps.length)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(11)
                        color: root.cSubtext
                    }
                }
            }

            // =============================================================
            // ===  РЕЖИМ ДЛЯ KAOMOJI / EMOJI / SYMBOLS (ленивый Loader)   ===
            // =============================================================
            Loader {
                id: charmLoader
                anchors.top: topBar.bottom
                anchors.topMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, Math.round(1140 * root.winScale))
                active: root.isCharmTab
                visible: root.isCharmTab
                z: 20
                sourceComponent: charmModeComp
            }
        }
    }

    // =====================================================================
    // ===  ЛЕНИВЫЕ КОМПОНЕНТЫ ПРЕДСТАВЛЕНИЙ  ==============================
    // =====================================================================
    Component {
        id: listModeComp
        Rectangle {
            property alias listRef: centeredList
            radius: root.r(26)
            color: Qt.alpha(root.cBgCard, root.glassCardAlpha * (1.0 - root.launchOverdrive * 0.7))
            border.width: 1
            border.color: Qt.alpha(root.cBorder, 0.85 * (1.0 - root.launchOverdrive * 0.7))
            clip: true

            PathView {
                id: centeredList
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                clip: true
                visible: root.filteredApps.length > 0
                model: root.filteredApps
                currentIndex: root.appSel
                onCurrentIndexChanged: {
                    if (root.appViewMode === "list" && currentIndex >= 0 && root.appSel !== currentIndex) {
                        root.appSel = currentIndex;
                    }
                }

                readonly property real rowPitch: Math.round(64 * root.densK)
                readonly property int targetSlots: Math.max(5, Math.ceil((height + rowPitch) / rowPitch) + 1)
                readonly property int visibleSlots: Math.min(Math.max(1, root.filteredApps.length), targetSlots)
                readonly property real halfSpan: (visibleSlots * rowPitch) / 2.0

                pathItemCount: visibleSlots
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                highlightMoveDuration: root.dur(240)
                dragMargin: 120

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real accum: 0
                    onWheel: function(event) {
                        root.addScrollMomentum(event.angleDelta.y);
                        accum += event.angleDelta.y;
                        while (accum >= 90) {
                            centeredList.decrementCurrentIndex();
                            accum -= 90;
                        }
                        while (accum <= -90) {
                            centeredList.incrementCurrentIndex();
                            accum += 90;
                        }
                        event.accepted = true;
                    }
                }

                path: Path {
                    startX: centeredList.width / 2
                    startY: centeredList.height / 2 - centeredList.halfSpan

                    PathAttribute { name: "rowScale"; value: 0.94 }
                    PathAttribute { name: "rowOpacity"; value: 0.34 }
                    PathAttribute { name: "rowZ"; value: 1 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2
                    }

                    PathAttribute { name: "rowScale"; value: 1.0 }
                    PathAttribute { name: "rowOpacity"; value: 1.0 }
                    PathAttribute { name: "rowZ"; value: 100 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2 + centeredList.halfSpan
                    }

                    PathAttribute { name: "rowScale"; value: 0.94 }
                    PathAttribute { name: "rowOpacity"; value: 0.34 }
                    PathAttribute { name: "rowZ"; value: 1 }
                }

                delegate: Item {
                    id: centerRow
                    required property var modelData
                    required property int index

                    readonly property bool isSel: PathView.isCurrentItem
                    readonly property real vScale: PathView.rowScale !== undefined ? PathView.rowScale : 1.0
                    readonly property real vOpacity: PathView.rowOpacity !== undefined ? PathView.rowOpacity : 1.0
                    readonly property real vZ: PathView.rowZ !== undefined ? PathView.rowZ : 1.0
                    readonly property real cascadeShift: root.fxHeavy ? Math.round((1.0 - root.modeCascadeProgress) * (14 + Math.min(index, 12) * 8)) : 0

                    width: centeredList.width
                    height: Math.round(60 * root.densK)
                    scale: vScale
                    opacity: vOpacity * (isSel ? 1.0 : (1.0 - root.launchOverdrive * 0.92))
                    z: vZ

                    transform: [
                        Translate { x: centerRow.cascadeShift },
                        Rotation {
                            origin.x: centerRow.width / 2
                            origin.y: centerRow.height / 2
                            axis { x: 0; y: 0; z: 1 }
                            angle: root.fxHeavy ? (root.scrollTilt * 0.45) : 0
                        }
                    ]

                    Item {
                        id: listRowInner
                        anchors.fill: parent
                        scale: centerRow.isSel ? (1.025 + root.launchOverdrive * 0.095) : 1.0
                        Behavior on scale {
                            enabled: root.fxHeavy
                            NumberAnimation { duration: root.dur(180); easing.type: Easing.OutExpo }
                        }

                        // 4. Chromatic Aberration RGB Split на выделенной строке
                        Loader {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            active: root.fxHeavy && centerRow.isSel
                            sourceComponent: chromaticComp
                            onLoaded: {
                                item.cornerRadius = root.r(18);
                                item.borderWidth = 1.5;
                            }
                        }

                        // 9. LIST Mode Impact Rail
                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            radius: root.r(18)
                            color: centerRow.isSel ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                                                   : (cRowMouse.containsMouse ? root.glass(root.cText, 0.05) : "transparent")
                            border.width: centerRow.isSel ? 2 : 0
                            border.color: centerRow.isSel ? root.cAccent : "transparent"
                            Behavior on color { ColorAnimation { duration: root.dur(120) } }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: Math.max(0, root.r(18) - 3)
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.alpha(root.isDark ? "#ffffff" : "#000000", 0.20)
                                visible: centerRow.isSel && root.fxHeavy
                            }

                            // 3. Impact Frame Micro-Strobe (60ms)
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: root.isDark ? "#ffffff" : "#000000"
                                opacity: root.impactFlash
                                visible: root.fxHeavy && centerRow.isSel && root.impactFlash > 0.001
                            }

                            // 2. Угловые засечки видоискателя (6x6 px)
                            Loader {
                                anchors.fill: parent
                                active: root.fxHeavy && centerRow.isSel
                                sourceComponent: viewfinderComp
                                onLoaded: {
                                    item.baseInset = 5;
                                    item.isFocused = true;
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 28
                            anchors.rightMargin: 28
                            anchors.bottom: parent.bottom
                            height: 1
                            color: root.cBorder
                            opacity: centerRow.isSel ? 0.0 : 0.35
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 28
                            anchors.rightMargin: 28
                            spacing: 14

                            Text {
                                Layout.preferredWidth: 28
                                text: root.pad2(centerRow.index + 1)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: centerRow.isSel
                                color: centerRow.isSel ? root.cAccent : root.cSubtext
                            }

                            Item {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                scale: (root.fxHeavy && centerRow.isSel) ? 1.07 : 1.0
                                transform: Translate {
                                    y: (root.fxHeavy && centerRow.isSel) ? -2 : 0
                                    Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                                Image {
                                    id: cRowIcon
                                    anchors.fill: parent
                                    source: {
                                        const ic = centerRow.modelData.icon;
                                        if (!ic) return "";
                                        if (ic.startsWith("/")) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                    sourceSize: Qt.size(36, 36)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: cRowIcon.status !== Image.Ready
                                    text: centerRow.modelData.terminal ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(21)
                                    color: centerRow.isSel ? root.cAccent : root.cSecondary
                                }
                            }

                            Text {
                                text: centerRow.modelData.name
                                font.family: root.fontUi
                                font.pixelSize: root.fs(centerRow.isSel ? 15 : 14)
                                font.bold: centerRow.isSel
                                color: centerRow.isSel ? root.cText : root.cSubtext
                                elide: Text.ElideRight
                                Layout.maximumWidth: 360
                            }

                            Text {
                                Layout.fillWidth: true
                                text: centerRow.modelData.comment !== "" ? ("— " + centerRow.modelData.comment) : ""
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                                color: root.cSubtext
                                elide: Text.ElideRight
                            }

                            Item {
                                Layout.preferredWidth: Math.min(280, execRowTxt.implicitWidth + 12)
                                Layout.preferredHeight: 22
                                clip: true

                                Text {
                                    id: execRowTxt
                                    x: Math.round((root.fxHeavy && !centerRow.isSel) ? 10 : 0)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    text: "$ " + centerRow.modelData.exec
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: centerRow.isSel ? root.cAccent : root.cSubtext
                                    elide: Text.ElideRight
                                    Behavior on x { NumberAnimation { duration: root.dur(180); easing.type: Easing.OutExpo } }
                                }
                            }

                            Rectangle {
                                width: Math.round(rowBadge.implicitWidth + 14)
                                height: 22
                                radius: root.r(11)
                                color: centerRow.isSel ? Qt.alpha(root.cBgBase, 0.4) : "transparent"
                                border.width: centerRow.isSel ? 1 : 0
                                border.color: Qt.alpha(root.cAccent, 0.45)

                                Text {
                                    id: rowBadge
                                    anchors.centerIn: parent
                                    text: centerRow.modelData.terminal ? "CLI" : "GUI"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: centerRow.isSel ? root.cAccent : root.cSubtext
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (centerRow.isSel) {
                                root.launchApp(centerRow.modelData);
                            } else {
                                centeredList.currentIndex = centerRow.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: cardsModeComp
        RowLayout {
            property alias gridRef: appGrid
            spacing: 20

            GridView {
                id: appGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cacheBuffer: 240
                cellWidth: Math.max(1, Math.floor(width / 4))
                cellHeight: Math.round(108 * root.densK)
                model: root.filteredApps
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(event) {
                        root.addScrollMomentum(event.angleDelta.y);
                        event.accepted = false;
                    }
                }

                delegate: Item {
                    id: appCardCell
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === root.appSel
                    readonly property real cascadeVal: root.fxHeavy
                                                     ? Math.max(0.0, Math.min(1.0, (root.modeCascadeProgress * 1.35) - Math.min(index, 12) * 0.028))
                                                     : 1.0

                    width: appGrid.cellWidth
                    height: appGrid.cellHeight
                    opacity: cascadeVal * (isSel ? 1.0 : (1.0 - root.launchOverdrive * 0.92))
                    z: isSel ? 50 : 1

                    transform: Rotation {
                        origin.x: appCardCell.width / 2
                        origin.y: appCardCell.height / 2
                        axis { x: 0; y: 0; z: 1 }
                        angle: root.fxHeavy ? root.scrollTilt : 0
                    }

                    // 4. Chromatic Aberration RGB Split на выбранной плитке
                    Loader {
                        anchors.fill: parent
                        anchors.margins: 5
                        active: root.fxHeavy && appCardCell.isSel
                        sourceComponent: chromaticComp
                        onLoaded: {
                            item.cornerRadius = root.r(22);
                            item.borderWidth = 1.5;
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: root.r(22)
                        color: appCardCell.isSel ? Qt.alpha(root.cBgElevated, root.glassSelAlpha) : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                        border.width: appCardCell.isSel ? 2 : 1
                        border.color: appCardCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                        scale: (cardCellM.pressed ? 0.94 : (appCardCell.isSel ? (1.03 + root.launchOverdrive * 0.09) : ((root.hoverFx && cardCellM.containsMouse) ? 1.02 : 1.0))) * (0.92 + 0.08 * appCardCell.cascadeVal)

                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale {
                            NumberAnimation {
                                duration: cardCellM.pressed ? 60 : root.dur(160)
                                easing.type: cardCellM.pressed ? Easing.OutQuad : root.easeEmph
                                easing.overshoot: root.overshoot
                            }
                        }

                        // 3. Impact Frame Micro-Strobe (60ms)
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: root.isDark ? "#ffffff" : "#000000"
                            opacity: root.impactFlash
                            visible: root.fxHeavy && appCardCell.isSel && root.impactFlash > 0.001
                        }

                        // 2. 4 угловые засечки видоискателя (6x6 px)
                        Loader {
                            anchors.fill: parent
                            active: root.fxHeavy && appCardCell.isSel
                            sourceComponent: viewfinderComp
                            onLoaded: {
                                item.baseInset = 6;
                                item.isFocused = true;
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            // 3. Магнитный микро-подъём иконки (y: -2, scale: 1.07, 140ms OutBack)
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 42
                                scale: (root.fxHeavy && appCardCell.isSel) ? 1.07 : 1.0
                                transform: Translate {
                                    y: (root.fxHeavy && appCardCell.isSel) ? -2 : 0
                                    Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                                Image {
                                    id: gridIcon
                                    anchors.fill: parent
                                    source: {
                                        const ic = appCardCell.modelData.icon;
                                        if (!ic) return "";
                                        if (ic.startsWith("/")) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: gridIcon.status !== Image.Ready
                                    text: appCardCell.modelData.terminal ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(26)
                                    color: appCardCell.isSel ? root.cAccent : root.cSecondary
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: appCardCell.modelData.name
                                font.family: root.fontUi
                                font.pixelSize: root.fs(11)
                                font.bold: appCardCell.isSel
                                color: appCardCell.isSel ? root.cAccent : root.cText
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: cardCellM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.appSel = index
                            onClicked: {
                                if (appCardCell.isSel) root.launchApp(appCardCell.modelData);
                                else root.appSel = index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // =============================================================
            // ===  10. STORYBOARD KEYFRAME INSPECTOR (KEYFRAME // XX)     ===
            // =============================================================
            Rectangle {
                id: storyboardInspector
                Layout.preferredWidth: 320
                Layout.fillHeight: true
                radius: root.r(28)
                color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                border.width: 1
                border.color: Qt.alpha(root.cBorder, 0.85)
                opacity: 1.0 - root.launchOverdrive * 0.9

                // 3. Impact Frame Micro-Strobe в правом инспекторе
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.isDark ? "#ffffff" : "#000000"
                    opacity: root.impactFlash * 0.85
                    visible: root.fxHeavy && root.impactFlash > 0.001
                }

                // 2. Угловые засечки видоискателя правого инспектора
                Loader {
                    anchors.fill: parent
                    active: root.fxHeavy
                    sourceComponent: viewfinderComp
                    onLoaded: {
                        item.baseInset = 9;
                        item.isFocused = Qt.binding(() => root.curApp !== null);
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 14
                    visible: root.curApp !== null

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // 4. Пульсирующий индикатор кадра ● REC // FRM 007 / 049
                        Rectangle {
                            id: recDot
                            width: 6
                            height: 6
                            radius: 3
                            color: root.cMagenta
                            visible: root.fxHeavy
                            SequentialAnimation on opacity {
                                running: root.fxHeavy && recDot.visible
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.25; duration: 520; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 0.25; to: 1.0; duration: 520; easing.type: Easing.InOutSine }
                            }
                        }

                        Text {
                            text: "KEYFRAME // " + root.pad2(root.appSel + 1) + "  FRM " + root.pad3(root.appSel + 1) + "/" + root.pad3(root.filteredApps.length)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(10)
                            font.bold: true
                            color: root.cSubtext
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: Math.round(appTypeTxt.implicitWidth + 16)
                            height: 24
                            radius: root.r(12)
                            color: Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.7)

                            Text {
                                id: appTypeTxt
                                anchors.centerIn: parent
                                text: (root.curApp && root.curApp.terminal) ? "TERMINAL" : "GUI APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: (root.curApp && root.curApp.terminal) ? root.cSecondary : root.cAccent
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // 96x96 Hero Icon + Вращающееся сегментированное кинетическое кольцо + RGB Split
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 132
                        Layout.preferredHeight: 132

                        Canvas {
                            id: kineticRingCanvas
                            anchors.fill: parent
                            visible: root.fxHeavy

                            property real ambientAngle: 0
                            property real impulseAngle: 0

                            NumberAnimation on ambientAngle {
                                running: root.fxHeavy && kineticRingCanvas.visible
                                from: 0
                                to: 360
                                duration: 9000
                                loops: Animation.Infinite
                            }

                            NumberAnimation {
                                id: ringImpulseAnim
                                target: kineticRingCanvas
                                property: "impulseAngle"
                                duration: root.dur(260)
                                easing.type: Easing.OutExpo
                            }

                            Connections {
                                target: root
                                function onKeyframeImpulseTickChanged() {
                                    if (!root.fxHeavy) return;
                                    ringImpulseAnim.stop();
                                    ringImpulseAnim.from = kineticRingCanvas.impulseAngle;
                                    ringImpulseAnim.to = kineticRingCanvas.impulseAngle + 120 * root.navDir;
                                    ringImpulseAnim.restart();
                                }
                            }

                            onAmbientAngleChanged: requestPaint()
                            onImpulseAngleChanged: requestPaint()
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                if (width <= 0 || height <= 0) return;
                                ctx.clearRect(0, 0, width, height);

                                const cx = width / 2;
                                const cy = height / 2;
                                const rad = Math.min(cx, cy) - 4;
                                const totalDeg = ambientAngle + impulseAngle;
                                const totalRad = (totalDeg * Math.PI) / 180.0;

                                const ac = root.cAccent;
                                ctx.lineWidth = 1.6;
                                ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.55).toString();

                                const segments = 4;
                                const span = (Math.PI * 2.0) / segments;
                                for (let s = 0; s < segments; s++) {
                                    const a0 = totalRad + s * span + 0.14;
                                    const a1 = totalRad + (s + 1) * span - 0.14;
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, rad, a0, a1);
                                    ctx.stroke();
                                }

                                ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.28).toString();
                                ctx.lineWidth = 1.0;
                                ctx.beginPath();
                                ctx.arc(cx, cy, rad - 6, -totalRad * 0.5, -totalRad * 0.5 + Math.PI * 1.35);
                                ctx.stroke();
                            }
                        }

                        // Chromatic Split кольца вокруг hero-иконки
                        Loader {
                            anchors.centerIn: parent
                            width: 106
                            height: 106
                            active: root.fxHeavy && root.curApp !== null
                            sourceComponent: chromaticComp
                            onLoaded: {
                                item.cornerRadius = 53;
                                item.borderWidth = 1.5;
                            }
                        }

                        Item {
                            anchors.centerIn: parent
                            width: 96
                            height: 96

                            Image {
                                id: heroAppIcon
                                anchors.fill: parent
                                asynchronous: true
                                source: {
                                    const ic = (root.curApp && root.curApp.icon) ? root.curApp.icon : "";
                                    if (!ic) return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return "image://icon/" + ic;
                                }
                                sourceSize: Qt.size(96, 96)
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: heroAppIcon.status !== Image.Ready
                                text: (root.curApp && root.curApp.terminal) ? "\uf120" : "\uf135"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(64)
                                color: root.cAccent
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.curApp ? root.curApp.name : ""
                        font.family: root.fontUi
                        font.pixelSize: root.fs(18)
                        font.bold: true
                        color: root.cText
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: (root.curApp && root.curApp.comment) ? root.curApp.comment : "No description provided"
                        font.family: root.fontUi
                        font.pixelSize: root.fs(12)
                        color: root.cSubtext
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    Item { Layout.fillHeight: true }

                    // 6. Бегущая строка (Marquee) для длинных $ exec
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: root.r(14)
                        color: Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                        border.width: 1
                        border.color: Qt.alpha(root.cBorder, 0.7)

                        Item {
                            id: execMarqueeBox
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            clip: true

                            property real scrollX: 0.0
                            readonly property real overflowPx: Math.max(0, execMarqueeTxt.implicitWidth - width)
                            readonly property string fullCmd: "$ " + (root.curApp ? root.curApp.exec : "")

                            onFullCmdChanged: restartMq()
                            onWidthChanged: restartMq()

                            function restartMq() {
                                execMqAnim.stop();
                                scrollX = 0.0;
                                if (root.curApp !== null && root.fxHeavy && overflowPx > 2) {
                                    execMqAnim.restart();
                                }
                            }

                            SequentialAnimation {
                                id: execMqAnim
                                loops: Animation.Infinite
                                PauseAnimation { duration: 450 }
                                NumberAnimation {
                                    target: execMarqueeBox
                                    property: "scrollX"
                                    from: 0
                                    to: -execMarqueeBox.overflowPx
                                    duration: Math.max(700, Math.round(execMarqueeBox.overflowPx * 24))
                                    easing.type: Easing.InOutSine
                                }
                                PauseAnimation { duration: 550 }
                                NumberAnimation {
                                    target: execMarqueeBox
                                    property: "scrollX"
                                    to: 0
                                    duration: Math.max(500, Math.round(execMarqueeBox.overflowPx * 18))
                                    easing.type: Easing.InOutSine
                                }
                            }

                            Text {
                                id: execMarqueeTxt
                                x: execMarqueeBox.overflowPx > 2 ? Math.round(execMarqueeBox.scrollX) : 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: execMarqueeBox.fullCmd
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                color: root.cSubtext
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: flowModeComp
        PathView {
            id: coverFlow
            model: root.filteredApps
            currentIndex: root.appSel
            onCurrentIndexChanged: {
                if (root.appViewMode === "flow" && currentIndex >= 0 && root.appSel !== currentIndex) {
                    root.appSel = currentIndex;
                }
            }
            pathItemCount: 9
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: root.dur(240)
            dragMargin: 120

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real accum: 0
                onWheel: function(event) {
                    const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                ? event.angleDelta.x : event.angleDelta.y;
                    root.addScrollMomentum(delta);
                    accum += delta;
                    while (accum >= 100) {
                        coverFlow.decrementCurrentIndex();
                        accum -= 100;
                    }
                    while (accum <= -100) {
                        coverFlow.incrementCurrentIndex();
                        accum += 100;
                    }
                    event.accepted = true;
                }
            }

            path: Path {
                startX: -40
                startY: coverFlow.height / 2

                PathAttribute { name: "itemScale"; value: 0.58 }
                PathAttribute { name: "itemAngle"; value: 54 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 1 }

                PathLine {
                    x: coverFlow.width / 2
                    y: coverFlow.height / 2
                }

                PathAttribute { name: "itemScale"; value: 1.0 }
                PathAttribute { name: "itemAngle"; value: 0 }
                PathAttribute { name: "itemOpacity"; value: 1.0 }
                PathAttribute { name: "itemZ"; value: 100 }

                PathLine {
                    x: coverFlow.width + 40
                    y: coverFlow.height / 2
                }

                PathAttribute { name: "itemScale"; value: 0.58 }
                PathAttribute { name: "itemAngle"; value: -54 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 1 }
            }

            delegate: Item {
                id: flowCardWrap
                required property var modelData
                required property int index

                readonly property bool isCenter: PathView.isCurrentItem
                readonly property real vScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                readonly property real vAngle: PathView.itemAngle !== undefined ? PathView.itemAngle : 0.0
                readonly property real vOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                readonly property real vZ: PathView.itemZ !== undefined ? PathView.itemZ : 1.0

                property real centerThrust: isCenter ? (1.08 + root.launchOverdrive * 0.08) : 1.0

                width: 240
                height: 296
                scale: vScale * centerThrust * (0.94 + 0.06 * root.modeCascadeProgress)
                opacity: vOpacity * (isCenter ? 1.0 : (1.0 - root.launchOverdrive * 0.92))
                z: vZ

                Behavior on centerThrust {
                    enabled: root.fxHeavy
                    NumberAnimation { duration: root.dur(220); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                }

                transform: Rotation {
                    origin.x: flowCardWrap.width / 2
                    origin.y: flowCardWrap.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: flowCardWrap.vAngle + (root.fxHeavy ? root.scrollTilt * 2.2 : 0)
                }

                // 4. Chromatic Aberration RGB Split на центральной 3D-карточке
                Loader {
                    anchors.fill: parent
                    active: root.fxHeavy && flowCardWrap.isCenter
                    sourceComponent: chromaticComp
                    onLoaded: {
                        item.cornerRadius = root.r(30);
                        item.borderWidth = 2;
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(30)
                    color: flowCardWrap.isCenter ? Qt.alpha(root.cBgElevated, root.glassSelAlpha) : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: flowCardWrap.isCenter ? 2 : 1
                    border.color: flowCardWrap.isCenter ? root.cAccent : Qt.alpha(root.cBorder, 0.85)

                    // 3. Impact Frame Micro-Strobe (60ms)
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: root.isDark ? "#ffffff" : "#000000"
                        opacity: root.impactFlash
                        visible: root.fxHeavy && flowCardWrap.isCenter && root.impactFlash > 0.001
                    }

                    // 2. Угловые засечки видоискателя
                    Loader {
                        anchors.fill: parent
                        active: root.fxHeavy && flowCardWrap.isCenter
                        sourceComponent: viewfinderComp
                        onLoaded: {
                            item.baseInset = 8;
                            item.isFocused = true;
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: Math.round(flowBadge.implicitWidth + 16)
                            height: 22
                            radius: root.r(11)
                            color: Qt.alpha(root.cBgBase, 0.35)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.7)

                            Text {
                                id: flowBadge
                                anchors.centerIn: parent
                                text: flowCardWrap.modelData.terminal ? "TERMINAL" : "GUI APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: flowCardWrap.isCenter ? root.cAccent : root.cSubtext
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 96
                            Layout.preferredHeight: 96
                            scale: (root.fxHeavy && flowCardWrap.isCenter) ? 1.06 : 1.0
                            transform: Translate {
                                y: (root.fxHeavy && flowCardWrap.isCenter) ? -3 : 0
                                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                            }
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                            Image {
                                id: flowIcon
                                anchors.fill: parent
                                source: {
                                    const ic = flowCardWrap.modelData.icon;
                                    if (!ic) return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return "image://icon/" + ic;
                                }
                                sourceSize: Qt.size(96, 96)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: flowIcon.status !== Image.Ready
                                text: flowCardWrap.modelData.terminal ? "\uf120" : "\uf135"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(64)
                                color: flowCardWrap.isCenter ? root.cAccent : root.cSecondary
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: flowCardWrap.modelData.name
                            font.family: root.fontUi
                            font.pixelSize: root.fs(15)
                            font.bold: flowCardWrap.isCenter
                            color: flowCardWrap.isCenter ? root.cText : root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (flowCardWrap.isCenter) {
                                root.launchApp(flowCardWrap.modelData);
                            } else {
                                coverFlow.currentIndex = flowCardWrap.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: charmModeComp
        ColumnLayout {
            id: charmViewContainer
            property alias gridRef: cGrid
            spacing: 18
            opacity: (root.tabKind === "none" && !root.fxHeavy) ? 1.0 : root.viewReveal
            transform: [
                Scale {
                    origin.x: charmViewContainer.width / 2
                    origin.y: charmViewContainer.height / 2
                    xScale: root.fxHeavy
                            ? (1.0 + 0.03 * (1.0 - root.viewReveal))
                            : (root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0)
                    yScale: root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0
                },
                Translate {
                    x: root.fxHeavy
                       ? Math.round((1.0 - root.viewReveal) * 34 * root.tabDir)
                       : (root.tabKind === "slideX" ? Math.round((1.0 - root.viewReveal) * 28 * root.tabDir) : 0)
                    y: (!root.fxHeavy && root.tabKind === "slideUp") ? Math.round((1.0 - root.viewReveal) * 16) : 0
                }
            ]

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 20

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridView {
                        id: cGrid
                        readonly property int cIdx: Math.max(0, root.activeTab - 2)
                        readonly property int cCols: cIdx === 0 ? 2 : 8
                        anchors.fill: parent
                        clip: true
                        cacheBuffer: 240
                        cellWidth: Math.max(1, Math.floor(width / cCols))
                        cellHeight: cIdx === 0 ? 64 : cellWidth
                        model: root.filteredCharms
                        boundsBehavior: Flickable.StopAtBounds

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: function(event) {
                                root.addScrollMomentum(event.angleDelta.y);
                                event.accepted = false;
                            }
                        }

                        delegate: Item {
                            id: cCell
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.charmSel

                            width: cGrid.cellWidth
                            height: cGrid.cellHeight
                            z: isSel ? 40 : 1

                            // 4. Chromatic Aberration RGB Split в CHARMS
                            Loader {
                                anchors.fill: parent
                                anchors.margins: 4
                                active: root.fxHeavy && cCell.isSel
                                sourceComponent: chromaticComp
                                onLoaded: {
                                    item.cornerRadius = Qt.binding(() => cGrid.cIdx === 0 ? root.r(20) : Math.min(width, height) / 2);
                                    item.borderWidth = 1.5;
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: cGrid.cIdx === 0 ? root.r(20) : Math.min(width, height) / 2
                                color: cCell.isSel ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                                                   : (cCellM.containsMouse ? root.glass(root.cText, 0.08) : Qt.alpha(root.cBgCard, root.glassCardAlpha))
                                border.width: cCell.isSel ? 2 : 1
                                border.color: cCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                                scale: cCellM.pressed ? 0.94 : ((root.hoverFx && cCellM.containsMouse && !cCell.isSel) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(120) } }
                                Behavior on border.color { ColorAnimation { duration: root.dur(120) } }
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: cCellM.pressed ? 60 : root.dur(140)
                                        easing.type: cCellM.pressed ? Easing.OutQuad : root.easeEmph
                                        easing.overshoot: root.overshoot
                                    }
                                }

                                // 3. Impact Frame Micro-Strobe (60ms)
                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: root.isDark ? "#ffffff" : "#000000"
                                    opacity: root.impactFlash
                                    visible: root.fxHeavy && cCell.isSel && root.impactFlash > 0.001
                                }

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    text: cCell.modelData[0]
                                    textFormat: Text.PlainText
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    fontSizeMode: (cGrid.cIdx === 0 || cCell.modelData[0].indexOf("\u200d") !== -1)
                                                  ? Text.Fit : Text.FixedSize
                                    minimumPixelSize: 8
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: cGrid.cIdx === 0 ? root.fs(17) : root.fs(26)
                                    color: cCell.isSel ? root.cAccent : root.cText
                                }

                                MouseArea {
                                    id: cCellM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.charmSel = index
                                    onClicked: {
                                        if (cCell.isSel) root.copyCharm(cCell.modelData);
                                        else root.charmSel = index;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredCharms.length === 0
                        text: "No matches"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(14)
                        color: root.cSubtext
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 320
                    Layout.fillHeight: true
                    radius: root.r(28)
                    color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: 1
                    border.color: Qt.alpha(root.cBorder, 0.85)

                    // 3. Impact Frame Micro-Strobe в правом инспекторе Charms
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: root.isDark ? "#ffffff" : "#000000"
                        opacity: root.impactFlash * 0.85
                        visible: root.fxHeavy && root.impactFlash > 0.001
                    }

                    // 2. Угловые засечки видоискателя
                    Loader {
                        anchors.fill: parent
                        active: root.fxHeavy
                        sourceComponent: viewfinderComp
                        onLoaded: {
                            item.baseInset = 9;
                            item.isFocused = Qt.binding(() => root.curCharm !== null);
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 24
                        spacing: 14
                        visible: root.curCharm !== null

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                id: charmRecDot
                                width: 6
                                height: 6
                                radius: 3
                                color: root.cMagenta
                                visible: root.fxHeavy
                                SequentialAnimation on opacity {
                                    running: root.fxHeavy && charmRecDot.visible
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 1.0; to: 0.25; duration: 520; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.25; to: 1.0; duration: 520; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                text: "FRM " + root.pad3(root.charmSel + 1) + " / " + root.pad3(root.filteredCharms.length)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: root.cSubtext
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                width: Math.round(charmBadge.implicitWidth + 16)
                                height: 24
                                radius: root.r(12)
                                color: Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                                border.width: 1
                                border.color: Qt.alpha(root.cBorder, 0.7)

                                Text {
                                    id: charmBadge
                                    anchors.centerIn: parent
                                    text: root.tabNames[root.activeTab].toUpperCase()
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: root.cAccent
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // 13. Charms Copy Shockwave
                            Rectangle {
                                anchors.centerIn: parent
                                visible: root.fxHeavy && root.charmShockwave > 0.001
                                width: Math.round(36 + root.charmShockwave * 190)
                                height: width
                                radius: width / 2
                                color: "transparent"
                                border.width: Math.max(1.5, (1.0 - root.charmShockwave) * 4.0)
                                border.color: Qt.alpha(root.cCyan, (1.0 - root.charmShockwave) * 0.9)
                            }

                            Text {
                                anchors.fill: parent
                                anchors.margins: 8
                                text: root.curCharm ? root.curCharm[0] : ""
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 12
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 110
                                color: root.cText
                                scale: 1.0 + root.charmShockwave * 0.14
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: (root.curCharm && root.curCharm[1] !== "") ? root.curCharm[1] : "Unicode symbol"
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            color: root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: root.r(14)
                            color: root.copyingCharm
                                   ? root.cAccent
                                   : (copyBtnM.containsMouse ? root.glass(root.cAccent, 0.22) : Qt.alpha(root.cBgElevated, root.glassSelAlpha))
                            border.width: 1
                            border.color: (root.copyingCharm || copyBtnM.containsMouse) ? root.cAccent : Qt.alpha(root.cBorder, 0.7)
                            scale: copyBtnM.pressed ? 0.94 : ((root.hoverFx && copyBtnM.containsMouse) ? 1.03 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(120) } }
                            Behavior on border.color { ColorAnimation { duration: root.dur(120) } }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: copyBtnM.pressed ? 60 : root.dur(140)
                                    easing.type: copyBtnM.pressed ? Easing.OutQuad : root.easeEmph
                                    easing.overshoot: root.overshoot
                                }
                            }

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: root.copyingCharm ? "COPIED // FRAME LOCKED" : "↵ wl-copy to clipboard"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: root.copyingCharm
                                color: root.copyingCharm ? root.onAccent : root.cAccent
                            }

                            MouseArea {
                                id: copyBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.curCharm) root.copyCharm(root.curCharm)
                            }
                        }
                    }
                }
            }

            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 24
                Repeater {
                    model: ["←↑↓→ select", "↵ copy", "tab section", "esc close"]
                    Text {
                        required property string modelData
                        readonly property bool lit: root.lastHotkey === modelData
                        text: modelData
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(11)
                        font.bold: lit
                        color: lit ? root.cAccent : root.cSubtext
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                }
            }
        }
    }
}