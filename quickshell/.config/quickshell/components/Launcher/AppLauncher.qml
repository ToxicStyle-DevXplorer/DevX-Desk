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
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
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
        if (sty.id === "system" && isDark) {
            return { bg: sysBgBase, surface: sysBgElevated, text: sysText, dim: sysSubtext };
        }
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }) : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" });
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: (sty.id === "system" && isDark && !dynamicColor) ? sysBgCard : pal.surface
    readonly property color cBgElevated: pal.surface
    readonly property color cSecondary: (sty.id === "system" && isDark && !dynamicColor) ? sysSecondary : cAccent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: (sty.id === "system" && isDark && !dynamicColor) ? sysBorder : Qt.alpha(pal.text, 0.16)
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

    // Предохранитель тяжёлых эффектов SHIBUYA CUT-IN // KINETIC DECK
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0

    readonly property real glassCardAlpha: solid ? 0.96 : Math.max(0.18, Math.min(0.95, 0.88 * (panelAlpha / 0.92)))
    readonly property real glassSelAlpha: solid ? 0.98 : Math.max(0.32, Math.min(0.98, 0.95 * (panelAlpha / 0.92)))

    // =====================================================================
    // ===  SHIBUYA CUT-IN // KINETIC DECK — РЕАКТИВНЫЕ КАНАЛЫ АНИМАЦИЙ   ===
    // =====================================================================
    property real slashProgress: 1.0
    property real iconPopScale: 1.0
    property real indexRollY: 0.0
    property real beatEnergy: 0.0
    property int beatSeed: 0
    property real keyPulseProgress: 0.0
    property bool keyPulseEscMode: false
    property real modeCascadeProgress: 1.0
    property string lastHotkey: ""

    property bool exiting: false
    property real exitProgress: 0.0

    NumberAnimation {
        id: slashShootAnim
        target: root
        property: "slashProgress"
        from: 0.0
        to: 1.0
        duration: 220
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: iconPopAnim
        target: root
        property: "iconPopScale"
        from: 0.80
        to: 1.0
        duration: 240
        easing.type: Easing.OutBack
        easing.overshoot: 2.05
    }

    NumberAnimation {
        id: indexRollAnim
        target: root
        property: "indexRollY"
        to: 0.0
        duration: 220
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: beatDecayAnim
        target: root
        property: "beatEnergy"
        from: 1.0
        to: 0.0
        duration: 260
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
        id: modeCascadeAnim
        target: root
        property: "modeCascadeProgress"
        from: 0.0
        to: 1.0
        duration: root.dur(240)
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: warpCutExitAnim
        NumberAnimation {
            target: root
            property: "exitProgress"
            from: 0.0
            to: 1.0
            duration: 130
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

    function triggerCutInSlash() {
        if (!fxHeavy) {
            slashProgress = 1.0;
            iconPopScale = 1.0;
            indexRollY = 0.0;
            return;
        }
        slashProgress = 0.0;
        slashShootAnim.restart();
        iconPopScale = 0.80;
        iconPopAnim.restart();
        indexRollY = 24 * navDir;
        indexRollAnim.restart();
    }

    function triggerBeatPulse() {
        if (!fxHeavy) {
            beatEnergy = 0.0;
            return;
        }
        beatSeed = (beatSeed + 1) % 16;
        beatEnergy = 1.0;
        beatDecayAnim.restart();
    }

    function triggerKeyPulse(isEsc) {
        triggerBeatPulse();
        if (!fxHeavy) return;
        keyPulseEscMode = !!isEsc;
        keyPulseProgress = 0.0;
        keyPulseAnim.restart();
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
    readonly property int charmCols: activeTab === 2 ? 2 : 6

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

    readonly property int activeCount: isCharmTab ? filteredCharms.length : filteredApps.length
    readonly property int activeIndex: isCharmTab ? charmSel : appSel

    onSearchQueryChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
        triggerKeyPulse(false);
        triggerCutInSlash();
    }

    onActiveTabChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
        triggerViewReveal();
        triggerCutInSlash();
        triggerBeatPulse();
    }

    onAppSelChanged: {
        if (isCharmTab || filteredApps.length === 0) return;
        triggerCutInSlash();
        triggerBeatPulse();
        if (appViewMode === "list" && listLoader.item && listLoader.item.listRef) {
            if (listLoader.item.listRef.currentIndex !== appSel) listLoader.item.listRef.currentIndex = appSel;
        } else if (appViewMode === "cards" && cardsLoader.item && cardsLoader.item.gridRef) {
            cardsLoader.item.gridRef.positionViewAtIndex(appSel, GridView.Contain);
        } else if (appViewMode === "flow" && flowLoader.item) {
            if (flowLoader.item.currentIndex !== appSel) flowLoader.item.currentIndex = appSel;
        }
    }

    onCharmSelChanged: {
        if (isCharmTab && filteredCharms.length > 0) {
            triggerCutInSlash();
            triggerBeatPulse();
            if (charmLoader.item && charmLoader.item.gridRef) {
                charmLoader.item.gridRef.positionViewAtIndex(charmSel, GridView.Contain);
            }
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        stateFile.reload();
        colorsFile.reload();
        scanAppsProc.running = true;
        Qt.callLater(() => {
            root.animShown = true;
            root.triggerCutInSlash();
            root.triggerBeatPulse();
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
            triggerBeatPulse();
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
        if (!app || !app.exec || exiting) return;
        exiting = true;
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
            warpCutExitAnim.restart();
        } else {
            Qt.quit();
        }
    }

    function copyCharm(item) {
        if (!item || exiting) return;
        exiting = true;
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v wl-copy >/dev/null 2>&1; then printf '%s' \"$1\" | wl-copy; " +
            "elif command -v xclip >/dev/null 2>&1; then printf '%s' \"$1\" | xclip -selection clipboard; " +
            "elif command -v xsel >/dev/null 2>&1; then printf '%s' \"$1\" | xsel -bi; fi",
            "sh", item[0]
        ]);
        if (fxHeavy) {
            warpCutExitAnim.restart();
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
        // Фон окна на весь экран с поддержкой прозрачности из Settings
        color: Qt.alpha(root.cBgBase, root.solid ? 0.96 : Math.max(0.18, Math.min(0.95, root.panelAlpha * 0.92)))

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            readonly property real minW: 960
            readonly property real minH: 600
            readonly property real fitScale: Math.max(0.45, Math.min(parent.width / minW, parent.height / minH, 1.0))
            anchors.centerIn: parent
            width: Math.round(parent.width / fitScale)
            height: Math.round(parent.height / fitScale)
            scale: fitScale
            transformOrigin: Item.Center
            focus: true
            Component.onCompleted: searchInput.forceActiveFocus()

            readonly property bool curtainOpen: !root.animWindow || !root.fxHeavy || root.animShown

            // =============================================================
            // ===  1. ПЛАВАЮЩИЙ КОМАНДНЫЙ ДОК (TOP BAR CAPSULE)           ===
            // =============================================================
            Rectangle {
                id: topBar
                anchors.top: parent.top
                anchors.topMargin: Math.round(22 * root.densK)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 56
                radius: root.r(20)
                color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                border.width: 1
                border.color: Qt.alpha(root.cBorder, 0.9)
                z: 200

                // Three-Point Curtain Slam (y: -36 -> 0) + Warp Cut Exit (y: -30)
                opacity: (mainScope.curtainOpen ? 1.0 : 0.0) * (1.0 - root.exitProgress)
                transform: Translate {
                    y: (mainScope.curtainOpen ? 0 : -36) - Math.round(30 * root.exitProgress)
                    Behavior on y {
                        enabled: root.fxHeavy && !root.exiting
                        NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
                    }
                }
                Behavior on opacity {
                    enabled: root.fxHeavy && !root.exiting
                    NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                }

                // Поглощаем клики внутри дока
                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    // ---------------------------------------------------------
                    // ЛЕВАЯ ЗОНА: APPS / CLI + БЕЙДЖ-СЧЁТЧИК [049]
                    // ---------------------------------------------------------
                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 8

                        Item {
                            id: leftTabGroup
                            width: leftTabRow.implicitWidth
                            height: 32

                            Rectangle {
                                id: leftSlidingPill
                                readonly property Item targetItem: leftTabRepeater.count > 0 ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, root.activeTab))) : null
                                visible: !root.isCharmTab && targetItem !== null
                                x: targetItem ? Math.round(targetItem.x) : 0
                                y: 0
                                width: targetItem ? Math.round(targetItem.width) : 0
                                height: 32
                                radius: root.r(14)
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
                                        height: 32
                                        scale: leftChipM.pressed ? 0.94 : ((root.hoverFx && leftChipM.containsMouse && !active) ? 1.03 : 1.0)
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: leftChipM.pressed ? 60 : root.dur(140)
                                                easing.type: leftChipM.pressed ? Easing.OutQuad : root.easeEmph
                                                easing.overshoot: root.overshoot
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: root.r(14)
                                            color: parent.active
                                                   ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                   : (leftChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                            border.width: parent.active ? 0 : 1
                                            border.color: parent.active ? "transparent" : (leftChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.55))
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

                        // Бейдж-счётчик найденных элементов [049]
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(countBadgeTxt.implicitWidth + 14)
                            height: 26
                            radius: root.r(10)
                            color: Qt.alpha(root.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(root.cAccent, 0.45)

                            Text {
                                id: countBadgeTxt
                                anchors.centerIn: parent
                                text: "[" + root.pad3(root.activeCount) + "]"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: root.cAccent
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ЦЕНТРАЛЬНАЯ ЗОНА: УГЛУБЛЁННОЕ ПОЛЕ ПОИСКА
                    // ---------------------------------------------------------
                    Rectangle {
                        id: searchWell
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: root.r(13)
                        color: Qt.alpha(root.cBgBase, 0.72)
                        border.width: 1
                        border.color: searchInput.activeFocus ? Qt.alpha(root.cAccent, 0.65) : Qt.alpha(root.cBorder, 0.7)
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: root.isCharmTab ? "\uf005" : "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(14)
                                color: root.cAccent
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: root.searchQuery
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(14)
                                color: root.cText
                                clip: true
                                onTextChanged: root.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(14)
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
                                        else if (root.appViewMode === "cards") root.moveAppSelection(-3);
                                        else root.moveAppSelection(-1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down) {
                                        root.triggerHotkeyFlash(root.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                        if (root.isCharmTab) root.moveCharmSelection(root.charmCols);
                                        else if (root.appViewMode === "cards") root.moveAppSelection(3);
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

                            // Кнопка очистки поиска \uf00d
                            Rectangle {
                                visible: root.searchQuery !== ""
                                width: 22
                                height: 22
                                radius: root.r(8)
                                color: clearSearchM.containsMouse ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cText, 0.08)
                                scale: clearSearchM.pressed ? 0.90 : 1.0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: clearSearchM.containsMouse ? root.cAccent : root.cSubtext
                                }

                                MouseArea {
                                    id: clearSearchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.searchQuery = "";
                                        root.triggerKeyPulse(true);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        // Нижняя яркая полоса фокуса cAccent + лазерный импульс
                        Item {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 2
                                width: Math.round(searchInput.activeFocus ? parent.width : parent.width * 0.22)
                                color: root.cAccent
                                Behavior on width { NumberAnimation { duration: root.dur(220); easing.type: Easing.OutExpo } }
                            }

                            Rectangle {
                                visible: root.fxHeavy && root.keyPulseProgress > 0.001 && root.keyPulseProgress < 0.999
                                height: 2
                                width: Math.round(parent.width * 0.28)
                                x: Math.round(-width + (parent.width + width) * root.keyPulseProgress)
                                color: root.isDark ? "#ffffff" : root.cAccent
                                opacity: 0.85
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ПРАВАЯ ЗОНА: KAOMOJI / EMOJI / SYMBOLS
                    // ---------------------------------------------------------
                    Item {
                        id: rightTabGroup
                        Layout.preferredWidth: rightTabRow.implicitWidth
                        Layout.preferredHeight: 32

                        Rectangle {
                            id: rightSlidingPill
                            readonly property Item targetItem: rightTabRepeater.count > 0 ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, root.activeTab - 2))) : null
                            visible: root.isCharmTab && targetItem !== null
                            x: targetItem ? Math.round(targetItem.x) : 0
                            y: 0
                            width: targetItem ? Math.round(targetItem.width) : 0
                            height: 32
                            radius: root.r(14)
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
                                    width: Math.round(rightChipLbl.implicitWidth + 16)
                                    height: 32
                                    scale: rightChipM.pressed ? 0.94 : ((root.hoverFx && rightChipM.containsMouse && !active) ? 1.03 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: rightChipM.pressed ? 60 : root.dur(140)
                                            easing.type: rightChipM.pressed ? Easing.OutQuad : root.easeEmph
                                            easing.overshoot: root.overshoot
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.r(14)
                                        color: parent.active
                                               ? (root.fxHeavy ? "transparent" : root.cAccent)
                                               : (rightChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        border.width: parent.active ? 0 : 1
                                        border.color: parent.active ? "transparent" : (rightChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.55))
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
            }

            // =============================================================
            // ===  2. ДВУХЗОННАЯ СЦЕНА (62% ЛЕВАЯ ЗОНА + 38% HERO CARD)    ===
            // =============================================================
            RowLayout {
                id: mainStage
                anchors.top: topBar.bottom
                anchors.topMargin: 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                spacing: 18
                z: 20

                // =========================================================
                // ===  ЛЕВАЯ РАБОЧАЯ ЗОНА (~62%)                         ===
                // =========================================================
                ColumnLayout {
                    id: leftWorkZone
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Three-Point Curtain Slam (x: -44 -> 0) + Warp Cut Exit
                    opacity: (mainScope.curtainOpen ? 1.0 : 0.0) * (1.0 - root.exitProgress * 0.9)
                    transform: Translate {
                        x: mainScope.curtainOpen ? 0 : -44
                        Behavior on x {
                            enabled: root.fxHeavy && !root.exiting
                            NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
                        }
                    }
                    Behavior on opacity {
                        enabled: root.fxHeavy && !root.exiting
                        NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                    }

                    // Контейнер контента (Apps 3 modes ИЛИ Charms grid)
                    Item {
                        id: leftContentArea
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        MouseArea { anchors.fill: parent }

                        opacity: (root.tabKind === "none" && !root.fxHeavy) ? 1.0 : root.viewReveal
                        transform: [
                            Scale {
                                origin.x: leftContentArea.width / 2
                                origin.y: leftContentArea.height / 2
                                xScale: root.fxHeavy
                                        ? (1.0 + 0.025 * (1.0 - root.viewReveal))
                                        : (root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0)
                                yScale: root.tabKind === "zoom" ? (0.95 + 0.05 * root.viewReveal) : 1.0
                            },
                            Translate {
                                x: root.fxHeavy
                                   ? Math.round((1.0 - root.viewReveal) * 28 * root.tabDir)
                                   : (root.tabKind === "slideX" ? Math.round((1.0 - root.viewReveal) * 24 * root.tabDir) : 0)
                                y: (!root.fxHeavy && root.tabKind === "slideUp") ? Math.round((1.0 - root.viewReveal) * 14) : 0
                            }
                        ]

                        Loader {
                            id: listLoader
                            anchors.fill: parent
                            active: !root.isCharmTab && root.appViewMode === "list"
                            visible: active
                            sourceComponent: listModeComp
                        }

                        Loader {
                            id: cardsLoader
                            anchors.fill: parent
                            active: !root.isCharmTab && root.appViewMode === "cards"
                            visible: active
                            sourceComponent: cardsModeComp
                        }

                        Loader {
                            id: flowLoader
                            anchors.fill: parent
                            active: !root.isCharmTab && root.appViewMode === "flow"
                            visible: active
                            sourceComponent: flowModeComp
                        }

                        Loader {
                            id: charmLoader
                            anchors.fill: parent
                            active: root.isCharmTab
                            visible: active
                            sourceComponent: charmModeComp
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !root.isCharmTab && root.filteredApps.length === 0
                            text: root.allApps.length === 0 ? "Scanning .desktop entries..." : "No matches"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(14)
                            color: root.cSubtext
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.isCharmTab && root.filteredCharms.length === 0
                            text: "No matches"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(14)
                            color: root.cSubtext
                        }
                    }

                    // Нижняя строка управления левой зоны (подсказки + переключатель LIST/CARDS/FLOW)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26

                        Row {
                            spacing: 14
                            Repeater {
                                model: root.isCharmTab
                                       ? ["←↑↓→ select", "↵ copy", "tab section", "esc close"]
                                       : ["↑↓ select", "↵ launch", "tab section", "alt+v view", "esc close"]
                                Text {
                                    required property string modelData
                                    readonly property bool lit: root.lastHotkey === modelData
                                    text: modelData
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: lit
                                    color: lit ? root.cAccent : root.cSubtext
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Row {
                            visible: !root.isCharmTab
                            spacing: 4
                            Repeater {
                                model: ["list", "cards", "flow"]
                                Rectangle {
                                    required property string modelData
                                    readonly property bool active: root.appViewMode === modelData
                                    width: Math.round(modeLbl.implicitWidth + 14)
                                    height: 24
                                    radius: root.r(11)
                                    color: active ? root.cAccent : (modeM.containsMouse ? root.glass(root.cText, 0.10) : Qt.alpha(root.cBgCard, 0.88))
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
                    }
                }

                // =========================================================
                // ===  ПРАВАЯ ПАНЕЛЬ: HERO CUT-IN CARD (ПОСТОЯННО ВИДНА)  ===
                // =========================================================
                Rectangle {
                    id: heroCutInCard
                    Layout.preferredWidth: Math.max(320, Math.min(480, Math.round(mainStage.width * 0.34)))
                    Layout.fillHeight: true
                    radius: root.r(26)
                    color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: 1.5
                    border.color: Qt.alpha(root.cAccent, 0.45)
                    clip: true

                    // Three-Point Curtain Slam (x: +44 -> 0, OutBack) + Warp Cut Exit (x: +120, opacity: 0)
                    opacity: (mainScope.curtainOpen ? 1.0 : 0.0) * (1.0 - root.exitProgress)
                    transform: Translate {
                        x: (mainScope.curtainOpen ? 0 : 44) + Math.round(120 * root.exitProgress)
                        Behavior on x {
                            enabled: root.fxHeavy && !root.exiting
                            NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                        }
                    }
                    Behavior on opacity {
                        enabled: root.fxHeavy && !root.exiting
                        NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                    }

                    // Поглощаем фоновые клики внутри карточки
                    MouseArea { anchors.fill: parent }

                    // 2. ГИГАНТСКИЙ ФОНОВЫЙ ИНДЕКС (01..49)
                    Text {
                        id: giantIndexBg
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: Math.round(-22 + root.indexRollY)
                        text: root.activeCount > 0 ? root.pad2(root.activeIndex + 1) : "00"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 144
                        font.bold: true
                        color: root.cText
                        opacity: 0.065
                        z: 1
                    }

                    // 1. ДИАГОНАЛЬНЫЙ СЛЭШ (ANIME CUT-IN SLASH) ЗА ЦЕНТРАЛЬНОЙ ИКОНКОЙ
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -42
                        width: parent.width
                        height: 150
                        rotation: -18
                        z: 2

                        Rectangle {
                            id: slashRibbon
                            width: Math.round(heroCutInCard.width * 1.85)
                            height: 150
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.round((parent.width - width) / 2 + (root.fxHeavy ? (1.0 - root.slashProgress) * -170 * root.navDir : 0))
                            color: Qt.alpha(root.cAccent, 0.16)

                            // Верхняя неоновая кромка 2px
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: root.cAccent
                            }

                            // Нижняя неоновая кромка 2px
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: root.cAccent
                            }
                        }
                    }

                    // ОСНОВНОЙ КОНТЕНТ HERO CUT-IN CARD
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 12
                        z: 10

                        // ШАПКА КАРТОЧКИ: БЕЙДЖ + ЖИВОЙ 6-ПОЛОСНЫЙ BEAT-VISUALIZER
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: Math.round(heroBadgeTxt.implicitWidth + 16)
                                height: 25
                                radius: root.r(12)
                                color: Qt.alpha(root.cBgBase, 0.78)
                                border.width: 1
                                border.color: Qt.alpha(root.cAccent, 0.5)

                                Text {
                                    id: heroBadgeTxt
                                    anchors.centerIn: parent
                                    text: {
                                        const idxStr = root.activeCount > 0 ? root.pad2(root.activeIndex + 1) : "00";
                                        if (root.isCharmTab) {
                                            return root.tabNames[root.activeTab].toUpperCase() + " // " + idxStr;
                                        }
                                        const kind = (root.curApp && root.curApp.terminal) ? "TERMINAL" : "GUI APP";
                                        return kind + " // " + idxStr;
                                    }
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: root.cAccent
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // 3. ЖИВОЙ 6-ПОЛОСНЫЙ BEAT-VISUALIZER
                            Row {
                                Layout.alignment: Qt.AlignVCenter
                                height: 22
                                spacing: 3

                                Repeater {
                                    model: 6
                                    Item {
                                        required property int index
                                        width: 3
                                        height: 22

                                        readonly property var baseWeights: [0.52, 0.96, 0.68, 1.0, 0.62, 0.84]
                                        readonly property real harmonic: {
                                            const shift = ((index + root.beatSeed) % 6);
                                            return baseWeights[shift];
                                        }
                                        readonly property real barH: root.fxHeavy
                                                                   ? Math.round(4 + root.beatEnergy * 18 * harmonic)
                                                                   : 4

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: 3
                                            height: parent.barH
                                            radius: 1.5
                                            color: (root.fxHeavy && root.beatEnergy > 0.08 && (parent.index === 1 || parent.index === 3))
                                                   ? root.cAccent
                                                   : Qt.alpha(root.cAccent, 0.78)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // ЦЕНТРАЛЬНАЯ ИКОНКА 108x108 (ИЛИ CHARM ПРЕВЬЮ)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: root.isCharmTab ? (parent.width - 16) : 108
                            Layout.preferredHeight: 108
                            scale: root.iconPopScale

                            // Режим приложений: 108x108 иконка
                            Item {
                                anchors.centerIn: parent
                                width: 108
                                height: 108
                                visible: !root.isCharmTab && root.curApp !== null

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
                                    sourceSize: Qt.size(108, 108)
                                    fillMode: Image.PreserveAspectFit
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: heroAppIcon.status !== Image.Ready
                                    text: (root.curApp && root.curApp.terminal) ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(68)
                                    color: root.cAccent
                                }
                            }

                            // Режим чармов: крупный глиф / каомодзи
                            Text {
                                anchors.fill: parent
                                visible: root.isCharmTab && root.curCharm !== null
                                text: root.curCharm ? root.curCharm[0] : ""
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 14
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 84
                                color: root.cText
                            }
                        }

                        // НАЗВАНИЕ И ОПИСАНИЕ ЭЛЕМЕНТА
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (root.isCharmTab) {
                                    return root.curCharm ? root.tabNames[root.activeTab].toUpperCase() + " CHARM" : "NO SELECTION";
                                }
                                return root.curApp ? root.curApp.name : "NO SELECTION";
                            }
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
                            text: {
                                if (root.isCharmTab) {
                                    return (root.curCharm && root.curCharm[1] !== "") ? root.curCharm[1] : "Ready to copy to clipboard";
                                }
                                return (root.curApp && root.curApp.comment !== "") ? root.curApp.comment : "No description provided";
                            }
                            font.family: root.fontUi
                            font.pixelSize: root.fs(12)
                            color: root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        // КОМПАКТНАЯ СТРОКА $ EXEC С БЕГУЩЕЙ ПРОКРУТКОЙ
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: root.r(11)
                            color: Qt.alpha(root.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.75)

                            Item {
                                id: execMarqueeBox
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                clip: true

                                property real scrollX: 0.0
                                readonly property real overflowPx: Math.max(0, execMarqueeTxt.implicitWidth - width)
                                readonly property string fullCmd: {
                                    if (root.isCharmTab) {
                                        return root.curCharm ? ("$ wl-copy \"" + root.curCharm[0] + "\"") : "$ wl-copy";
                                    }
                                    return "$ " + (root.curApp ? root.curApp.exec : "");
                                }

                                onFullCmdChanged: restartMq()
                                onWidthChanged: restartMq()

                                function restartMq() {
                                    execMqAnim.stop();
                                    scrollX = 0.0;
                                    if ((root.curApp !== null || root.curCharm !== null) && root.fxHeavy && overflowPx > 2) {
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

                        // 4. ИНТЕРАКТИВНАЯ КНОПКА ДЕЙСТВИЯ ВНИЗУ КАРТОЧКИ (42px)
                        Rectangle {
                            id: heroActionBtn
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: root.r(14)
                            readonly property bool hasTarget: root.isCharmTab ? (root.curCharm !== null) : (root.curApp !== null)
                            color: hasTarget ? root.cAccent : Qt.alpha(root.cBgElevated, 0.6)
                            opacity: hasTarget ? 1.0 : 0.45
                            scale: heroBtnM.pressed && hasTarget ? 0.96 : ((root.hoverFx && heroBtnM.containsMouse && hasTarget) ? 1.02 : 1.0)

                            Behavior on scale {
                                NumberAnimation {
                                    duration: heroBtnM.pressed ? 60 : root.dur(140)
                                    easing.type: heroBtnM.pressed ? Easing.OutQuad : root.easeEmph
                                    easing.overshoot: root.overshoot
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.isCharmTab ? "\u21b5 COPY TO CLIPBOARD" : "\u21b5 LAUNCH APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: true
                                color: heroActionBtn.hasTarget ? root.onAccent : root.cSubtext
                            }

                            MouseArea {
                                id: heroBtnM
                                anchors.fill: parent
                                enabled: heroActionBtn.hasTarget
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.isCharmTab) {
                                        if (root.curCharm) root.copyCharm(root.curCharm);
                                    } else {
                                        if (root.curApp) root.launchApp(root.curApp);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // ===  РЕЖИМ 1: LIST (VELOCITY CUT-IN RAIL)                           ===
    // =====================================================================
    Component {
        id: listModeComp
        Rectangle {
            property alias listRef: centeredList
            radius: root.r(24)
            color: Qt.alpha(root.cBgCard, 0.78)
            border.width: 1
            border.color: Qt.alpha(root.cBorder, 0.75)
            clip: true

            PathView {
                id: centeredList
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 16
                anchors.topMargin: 6
                anchors.bottomMargin: 6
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
                highlightMoveDuration: root.dur(220)
                dragMargin: 120

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real accum: 0
                    onWheel: function(event) {
                        root.triggerBeatPulse();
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

                    PathAttribute { name: "edgeFade"; value: 0.72 }
                    PathAttribute { name: "rowZ"; value: 1 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2
                    }

                    PathAttribute { name: "edgeFade"; value: 1.0 }
                    PathAttribute { name: "rowZ"; value: 100 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2 + centeredList.halfSpan
                    }

                    PathAttribute { name: "edgeFade"; value: 0.72 }
                    PathAttribute { name: "rowZ"; value: 1 }
                }

                delegate: Item {
                    id: centerRow
                    required property var modelData
                    required property int index

                    readonly property bool isSel: PathView.isCurrentItem
                    readonly property real edgeFade: PathView.edgeFade !== undefined ? PathView.edgeFade : 1.0
                    readonly property real vZ: PathView.rowZ !== undefined ? PathView.rowZ : 1.0

                    width: centeredList.width - 16
                    height: Math.round(64 * root.densK)
                    z: vZ

                    // Главная фишка: выбранная строка выдвигается вправо на +16px (SpringAnimation)
                    property real cutInShift: isSel ? 16 : 0
                    Behavior on cutInShift {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 4.5; damping: 0.38; epsilon: 0.2 }
                    }

                    transform: Translate {
                        x: Math.round(centerRow.cutInShift)
                    }

                    Rectangle {
                        id: rowCard
                        anchors.fill: parent
                        anchors.topMargin: 3
                        anchors.bottomMargin: 3
                        radius: root.r(16)
                        color: centerRow.isSel
                               ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                               : (cRowMouse.containsMouse ? root.glass(root.cText, 0.06) : "transparent")
                        border.width: centerRow.isSel ? 1.5 : 0
                        border.color: centerRow.isSel ? Qt.alpha(root.cAccent, 0.7) : "transparent"

                        // Неактивные строки приглушены (opacity: 0.55, scale: 0.96)
                        opacity: centerRow.isSel ? 1.0 : (0.55 * centerRow.edgeFade)
                        scale: centerRow.isSel ? 1.0 : 0.96

                        Behavior on color { ColorAnimation { duration: root.dur(120) } }
                        Behavior on opacity { NumberAnimation { duration: root.dur(140) } }
                        Behavior on scale {
                            enabled: root.fxHeavy
                            NumberAnimation { duration: root.dur(160); easing.type: Easing.OutExpo }
                        }

                        // Левая акцентная полоса-лезвие (width: 5px)
                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 5
                            height: parent.height - 14
                            radius: 2.5
                            color: root.cAccent
                            visible: centerRow.isSel
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 16
                            spacing: 12

                            Text {
                                Layout.preferredWidth: 24
                                text: root.pad2(centerRow.index + 1)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: centerRow.isSel
                                color: centerRow.isSel ? root.cAccent : root.cSubtext
                            }

                            // Увеличенная иконка 38x38 на активной строке
                            Item {
                                Layout.preferredWidth: centerRow.isSel ? 38 : 30
                                Layout.preferredHeight: centerRow.isSel ? 38 : 30

                                Behavior on Layout.preferredWidth {
                                    enabled: root.fxHeavy
                                    NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                                }
                                Behavior on Layout.preferredHeight {
                                    enabled: root.fxHeavy
                                    NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                                }

                                Image {
                                    id: cRowIcon
                                    anchors.fill: parent
                                    source: {
                                        const ic = centerRow.modelData.icon;
                                        if (!ic) return "";
                                        if (ic.startsWith("/")) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                    sourceSize: Qt.size(40, 40)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: cRowIcon.status !== Image.Ready
                                    text: centerRow.modelData.terminal ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(centerRow.isSel ? 22 : 18)
                                    color: centerRow.isSel ? root.cAccent : root.cSecondary
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: centerRow.modelData.name
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(centerRow.isSel ? 15 : 13)
                                    font.bold: centerRow.isSel
                                    color: centerRow.isSel ? root.cText : root.cSubtext
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: centerRow.modelData.comment !== ""
                                    text: centerRow.modelData.comment
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                    color: root.cSubtext
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                width: Math.round(rowBadge.implicitWidth + 14)
                                height: 22
                                radius: root.r(10)
                                color: centerRow.isSel ? Qt.alpha(root.cAccent, 0.16) : "transparent"
                                border.width: centerRow.isSel ? 1 : 0
                                border.color: Qt.alpha(root.cAccent, 0.5)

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

    // =====================================================================
    // ===  РЕЖИМ 2: CARDS (3-COLUMN TACTICAL DECK)                        ===
    // =====================================================================
    Component {
        id: cardsModeComp
        GridView {
            id: appGrid
            clip: true
            cacheBuffer: 240
            cellWidth: Math.max(1, Math.floor(width / 3))
            cellHeight: Math.round(118 * root.densK)
            model: root.filteredApps
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    root.triggerBeatPulse();
                    event.accepted = false;
                }
            }

            delegate: Item {
                id: appCardCell
                required property var modelData
                required property int index
                readonly property bool isSel: index === root.appSel
                readonly property real cascadeVal: root.fxHeavy
                                                 ? Math.max(0.0, Math.min(1.0, (root.modeCascadeProgress * 1.35) - Math.min(index, 12) * 0.03))
                                                 : 1.0

                width: appGrid.cellWidth
                height: appGrid.cellHeight
                opacity: cascadeVal
                z: isSel ? 50 : 1

                Rectangle {
                    id: tacticalTile
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: root.r(20)
                    color: appCardCell.isSel
                           ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                           : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: appCardCell.isSel ? 2 : 1
                    border.color: appCardCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                    clip: true

                    scale: (cardCellM.pressed ? 0.95 : (appCardCell.isSel ? 1.025 : ((root.hoverFx && cardCellM.containsMouse) ? 1.015 : 1.0))) * (0.93 + 0.07 * appCardCell.cascadeVal)

                    Behavior on color { ColorAnimation { duration: root.dur(140) } }
                    Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: cardCellM.pressed ? 60 : root.dur(160)
                            easing.type: cardCellM.pressed ? Easing.OutQuad : root.easeEmph
                            easing.overshoot: root.overshoot
                        }
                    }

                    // Диагональный акцентный уголок в правом верхнем углу у активной плитки
                    Item {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: 32
                        height: 32
                        clip: true
                        visible: appCardCell.isSel

                        Rectangle {
                            width: 44
                            height: 44
                            x: 10
                            y: -22
                            rotation: 45
                            color: root.cAccent
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            scale: (root.fxHeavy && appCardCell.isSel) ? 1.06 : 1.0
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
                                font.pixelSize: root.fs(28)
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
                            color: appCardCell.isSel ? root.cText : root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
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
    }

    // =====================================================================
    // ===  РЕЖИМ 3: FLOW (CURVED FAN ARC)                                 ===
    // =====================================================================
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
            pathItemCount: 7
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: root.dur(240)
            dragMargin: 120

            readonly property real arcPeakY: height * 0.44
            readonly property real arcEdgeY: arcPeakY + 48

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real accum: 0
                onWheel: function(event) {
                    const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                ? event.angleDelta.x : event.angleDelta.y;
                    root.triggerBeatPulse();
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

            // Изогнутая дуга (веер): края опущены на +48px и наклонены, центр в верхней точке дуги
            path: Path {
                startX: -20
                startY: coverFlow.arcEdgeY

                PathAttribute { name: "itemScale"; value: 0.72 }
                PathAttribute { name: "itemTilt"; value: -16 }
                PathAttribute { name: "itemOpacity"; value: 0.44 }
                PathAttribute { name: "itemZ"; value: 1 }

                PathQuad {
                    x: coverFlow.width / 2
                    y: coverFlow.arcPeakY
                    controlX: coverFlow.width * 0.25
                    controlY: coverFlow.arcPeakY
                }

                PathAttribute { name: "itemScale"; value: 1.0 }
                PathAttribute { name: "itemTilt"; value: 0 }
                PathAttribute { name: "itemOpacity"; value: 1.0 }
                PathAttribute { name: "itemZ"; value: 100 }

                PathQuad {
                    x: coverFlow.width + 20
                    y: coverFlow.arcEdgeY
                    controlX: coverFlow.width * 0.75
                    controlY: coverFlow.arcPeakY
                }

                PathAttribute { name: "itemScale"; value: 0.72 }
                PathAttribute { name: "itemTilt"; value: 16 }
                PathAttribute { name: "itemOpacity"; value: 0.44 }
                PathAttribute { name: "itemZ"; value: 1 }
            }

            delegate: Item {
                id: flowCardWrap
                required property var modelData
                required property int index

                readonly property bool isCenter: PathView.isCurrentItem
                readonly property real vScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                readonly property real vTilt: PathView.itemTilt !== undefined ? PathView.itemTilt : 0.0
                readonly property real vOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                readonly property real vZ: PathView.itemZ !== undefined ? PathView.itemZ : 1.0

                property real centerThrust: isCenter ? 1.12 : 1.0

                width: 210
                height: 268
                scale: vScale * centerThrust * (0.94 + 0.06 * root.modeCascadeProgress)
                opacity: vOpacity
                z: vZ

                Behavior on centerThrust {
                    enabled: root.fxHeavy
                    NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }

                transform: Rotation {
                    origin.x: flowCardWrap.width / 2
                    origin.y: flowCardWrap.height * 0.88
                    axis { x: 0; y: 0; z: 1 }
                    angle: flowCardWrap.vTilt
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(26)
                    color: flowCardWrap.isCenter
                           ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                           : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: flowCardWrap.isCenter ? 2.5 : 1
                    border.color: flowCardWrap.isCenter ? root.cAccent : Qt.alpha(root.cBorder, 0.85)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: Math.round(flowBadge.implicitWidth + 14)
                            height: 22
                            radius: root.r(10)
                            color: Qt.alpha(root.cBgBase, 0.55)
                            border.width: 1
                            border.color: flowCardWrap.isCenter ? Qt.alpha(root.cAccent, 0.6) : Qt.alpha(root.cBorder, 0.7)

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
                            Layout.preferredWidth: 84
                            Layout.preferredHeight: 84

                            Image {
                                id: flowIcon
                                anchors.fill: parent
                                source: {
                                    const ic = flowCardWrap.modelData.icon;
                                    if (!ic) return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return "image://icon/" + ic;
                                }
                                sourceSize: Qt.size(84, 84)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: flowIcon.status !== Image.Ready
                                text: flowCardWrap.modelData.terminal ? "\uf120" : "\uf135"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(56)
                                color: flowCardWrap.isCenter ? root.cAccent : root.cSecondary
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: flowCardWrap.modelData.name
                            font.family: root.fontUi
                            font.pixelSize: root.fs(14)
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

    // =====================================================================
    // ===  РЕЖИМ ДЛЯ KAOMOJI / EMOJI / SYMBOLS В ЛЕВОЙ ЗОНЕ               ===
    // =====================================================================
    Component {
        id: charmModeComp
        GridView {
            id: cGrid
            readonly property int cIdx: Math.max(0, root.activeTab - 2)
            readonly property int cCols: root.charmCols
            clip: true
            cacheBuffer: 240
            cellWidth: Math.max(1, Math.floor(width / cCols))
            cellHeight: cIdx === 0 ? 64 : cellWidth
            model: root.filteredCharms
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    root.triggerBeatPulse();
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

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: cGrid.cIdx === 0 ? root.r(18) : root.r(20)
                    color: cCell.isSel
                           ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                           : (cCellM.containsMouse ? root.glass(root.cText, 0.08) : Qt.alpha(root.cBgCard, root.glassCardAlpha))
                    border.width: cCell.isSel ? 2 : 1
                    border.color: cCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                    scale: cCellM.pressed ? 0.94 : (cCell.isSel ? 1.03 : ((root.hoverFx && cCellM.containsMouse) ? 1.02 : 1.0))

                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                    Behavior on border.color { ColorAnimation { duration: root.dur(120) } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: cCellM.pressed ? 60 : root.dur(140)
                            easing.type: cCellM.pressed ? Easing.OutQuad : root.easeEmph
                            easing.overshoot: root.overshoot
                        }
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
                        font.pixelSize: cGrid.cIdx === 0 ? root.fs(16) : root.fs(24)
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
    }
}