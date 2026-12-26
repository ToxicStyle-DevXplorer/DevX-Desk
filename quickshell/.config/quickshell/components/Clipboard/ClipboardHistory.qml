pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

ShellRoot {
    id: root

    // =====================================================================
    // === ДВИЖОК СТИЛЯ И АНИМАЦИЙ (синхронизируется с devx-ui.json)
    // =====================================================================
    readonly property string uiCfgPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/devx-ui.json"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property var hotkeyHints: ["←→ scrub", "↵ copy", "ctrl+↵ png", "alt+t/m ocr", "alt+p pin", "del ripple", "alt+v mode", "esc close"]
    readonly property var viewModeList: ["timeline", "dopesheet", "mediabin"]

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

    readonly property int nowHour: new Date().getHours()
    property bool animShown: false
    property real viewReveal: 1.0
    property int tabDir: 1

    // Системная палитра (из matugen colors.json для пресета "system")
    property color sysBgBase: "#11131A"
    property color sysBgCard: "#181B24"
    property color sysBgElevated: "#222634"
    property color sysAccent: "#CBA6F7"
    property color sysSecondary: "#89B4FA"
    property color sysText: "#CDD6F4"
    property color sysSubtext: "#9399B2"
    property color sysBorder: "#2E3244"

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    // O(1) lookup maps
    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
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
    readonly property string _motKey: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[_motKey] || animProfileMap["oneui"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        if (sty.id === "system" && accentMode !== "custom") return c;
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
        if (sty.id === "system" && isDark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext };
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: Qt.lighter(pal.surface, isDark ? 1.18 : 0.96)
    readonly property color cAccent: accent
    readonly property color cSecondary: sty.id === "system" ? sysSecondary : "#38BDF8"
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: Qt.alpha(pal.text, 0.14)
    readonly property color cOnAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cGold: "#F59E0B"
    readonly property color cCyan: "#00F0FF"
    readonly property color cCrimson: "#FF0055"

    // Cached alpha colors shared across all 6 QML files (zero Qt.alpha calls in delegates!)
    readonly property color cBackdrop: Qt.alpha(cBgBase, solid ? 0.96 : 0.88)
    readonly property color cDeckBg: Qt.alpha(cBgBase, solid ? 0.98 : 0.90)
    readonly property color cPanelBg95: Qt.alpha(cBgCard, 0.95)
    readonly property color cPanelBg94: Qt.alpha(cBgCard, 0.94)
    readonly property color cPanelBg92: Qt.alpha(cBgCard, 0.92)
    readonly property color cPanelBg90: Qt.alpha(cBgCard, 0.90)
    readonly property color cPanelBg85: Qt.alpha(cBgCard, 0.85)
    readonly property color cBase95: Qt.alpha(cBgBase, 0.95)
    readonly property color cBase88: Qt.alpha(cBgBase, 0.88)
    readonly property color cBase85: Qt.alpha(cBgBase, 0.85)
    readonly property color cBase82: Qt.alpha(cBgBase, 0.82)
    readonly property color cBase78: Qt.alpha(cBgBase, 0.78)
    readonly property color cBase72: Qt.alpha(cBgBase, 0.72)
    readonly property color cElev98: Qt.alpha(cBgElevated, 0.98)
    readonly property color cElev96: Qt.alpha(cBgElevated, 0.96)
    readonly property color cHover06: Qt.alpha(cText, 0.06)
    readonly property color cHover08: Qt.alpha(cText, 0.08)
    readonly property color cHover10: Qt.alpha(cText, 0.10)
    readonly property color cHover12: Qt.alpha(cText, 0.12)
    readonly property color cAccent14: Qt.alpha(cAccent, 0.14)
    readonly property color cAccent16: Qt.alpha(cAccent, 0.16)
    readonly property color cAccent18: Qt.alpha(cAccent, 0.18)
    readonly property color cAccent22: Qt.alpha(cAccent, 0.22)
    readonly property color cAccent25: Qt.alpha(cAccent, 0.25)
    readonly property color cAccent35: Qt.alpha(cAccent, 0.35)
    readonly property color cAccent40: Qt.alpha(cAccent, 0.40)
    readonly property color cAccent70: Qt.alpha(cAccent, 0.70)
    readonly property color cSec18: Qt.alpha(cSecondary, 0.18)
    readonly property color cSec22: Qt.alpha(cSecondary, 0.22)
    readonly property color cSec55: Qt.alpha(cSecondary, 0.55)
    readonly property color cGold22: Qt.alpha(cGold, 0.22)
    readonly property color cGold25: Qt.alpha(cGold, 0.25)
    readonly property color cDanger22: Qt.alpha(cDanger, 0.22)
    readonly property color cCyan75: Qt.alpha(cCyan, 0.75)
    readonly property color cCrimson75: Qt.alpha(cCrimson, 0.75)
    readonly property color cCyan25: Qt.alpha(cCyan, 0.25)
    readonly property color cBorder60: Qt.alpha(cBorder, 0.60)
    readonly property color cBorder65: Qt.alpha(cBorder, 0.65)
    readonly property color cText02: Qt.alpha(cText, 0.02)
    readonly property color cText07: Qt.alpha(cText, 0.07)
    readonly property color cText16: Qt.alpha(cText, 0.16)
    readonly property color cText35: Qt.alpha(cText, 0.35)

    // Cached radii & font sizes
    readonly property int rad4: r(4)
    readonly property int rad6: r(6)
    readonly property int rad7: r(7)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad11: r(11)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad16: r(16)
    readonly property int rad20: r(20)
    readonly property int rad24: r(24)
    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs13: fs(13)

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
    readonly property string tabAnim: (!animTabs || durMul === 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff";
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: int): int { return perfMode ? 0 : Math.round(ms * durMul); }
    function applyUiCfg(d: var): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["clipboard"] && d.componentOverrides["clipboard"].enabled === true)
            ? d.componentOverrides["clipboard"] : null;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            const v = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (v !== undefined && v !== null && root[k] !== v) root[k] = v;
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "clipboard") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                root.applyUiCfg(Theme._rawUiCfg);
            }
        }
    }
    function pad2(n: int): string {
        const v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    // =====================================================================
    // === NLE MOTION ENGINE
    // =====================================================================
    property int navDir: 1
    property int prevSelectedIndex: 0
    property real whipProgress: 1.0
    property real snapPulse: 1.0
    property real wipeProgress: 1.0

    property real eqEnergy: 0.0
    property int eqSeed: 0
    property real velocityStretch: 0.0
    property real razorSliceProgress: 0.0
    property real chromaticSplit: 0.0
    property real impactFlash: 0.0
    property real ocrScanPos: 0.0
    property real ocrCompleteDiamond: 0.0
    property real keyframeDropScale: 1.0
    property real keyframeDropY: 0.0
    property string keyframeDropId: ""
    property string deletingItemId: ""
    property real deleteCollapseProgress: 0.0
    property bool exporting: false
    property real exportSlamProgress: 0.0
    property string lastHotkey: ""

    NumberAnimation { id: whipCutAnim; target: root; property: "whipProgress"; from: 0.0; to: 1.0; duration: 135; easing.type: Easing.OutExpo }

    SequentialAnimation {
        id: microChromaAnim
        NumberAnimation { target: root; property: "chromaticSplit"; from: 0.0; to: 2.4; duration: 24; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 70; easing.type: Easing.OutExpo }
    }

    NumberAnimation { id: snapPulseAnim; target: root; property: "snapPulse"; from: 1.28; to: 1.0; duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    NumberAnimation { id: linearWipeAnim; target: root; property: "wipeProgress"; from: 0.0; to: 1.0; duration: 185; easing.type: Easing.OutExpo }
    NumberAnimation { id: viewRevealAnim; target: root; property: "viewReveal"; from: 0.0; to: 1.0; duration: root.dur(240); easing.type: root.easeStd }
    NumberAnimation { id: eqDecayAnim; target: root; property: "eqEnergy"; from: 1.0; to: 0.0; duration: 260; easing.type: Easing.OutQuad }
    NumberAnimation { id: velocityDecayAnim; target: root; property: "velocityStretch"; to: 0.0; duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.2 }

    ParallelAnimation {
        id: razorSliceAnim
        NumberAnimation { target: root; property: "razorSliceProgress"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutExpo }
        SequentialAnimation {
            NumberAnimation { target: root; property: "chromaticSplit"; from: 0.0; to: 3.5; duration: 30; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 75; easing.type: Easing.OutExpo }
        }
    }

    SequentialAnimation {
        id: ocrScannerLoop
        running: root.ocrRunning && root.fxHeavy
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "ocrScanPos"; from: 0.0; to: 1.0; duration: 850; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "ocrScanPos"; from: 1.0; to: 0.0; duration: 850; easing.type: Easing.InOutSine }
    }

    NumberAnimation { id: ocrDiamondDropAnim; target: root; property: "ocrCompleteDiamond"; from: 1.8; to: 1.0; duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.8 }

    ParallelAnimation {
        id: keyframeDropAnim
        NumberAnimation { target: root; property: "keyframeDropScale"; from: 1.7; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.9 }
        NumberAnimation { target: root; property: "keyframeDropY"; from: -16; to: 0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    }

    SequentialAnimation {
        id: rippleDeleteAnim
        property string targetId: ""
        NumberAnimation { target: root; property: "deleteCollapseProgress"; from: 0.0; to: 1.0; duration: 165; easing.type: Easing.OutExpo }
        ScriptAction {
            script: {
                const delId = rippleDeleteAnim.targetId;
                root.deletingItemId = "";
                root.deleteCollapseProgress = 0.0;
                if (delId !== "") {
                    Quickshell.execDetached([root.daemonBin, "--delete", delId]);
                    reloadTimer.restart();
                }
            }
        }
    }

    SequentialAnimation {
        id: beatDropExportAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "exportSlamProgress"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutExpo }
            NumberAnimation { target: root; property: "impactFlash"; from: 0.28; to: 0.0; duration: 65; easing.type: Easing.OutQuad }
        }
        PauseAnimation { duration: 160 }
        ScriptAction { script: Qt.quit() }
    }

    Timer { id: hotkeyFlashTimer; interval: 220; onTriggered: root.lastHotkey = "" }

    function triggerHotkeyFlash(tag: string): void {
        lastHotkey = tag;
        hotkeyFlashTimer.restart();
    }

    function triggerWhipCut(): void {
        if (!fxHeavy) { whipProgress = 1.0; snapPulse = 1.0; return; }
        whipProgress = 0.0;
        whipCutAnim.restart();
        snapPulse = 1.28;
        snapPulseAnim.restart();
        if (!razorSliceAnim.running) microChromaAnim.restart();
    }

    function triggerLinearWipe(): void {
        if (!fxHeavy) { wipeProgress = 1.0; return; }
        wipeProgress = 0.0;
        linearWipeAnim.restart();
    }

    function triggerEqPulse(): void {
        if (!fxHeavy) { eqEnergy = 0.0; return; }
        eqSeed = (eqSeed + 1) % 16;
        eqEnergy = 1.0;
        eqDecayAnim.restart();
    }

    function addVelocityImpulse(amount: real): void {
        if (!fxHeavy) return;
        velocityStretch = Math.min(1.0, velocityStretch * 0.45 + Math.abs(amount));
        velocityDecayAnim.restart();
    }

    function triggerRazorSlice(): void {
        if (!fxHeavy) return;
        razorSliceAnim.restart();
    }

    function triggerViewReveal(dir: int): void {
        if (root.tabAnim === "none" && !fxHeavy) { root.viewReveal = 1.0; return; }
        root.tabDir = dir || 1;
        root.viewReveal = 0.0;
        viewRevealAnim.restart();
    }

    function finishWithExportSlam(): void {
        if (exporting) return;
        exporting = true;
        if (fxHeavy) {
            chromaticSplit = 3.5;
            beatDropExportAnim.restart();
        } else {
            Qt.quit();
        }
    }

    // =====================================================================
    // === СОСТОЯНИЕ И ЛОГИКА БУФЕРА ОБМЕНА
    // =====================================================================
    property var allItems: []
    property string searchQuery: ""
    property int activeTab: 0 // 0: main, 1: pin | 2: text, 3: img, 4: ocr
    property int selectedIndex: 0
    property string viewMode: "timeline" // "timeline" | "dopesheet" | "mediabin"
    property real clipZoom: 1.0

    property string activeOcrMode: "text"
    property string ocrDraftText: ""
    property string ocrEngineLabel: ""
    property bool ocrRunning: false
    property string ocrForItemId: ""

    property string textDraft: ""
    property string textForItemId: ""

    property bool confirmClearPending: false
    Timer { id: confirmClearTimer; interval: 2500; onTriggered: root.confirmClearPending = false }

    readonly property var tabNames: ["main", "pin", "text", "img", "ocr"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]

    readonly property string clipDir: (Quickshell.env("HOME") || "") + "/.local/share/quickshell/clipboard"
    readonly property string compDir: (Quickshell.env("HOME") || "") + "/.config/quickshell/components/Clipboard"
    readonly property string daemonBin: compDir + "/clip_daemon"
    readonly property string ocrBin: compDir + "/ocr_helper"

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var poolCounts: {
        const total = allItems.length;
        let pin = 0, txt = 0, img = 0, ocr = 0;
        for (let i = 0; i < total; i++) {
            const it = allItems[i];
            if (it.pinned) pin++;
            if (it.type === "image") {
                img++;
                if ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "") ocr++;
            } else {
                txt++;
                if (it.type === "ocr") ocr++;
            }
        }
        return [total, pin, txt, img, ocr];
    }

    // Precompute _preview, _hay, _subUpper, _isUrl, _wave ONCE on load!
    function enrichItems(rawArr: var): var {
        if (!Array.isArray(rawArr)) return [];
        const len = rawArr.length;
        for (let i = 0; i < len; i++) {
            const it = rawArr[i];
            if (!it || typeof it !== "object") continue;
            const c = String(it.content || "");
            const head = c.length > 180 ? c.slice(0, 180) : c;
            it._preview = head.replace(/\s+/g, " ").trim();
            const sub = String(it.subtype || "txt");
            it._subLower = sub.toLowerCase();
            it._subUpper = sub.toUpperCase().replace("OCR_", "");
            it._isUrl = (it._subLower === "url") || head.trim().startsWith("http://") || head.trim().startsWith("https://");
            it._hay = (c.slice(0, 4096) + " " + (it.ocrText || "") + " " + (it.ocrLatex || "") + " " + sub).toLowerCase().replace(/ё/g, "е");
            if (it.type !== "image") {
                const wave = [];
                const src = c.length > 0 ? c : "clip";
                const slen = src.length;
                for (let b = 0; b < 16; b++) {
                    const cv = src.charCodeAt(b % slen) || 65;
                    const norm = ((cv * 37 + b * 19 + slen * 7) % 100) / 100.0;
                    wave.push(Math.max(3, Math.round(3 + norm * 16)));
                }
                it._wave = wave;
            }
        }
        return rawArr;
    }

    // Fast O(N) filtering using precomputed _hay & _isUrl
    readonly property var filteredItems: {
        if (activeTab === 0 && normQuery === "") return allItems;

        let reqPin = (activeTab === 1);
        let reqType = "";
        if (activeTab === 2) reqType = "text";
        else if (activeTab === 3) reqType = "image";
        else if (activeTab === 4) reqType = "ocr";
        let reqUrl = false;

        const tokens = [];
        if (normQuery !== "") {
            if (normQuery.indexOf(" ") === -1) {
                if (normQuery === "#pin") reqPin = true;
                else if (normQuery === "#img" || normQuery === "#image") reqType = "image";
                else if (normQuery === "#ocr" || normQuery === "#tex") reqType = "ocr";
                else if (normQuery === "#url" || normQuery === "#link") reqUrl = true;
                else tokens.push(normQuery);
            } else {
                const rawTokens = normQuery.split(/\s+/);
                for (let t = 0; t < rawTokens.length; t++) {
                    const tok = rawTokens[t];
                    if (tok === "#pin") reqPin = true;
                    else if (tok === "#img" || tok === "#image") reqType = "image";
                    else if (tok === "#ocr" || tok === "#tex") reqType = "ocr";
                    else if (tok === "#url" || tok === "#link") reqUrl = true;
                    else if (tok !== "") tokens.push(tok);
                }
            }
        }

        const out = [];
        const tlen = tokens.length;
        for (let i = 0; i < allItems.length; i++) {
            const it = allItems[i];
            if (reqPin && !it.pinned) continue;
            if (reqType === "text" && it.type !== "text" && it.type !== "ocr") continue;
            if (reqType === "image" && it.type !== "image") continue;
            if (reqType === "ocr") {
                const hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr) continue;
            }
            if (reqUrl && !it._isUrl) continue;

            if (tlen > 0) {
                const hay = it._hay || "";
                let matchedAll = true;
                for (let k = 0; k < tlen; k++) {
                    if (hay.indexOf(tokens[k]) === -1) { matchedAll = false; break; }
                }
                if (!matchedAll) continue;
            }
            out.push(it);
        }
        return out;
    }

    readonly property var curItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                   ? filteredItems[selectedIndex]
                                   : null

    readonly property string liveTimecode: {
        const totalFrames = selectedIndex * 18;
        const ff = totalFrames % 24;
        const totalSec = Math.floor(totalFrames / 24);
        const ss = totalSec % 60;
        const mm = Math.floor(totalSec / 60) % 60;
        return "TC 00:" + pad2(mm) + ":" + pad2(ss) + ":" + pad2(ff);
    }

    onSearchQueryChanged: {
        prevSelectedIndex = 0;
        selectedIndex = 0;
        syncInspectorForCurrent();
        triggerEqPulse();
        triggerWhipCut();
    }

    onActiveTabChanged: {
        prevSelectedIndex = 0;
        selectedIndex = 0;
        syncInspectorForCurrent();
        triggerViewReveal(1);
        triggerRazorSlice();
        triggerEqPulse();
        triggerWhipCut();
    }

    onSelectedIndexChanged: {
        navDir = (selectedIndex >= prevSelectedIndex) ? 1 : -1;
        prevSelectedIndex = selectedIndex;
        wipeProgress = 1.0;

        if (viewMode === "timeline" && timelineLoader.item) {
            const tl = timelineLoader.item as ClipboardTimeline_UX;
            if (tl && tl.listRef && filteredItems.length > 0 && tl.listRef.currentIndex !== selectedIndex) {
                tl.listRef.currentIndex = selectedIndex;
            }
        } else if (viewMode === "dopesheet" && dopesheetLoader.item) {
            const ds = dopesheetLoader.item as ClipboardDopesheet_UX;
            if (ds && ds.listRef && filteredItems.length > 0) {
                ds.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
            }
        } else if (viewMode === "mediabin" && mediabinLoader.item && filteredItems.length > 0) {
            const mb = mediabinLoader.item as Item;
            if (mb && mb.children.length > 0) {
                const gv = mb.children[0] as GridView;
                if (gv) gv.positionViewAtIndex(selectedIndex, GridView.Contain);
            }
        }
        syncInspectorForCurrent();
        triggerEqPulse();
        triggerWhipCut();
    }

    onCurItemChanged: syncInspectorForCurrent()

    function syncInspectorForCurrent(): void {
        if (!curItem) {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            textForItemId = "";
            textDraft = "";
            return;
        }
        if (curItem.type === "image") {
            textForItemId = "";
            textDraft = "";
            if (ocrForItemId !== curItem.id) {
                ocrForItemId = curItem.id;
                ocrCompleteDiamond = 0.0;
                if ((curItem.ocrLatex || "") !== "" && (curItem.ocrText || "") === "") {
                    activeOcrMode = "latex";
                    ocrDraftText = curItem.ocrLatex;
                    ocrEngineLabel = "CACHED LATEX";
                } else if ((curItem.ocrText || "") !== "") {
                    activeOcrMode = "text";
                    ocrDraftText = curItem.ocrText;
                    ocrEngineLabel = "CACHED TEXT";
                } else {
                    ocrDraftText = "";
                    ocrEngineLabel = "";
                }
            }
        } else {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            if (textForItemId !== curItem.id) {
                textForItemId = curItem.id;
                textDraft = curItem.content || "";
            }
        }
    }

    function applyTextTransform(kind: string): void {
        if (!curItem || curItem.type === "image") return;
        let s = textDraft;
        if (kind === "trim") {
            s = s.trim().replace(/\n\s*\n+/g, "\n");
        } else if (kind === "oneline") {
            s = s.replace(/\s*\n+\s*/g, " ").replace(/[ \t]{2,}/g, " ").trim();
        } else if (kind === "case") {
            if (/[a-zа-яё]/.test(s)) s = s.toUpperCase();
            else s = s.toLowerCase();
        } else if (kind === "tex") {
            const trimmed = s.trim();
            if (trimmed.startsWith("$$") && trimmed.endsWith("$$") && trimmed.length >= 4) {
                s = trimmed.slice(2, -2).trim();
            } else {
                s = "$$\n" + trimmed + "\n$$";
            }
        }
        textDraft = s;
        triggerEqPulse();
        triggerLinearWipe();
    }

    Component.onCompleted: {
        captureNowProc.running = true;
        Qt.callLater(() => {
            root.animShown = true;
            root.triggerEqPulse();
        });
    }

    Component.onDestruction: {
        reloadTimer.stop();
        confirmClearTimer.stop();
        hotkeyFlashTimer.stop();
        if (captureNowProc.running) captureNowProc.running = false;
        if (ocrProc.running) ocrProc.running = false;
    }

    function setViewMode(mode: string): void {
        if (mode !== "timeline" && mode !== "dopesheet" && mode !== "mediabin") return;
        if (root.viewMode !== mode) {
            root.viewMode = mode;
            triggerViewReveal(1);
            triggerRazorSlice();
        }
        Quickshell.execDetached([daemonBin, "--set-view-mode", stateFile.path, mode]);
    }

    function cycleViewMode(): void {
        if (viewMode === "timeline") setViewMode("dopesheet");
        else if (viewMode === "dopesheet") setViewMode("mediabin");
        else setViewMode("timeline");
    }

    function adjustClipZoom(delta: real): void {
        clipZoom = Math.max(0.7, Math.min(1.5, Math.round((clipZoom + delta) * 10) / 10));
    }

    function moveSelection(delta: int): void {
        if (filteredItems.length === 0) return;
        addVelocityImpulse(Math.min(1.0, Math.abs(delta) * 0.45));
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
    }

    function jumpToBoundary(toEnd: bool): void {
        if (filteredItems.length === 0) return;
        addVelocityImpulse(0.95);
        selectedIndex = toEnd ? (filteredItems.length - 1) : 0;
    }

    function runOcr(mode: string): void {
        if (!curItem || curItem.type !== "image" || !curItem.imagePath) return;
        activeOcrMode = mode;
        ocrForItemId = curItem.id;
        ocrRunning = true;
        ocrCompleteDiamond = 0.0;
        ocrEngineLabel = mode === "latex" ? "SCANNING LATEX..." : "SCANNING TEXT...";
        ocrProc.command = [ocrBin, "--image", curItem.imagePath, "--mode", mode, "--id", curItem.id];
        ocrProc.running = true;
    }

    function copyAndSaveOcr(): void {
        if (!curItem || curItem.type !== "image") return;
        const txt = ocrDraftText.trim();
        if (txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        Quickshell.execDetached([daemonBin, "--save-ocr", activeOcrMode, txt, curItem.id]);
        finishWithExportSlam();
    }

    function activateCurrentItem(forceRawImage: bool): void {
        if (!curItem || exporting) return;
        if (curItem.type === "image") {
            if (!forceRawImage && ocrDraftText.trim() !== "") {
                copyAndSaveOcr();
                return;
            }
            if (curItem.imagePath) {
                Quickshell.execDetached([daemonBin, "--copy-image", curItem.imagePath]);
            }
            finishWithExportSlam();
            return;
        }
        const finalTxt = textDraft !== "" ? textDraft : (curItem.content || "");
        Quickshell.execDetached(["wl-copy", "--", finalTxt]);
        finishWithExportSlam();
    }

    function togglePinItem(item: var): void {
        if (!item) return;
        if (fxHeavy) {
            keyframeDropId = item.id;
            keyframeDropAnim.restart();
        }
        Quickshell.execDetached([daemonBin, "--pin", item.id]);
        reloadTimer.restart();
    }

    function deleteHistoryItem(item: var): void {
        if (!item) return;
        if (fxHeavy && deletingItemId === "") {
            deletingItemId = item.id;
            rippleDeleteAnim.targetId = item.id;
            rippleDeleteAnim.restart();
        } else {
            Quickshell.execDetached([daemonBin, "--delete", item.id]);
            reloadTimer.restart();
        }
    }

    function requestClearUnpinned(): void {
        if (!confirmClearPending) {
            confirmClearPending = true;
            confirmClearTimer.restart();
            return;
        }
        confirmClearPending = false;
        confirmClearTimer.stop();
        Quickshell.execDetached([daemonBin, "--clear"]);
        reloadTimer.restart();
    }

    Timer {
        id: reloadTimer
        interval: 250
        onTriggered: historyFile.reload()
    }

    Process {
        id: captureNowProc
        command: [root.daemonBin, "--capture-now"]
        onExited: historyFile.reload()
    }

    Process {
        id: ocrProc
        onRunningChanged: if (!running) root.ocrRunning = false
        stdout: StdioCollector {
            onStreamFinished: {
                root.ocrRunning = false;
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    root.ocrDraftText = res.result || "";
                    root.ocrEngineLabel = (res.engine || "OCR").toUpperCase();
                    if (root.fxHeavy && root.ocrDraftText !== "") {
                        ocrDiamondDropAnim.restart();
                        root.triggerLinearWipe();
                    } else if (root.ocrDraftText !== "") {
                        root.ocrCompleteDiamond = 1.0;
                    }
                    historyFile.reload();
                } catch (e) {
                    root.ocrEngineLabel = "OCR ERROR";
                }
            }
        }
    }

    Timer {
        id: uiCfgReloadDebounce
        interval: 45
        onTriggered: uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: uiCfgReloadDebounce.restart()
        onLoaded: {
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try { root.applyUiCfg(JSON.parse(raw)); } catch (e) {}
        }
    }

    FileView {
        id: stateFile
        path: root.compDir + "/clipboard_state.json"
        blockLoading: false
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "{}");
                if (d.viewMode === "timeline" || d.viewMode === "dopesheet" || d.viewMode === "mediabin") {
                    root.viewMode = d.viewMode;
                } else if (d.viewMode === "split") {
                    root.viewMode = "timeline";
                } else if (d.viewMode === "accordion") {
                    root.viewMode = "dopesheet";
                } else if (d.viewMode === "masonry") {
                    root.viewMode = "mediabin";
                }
            } catch (e) {}
        }
    }

    FileView {
        id: historyFile
        path: root.clipDir + "/history.json"
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            reloadTimer.stop();
            try {
                const d = JSON.parse(text().trim() || "[]");
                root.allItems = root.enrichItems(d);
                if (root.selectedIndex >= root.filteredItems.length) {
                    root.selectedIndex = Math.max(0, root.filteredItems.length - 1);
                }
                root.syncInspectorForCurrent();
            } catch (e) {
                root.allItems = [];
            }
        }
    }

    FileView {
        id: colorsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/config/colors.json"
        blockLoading: false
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

    PanelWindow {
        id: clipWin
        visible: true
        WlrLayershell.namespace: "quickshell-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: root.cBackdrop

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.fill: parent
            focus: true
            Component.onCompleted: if (transportBar.searchInput) transportBar.searchInput.forceActiveFocus()

            Rectangle {
                id: nleDeckFrame
                readonly property real designW: 1340
                readonly property real designH: 820
                readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 32) / designW, (parent.height - 32) / designH, root.winScale))
                anchors.centerIn: parent
                width: designW
                height: designH
                radius: root.rad24
                color: root.cDeckBg
                border.width: 1
                border.color: root.cBorder

                layer.enabled: deckOpacityAnim.running || deckScaleAnim.running
                opacity: (!root.animWindow || !root.fxHeavy || root.animShown) ? 1.0 : 0.0
                scale: ((!root.animWindow || !root.fxHeavy || root.animShown) ? 1.0 : 0.96) * fitScale
                transformOrigin: Item.Center
                Behavior on opacity { enabled: root.animWindow && root.fxHeavy; NumberAnimation { id: deckOpacityAnim; duration: 200; easing.type: Easing.OutExpo } }
                Behavior on scale { enabled: root.animWindow && root.fxHeavy; NumberAnimation { id: deckScaleAnim; duration: 220; easing.type: Easing.OutExpo } }

                MouseArea { anchors.fill: parent; hoverEnabled: false }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(14 * root.densK)
                    spacing: Math.round(12 * root.densK)

                    ClipboardTransportBar_UI { id: transportBar; host: root }

                    RowLayout {
                        id: upperStage
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round((nleDeckFrame.height - 96) * 0.58)
                        spacing: 14

                        ClipboardMonitor_UI { host: root }
                        ClipboardInspector_UI { host: root; searchInput: transportBar.searchInput }
                    }

                    Item {
                        id: lowerTimelineStage
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        opacity: (root.tabAnim === "none" && !root.fxHeavy) ? 1.0 : root.viewReveal
                        transform: [
                            Scale {
                                origin.x: lowerTimelineStage.width / 2
                                origin.y: lowerTimelineStage.height / 2
                                xScale: root.tabAnim === "zoom" ? (0.96 + 0.04 * root.viewReveal) : 1.0
                                yScale: root.tabAnim === "zoom" ? (0.96 + 0.04 * root.viewReveal) : 1.0
                            },
                            Translate {
                                x: root.tabAnim === "slideX" ? Math.round((1.0 - root.viewReveal) * 28 * root.tabDir) : 0
                                y: root.tabAnim === "slideUp" ? Math.round((1.0 - root.viewReveal) * 16) : 0
                            }
                        ]

                        Loader {
                            id: timelineLoader
                            anchors.fill: parent
                            active: root.viewMode === "timeline"
                            visible: active
                            sourceComponent: timelineDeckComp
                        }
                        Loader {
                            id: dopesheetLoader
                            anchors.fill: parent
                            active: root.viewMode === "dopesheet"
                            visible: active
                            sourceComponent: dopesheetComp
                        }
                        Loader {
                            id: mediabinLoader
                            anchors.fill: parent
                            active: root.viewMode === "mediabin"
                            visible: active
                            sourceComponent: mediabinComp
                        }
                    }

                    // НИЖНИЙ СТАТУС-БАР
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        spacing: 12

                        Row {
                            spacing: 14
                            Repeater {
                                model: root.hotkeyHints
                                Text {
                                    required property string modelData
                                    readonly property bool lit: root.lastHotkey === modelData
                                    text: modelData
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: root.fs10
                                    font.bold: lit
                                    color: lit ? root.cAccent : root.cSubtext
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Row {
                            visible: root.viewMode === "timeline"
                            spacing: 4

                            Rectangle {
                                width: 22; height: 22; radius: root.rad6
                                color: zOutM.containsMouse ? root.cHover10 : root.cPanelBg90
                                border.width: 1; border.color: root.cBorder
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "-"
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: root.fs11
                                    color: root.cText
                                }
                                MouseArea { id: zOutM; anchors.fill: parent; hoverEnabled: root.hoverFx; cursorShape: Qt.PointingHandCursor; onClicked: root.adjustClipZoom(-0.15) }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(root.clipZoom * 100) + "%"
                                textFormat: Text.PlainText
                                font.family: root.fontMono
                                font.pixelSize: root.fs9
                                color: root.cSubtext
                            }

                            Rectangle {
                                width: 22; height: 22; radius: root.rad6
                                color: zInM.containsMouse ? root.cHover10 : root.cPanelBg90
                                border.width: 1; border.color: root.cBorder
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "+"
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: root.fs11
                                    color: root.cText
                                }
                                MouseArea { id: zInM; anchors.fill: parent; hoverEnabled: root.hoverFx; cursorShape: Qt.PointingHandCursor; onClicked: root.adjustClipZoom(0.15) }
                            }
                        }

                        Row {
                            spacing: 4
                            Repeater {
                                model: root.viewModeList
                                Rectangle {
                                    id: vmBtn
                                    required property string modelData
                                    readonly property bool active: root.viewMode === modelData
                                    width: Math.round(vmTxt.implicitWidth + 14)
                                    height: 24
                                    radius: root.rad8
                                    color: active ? root.cAccent : (vmM.containsMouse ? root.cHover10 : root.cPanelBg90)
                                    border.width: active ? 0 : 1
                                    border.color: vmM.containsMouse ? root.cAccent : root.cBorder

                                    Text {
                                        id: vmTxt
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: vmBtn.modelData.toUpperCase()
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: root.fs9
                                        font.bold: true
                                        color: vmBtn.active ? root.cOnAccent : root.cSubtext
                                    }

                                    MouseArea {
                                        id: vmM
                                        anchors.fill: parent
                                        hoverEnabled: root.hoverFx
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.setViewMode(vmBtn.modelData);
                                            if (transportBar && transportBar.searchInput) transportBar.searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: Math.round(clrBtnTxt.implicitWidth + 16)
                            Layout.preferredHeight: 24
                            radius: root.rad8
                            color: root.confirmClearPending ? root.cDanger : (clrM.containsMouse ? root.cDanger22 : root.cPanelBg90)
                            border.width: 1
                            border.color: (root.confirmClearPending || clrM.containsMouse) ? root.cDanger : root.cBorder

                            Text {
                                id: clrBtnTxt
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: root.confirmClearPending ? "CONFIRM CLEAR?" : "CLEAR"
                                textFormat: Text.PlainText
                                font.family: root.fontMono
                                font.pixelSize: root.fs9
                                font.bold: true
                                color: root.confirmClearPending ? "#ffffff" : (clrM.containsMouse ? root.cDanger : root.cSubtext)
                            }

                            MouseArea {
                                id: clrM
                                anchors.fill: parent
                                hoverEnabled: root.hoverFx
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.requestClearUnpinned()
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: timelineDeckComp
        ClipboardTimeline_UX { host: root; searchInput: transportBar.searchInput }
    }

    Component {
        id: dopesheetComp
        ClipboardDopesheet_UX { host: root; searchInput: transportBar.searchInput }
    }

    Component {
        id: mediabinComp
        Rectangle {
            radius: root.rad20
            color: root.cPanelBg92
            border.width: 1
            border.color: root.cBorder

            GridView {
                id: binGrid
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                reuseItems: true
                pixelAligned: true
                cacheBuffer: 240
                cellWidth: Math.max(1, Math.floor(width / 2))
                cellHeight: 112
                model: root.filteredItems
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                delegate: Item {
                    id: binCell
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === root.selectedIndex
                    readonly property bool isImg: modelData.type === "image"

                    width: binGrid.cellWidth
                    height: binGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: root.rad14
                        color: binCell.isSel ? root.cElev96 : root.cBase78
                        border.width: binCell.isSel ? 2 : 1
                        border.color: binCell.isSel ? root.cAccent : root.cBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: binCell.isImg ? 92 : 44
                                Layout.fillHeight: true
                                radius: root.rad10
                                color: root.cBgCard
                                clip: binCell.isImg

                                Loader {
                                    anchors.fill: parent
                                    active: binCell.isImg
                                    sourceComponent: Component {
                                        Image {
                                            source: binCell.modelData.imagePath ? ("file://" + binCell.modelData.imagePath) : ""
                                            sourceSize: Qt.size(200, 140)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            mipmap: false
                                        }
                                    }
                                }

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    visible: !binCell.isImg
                                    text: binCell.modelData._subUpper || "TXT"
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: root.fs10
                                    font.bold: true
                                    color: binCell.isSel ? root.cAccent : root.cSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: (binCell.isImg ? "V1 // PNG" : "T1 // TXT") + " · " + (binCell.modelData.timestamp || "")
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: root.fs9
                                        font.bold: true
                                        color: binCell.isSel ? root.cAccent : root.cSubtext
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        visible: Boolean(binCell.modelData.pinned)
                                        text: "◆"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: root.fs11
                                        color: root.cGold
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    text: binCell.isImg
                                          ? (binCell.modelData.width > 0 ? (binCell.modelData.width + "x" + binCell.modelData.height + " Screenshot") : "Clipboard Image")
                                          : (binCell.modelData._preview || "")
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: root.fs11
                                    color: binCell.isSel ? root.cText : root.cSubtext
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = binCell.index
                            onClicked: {
                                if (binCell.isSel) root.activateCurrentItem(false);
                                else root.selectedIndex = binCell.index;
                                if (transportBar && transportBar.searchInput) transportBar.searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: clipboardStyleOverlayLoader
        property bool keepAlive: false
        active: Theme.styleEditorOpen || keepAlive
        source: active ? Qt.resolvedUrl("../Settings/ComponentStyleOverlay_UI.qml") : ""
    }
    Connections {
        target: Theme
        function onStyleEditorOpenChanged(): void {
            if (Theme.styleEditorOpen) {
                clipboardStyleUnloadTimer.stop();
                clipboardStyleOverlayLoader.keepAlive = true;
            } else {
                clipboardStyleUnloadTimer.interval = 450;
                clipboardStyleUnloadTimer.restart();
            }
        }
    }
    Timer {
        id: clipboardStyleUnloadTimer
        interval: 450
        onTriggered: {
            if (Theme.styleEditorOpen) return;
            if (clipboardStyleOverlayLoader.item && clipboardStyleOverlayLoader.item.windowOpacity > 0.01) {
                interval = 100;
                restart();
            } else {
                interval = 450;
                clipboardStyleOverlayLoader.keepAlive = false;
            }
        }
    }
}
