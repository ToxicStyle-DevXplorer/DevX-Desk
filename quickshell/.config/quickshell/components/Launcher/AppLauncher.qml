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

    property var editorRecentEntries: []
    property var studioRecentMap: ({})

    FileView {
        id: editorStateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/editor_state.json"
        onLoaded: {
            try {
                const d = JSON.parse((text() || "").trim() || "{}");
                if (Array.isArray(d.recentFiles)) root.editorRecentEntries = d.recentFiles;
            } catch (e) {}
        }
    }

    FileView {
        id: studioStateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/studio_state.json"
        onLoaded: {
            try {
                const d = JSON.parse((text() || "").trim() || "{}");
                if (d.recentByStudio && typeof d.recentByStudio === "object") root.studioRecentMap = d.recentByStudio;
            } catch (e) {}
        }
    }

    readonly property var filteredApps: {
        if (isCharmTab) return [];
        const rawTrim = searchQuery.trim();
        const lowTrim = rawTrim.toLowerCase();

        // Быстрый доступ в CodeEditor по префиксу "ed " или "e "
        if (activeTab === 0 && (lowTrim.startsWith("ed ") || lowTrim === "ed" || lowTrim.startsWith("e "))) {
            const subQ = (lowTrim.startsWith("ed ") ? rawTrim.slice(3) : (lowTrim === "ed" ? "" : rawTrim.slice(2))).trim().toLowerCase();
            const home = Quickshell.env("HOME") || "";
            let items = [];
            let seen = {};
            const quickCfgs = [
                { name: "hyprland.lua", path: home + "/.config/hypr/hyprland.lua" },
                { name: "shell.qml", path: home + "/.config/quickshell/shell.qml" },
                { name: "Theme.qml", path: home + "/.config/quickshell/theme/Theme.qml" },
                { name: "devx-ui.json", path: home + "/.config/quickshell/devx-ui.json" },
                { name: "kitty.conf", path: home + "/.config/kitty/kitty.conf" }
            ];
            for (let i = 0; i < editorRecentEntries.length; i++) {
                const r = editorRecentEntries[i];
                if (!r || !r.path || seen[r.path]) continue;
                seen[r.path] = true;
                const sh = r.path.startsWith(home + "/") ? ("~" + r.path.slice(home.length)) : r.path;
                if (!subQ || (r.name || "").toLowerCase().indexOf(subQ) !== -1 || sh.toLowerCase().indexOf(subQ) !== -1) {
                    items.push({
                        name: r.name || sh,
                        exec: "quickshell ipc call editor open",
                        argv: ["quickshell", "ipc", "call", "editor", "open", r.path],
                        icon: "text-x-generic",
                        comment: "CodeEditor · Recent · " + sh,
                        terminal: false
                    });
                }
            }
            for (let j = 0; j < quickCfgs.length; j++) {
                const c = quickCfgs[j];
                if (seen[c.path]) continue;
                seen[c.path] = true;
                const sh = c.path.startsWith(home + "/") ? ("~" + c.path.slice(home.length)) : c.path;
                if (!subQ || c.name.toLowerCase().indexOf(subQ) !== -1 || sh.toLowerCase().indexOf(subQ) !== -1) {
                    items.push({
                        name: c.name,
                        exec: "quickshell ipc call editor open",
                        argv: ["quickshell", "ipc", "call", "editor", "open", c.path],
                        icon: "text-x-script",
                        comment: "CodeEditor · Config · " + sh,
                        terminal: false
                    });
                }
            }
            return items;
        }

        // Быстрый доступ в DevX Studio Suite по префиксу "st " или "st"
        if (activeTab === 0 && (lowTrim.startsWith("st ") || lowTrim === "st")) {
            const subQ = (lowTrim.startsWith("st ") ? rawTrim.slice(3) : "").trim().toLowerCase();
            const home = Quickshell.env("HOME") || "";
            const studios = [
                { id: "DataGrid",      name: "DataGrid",      desc: "SQLite, CSV, TSV & Tabular JSON", icon: "x-office-spreadsheet" },
                { id: "SchemaEditor",  name: "SchemaEditor",  desc: "Visual SQLite Schema Designer",   icon: "network-workgroup" },
                { id: "ArchiveStudio", name: "ArchiveStudio", desc: "Archive Manager (.zip/.tar/.7z)", icon: "package-x-generic" },
                { id: "LogicEditor",   name: "LogicEditor",   desc: "Digital Logic Circuit Simulator", icon: "applications-engineering" },
                { id: "DiagramEditor", name: "DiagramEditor", desc: "Mermaid, PlantUML & Graphviz",    icon: "applications-graphics" },
                { id: "FormulaEditor", name: "FormulaEditor", desc: "LaTeX & Typst Formula Studio",    icon: "accessories-calculator" },
                { id: "WidgetEditor",  name: "WidgetEditor",  desc: "Visual Desktop Widget Builder",   icon: "preferences-desktop-theme" }
            ];
            let items = [];
            for (let i = 0; i < studios.length; i++) {
                const st = studios[i];
                if (!subQ || st.name.toLowerCase().indexOf(subQ) !== -1 || st.desc.toLowerCase().indexOf(subQ) !== -1) {
                    items.push({
                        name: st.name,
                        exec: "quickshell ipc call studio openWith " + st.id,
                        argv: ["quickshell", "ipc", "call", "studio", "openWith", st.id, ""],
                        icon: st.icon,
                        comment: "DevX Studio · " + st.desc,
                        terminal: false
                    });
                }
                const recents = Array.isArray(studioRecentMap[st.id]) ? studioRecentMap[st.id] : [];
                for (let j = 0; j < Math.min(3, recents.length); j++) {
                    const r = recents[j];
                    if (!r || !r.path) continue;
                    const sh = r.path.startsWith(home + "/") ? ("~" + r.path.slice(home.length)) : r.path;
                    if (!subQ || (r.name || "").toLowerCase().indexOf(subQ) !== -1 || sh.toLowerCase().indexOf(subQ) !== -1 || st.name.toLowerCase().indexOf(subQ) !== -1) {
                        items.push({
                            name: (r.name || sh) + "  [" + st.name + "]",
                            exec: "quickshell ipc call studio openWith " + st.id,
                            argv: ["quickshell", "ipc", "call", "studio", "openWith", st.id, r.path],
                            icon: st.icon,
                            comment: st.name + " · Recent · " + sh,
                            terminal: false
                        });
                    }
                }
            }
            return items;
        }

        const q = lowTrim;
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
        editorStateFile.reload();
        studioStateFile.reload();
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
        const argv = (app && Array.isArray(app.argv) && app.argv.length > 0) ? app.argv : null;
        if (!argv || exiting) return;
        exiting = true;
        if (app.terminal) {
            Quickshell.execDetached(
                [
                    "sh", "-c",
                    "for t in \"$TERMINAL\" kitty foot alacritty wezterm ghostty konsole gnome-terminal xfce4-terminal xterm; do " +
                    "  [ -n \"$t\" ] && command -v \"$t\" >/dev/null 2>&1 || continue; " +
                    "  if [ \"$t\" = \"foot\" ]; then exec foot -- \"$@\"; " +
                    "  elif [ \"$t\" = \"wezterm\" ]; then exec wezterm start -- \"$@\"; " +
                    "  elif [ \"$t\" = \"gnome-terminal\" ]; then exec gnome-terminal -- \"$@\"; " +
                    "  else exec \"$t\" -e \"$@\"; fi; " +
                    "done",
                    "sh"
                ].concat(argv)
            );
        } else {
            Quickshell.execDetached(argv);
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
            "import json, os, pathlib, re, shlex\n" +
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
            "seen, field_re = {}, re.compile(r'%%|%([fFuUdDnNickvm])')\n" +
            "env_re = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*=')\n" +
            "def parse_exec(raw):\n" +
            "    try:\n" +
            "        toks = shlex.split(raw)\n" +
            "    except ValueError:\n" +
            "        toks = raw.split()\n" +
            "    argv = []\n" +
            "    for t in toks:\n" +
            "        if re.fullmatch(r'%[fFuUdDnNickvm]', t):\n" +
            "            continue\n" +
            "        cleaned = field_re.sub(lambda m: '%' if m.group(0) == '%%' else '', t)\n" +
            "        if cleaned != '':\n" +
            "            argv.append(cleaned)\n" +
            "    if argv and env_re.match(argv[0]):\n" +
            "        argv.insert(0, 'env')\n" +
            "    return argv\n" +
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
            "        argv = parse_exec(raw_exec)\n" +
            "        if not argv: continue\n" +
            "        seen[f.name] = {\n" +
            "            'name': name,\n" +
            "            'exec': ' '.join(argv),\n" +
            "            'argv': argv,\n" +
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
            Component.onCompleted: topBar.searchInput.forceActiveFocus()

            readonly property bool curtainOpen: !root.animWindow || !root.fxHeavy || root.animShown

            // =============================================================
            // ===  1. ПЛАВАЮЩИЙ КОМАНДНЫЙ ДОК (TOP BAR CAPSULE)           ===
            // =============================================================
            LauncherTopDock_UI { id: topBar; host: root; mainScopeRef: mainScope }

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
                                            topBar.searchInput.forceActiveFocus();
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
                LauncherHeroCard_UI { host: root; mainScopeRef: mainScope; mainStageRef: mainStage }
            }
        }
    }

    // =====================================================================
    // ===  РЕЖИМ 1: LIST (VELOCITY CUT-IN RAIL)                           ===
    // =====================================================================
    Component {
        id: listModeComp
        LauncherListMode_UX { host: root }
    }

    // =====================================================================
    // ===  РЕЖИМ 2: CARDS (3-COLUMN TACTICAL DECK)                        ===
    // =====================================================================
    Component {
        id: cardsModeComp
        LauncherCardsMode_UX { host: root }
    }

    // =====================================================================
    // ===  РЕЖИМ 3: FLOW (CURVED FAN ARC)                                 ===
    // =====================================================================
    Component {
        id: flowModeComp
        LauncherFlowMode_UX { host: root }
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
                            topBar.searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}