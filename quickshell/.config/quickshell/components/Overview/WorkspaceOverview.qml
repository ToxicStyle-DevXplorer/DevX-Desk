pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: ovWindow

    property bool instantHide: false
    visible: (SystemState.overviewOpen || container.opacity > 0.01) && !instantHide
    color: "transparent"

    WlrLayershell.namespace: "devx-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    IpcHandler {
        target: "overview"
        function reloadStyle() { uiCfgFile.reload() }
        function toggle() { SystemState.overviewOpen = !SystemState.overviewOpen }
    }

    // =====================================================================
    // ===  ДВИЖОК СТИЛЯ И АНИМАЦИЙ (синхронизируется с Settings devx-ui.json)
    // =====================================================================
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property string helperBin: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/overview_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property var emptyList: []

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
    property bool animHover: true
    property bool perfMode: false

    property real userOpacityOverride: -1
    property int nowHour: new Date().getHours()
    property bool animShown: false
    property real bootScanProgress: 0.0

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"
    ]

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
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.92, openY: 0 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  openScale: 0.86, openY: 0 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.88, openY: 0 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.90, openY: 0 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  openScale: 0.96, openY: 36 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 22 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.95, openY: 0 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.96, openY: 0 },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.2,  openScale: 0.74, openY: 0 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }
    })

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["oneui"]
    readonly property var mot: {
        const key = reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
        return animProfileMap[key] || animProfileMap["oneui"]
    }
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1)
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0)
        if (sty.id === "system" && accentMode !== "custom") return c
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
        if (sty.id === "system" && isDark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" })
                      : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" })
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color cOnAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"
    readonly property color cYamanote: "#80C241"

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real effectivePanelAlpha: userOpacityOverride >= 0 ? Math.max(0.15, Math.min(1.0, userOpacityOverride)) : panelAlpha
    readonly property real effectiveDimAlpha: userOpacityOverride >= 0
        ? Math.max(0.12, Math.min(0.92, userOpacityOverride * (isDark ? 0.74 : 0.48)))
        : (solid ? 0.85 : (isDark ? 0.68 : 0.42))
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool fxHeavy: !perfMode && !reduceMotion
    readonly property bool hoverFx: animHover && fxHeavy && durMul > 0

    // Кэшированные полупрозрачные цвета
    readonly property color cBackdrop: Qt.alpha(cBg, effectiveDimAlpha)
    readonly property color cContainerBg: Qt.alpha(cBg, effectivePanelAlpha)
    readonly property color cContainerBorder: glass(accent, 0.30)
    readonly property color cDualRimBorder: Qt.alpha(cText, isDark ? 0.07 : 0.12)
    readonly property color cCardBg: glass(cSurface, 0.58)
    readonly property color cCardOverlay: isDark ? Qt.alpha(cBg, 0.36) : Qt.alpha(cBg, 0.24)
    readonly property color cBoardBg: glass(cSurface, 0.60)
    readonly property color cListBg: glass(cBg, 0.60)
    readonly property color cTopPillBg: glass(cSurface, 0.78)
    readonly property color cTopPillBorder: glass(cText, 0.10)
    readonly property color cSearchBg: glass(cSurface, 0.78)
    readonly property color cSearchBorder: glass(cText, 0.12)
    readonly property color cSurf90: glass(cSurface, 0.90)
    readonly property color cSurf95: glass(cSurface, 0.95)
    readonly property color cBg65: glass(cBg, 0.65)
    readonly property color cBg72: glass(cBg, 0.72)
    readonly property color cBg74: glass(cBg, 0.74)
    readonly property color cBg82: glass(cBg, 0.82)
    readonly property color cBg86: glass(cBg, 0.86)
    readonly property color cBg88: glass(cBg, 0.88)
    readonly property color cBg90: glass(cBg, 0.90)
    readonly property color cBg92: glass(cBg, 0.92)
    readonly property color cBg95: Qt.alpha(cBg, 0.95)
    readonly property color cBg96: Qt.alpha(cBg, 0.96)
    readonly property color cText06: glass(cText, 0.06)
    readonly property color cText10: glass(cText, 0.10)
    readonly property color cText12: glass(cText, 0.12)
    readonly property color cText14: glass(cText, 0.14)
    readonly property color cText16: glass(cText, 0.16)
    readonly property color cText08Alpha: Qt.alpha(cText, 0.08)
    readonly property color cText16Alpha: Qt.alpha(cText, 0.16)
    readonly property color cWhite35: Qt.alpha("#ffffff", 0.35)
    readonly property color cYamanote09: Qt.alpha(cYamanote, 0.09)
    readonly property color cYamanote20: Qt.alpha(cYamanote, 0.20)
    readonly property color cYamanote22: Qt.alpha(cYamanote, 0.22)
    readonly property color cYamanote25: Qt.alpha(cYamanote, 0.25)
    readonly property color cYamanote26: Qt.alpha(cYamanote, 0.26)
    readonly property color cYamanote55: Qt.alpha(cYamanote, 0.55)
    readonly property color cYamanote88: Qt.alpha(cYamanote, 0.88)
    readonly property color cDanger22: Qt.alpha(cDanger, 0.22)
    readonly property color cDanger24: Qt.rgba(0.95, 0.35, 0.45, 0.24)
    readonly property color cAccent14: Qt.alpha(accent, 0.14)
    readonly property color cAccent24: glass(accent, 0.24)
    readonly property color cAccent32: Qt.alpha(accent, 0.32)
    readonly property color cCyan16: Qt.alpha("#00F5D4", 0.16)
    readonly property color cCyan24: glass("#00F5D4", 0.24)
    readonly property color cOrange45: Qt.alpha("#FF9500", 0.45)
    readonly property color cTextDim72: Qt.alpha(cTextDim, 0.72)
    readonly property color cHudBg: Qt.alpha("#0b0c10", 0.84)

    // Кэшированные радиусы и размеры шрифтов
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad16: r(16)
    readonly property int rad18: r(18)
    readonly property int rad19: r(19)
    readonly property int rad20: r(20)
    readonly property int rad22: r(22)
    readonly property int rad24: r(24)
    readonly property int rad28: r(28)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs13: fs(13)
    readonly property int fsTitle: fs(Math.min(20, sty.title))

    // =====================================================================
    // ===  TOKYO METRO LINES & БЫСТРЫЙ appIconRules + КЭШ  ================
    // =====================================================================
    readonly property var metroLines: ({
        10: { code: "JY", name: "Yamanote",   shortLabel: "Dev",   jp: "DEV // STUDIO",   color: "#80C241", tag: "dev" },
        9:  { code: "G",  name: "Ginza",      shortLabel: "Web",   jp: "WEB // GATE",     color: "#FF9500", tag: "web" },
        8:  { code: "T",  name: "Tozai",      shortLabel: "Chat",  jp: "COMMS // LINK",   color: "#009BBF", tag: "chat" },
        7:  { code: "M",  name: "Marunouchi", shortLabel: "Media", jp: "MEDIA // DECK",   color: "#F62E36", tag: "media" },
        6:  { code: "Z",  name: "Hanzomon",   shortLabel: "Games", jp: "GAMES // ARENA",  color: "#8F76D6", tag: "games" },
        5:  { code: "F",  name: "Fukutoshin", shortLabel: "Art",   jp: "ART // CANVAS",   color: "#FF5E99", tag: "art" },
        4:  { code: "C",  name: "Chiyoda",    shortLabel: "Docs",  jp: "DOCS // ARCHIVE", color: "#00BB85", tag: "docs" },
        3:  { code: "Y",  name: "Yurakucho",  shortLabel: "Files", jp: "FILES // VAULT",  color: "#C1A470", tag: "files" },
        2:  { code: "N",  name: "Namboku",    shortLabel: "Sys",   jp: "SYS // CORE",     color: "#00AC9B", tag: "sys" },
        1:  { code: "S",  name: "Shinjuku",   shortLabel: "Term",  jp: "TERM // SHELL",   color: "#6CBB5A", tag: "term" },
        0:  { code: "EX", name: "Express",    shortLabel: "Other", jp: "STANDBY // IDLE", color: "",        tag: "other" }
    })

    readonly property var termBins: ["kitty", "foot", "alacritty", "ghostty", "wezterm"]
    readonly property var browserBins: ["zen-browser", "zen", "firefox", "chromium", "brave"]
    readonly property var filesBins: ["dolphin", "nautilus", "thunar", "nemo"]

    readonly property var quickLaunchDefs: [
        { label: "+ Term",    stationLabel: "\uf120 Term",    bins: termBins,    col: "#6CBB5A" },
        { label: "+ Zen",     stationLabel: "\uf0ac Zen",     bins: browserBins, col: "#FF9500" },
        { label: "+ Dolphin", stationLabel: "\uf07b Dolphin", bins: filesBins,   col: "#C1A470" }
    ]

    // O(1) словарь частых классов (обходит 45 RegExp в 90% случаев!)
    readonly property var fastClassMap: ({
        "kitty": { prio: 1, glyph: "\uf120" }, "ghostty": { prio: 1, glyph: "\uf120" },
        "alacritty": { prio: 1, glyph: "\uf120" }, "foot": { prio: 1, glyph: "\uf120" },
        "wezterm": { prio: 1, glyph: "\uf120" }, "org.wezfurlong.wezterm": { prio: 1, glyph: "\uf120" },
        "firefox": { prio: 9, glyph: "\uf269" }, "zen": { prio: 9, glyph: "\uf0ac" },
        "zen-browser": { prio: 9, glyph: "\uf0ac" }, "chromium": { prio: 9, glyph: "\uf268" },
        "google-chrome": { prio: 9, glyph: "\uf268" }, "brave-browser": { prio: 9, glyph: "\uf0ac" },
        "code": { prio: 10, glyph: "\uf121" }, "code-oss": { prio: 10, glyph: "\uf121" },
        "codium": { prio: 10, glyph: "\uf121" }, "cursor": { prio: 10, glyph: "\uf121" },
        "dev.zed.zed": { prio: 10, glyph: "\uf121" }, "neovide": { prio: 10, glyph: "\uf121" },
        "obsidian": { prio: 4, glyph: "\uf249" }, "org.telegram.desktop": { prio: 8, glyph: "\uf2c6" },
        "telegramdesktop": { prio: 8, glyph: "\uf2c6" }, "ayugram-desktop": { prio: 8, glyph: "\uf2c6" },
        "discord": { prio: 8, glyph: "\uf1d8" }, "vesktop": { prio: 8, glyph: "\uf1d8" },
        "org.kde.dolphin": { prio: 3, glyph: "\uf07b" }, "dolphin": { prio: 3, glyph: "\uf07b" },
        "thunar": { prio: 3, glyph: "\uf07b" }, "spotify": { prio: 7, glyph: "\uf1bc" },
        "mpv": { prio: 7, glyph: "\uf144" }, "vlc": { prio: 7, glyph: "\uf008" },
        "steam": { prio: 6, glyph: "\uf1b6" }, "obs": { prio: 5, glyph: "\uf03d" },
        "blender": { prio: 5, glyph: "\uf1b2" }, "gimp": { prio: 5, glyph: "\uf1fc" }
    })

    readonly property var appIconRules: [
        { re: /(vscodium|codium|\bcode\b|code-oss|visual-studio-code|cursor|\bzed\b|dev\.zed\.zed|zeditor|neovim|nvim|neovide|\bvim\b|gvim|emacs|sublime|pycharm|goland|rustrover|webstorm|clion|android-studio|jetbrains|intellij|idea|datagrip|rider|phpstorm|rubymine|qtcreator|kate|kwrite|lapce|helix)/, prio: 10, glyph: "\uf121" },
        { re: /(geany|mousepad|gedit|gnome-text-editor|leafpad|featherpad)/, prio: 10, glyph: "\uf15c" },
        { re: /(postman|insomnia|bruno|hoppscotch)/, prio: 10, glyph: "\uf1e6" },
        { re: /(dbeaver|beekeeper|pgadmin)/, prio: 10, glyph: "\uf1c0" },
        { re: /(gitkraken|sublime_merge|gitahead|gitg|meld|kompare)/, prio: 10, glyph: "\uf1d3" },
        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(google-chrome|chromium|thorium|ungoogled-chromium)/, prio: 9, glyph: "\uf268" },
        { re: /(opera)/, prio: 9, glyph: "\uf26a" },
        { re: /(microsoft-edge|\bedge\b)/, prio: 9, glyph: "\uf282" },
        { re: /(\bzen\b|zen-browser|zen_browser|brave|vivaldi|tor-browser|torbrowser|qutebrowser|epiphany|falkon|midori|nyxt)/, prio: 9, glyph: "\uf0ac" },
        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord|dorion)/, prio: 8, glyph: "\uf1d8" },
        { re: /(whatsapp|wasistlos|zapzap)/, prio: 8, glyph: "\uf232" },
        { re: /(slack)/, prio: 8, glyph: "\uf198" },
        { re: /(signal|element|nheko|fractal|cinny|mattermost|rocketchat|zulip|hexchat|weechat)/, prio: 8, glyph: "\uf086" },
        { re: /(skype|viber|\bteams\b|teams-for-linux|\bzoom\b)/, prio: 8, glyph: "\uf03d" },
        { re: /(thunderbird|betterbird|geary|evolution|mailspring|kmail|claws-mail)/, prio: 8, glyph: "\uf0e0" },
        { re: /(spotify)/, prio: 7, glyph: "\uf1bc" },
        { re: /(youtube-music|freetube|pear-desktop)/, prio: 7, glyph: "\uf16a" },
        { re: /(mpv)/, prio: 7, glyph: "\uf144" },
        { re: /(vlc|celluloid|haruna|smplayer|totem|dragon|clapper|stremio|kodi|plex)/, prio: 7, glyph: "\uf008" },
        { re: /(cider|amberol|rhythmbox|elisa|lollypop|strawberry|clementine|audacious|deadbeef|feishin|tauon)/, prio: 7, glyph: "\uf001" },
        { re: /(audacity|tenacity|ardour|lmms|reaper|bitwig|calf|carla)/, prio: 7, glyph: "\uf1de" },
        { re: /(steam)/, prio: 6, glyph: "\uf1b6" },
        { re: /(prismlauncher|minecraft|modrinth|atlauncher|multimc)/, prio: 6, glyph: "\uf1b2" },
        { re: /(lutris|heroic|gamescope|osu|bottles|wine|protontricks|retroarch|duckstation|pcsx2|rpcs3|dolphin-emu|yuzu|ryujinx|ppsspp|citra)/, prio: 6, glyph: "\uf11b" },
        { re: /(blender|freecad|openscad|prusaslicer|orcaslicer|cura)/, prio: 5, glyph: "\uf1b2" },
        { re: /(gimp|inkscape|krita|figma|aseprite|libresprite|pinta|mypaint)/, prio: 5, glyph: "\uf1fc" },
        { re: /(\bobs\b|obsproject|kdenlive|resolve|shotcut|openshot|pitivi|handbrake)/, prio: 5, glyph: "\uf03d" },
        { re: /(darktable|rawtherapee|digikam|loupe|gwenview|\beog\b|swayimg|\bfeh\b|\bimv\b|nomacs|ristretto|viewnior)/, prio: 5, glyph: "\uf03e" },
        { re: /(obsidian|logseq|notion|joplin|anytype|appflowy|trilium|standard-notes|xournalpp|rnote)/, prio: 4, glyph: "\uf249" },
        { re: /(zathura|okular|evince|papers|sioyek|mupdf|qpdfview)/, prio: 4, glyph: "\uf1c1" },
        { re: /(calibre|foliate|koreader|anki)/, prio: 4, glyph: "\uf02d" },
        { re: /(libreoffice|soffice|swriter|scalc|simpress|onlyoffice|desktopeditors|wps)/, prio: 4, glyph: "\uf15c" },
        { re: /(thunar|dolphin|nautilus|nemo|pcmanfm|caja|spacefm|doublecmd|krusader|yazi|ranger|\blf\b|\bmc\b|vifm|nnn)/, prio: 3, glyph: "\uf07b" },
        { re: /(file-roller|\bark\b|engrampa|xarchiver|peazip)/, prio: 3, glyph: "\uf1c6" },
        { re: /(keepassxc|1password|gnome-keyring|seahorse|bitwarden|wireguard|protonvpn|mullvad|openvpn)/, prio: 2, glyph: "\uf023" },
        { re: /(qbittorrent|transmission|deluge|fragments|motrix|aria2|nicotine)/, prio: 2, glyph: "\uf019" },
        { re: /(docker|podman|virt-manager|virtualbox|vmware|qemu|gnome-boxes)/, prio: 2, glyph: "\uf108" },
        { re: /(btop|htop|missioncenter|gnome-system-monitor|ksysguard|plasma-systemmonitor|resources)/, prio: 2, glyph: "\uf080" },
        { re: /(pavucontrol|easyeffects|helvum|qpwgraph|jamesdsp)/, prio: 2, glyph: "\uf028" },
        { re: /(blueman|overskride)/, prio: 2, glyph: "\uf293" },
        { re: /(nm-connection|nm-applet|iwgtk|wireshark)/, prio: 2, glyph: "\uf1eb" },
        { re: /(gparted|gnome-disks|partitionmanager|baobab|qdirstat|filelight|pamac|bauh|octopi|nwg-look|qt5ct|qt6ct|lxappearance|kvantummanager|timeshift|bleachbit|stacer|grub-customizer)/, prio: 2, glyph: "\uf0ad" },
        { re: /(ghostty|kitty|alacritty|wezterm|foot|konsole|gnome-terminal|ptyxis|tilix|terminator|xterm|urxvt|\bst\b|st-256color|rio|warp)/, prio: 1, glyph: "\uf120" }
    ]

    property var _appRuleCache: ({})
    property int _appRuleCacheCount: 0

    function lineMeta(prio: int): var {
        const m = metroLines[prio] || metroLines[0]
        return {
            prio: prio, code: m.code, name: m.name, shortLabel: m.shortLabel,
            jp: m.jp, color: m.color !== "" ? m.color : String(ovWindow.accent), tag: m.tag
        }
    }

    function matchAppRule(clsLower: string, titleLower: string): var {
        const cacheKey = clsLower + "\u0000" + titleLower
        const cached = _appRuleCache[cacheKey]
        if (cached !== undefined) {
            const lm = lineMeta(cached.prio)
            return { prio: cached.prio, glyph: cached.glyph, lineCode: lm.code, lineName: lm.name, lineColor: lm.color, lineJp: lm.jp, lineTag: lm.tag }
        }

        let best = fastClassMap[clsLower] || null
        if (!best) {
            for (let i = 0; i < appIconRules.length; i++) {
                const rule = appIconRules[i]
                if (rule.re.test(clsLower)) {
                    if (!best || rule.prio > best.prio) best = rule
                }
            }
        }
        if (!best && titleLower) {
            for (let i = 0; i < appIconRules.length; i++) {
                const rule = appIconRules[i]
                if (rule.re.test(titleLower)) {
                    if (!best || rule.prio > best.prio) best = rule
                }
            }
        }

        const prio = best ? best.prio : 0
        const glyph = (best && best.glyph !== "") ? best.glyph : "\uf2d0"
        if (_appRuleCacheCount > 256) { _appRuleCache = {}; _appRuleCacheCount = 0 }
        _appRuleCache[cacheKey] = { prio: prio, glyph: glyph }
        _appRuleCacheCount++

        const lm = lineMeta(prio)
        return { prio: prio, glyph: glyph, lineCode: lm.code, lineName: lm.name, lineColor: lm.color, lineJp: lm.jp, lineTag: lm.tag }
    }

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false
        return from < to ? (h >= from && h < to) : (h >= from || h < to)
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff"
    }
    function glass(c: color, alpha: real): color {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)))
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)) }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms: int): int { return Math.round(ms * durMul) }
    function iconRadius(sz: real): real {
        if (iconKind === "circle") return sz / 2
        if (iconKind === "squircle") return Math.round(sz * 0.28)
        if (iconKind === "square") return Math.max(3, Math.round(sz * 0.14))
        return 0
    }
    function applyUiCfg(d: var): void {
        if (!d) return
        const ov = (d.componentOverrides && d.componentOverrides["overview"] && d.componentOverrides["overview"].enabled === true)
            ? d.componentOverrides["overview"] : null
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k]
            if (rawVal !== undefined && rawVal !== null && ovWindow[k] !== rawVal) ovWindow[k] = rawVal
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "overview") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                ovWindow.applyUiCfg(Theme._rawUiCfg)
            }
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ HYPRLAND, ТРАНЗИТНЫХ МАРШРУТОВ И SOFT-BODY DRAG  ======
    // =====================================================================
    property var clientsList: []
    property var monitorsMap: ({})
    property var wsWallMap: ({})
    property string defaultWall: ""
    property int thumbRevision: 0

    property string searchQuery: ""
    property int activeLineFilter: -1
    property int selectedWindowIdx: 0
    property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    property bool quickPeekActive: false
    property real expressPulse: 0.0

    property string draggedAddress: ""
    property string draggedAddrClean: ""
    property var draggedClientData: null
    property real dragGhostW: 232
    property real dragGhostH: 128
    property int dragSourceWsId: -1
    property string dragOrigin: ""
    property int hoveredWsId: -1
    property string hoveredTargetAddr: ""
    property var hoveredTargetClient: null
    property var transitWaypoints: []
    property var transitViaSet: ({})
    property var pinnedWaypoints: []
    property bool transitHoldMode: false
    property bool ctrlPressedDuringDrag: false
    property bool shiftPressedDuringDrag: false

    property real dragCursorX: 0
    property real dragCursorY: 0
    property real _prevFrameDragX: 0
    property real _prevFrameDragY: 0
    property real dragVelX: 0
    property real dragVelY: 0

    property var tileRegistry: ({})
    property var _cachedTileRects: []
    property var filteredClients: []
    property var clientsByWs: ({ 1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: [], 8: [], 9: [] })
    property var indexByAddr: ({})
    property var waylandByAddr: ({})
    property var activeLinePrios: []

    readonly property bool hasSearchOrFilter: searchQuery.trim() !== "" || activeLineFilter !== -1
    readonly property var currentSelectedClient: (filteredClients.length > 0 && selectedWindowIdx >= 0 && selectedWindowIdx < filteredClients.length)
        ? filteredClients[selectedWindowIdx] : null
    readonly property string currentSelectedAddr: currentSelectedClient ? String(currentSelectedClient._addrClean || "") : ""

    onTransitWaypointsChanged: {
        const s = {}
        for (let i = 0; i < transitWaypoints.length; i++) s[transitWaypoints[i]] = true
        transitViaSet = s
    }

    function normalizeAddr(rawAddr: string): string {
        const s = String(rawAddr || "").trim()
        if (s === "") return ""
        return s.startsWith("0x") ? s : ("0x" + s)
    }

    function registerWinTile(addrClean: string, tileItem: var): void {
        if (!addrClean || !tileItem) return
        tileRegistry[addrClean] = tileItem
    }

    function unregisterWinTile(addrClean: string, tileItem: var): void {
        if (!addrClean) return
        if (tileRegistry[addrClean] === tileItem) delete tileRegistry[addrClean]
    }

    function isWaypointPinned(wsId: int): bool {
        return pinnedWaypoints.indexOf(wsId) !== -1
    }

    function pinCurrentWaypoint(): void {
        if (draggedAddress === "" || hoveredWsId <= 0) return
        const ws = hoveredWsId
        const nextWp = transitWaypoints.slice()
        if (nextWp.length === 0 || nextWp[nextWp.length - 1] !== ws) {
            nextWp.push(ws)
            transitWaypoints = nextWp
        }
        if (pinnedWaypoints.indexOf(ws) === -1) {
            const nextPin = pinnedWaypoints.slice()
            nextPin.push(ws)
            pinnedWaypoints = nextPin
        }
        if (activeTransitCanvas.visible) activeTransitCanvas.requestPaint()
    }

    function recordTransitWaypoint(wsId: int): void {
        if (wsId <= 0) return
        const wp = transitWaypoints.slice()
        if (wp.length === 0) { wp.push(wsId); transitWaypoints = wp; return }
        const last = wp[wp.length - 1]
        if (last === wsId) return
        if (wp.length >= 2 && wp[wp.length - 2] === wsId && !isWaypointPinned(last)) {
            wp.pop(); transitWaypoints = wp; return
        }
        wp.push(wsId)
        if (wp.length > 14) wp.shift()
        transitWaypoints = wp
    }

    function snapshotTileRects(): void {
        let rects = []
        for (let addrKey in tileRegistry) {
            if (addrKey === draggedAddrClean) continue
            const tile = tileRegistry[addrKey]
            if (!tile || !tile.visible || !tile.modelData) continue
            const tl = tile.mapToItem(gridStage, 0, 0)
            rects.push({
                x: tl.x, y: tl.y, x2: tl.x + tile.width, y2: tl.y + tile.height,
                focusOrder: (tile.modelData.focusHistoryID !== undefined) ? tile.modelData.focusHistoryID : 0,
                client: tile.modelData
            })
        }
        _cachedTileRects = rects
    }

    function resolveDropTargets(containerX: real, containerY: real): void {
        if (draggedAddress === "") return
        const pt = container.mapToItem(gridStage, containerX, containerY)
        if (pt.x < 0 || pt.x > gridStage.width || pt.y < 0 || pt.y > gridStage.height) {
            if (hoveredWsId !== -1 || hoveredTargetAddr !== "") {
                hoveredWsId = -1
                hoveredTargetAddr = ""
                hoveredTargetClient = null
                if (activeTransitCanvas.visible) activeTransitCanvas.requestPaint()
            }
            return
        }

        const cw = (gridStage.width - 24) / 3
        const ch = (gridStage.height - 24) / 3
        const col = Math.max(0, Math.min(2, Math.floor(pt.x / (cw + 12))))
        const row = Math.max(0, Math.min(2, Math.floor(pt.y / (ch + 12))))
        const wsId = row * 3 + col + 1

        let changed = false
        if (hoveredWsId !== wsId) {
            hoveredWsId = wsId
            recordTransitWaypoint(wsId)
            changed = true
        }

        let matchedClient = null
        let bestFocusOrder = 999999
        for (let i = 0; i < _cachedTileRects.length; i++) {
            const r0 = _cachedTileRects[i]
            if (pt.x >= r0.x && pt.x <= r0.x2 && pt.y >= r0.y && pt.y <= r0.y2) {
                if (r0.focusOrder <= bestFocusOrder) {
                    bestFocusOrder = r0.focusOrder
                    matchedClient = r0.client
                }
            }
        }

        const nextTargetAddr = matchedClient ? matchedClient._addrClean : ""
        if (hoveredTargetAddr !== nextTargetAddr) {
            hoveredTargetAddr = nextTargetAddr
            hoveredTargetClient = matchedClient
            changed = true
        }
        if (changed && activeTransitCanvas.visible) activeTransitCanvas.requestPaint()
    }

    function beginDrag(client: var, sourceWsId: int, origin: string, containerX: real, containerY: real): void {
        if (!client) return
        quickPeekActive = false
        draggedAddress = String(client.address || "")
        draggedAddrClean = String(client._addrClean || "")
        draggedClientData = client
        const regTile = tileRegistry[draggedAddrClean]
        dragGhostW = (regTile && regTile.width > 40) ? Math.round(regTile.width) : 232
        dragGhostH = (regTile && regTile.height > 40) ? Math.round(regTile.height) : 128
        dragSourceWsId = sourceWsId
        dragOrigin = origin
        dragCursorX = containerX
        dragCursorY = containerY
        _prevFrameDragX = containerX
        _prevFrameDragY = containerY
        dragVelX = 0
        dragVelY = 0
        hoveredWsId = sourceWsId
        hoveredTargetAddr = ""
        hoveredTargetClient = null
        transitWaypoints = sourceWsId > 0 ? [sourceWsId] : []
        pinnedWaypoints = []
        snapshotTileRects()
        if (activeTransitCanvas.visible) activeTransitCanvas.requestPaint()
    }

    function updateDrag(containerX: real, containerY: real, modifiers: int): void {
        if (draggedAddress === "") return
        dragCursorX = containerX
        dragCursorY = containerY
        ctrlPressedDuringDrag = !!(modifiers & Qt.ControlModifier)
        shiftPressedDuringDrag = !!(modifiers & Qt.ShiftModifier)
        resolveDropTargets(containerX, containerY)
    }

    function resetDragState(): void {
        draggedAddress = ""
        draggedAddrClean = ""
        draggedClientData = null
        dragSourceWsId = -1
        dragOrigin = ""
        hoveredWsId = -1
        hoveredTargetAddr = ""
        hoveredTargetClient = null
        transitWaypoints = []
        pinnedWaypoints = []
        _cachedTileRects = []
        ctrlPressedDuringDrag = false
        shiftPressedDuringDrag = false
        dragVelX = 0
        dragVelY = 0
    }

    function finishDrag(modifiers: int): void {
        if (draggedAddress === "") { resetDragState(); return }
        const addr = draggedAddress
        const targetClient = hoveredTargetClient
        const targetWs = hoveredWsId
        const srcWs = dragSourceWsId
        const ctrlHeld = !!(modifiers & Qt.ControlModifier) || ctrlPressedDuringDrag
        const holdSeries = transitHoldMode || !!(modifiers & Qt.ShiftModifier) || shiftPressedDuringDrag
        resetDragState()
        if (targetClient && !holdSeries) dropWindowOntoWindow(addr, targetClient, ctrlHeld)
        else if (targetWs > 0 && targetWs !== srcWs) moveWindowToWorkspace(addr, targetWs)
    }

    function rebuildWaylandIndex(): void {
        let map = {}
        let hyprTops = modelToArray(Hyprland.toplevels)
        for (let i = 0; i < hyprTops.length; i++) {
            let ht = hyprTops[i]
            if (!ht || !ht.wayland) continue
            let addr = String(ht.address || "").replace(/^0x/i, "").toLowerCase()
            if (addr !== "") map[addr] = ht.wayland
        }
        waylandByAddr = map
    }

    function matchesTokensList(c: var, tokens: var): bool {
        for (let i = 0; i < tokens.length; i++) {
            const tok = tokens[i]
            if (tok === "") continue
            if (tok.startsWith("@")) {
                const wsNum = parseInt(tok.slice(1))
                if (!isNaN(wsNum) && c._wsId !== wsNum) return false
            } else if (tok.startsWith("#")) {
                const tag = tok.slice(1)
                if (tag !== "" && c._lineTag !== tag && c._lineCode.toLowerCase() !== tag) return false
            } else if (tok === ":float") {
                if (!c.floating) return false
            } else if (tok === ":xwayland") {
                if (!c.xwayland) return false
            } else if (tok === ":pin") {
                if (!c.pinned) return false
            } else if (tok.startsWith(":")) {
                const pidStr = tok.slice(1)
                if (pidStr !== "" && String(c.pid || "").indexOf(pidStr) === -1) return false
            } else {
                if (c._searchText.indexOf(tok) === -1) return false
            }
        }
        return true
    }

    function rebuildFilteredState(): void {
        const q = searchQuery.trim().toLowerCase()
        const tokens = q === "" ? [] : q.split(/\s+/)
        const hasTokens = tokens.length > 0
        const list = []
        const byWs = { 1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: [], 8: [], 9: [] }
        const idxMap = {}
        const seenPrios = {}

        for (let i = 0; i < clientsList.length; i++) {
            const c = clientsList[i]
            if (!c) continue
            seenPrios[c._prio] = true
            if (activeLineFilter !== -1 && c._prio !== activeLineFilter) continue
            if (hasTokens && !matchesTokensList(c, tokens)) continue
            const idx = list.length
            list.push(c)
            idxMap[c._addrClean] = idx
            if (byWs[c._wsId]) byWs[c._wsId].push(c)
        }

        const prios = []
        for (let p = 10; p >= 0; p--) {
            if (seenPrios[p]) prios.push(p)
        }
        activeLinePrios = prios
        filteredClients = list
        clientsByWs = byWs
        indexByAddr = idxMap
        if (selectedWindowIdx >= list.length) selectedWindowIdx = Math.max(0, list.length - 1)
        if (ovWindow.visible) staticMetroCanvas.requestPaint()
    }

    onSearchQueryChanged: rebuildFilteredState()
    onActiveLineFilterChanged: rebuildFilteredState()

    onVisibleChanged: {
        if (!visible) {
            openAnimTimer.stop()
            refreshDelayTimer.stop()
            postLaunchRefreshTimer.stop()
            resetDragState()
            quickPeekActive = false
            waylandByAddr = ({})
            tileRegistry = ({})
        } else {
            sharedCardMask.scheduleUpdate()
            staticMetroCanvas.requestPaint()
        }
    }

    function initOverview(): void {
        instantHide = false
        if (colorMode === "auto") nowHour = new Date().getHours()
        searchQuery = ""
        activeLineFilter = -1
        selectedWindowIdx = 0
        resetDragState()
        quickPeekActive = false
        bootScanProgress = 0.0
        uiCfgFile.reload()
        wsWallFile.reload()
        rebuildWaylandIndex()
        refreshHyprState()
        openAnimTimer.restart()
    }

    Component.onCompleted: {
        if (SystemState.overviewOpen) initOverview()
        else uiCfgFile.reload()
    }

    Component.onDestruction: {
        openAnimTimer.stop()
        refreshDelayTimer.stop()
        postLaunchRefreshTimer.stop()
        bootScanAnim.stop()
        expressPulseAnim.stop()
        hyprQueryProc.running = false
        thumbExtractProc.running = false
    }

    Connections {
        target: SystemState
        function onOverviewOpenChanged() {
            if (SystemState.overviewOpen) {
                ovWindow.initOverview()
            } else {
                openAnimTimer.stop()
                ovWindow.animShown = false
                ovWindow.resetDragState()
                ovWindow.quickPeekActive = false
            }
        }
    }

    // =====================================================================
    // ===  НАТИВНЫЕ КОМАНДЫ HYPRLAND (через C++20 overview_helper сокет)  ==
    // =====================================================================
    function closeOverview(): void {
        quickPeekActive = false
        SystemState.overviewOpen = false
    }

    function refreshHyprState(): void {
        if (!hyprQueryProc.running) hyprQueryProc.running = true
    }

    function openAppearanceSettings(): void {
        ovWindow.instantHide = true
        closeOverview()
        if (typeof SystemState.openSettingsTab === "function") {
            SystemState.openSettingsTab("appearance")
        } else {
            Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "openTab", "appearance"])
        }
    }

    function focusClient(client: var): void {
        if (!client) return
        const addr = normalizeAddr(client.address)
        const targetWs = client._wsId || -1
        const waylandWin = waylandByAddr[client._addrClean] || null

        ovWindow.instantHide = true
        closeOverview()

        Qt.callLater(() => {
            if (addr !== "") Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + addr])
            else if (targetWs > 0) Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(targetWs)])
            if (waylandWin && typeof waylandWin.activate === "function") waylandWin.activate()
        })
    }

    function closeWindow(rawAddr: string): void {
        const addr = normalizeAddr(rawAddr)
        if (addr === "") return
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr])
        refreshDelayTimer.restart()
    }

    function forceKillWindow(pid: int, rawAddr: string): void {
        if (pid > 0) {
            Quickshell.execDetached(["kill", "-9", String(pid)])
            refreshDelayTimer.restart()
        } else if (rawAddr) {
            closeWindow(rawAddr)
        }
    }

    function switchWorkspace(wsId: int): void {
        if (wsId < 1) return
        ovWindow.instantHide = true
        closeOverview()
        Qt.callLater(() => Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(wsId)]))
    }

    function moveWindowToWorkspace(rawAddr: string, wsId: int): void {
        const addr = normalizeAddr(rawAddr)
        if (addr === "" || wsId < 1) return
        const clean = addr.replace(/^0x/i, "").toLowerCase()

        const nextList = clientsList.slice()
        for (let i = 0; i < nextList.length; i++) {
            if (nextList[i] && nextList[i]._addrClean === clean) {
                nextList[i]._wsId = wsId
                if (nextList[i].workspace) nextList[i].workspace.id = wsId
                break
            }
        }
        clientsList = nextList
        rebuildFilteredState()

        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr])
        refreshDelayTimer.restart()
    }

    function dropWindowOntoWindow(draggedRawAddr: string, targetClient: var, ctrlHeld: bool): void {
        const dAddr = normalizeAddr(draggedRawAddr)
        if (dAddr === "" || !targetClient) return
        const tAddr = normalizeAddr(targetClient.address)
        const targetWs = targetClient._wsId || 1
        const waylandWin = waylandByAddr[dAddr.replace(/^0x/i, "").toLowerCase()] || null

        ovWindow.instantHide = true
        closeOverview()

        const batch = ctrlHeld
            ? ("dispatch movetoworkspace " + String(targetWs) + ",address:" + dAddr +
               " ; dispatch focuswindow address:" + tAddr +
               " ; dispatch focuswindow address:" + dAddr)
            : ("dispatch movetoworkspace " + String(targetWs) + ",address:" + dAddr +
               " ; dispatch focuswindow address:" + dAddr +
               " ; dispatch fullscreen 1")

        Qt.callLater(() => {
            Quickshell.execDetached([ovWindow.helperBin, "batch", batch])
            if (waylandWin && typeof waylandWin.activate === "function") waylandWin.activate()
        })
    }

    function dispatchAppOnWorkspace(wsId: int, binList: var): void {
        if (!binList || binList.length === 0) return
        const targetWs = (wsId && wsId > 0) ? wsId : ovWindow.activeWsId
        Quickshell.execDetached([ovWindow.helperBin, "launch-ws", String(targetWs)].concat(binList))
        refreshDelayTimer.restart()
        postLaunchRefreshTimer.restart()
    }

    function swapWorkspaces(wsA: int, wsB: int): void {
        if (wsA < 1 || wsB < 1 || wsA === wsB) return
        const listA = clientsByWs[wsA] || emptyList
        const listB = clientsByWs[wsB] || emptyList
        const cmds = []
        for (let i = 0; i < listA.length; i++) {
            const addr = normalizeAddr(listA[i].address)
            if (addr !== "") cmds.push("dispatch movetoworkspacesilent " + String(wsB) + ",address:" + addr)
        }
        for (let j = 0; j < listB.length; j++) {
            const addr = normalizeAddr(listB[j].address)
            if (addr !== "") cmds.push("dispatch movetoworkspacesilent " + String(wsA) + ",address:" + addr)
        }
        if (cmds.length > 0) {
            Quickshell.execDetached([ovWindow.helperBin, "batch", cmds.join(" ; ")])
            refreshDelayTimer.restart()
        }
    }

    function clearWorkspace(wsId: int): void {
        const list = clientsByWs[wsId] || emptyList
        const cmds = []
        for (let i = 0; i < list.length; i++) {
            const addr = normalizeAddr(list[i].address)
            if (addr !== "") cmds.push("dispatch closewindow address:" + addr)
        }
        if (cmds.length > 0) {
            Quickshell.execDetached([ovWindow.helperBin, "batch", cmds.join(" ; ")])
            refreshDelayTimer.restart()
        }
    }

    function applyWindowModifier(rawAddr: string, dispatcher: string): void {
        const addr = normalizeAddr(rawAddr)
        if (addr === "") return
        Quickshell.execDetached([
            ovWindow.helperBin, "batch",
            "dispatch focuswindow address:" + addr + " ; dispatch " + dispatcher
        ])
        refreshDelayTimer.restart()
    }

    function cycleOpacityPreset(): void {
        if (userOpacityOverride < 0) userOpacityOverride = 0.35
        else if (userOpacityOverride < 0.55) userOpacityOverride = 0.72
        else if (userOpacityOverride < 0.88) userOpacityOverride = 0.96
        else userOpacityOverride = -1
    }

    function isVideoPath(p: string): bool {
        return /\.(mp4|mkv|webm|mov|avi|gif)$/i.test(p || "")
    }

    function videoThumbPath(p: string): string {
        let base = (p || "").split("/").pop().replace(/[^a-zA-Z0-9._-]/g, "_")
        return homeDir + "/.cache/devx-wall-thumbs/" + base + ".jpg"
    }

    function extractMissingVideoThumbs(): void {
        let paths = []
        if (isVideoPath(defaultWall)) paths.push(defaultWall)
        for (let k in wsWallMap) {
            let v = wsWallMap[k]
            if (isVideoPath(v) && paths.indexOf(v) === -1) paths.push(v)
        }
        if (paths.length === 0) return
        thumbExtractProc.command = [ovWindow.helperBin, "thumbs", homeDir + "/.cache/devx-wall-thumbs"].concat(paths)
        if (!thumbExtractProc.running) thumbExtractProc.running = true
    }

    function wallForWorkspace(wsId: int): string {
        if (!ovWindow.visible) return ""
        const _rev = thumbRevision
        let p = wsWallMap[String(wsId)] || defaultWall || ""
        if (isVideoPath(p)) p = videoThumbPath(p)
        if (!p) p = homeDir + "/.cache/devx-current-wall.img"
        return p.startsWith("file://") ? p : ("file://" + p)
    }

    function modelToArray(m: var): var {
        if (!m) return []
        if (m.values !== undefined) return m.values
        let arr = []
        if (typeof m.count === "number" && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) arr.push(m.get(i))
        }
        return arr
    }

    // =====================================================================
    // ===  ПРОЦЕССЫ, ТАЙМЕРЫ И ПОКАДРОВЫЙ ТРЕКИНГ СКОРОСТИ WOBBLE  =========
    // =====================================================================
    Timer {
        id: uiCfgReloadDebounce
        interval: 45
        onTriggered: uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: ovWindow.uiCfgPath
        watchChanges: true
        blockLoading: false
        property string _lastUiCfgRaw: ""
        onFileChanged: uiCfgReloadDebounce.restart()
        onLoaded: {
            const raw = (text() || "").trim()
            if (!raw || raw === _lastUiCfgRaw) return
            _lastUiCfgRaw = raw
            try { ovWindow.applyUiCfg(JSON.parse(raw)) } catch (e) {}
        }
    }

    FileView {
        id: wsWallFile
        path: ovWindow.homeDir + "/.cache/devx-wall-ws.json"
        watchChanges: true
        blockLoading: false
        onFileChanged: reload()
        onLoaded: {
            try {
                let parsed = JSON.parse(text().trim() || "{}")
                ovWindow.defaultWall = parsed.defaultWall || ""
                ovWindow.wsWallMap = parsed.workspaces || {}
                ovWindow.extractMissingVideoThumbs()
            } catch (e) {}
        }
    }

    Timer {
        id: openAnimTimer
        interval: 16
        repeat: false
        onTriggered: {
            if (!SystemState.overviewOpen) return
            ovWindow.animShown = true
            if (ovWindow.fxHeavy) bootScanAnim.restart()
            ovTopBar.searchInput.forceActiveFocus()
        }
    }

    Timer {
        id: refreshDelayTimer
        interval: 140
        onTriggered: if (ovWindow.visible) ovWindow.refreshHyprState()
    }

    Timer {
        id: postLaunchRefreshTimer
        interval: 700
        onTriggered: if (ovWindow.visible) ovWindow.refreshHyprState()
    }

    FrameAnimation {
        id: softBodyFrameAnim
        running: ovWindow.visible && ovWindow.draggedAddress !== "" && ovWindow.fxHeavy
        onTriggered: {
            const dx = ovWindow.dragCursorX - ovWindow._prevFrameDragX
            const dy = ovWindow.dragCursorY - ovWindow._prevFrameDragY
            ovWindow._prevFrameDragX = ovWindow.dragCursorX
            ovWindow._prevFrameDragY = ovWindow.dragCursorY
            ovWindow.dragVelX = dx
            ovWindow.dragVelY = dy
        }
    }

    NumberAnimation {
        id: bootScanAnim
        target: ovWindow
        property: "bootScanProgress"
        from: 0.0
        to: 1.0
        duration: 480
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: expressPulseAnim
        target: ovWindow
        property: "expressPulse"
        from: 0.0
        to: 1.0
        duration: 680
        loops: Animation.Infinite
        running: ovWindow.visible && ovWindow.fxHeavy && ovWindow.draggedAddress !== "" &&
                 (ovWindow.transitWaypoints.length > 1 || (ovWindow.hoveredWsId > 0 && ovWindow.hoveredWsId !== ovWindow.dragSourceWsId))
        onRunningChanged: if (running && activeTransitCanvas.visible) activeTransitCanvas.requestPaint()
    }

    onExpressPulseChanged: if (activeTransitCanvas.visible) activeTransitCanvas.requestPaint()

    Process {
        id: thumbExtractProc
        onExited: ovWindow.thumbRevision++
    }

    Process {
        id: hyprQueryProc
        command: [ovWindow.helperBin, "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim() || "{}")
                    const mMap = {}
                    const mons = data.monitors || []
                    for (let i = 0; i < mons.length; i++) {
                        const m = mons[i]
                        mMap[m.id] = {
                            x: m.x || 0, y: m.y || 0,
                            w: Math.max(1, m.width || 1920),
                            h: Math.max(1, m.height || 1080)
                        }
                    }
                    ovWindow.monitorsMap = mMap

                    const normalized = []
                    const rawClients = data.clients || []
                    for (let j = 0; j < rawClients.length; j++) {
                        const c = rawClients[j]
                        if (!c || !c.mapped || c.hidden || !c.workspace || c.workspace.id <= 0) continue
                        const clsLower = (c.class || "").toLowerCase()
                        const titleLower = (c.title || "").toLowerCase()
                        const wsId = c.workspace.id
                        const rule = ovWindow.matchAppRule(clsLower, titleLower)
                        c._wsId = wsId
                        c._addrClean = String(c.address || "").replace(/^0x/i, "").toLowerCase()
                        c._prio = rule.prio
                        c._glyph = rule.glyph
                        c._accent = rule.lineColor
                        c._lineCode = rule.lineCode
                        c._lineName = rule.lineName
                        c._lineJp = rule.lineJp
                        c._lineTag = rule.lineTag
                        c._searchText = titleLower + "\n" + clsLower + "\nws " + wsId + "\n" + rule.lineCode.toLowerCase() + "\n" + rule.lineTag
                        normalized.push(c)
                    }
                    normalized.sort((a, b) => (a._wsId - b._wsId) || (a.focusHistoryID - b.focusHistoryID))

                    ovWindow.clientsList = normalized
                    if (data.active && data.active.id) ovWindow.activeWsId = data.active.id
                    ovWindow.rebuildWaylandIndex()
                    ovWindow.rebuildFilteredState()
                } catch (e) {
                    console.warn("Overview query parse failed:", e)
                }
            }
        }
    }

    // =====================================================================
    // ===  ФОНОВЫЙ ЗАТЕМНИТЕЛЬ И ГЛАВНОЕ ОКНО BLUEPRINT  ==================
    // =====================================================================
    Rectangle {
        id: backdropDimmer
        anchors.fill: parent
        color: ovWindow.cBackdrop
        opacity: ovWindow.animShown ? 1.0 : 0.0
        visible: opacity > 0.001
        Behavior on opacity { enabled: ovWindow.animWindow && !ovWindow.perfMode; NumberAnimation { duration: ovWindow.dur(190); easing.type: ovWindow.easeStd } }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: ovWindow.closeOverview()
        }
    }

    FocusScope {
        id: containerBox
        readonly property real designW: 1320
        readonly property real designH: 810
        readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 48) / designW, (parent.height - 56) / designH, ovWindow.winScale))
        anchors.centerIn: parent
        width: designW
        height: designH
        scale: fitScale
        transformOrigin: Item.Center
        focus: true

        Keys.onReturnPressed: { if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient) }
        Keys.onEnterPressed: { if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient) }
        Keys.onEscapePressed: {
            if (ovWindow.draggedAddress !== "") ovWindow.resetDragState()
            else if (ovWindow.quickPeekActive) ovWindow.quickPeekActive = false
            else ovWindow.closeOverview()
        }
        Keys.onPressed: (event) => {
            ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
            ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

            if (ovWindow.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                ovWindow.pinCurrentWaypoint()
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_Space && !event.isAutoRepeat && !ovTopBar.searchInput.activeFocus && ovWindow.currentSelectedClient) {
                ovWindow.quickPeekActive = true; event.accepted = true
            } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                ovWindow.switchWorkspace(event.key - Qt.Key_F1 + 1); event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                ovWindow.switchWorkspace(event.key - Qt.Key_0); event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_F && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "togglefloating"); event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "pin"); event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "fullscreen 1"); event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && ovWindow.filteredClients.length > 0) {
                ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length; event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && ovWindow.filteredClients.length > 0) {
                ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length; event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                ovWindow.forceKillWindow(ovWindow.currentSelectedClient.pid, ovWindow.currentSelectedClient.address); event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                ovWindow.closeWindow(ovWindow.currentSelectedClient.address); event.accepted = true
            }
        }
        Keys.onReleased: (event) => {
            ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
            ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                ovWindow.quickPeekActive = false
                event.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: ovWindow.rad28
            color: ovWindow.cContainerBg
            border.width: 1.5
            border.color: ovWindow.cContainerBorder
            clip: ovWindow.bootScanProgress > 0.01 && ovWindow.bootScanProgress < 0.99
            layer.enabled: containerOpacityAnim.running || containerScaleAnim.running

            opacity: ovWindow.animShown ? 1.0 : 0.0
            scale: (ovWindow.animShown || !ovWindow.animWindow) ? 1.0 : ovWindow.mot.openScale
            transform: Translate {
                y: (ovWindow.animShown || !ovWindow.animWindow) ? 0 : ovWindow.mot.openY
                Behavior on y { enabled: ovWindow.animWindow && !ovWindow.perfMode; NumberAnimation { duration: ovWindow.dur(320); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }
            }
            Behavior on opacity {
                enabled: ovWindow.animWindow && !ovWindow.perfMode
                NumberAnimation { id: containerOpacityAnim; duration: ovWindow.dur(200); easing.type: ovWindow.easeStd }
            }
            Behavior on scale {
                enabled: ovWindow.animWindow && !ovWindow.perfMode
                NumberAnimation { id: containerScaleAnim; duration: ovWindow.dur(300); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot }
            }

            // Ленивый слой TikTok Edit × Manga
            Loader {
                id: ovChromeLoader
                anchors.fill: parent
                z: 88
                active: ovWindow.visible && !ovWindow.perfMode
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        id: ovEditChrome
                        accent: ovWindow.accent
                        radius: container.radius
                        isDark: ovWindow.isDark
                        perfMode: ovWindow.perfMode
                        fxEnabled: ovWindow.animWindow
                        durMul: ovWindow.durMul
                        tagText: ""
                        Connections {
                            target: ovWindow
                            function onAnimShownChanged() {
                                if (ovWindow.animShown) ovEditChrome.triggerImpact()
                            }
                        }
                    }
                }
            }

            // Dual-Rim Blueprint Frame
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(0, container.radius - 2)
                color: "transparent"
                border.width: 1
                border.color: ovWindow.cDualRimBorder
                z: 1
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                z: 0
                onClicked: containerBox.forceActiveFocus()
            }

            // Ленивая кэшированная инженерная сетка чертежа
            Loader {
                anchors.fill: parent
                z: 0
                active: ovWindow.visible && !ovWindow.perfMode
                sourceComponent: Component {
                    Canvas {
                        id: blueprintGridCanvas
                        renderStrategy: Canvas.Cooperative
                        layer.enabled: true

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Connections {
                            target: ovWindow
                            function onIsDarkChanged() { blueprintGridCanvas.requestPaint() }
                            function onAccentChanged() { blueprintGridCanvas.requestPaint() }
                            function onCTextChanged() { blueprintGridCanvas.requestPaint() }
                        }

                        onPaint: {
                            if (width < 20 || height < 20) return
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            const minor = 24, major = 120
                            const baseCol = ovWindow.cText

                            ctx.lineWidth = 1
                            ctx.strokeStyle = Qt.alpha(baseCol, 0.038)
                            ctx.beginPath()
                            for (let x = 0; x < width; x += minor) { ctx.moveTo(x + 0.5, 0); ctx.lineTo(x + 0.5, height) }
                            for (let y = 0; y < height; y += minor) { ctx.moveTo(0, y + 0.5); ctx.lineTo(width, y + 0.5) }
                            ctx.stroke()

                            ctx.strokeStyle = Qt.alpha(baseCol, 0.085)
                            ctx.beginPath()
                            for (let x2 = 0; x2 < width; x2 += major) { ctx.moveTo(x2 + 0.5, 0); ctx.lineTo(x2 + 0.5, height) }
                            for (let y2 = 0; y2 < height; y2 += major) { ctx.moveTo(0, y2 + 0.5); ctx.lineTo(width, y2 + 0.5) }
                            ctx.stroke()

                            ctx.strokeStyle = Qt.alpha(ovWindow.accent, 0.34)
                            ctx.lineWidth = 1.25
                            const pts = [[18, 18], [width - 18, 18], [18, height - 18], [width - 18, height - 18]]
                            ctx.beginPath()
                            for (let i = 0; i < pts.length; i++) {
                                const px = pts[i][0], py = pts[i][1]
                                ctx.moveTo(px - 6, py); ctx.lineTo(px + 6, py)
                                ctx.moveTo(px, py - 6); ctx.lineTo(px, py + 6)
                            }
                            ctx.stroke()
                        }
                    }
                }
            }

            // Сканирующий луч (GPU Translate)
            Rectangle {
                id: bootScanBeam
                visible: ovWindow.visible && ovWindow.fxHeavy && ovWindow.bootScanProgress > 0.01 && ovWindow.bootScanProgress < 0.99
                y: 0
                width: 96
                height: container.height
                z: 2
                transform: Translate {
                    x: Math.round(container.width * ovWindow.bootScanProgress - bootScanBeam.width / 2)
                }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: ovWindow.cAccent14 }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Инженерные метки по углам чертежа
            Text {
                anchors.left: parent.left; anchors.bottom: parent.bottom
                anchors.leftMargin: 22; anchors.bottomMargin: 6
                text: ovWindow.draggedAddress !== ""
                    ? "DRAG: RMB / SPACE / T PIN VIA   ·   SHIFT: HOLD OVERVIEW   ·   CTRL+DROP ON WIN: TILE SPLIT"
                    : "SEC-A1 // GRID 1:100   ·   SPACE: QUICK PEEK   ·   ALT+1..9: JUMP   ·   DRAG ANY WINDOW TO REROUTE"
                textFormat: Text.PlainText
                font.family: ovWindow.fontMono; font.pixelSize: 9
                color: ovWindow.draggedAddress !== "" ? ovWindow.cYamanote : ovWindow.cTextDim72
                z: 4
            }
            Text {
                anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.rightMargin: 22; anchors.bottomMargin: 6
                text: "YAMANOTE RING // TRANSIT CONTROL"
                textFormat: Text.PlainText
                font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true
                color: ovWindow.cYamanote88
                z: 4
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                anchors.bottomMargin: 22
                spacing: 12
                z: 3

                OverviewTopBar_UI { id: ovTopBar; host: ovWindow }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    Item {
                        id: gridStage
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        onWidthChanged: if (ovWindow.visible) sharedCardMask.scheduleUpdate()
                        onHeightChanged: if (ovWindow.visible) sharedCardMask.scheduleUpdate()

                        function stationCenter(wsId: int): var {
                            const col = (wsId - 1) % 3
                            const row = Math.floor((wsId - 1) / 3)
                            const cw = (width - 24) / 3
                            const ch = (height - 24) / 3
                            return { x: col * (cw + 12) + cw / 2, y: row * (ch + 12) + ch / 2 }
                        }

                        function drawOctilinear(ctx: var, p1: var, p2: var, offset: real): void {
                            const dx = p2.x - p1.x, dy = p2.y - p1.y
                            const sx = dx >= 0 ? 1 : -1, sy = dy >= 0 ? 1 : -1
                            const ax = Math.abs(dx), ay = Math.abs(dy)
                            const ox = offset * (ay > ax ? 1 : 0.5)
                            const oy = offset * (ax >= ay ? 1 : 0.5)
                            ctx.beginPath()
                            ctx.moveTo(p1.x + ox, p1.y + oy)
                            if (ax > 4 && ay > 4) {
                                const diag = Math.min(ax, ay) * 0.45
                                ctx.lineTo(p1.x + ox + sx * diag, p1.y + oy + sy * diag)
                                ctx.lineTo(p2.x + ox - sx * diag * 0.3, p2.y + oy - sy * diag * 0.3)
                            }
                            ctx.lineTo(p2.x + ox, p2.y + oy)
                            ctx.stroke()
                        }

                        ShaderEffectSource {
                            id: sharedCardMask
                            hideSource: true
                            live: false
                            visible: false
                            sourceItem: Rectangle {
                                width: Math.max(2, Math.floor((gridStage.width - 24) / 3) - 2)
                                height: Math.max(2, Math.floor((gridStage.height - 24) / 3) - 2)
                                radius: Math.max(0, ovWindow.rad22 - 1)
                                color: "#ffffff"
                            }
                        }

                        Connections {
                            target: ovWindow
                            function onRMulChanged() { if (ovWindow.visible) sharedCardMask.scheduleUpdate() }
                        }

                        // СЛОЙ 1: Статические ветки метро (кэшируются на GPU, не перерисовываются при Drag!)
                        Canvas {
                            id: staticMetroCanvas
                            anchors.fill: parent
                            visible: ovWindow.visible
                            renderStrategy: Canvas.Cooperative
                            layer.enabled: visible
                            z: 0

                            onWidthChanged: if (visible) requestPaint()
                            onHeightChanged: if (visible) requestPaint()
                            Connections {
                                target: ovWindow
                                function onIsDarkChanged() { if (staticMetroCanvas.visible) staticMetroCanvas.requestPaint() }
                                function onAccentChanged() { if (staticMetroCanvas.visible) staticMetroCanvas.requestPaint() }
                            }

                            onPaint: {
                                if (!ovWindow.visible || width < 40 || height < 40) return
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                const nodes = []
                                for (let prio = 10; prio >= 1; prio--) {
                                    if (ovWindow.activeLineFilter !== -1 && ovWindow.activeLineFilter !== prio) continue
                                    const wsWithLine = []
                                    for (let ws = 1; ws <= 9; ws++) {
                                        const arr = ovWindow.clientsByWs[ws] || ovWindow.emptyList
                                        for (let k = 0; k < arr.length; k++) {
                                            if (arr[k]._prio === prio) { wsWithLine.push(ws); break }
                                        }
                                    }
                                    if (wsWithLine.length < 2) continue
                                    const lm = ovWindow.lineMeta(prio)
                                    const offset = (prio - 5) * 3.2
                                    ctx.strokeStyle = Qt.alpha(lm.color, 0.72)
                                    ctx.lineWidth = 3.0
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"
                                    for (let i = 0; i < wsWithLine.length - 1; i++) {
                                        const a = gridStage.stationCenter(wsWithLine[i])
                                        const b = gridStage.stationCenter(wsWithLine[i + 1])
                                        gridStage.drawOctilinear(ctx, a, b, offset)
                                        nodes.push({ pt: a, ox: offset, oy: offset, color: lm.color })
                                        nodes.push({ pt: b, ox: offset, oy: offset, color: lm.color })
                                    }
                                }

                                for (let n = 0; n < nodes.length; n++) {
                                    const nd = nodes[n]
                                    const nx = nd.pt.x + (Math.abs(nd.ox) > 0 ? nd.ox * 0.5 : 0)
                                    const ny = nd.pt.y + (Math.abs(nd.oy) > 0 ? nd.oy * 0.5 : 0)
                                    ctx.beginPath()
                                    ctx.arc(nx, ny, 4.2, 0, Math.PI * 2)
                                    ctx.fillStyle = "#ffffff"
                                    ctx.fill()
                                    ctx.lineWidth = 2
                                    ctx.strokeStyle = nd.color
                                    ctx.stroke()
                                }
                            }
                        }

                        // СЛОЙ 2: Динамическая транзитная трасса (0% CPU в покое!)
                        Canvas {
                            id: activeTransitCanvas
                            anchors.fill: parent
                            visible: ovWindow.visible && ovWindow.draggedAddress !== ""
                            renderStrategy: Canvas.Cooperative
                            z: 0

                            function traceRoundRect(ctx: var, x: real, y: real, w: real, h: real, rad: real): void {
                                const rr = Math.min(rad, w / 2, h / 2)
                                ctx.beginPath()
                                ctx.moveTo(x + rr, y)
                                ctx.arcTo(x + w, y, x + w, y + h, rr)
                                ctx.arcTo(x + w, y + h, x, y + h, rr)
                                ctx.arcTo(x, y + h, x, y, rr)
                                ctx.arcTo(x, y, x + w, y, rr)
                                ctx.closePath()
                            }

                            function drawWaypointBadge(ctx: var, cx: real, cy: real, text: string, isPinned: bool): void {
                                ctx.font = "bold 9px 'JetBrainsMono Nerd Font'"
                                const bw = ctx.measureText(text).width + 12
                                const bh = 16
                                const bx = Math.max(4, Math.min(width - bw - 4, cx - bw / 2))
                                const by = Math.max(4, Math.min(height - bh - 4, cy + 12))
                                ctx.fillStyle = isPinned ? "#FF9500" : "#101318"
                                traceRoundRect(ctx, bx, by, bw, bh, 5)
                                ctx.fill()
                                ctx.lineWidth = 1.2
                                ctx.strokeStyle = isPinned ? "#ffffff" : "#80C241"
                                ctx.stroke()
                                ctx.fillStyle = isPinned ? "#101114" : "#80C241"
                                ctx.textAlign = "center"
                                ctx.textBaseline = "middle"
                                ctx.fillText(text, bx + bw / 2, by + bh / 2 + 0.5)
                            }

                            onPaint: {
                                if (!visible || width < 40 || height < 40) return
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                const route = ovWindow.transitWaypoints.slice()
                                if (ovWindow.hoveredWsId > 0 && (route.length === 0 || route[route.length - 1] !== ovWindow.hoveredWsId)) {
                                    route.push(ovWindow.hoveredWsId)
                                }
                                if (route.length < 2) return

                                const pts = []
                                for (let rIdx = 0; rIdx < route.length; rIdx++) pts.push(gridStage.stationCenter(route[rIdx]))

                                ctx.strokeStyle = Qt.alpha("#80C241", 0.25)
                                ctx.lineWidth = 9
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                for (let s = 0; s < pts.length - 1; s++) gridStage.drawOctilinear(ctx, pts[s], pts[s + 1], 0)

                                ctx.strokeStyle = Qt.alpha("#80C241", 0.95)
                                ctx.lineWidth = 3.6
                                for (let s2 = 0; s2 < pts.length - 1; s2++) gridStage.drawOctilinear(ctx, pts[s2], pts[s2 + 1], 0)

                                const pulseR = 7 + 3 * Math.sin(ovWindow.expressPulse * Math.PI * 2)
                                for (let w = 0; w < pts.length; w++) {
                                    const wsNum = route[w]
                                    const p = pts[w]
                                    const pinned = ovWindow.isWaypointPinned(wsNum)
                                    const isMid = (w > 0 && w < pts.length - 1) || pinned
                                    if (isMid) {
                                        ctx.beginPath()
                                        ctx.arc(p.x, p.y, pulseR, 0, Math.PI * 2)
                                        ctx.fillStyle = Qt.alpha(pinned ? "#FF9500" : "#80C241", 0.28)
                                        ctx.fill()
                                    }
                                    ctx.beginPath()
                                    ctx.arc(p.x, p.y, isMid ? 6 : 5, 0, Math.PI * 2)
                                    ctx.fillStyle = "#ffffff"
                                    ctx.fill()
                                    ctx.lineWidth = 2.5
                                    ctx.strokeStyle = pinned ? "#FF9500" : "#80C241"
                                    ctx.stroke()
                                    if (isMid) drawWaypointBadge(ctx, p.x, p.y, (pinned ? "PIN // " : "") + "VIA JY-0" + wsNum, pinned)
                                }

                                let totalLen = 0
                                const segLens = []
                                for (let g = 0; g < pts.length - 1; g++) {
                                    const d0 = Math.hypot(pts[g + 1].x - pts[g].x, pts[g + 1].y - pts[g].y)
                                    segLens.push(d0)
                                    totalLen += d0
                                }
                                if (totalLen > 1) {
                                    let targetDist = ovWindow.expressPulse * totalLen
                                    for (let g2 = 0; g2 < segLens.length; g2++) {
                                        if (targetDist <= segLens[g2] || g2 === segLens.length - 1) {
                                            const localT = segLens[g2] > 0 ? Math.max(0, Math.min(1, targetDist / segLens[g2])) : 0
                                            const px = pts[g2].x + (pts[g2 + 1].x - pts[g2].x) * localT
                                            const py = pts[g2].y + (pts[g2 + 1].y - pts[g2].y) * localT
                                            ctx.beginPath()
                                            ctx.arc(px, py, 10.5, 0, Math.PI * 2)
                                            ctx.fillStyle = Qt.alpha("#80C241", 0.30)
                                            ctx.fill()
                                            ctx.beginPath()
                                            ctx.arc(px, py, 6.0, 0, Math.PI * 2)
                                            ctx.fillStyle = "#ffffff"
                                            ctx.fill()
                                            ctx.lineWidth = 2.8
                                            ctx.strokeStyle = "#80C241"
                                            ctx.stroke()
                                            break
                                        }
                                        targetDist -= segLens[g2]
                                    }
                                }
                            }
                        }

                        GridLayout {
                            anchors.fill: parent
                            columns: 3
                            rowSpacing: 12
                            columnSpacing: 12
                            z: 1

                            Repeater {
                                model: 9

                                delegate: Rectangle {
                                    id: wsCard
                                    required property int index
                                    readonly property int wsId: index + 1
                                    readonly property bool isActiveWs: wsId === ovWindow.activeWsId
                                    readonly property bool isDropTarget: ovWindow.hoveredWsId === wsId && ovWindow.draggedAddress !== ""
                                    readonly property bool isTransitVia: ovWindow.draggedAddress !== "" && !isDropTarget && Boolean(ovWindow.transitViaSet[wsId]) && wsId !== ovWindow.dragSourceWsId
                                    readonly property string bgWallSource: ovWindow.wallForWorkspace(wsId)
                                    readonly property var wsClients: ovWindow.clientsByWs[wsId] || ovWindow.emptyList
                                    readonly property bool dimmedBySearch: ovWindow.hasSearchOrFilter && wsClients.length === 0
                                    readonly property real radialDist: Math.hypot((index % 3) - 1, Math.floor(index / 3) - 1)
                                    readonly property int dominantPrio: {
                                        if (wsClients.length === 0) return 0
                                        let best = 0
                                        for (let i = 0; i < wsClients.length; i++) {
                                            if (wsClients[i]._prio > best) best = wsClients[i]._prio
                                        }
                                        return best
                                    }
                                    readonly property var stationLine: ovWindow.lineMeta(dominantPrio)
                                    readonly property bool cardHovered: wsCardHover.hovered

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: ovWindow.rad22
                                    color: ovWindow.cCardBg
                                    border.width: (isDropTarget || isActiveWs || isTransitVia) ? 2 : Math.max(1, ovWindow.cardBorderW)
                                    border.color: isDropTarget ? ovWindow.cYamanote : (isTransitVia ? "#FF9500" : (isActiveWs ? ovWindow.accent : ovWindow.cText12))
                                    opacity: ovWindow.animShown ? (dimmedBySearch ? 0.30 : 1.0) : 0.0
                                    scale: (ovWindow.animShown || !ovWindow.fxHeavy) ? 1.0 : 0.88
                                    z: isDropTarget ? 12 : (isTransitVia ? 6 : 1)

                                    Behavior on opacity { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 180 + Math.round(wsCard.radialDist * 65); easing.type: Easing.OutCubic } }
                                    Behavior on scale { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 200 + Math.round(wsCard.radialDist * 70); easing.type: Easing.OutBack } }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        radius: wsCard.radius + 3
                                        color: "transparent"
                                        border.width: 2
                                        border.color: wsCard.isDropTarget ? ovWindow.cYamanote55 : (wsCard.isTransitVia ? ovWindow.cOrange45 : ovWindow.cAccent32)
                                        visible: ovWindow.fxHeavy && (wsCard.isActiveWs || wsCard.isDropTarget || wsCard.isTransitVia)
                                        z: -1
                                    }

                                    Image {
                                        id: wsBgImage
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: wsCard.bgWallSource
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(320, 200)
                                        visible: false
                                    }

                                    MultiEffect {
                                        anchors.fill: wsBgImage
                                        source: wsBgImage
                                        maskEnabled: ovWindow.visible && !ovWindow.perfMode && wsBgImage.status === Image.Ready
                                        maskSource: (ovWindow.visible && !ovWindow.perfMode && wsBgImage.status === Image.Ready) ? sharedCardMask : null
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1.0
                                        visible: ovWindow.visible && !ovWindow.perfMode && wsBgImage.status === Image.Ready
                                        opacity: ovWindow.isDark ? 0.42 : 0.30
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: Math.max(0, wsCard.radius - 1)
                                        color: ovWindow.cCardOverlay
                                    }

                                    Rectangle {
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                        anchors.leftMargin: 16; anchors.rightMargin: 16; anchors.bottomMargin: 2
                                        height: 2.5; radius: 1.25
                                        color: wsCard.stationLine.color
                                        opacity: wsCard.wsClients.length > 0 ? 0.78 : 0.18
                                        z: 4
                                    }

                                    HoverHandler { id: wsCardHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: false
                                        cursorShape: Qt.PointingHandCursor
                                        z: 0
                                        onClicked: ovWindow.switchWorkspace(wsCard.wsId)
                                    }

                                    // ШАПКА СТАНЦИИ
                                    RowLayout {
                                        id: wsCardHeader
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                        anchors.margins: 10
                                        height: 24
                                        spacing: 6
                                        z: 10

                                        Rectangle {
                                            Layout.preferredWidth: wsBadgeRow.implicitWidth + 14
                                            Layout.preferredHeight: 22
                                            radius: 11
                                            color: wsCard.isActiveWs ? wsCard.stationLine.color : ovWindow.cBg86
                                            border.width: 1.5
                                            border.color: wsCard.stationLine.color

                                            Row {
                                                id: wsBadgeRow
                                                anchors.centerIn: parent
                                                spacing: 5
                                                Rectangle {
                                                    width: 7; height: 7; radius: 3.5
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    color: wsCard.isActiveWs ? "#ffffff" : wsCard.stationLine.color
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "JY-0" + wsCard.wsId
                                                    textFormat: Text.PlainText
                                                    font.family: ovWindow.fontMono; font.pixelSize: ovWindow.fs10; font.bold: true
                                                    color: wsCard.isActiveWs ? "#101114" : ovWindow.cText
                                                }
                                            }
                                        }

                                        Text {
                                            text: wsCard.stationLine.jp
                                            textFormat: Text.PlainText
                                            font.family: ovWindow.fontMono; font.pixelSize: ovWindow.fs9
                                            color: ovWindow.cTextDim
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 116
                                        }

                                        Rectangle {
                                            visible: wsCard.isActiveWs
                                            Layout.preferredWidth: liveLbl.implicitWidth + 10
                                            Layout.preferredHeight: 16
                                            radius: 8
                                            color: ovWindow.cYamanote22
                                            border.width: 1
                                            border.color: ovWindow.cYamanote
                                            Text {
                                                id: liveLbl
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                text: "LIVE"; textFormat: Text.PlainText
                                                font.family: ovWindow.fontMono; font.pixelSize: 8; font.bold: true
                                                color: ovWindow.cYamanote
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Ленивый Station Control Bar (0 лишних узлов на неактивных станциях!)
                                        Loader {
                                            active: wsCard.wsClients.length > 0 && wsCard.cardHovered && ovWindow.draggedAddress === ""
                                            visible: active
                                            sourceComponent: Component {
                                                Row {
                                                    spacing: 4
                                                    Rectangle {
                                                        width: 21; height: 21; radius: 10.5
                                                        color: colMa.containsMouse ? ovWindow.accent : ovWindow.cBg88
                                                        border.width: 1
                                                        border.color: colMa.containsMouse ? ovWindow.accent : ovWindow.cText16
                                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "\uf063"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; color: colMa.containsMouse ? "#ffffff" : ovWindow.cText }
                                                        MouseArea {
                                                            id: colMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                            onClicked: { if (ovWindow.currentSelectedClient) ovWindow.moveWindowToWorkspace(ovWindow.currentSelectedClient.address, wsCard.wsId) }
                                                        }
                                                    }
                                                    Rectangle {
                                                        visible: !wsCard.isActiveWs
                                                        width: 21; height: 21; radius: 10.5
                                                        color: swpMa.containsMouse ? "#FF9500" : ovWindow.cBg88
                                                        border.width: 1
                                                        border.color: swpMa.containsMouse ? "#FF9500" : ovWindow.cText16
                                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "\uf0ec"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; color: swpMa.containsMouse ? "#101114" : ovWindow.cText }
                                                        MouseArea {
                                                            id: swpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                            onClicked: ovWindow.swapWorkspaces(ovWindow.activeWsId, wsCard.wsId)
                                                        }
                                                    }
                                                    Rectangle {
                                                        width: 21; height: 21; radius: 10.5
                                                        color: clrWsMa.containsMouse ? ovWindow.cDanger : ovWindow.cBg88
                                                        border.width: 1
                                                        border.color: clrWsMa.containsMouse ? ovWindow.cDanger : ovWindow.cText16
                                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "\uf1f8"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; color: clrWsMa.containsMouse ? "#ffffff" : ovWindow.cDanger }
                                                        MouseArea {
                                                            id: clrWsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                            onClicked: ovWindow.clearWorkspace(wsCard.wsId)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: wsCard.wsClients.length > 0 && (!wsCard.cardHovered || ovWindow.draggedAddress !== "")
                                            Layout.preferredWidth: wsCntTxt.implicitWidth + 12
                                            Layout.preferredHeight: 18
                                            radius: 9
                                            color: ovWindow.cBg74
                                            Text {
                                                id: wsCntTxt
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                text: String(wsCard.wsClients.length)
                                                textFormat: Text.PlainText
                                                font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true
                                                color: ovWindow.cTextDim
                                            }
                                        }
                                    }

                                    // Бейдж VIA JY-0X
                                    Rectangle {
                                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                                        z: 28
                                        width: viaBadgeTxt.implicitWidth + 14; height: 20; radius: 6
                                        color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#FF9500" : ovWindow.cBg92
                                        border.width: 1
                                        border.color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#ffffff" : ovWindow.cYamanote
                                        visible: wsCard.isTransitVia
                                        Text {
                                            id: viaBadgeTxt
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: "VIA JY-0" + wsCard.wsId
                                            textFormat: Text.PlainText
                                            font.family: ovWindow.fontMono; font.pixelSize: 8; font.bold: true
                                            color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#101114" : ovWindow.cYamanote
                                        }
                                    }

                                    // Штамп TRANSFER // REROUTE
                                    Rectangle {
                                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                                        z: 30
                                        width: trTxt.implicitWidth + 16; height: 22; radius: 6
                                        color: ovWindow.cYamanote
                                        visible: wsCard.isDropTarget && ovWindow.hoveredTargetAddr === ""
                                        scale: visible ? 1.0 : 0.7
                                        Behavior on scale { enabled: ovWindow.fxHeavy; NumberAnimation { duration: ovWindow.dur(200); easing.type: Easing.OutBack } }
                                        Text {
                                            id: trTxt
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: "TRANSFER // REROUTE"
                                            textFormat: Text.PlainText
                                            font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true
                                            color: "#101114"
                                        }
                                    }

                                    Item {
                                        id: stageCanvas
                                        anchors.left: parent.left; anchors.right: parent.right
                                        anchors.top: wsCardHeader.bottom; anchors.bottom: parent.bottom
                                        anchors.margins: 10; anchors.topMargin: 6
                                        z: 5

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: parent.width * 0.76; height: parent.height * 0.74
                                            radius: 10
                                            color: ovWindow.cYamanote09
                                            border.width: 1.5; border.color: ovWindow.cYamanote
                                            visible: wsCard.isDropTarget && ovWindow.hoveredTargetAddr === ""
                                            Text {
                                                anchors.centerIn: parent
                                                text: "TRACK READY"
                                                textFormat: Text.PlainText
                                                font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true
                                                color: ovWindow.cYamanote
                                            }
                                        }

                                        // Ленивые 3 кнопки быстрого запуска на пустых станциях
                                        Loader {
                                            anchors.centerIn: parent
                                            active: wsCard.wsClients.length === 0 && !wsCard.isDropTarget
                                            visible: active
                                            sourceComponent: Component {
                                                Row {
                                                    spacing: 6
                                                    Repeater {
                                                        model: ovWindow.quickLaunchDefs
                                                        delegate: Rectangle {
                                                            id: spBtn
                                                            required property var modelData
                                                            width: spLbl.implicitWidth + 14; height: 26; radius: 9
                                                            color: spMa.containsMouse ? Qt.alpha(spBtn.modelData.col, 0.28) : ovWindow.cBg72
                                                            border.width: 1
                                                            border.color: spMa.containsMouse ? spBtn.modelData.col : ovWindow.cText14
                                                            scale: spMa.pressed ? 0.94 : 1.0
                                                            Behavior on scale { enabled: ovWindow.fxHeavy; NumberAnimation { duration: ovWindow.dur(120) } }
                                                            Text {
                                                                id: spLbl
                                                                anchors.fill: parent
                                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                                text: spBtn.modelData.stationLabel
                                                                textFormat: Text.PlainText
                                                                font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true
                                                                color: spMa.containsMouse ? ovWindow.cText : ovWindow.cTextDim
                                                            }
                                                            MouseArea {
                                                                id: spMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                onClicked: ovWindow.dispatchAppOnWorkspace(wsCard.wsId, spBtn.modelData.bins)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Repeater {
                                            model: wsCard.wsClients

                                            delegate: Item {
                                                id: winTile
                                                required property var modelData
                                                required property int index
                                                readonly property var mon: ovWindow.monitorsMap[modelData.monitor] || ({ x: 0, y: 0, w: 1920, h: 1080 })
                                                readonly property real monW: Math.max(1, mon.w || 1920)
                                                readonly property real monH: Math.max(1, mon.h || 1080)
                                                readonly property real relX: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[0] : 0) - (mon.x || 0)) / monW))
                                                readonly property real relY: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[1] : 0) - (mon.y || 0)) / monH))
                                                readonly property real relW: Math.max(0.18, Math.min(1.0 - relX, (modelData.size ? modelData.size[0] : 600) / monW))
                                                readonly property real relH: Math.max(0.22, Math.min(1.0 - relY, (modelData.size ? modelData.size[1] : 400) / monH))
                                                readonly property bool isBeingDragged: ovWindow.draggedAddress !== "" && ovWindow.draggedAddrClean === modelData._addrClean
                                                readonly property bool fanActive: ovWindow.fxHeavy && wsCard.cardHovered && wsCard.wsClients.length > 1 && ovWindow.draggedAddress === ""
                                                readonly property real fanOffset: index - (wsCard.wsClients.length - 1) / 2.0
                                                readonly property var waylandToplevel: ovWindow.waylandByAddr[modelData._addrClean] || null
                                                readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent
                                                readonly property bool isGlobalSelected: ovWindow.currentSelectedAddr !== "" && ovWindow.currentSelectedAddr === modelData._addrClean
                                                readonly property bool isWindowDropTarget: ovWindow.draggedAddress !== ""
                                                                                         && ovWindow.hoveredTargetAddr === modelData._addrClean
                                                                                         && ovWindow.draggedAddrClean !== modelData._addrClean
                                                property bool _btnHovered: false
                                                readonly property bool isTileHovered: tileHover.hovered || _btnHovered || tileCloseMa.containsMouse

                                                property string _regAddr: ""
                                                function syncRegistration(): void {
                                                    const nextAddr = modelData ? String(modelData._addrClean || "") : ""
                                                    if (_regAddr !== "" && _regAddr !== nextAddr) ovWindow.unregisterWinTile(_regAddr, winTile)
                                                    if (nextAddr !== "") ovWindow.registerWinTile(nextAddr, winTile)
                                                    _regAddr = nextAddr
                                                }
                                                Component.onCompleted: syncRegistration()
                                                onModelDataChanged: syncRegistration()
                                                Component.onDestruction: if (_regAddr !== "") ovWindow.unregisterWinTile(_regAddr, winTile)

                                                // Статические x/y + GPU Translate для fan-разлёта (0 релейаута на ховере!)
                                                x: Math.round(relX * stageCanvas.width) + 2
                                                y: Math.round(relY * stageCanvas.height) + 2
                                                width: Math.max(48, Math.round(relW * stageCanvas.width) - 4)
                                                height: Math.max(36, Math.round(relH * stageCanvas.height) - 4)
                                                z: isWindowDropTarget ? 35 : ((isGlobalSelected || isTileHovered) ? 10 : 2)
                                                opacity: isBeingDragged ? 0.26 : 1.0
                                                rotation: (!isBeingDragged && fanActive) ? fanOffset * 2.2 : 0
                                                scale: (isTileHovered && !isBeingDragged && ovWindow.hoverFx) ? 1.02 : 1.0

                                                transform: Translate {
                                                    x: winTile.fanActive ? Math.round(winTile.fanOffset * 10) : 0
                                                    y: winTile.fanActive ? Math.round(Math.abs(winTile.fanOffset) * 5) : 0
                                                    Behavior on x { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                                    Behavior on y { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                                }

                                                Behavior on rotation { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                Behavior on scale { enabled: ovWindow.hoverFx; NumberAnimation { duration: ovWindow.dur(140); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }
                                                Behavior on opacity { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 120 } }

                                                HoverHandler { id: tileHover }

                                                // Ленивая неоновая подсветка цели
                                                Loader {
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    z: 20
                                                    active: winTile.isWindowDropTarget
                                                    sourceComponent: Component {
                                                        Rectangle {
                                                            radius: ovWindow.rad14
                                                            color: ovWindow.cCyan16
                                                            border.width: 2.5
                                                            border.color: "#00F5D4"
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    id: tileFrame
                                                    anchors.fill: parent
                                                    radius: ovWindow.rad12
                                                    clip: true
                                                    color: winTile.isWindowDropTarget
                                                        ? ovWindow.cCyan24
                                                        : (winTile.isGlobalSelected ? ovWindow.glass(winTile.itemAccent, 0.22) : ovWindow.cBg90)
                                                    border.width: winTile.isWindowDropTarget ? 2.2 : ((winTile.isGlobalSelected || winTile.isTileHovered) ? 1.8 : 1)
                                                    border.color: winTile.isWindowDropTarget ? "#00F5D4" : ((winTile.isGlobalSelected || winTile.isTileHovered) ? winTile.itemAccent : ovWindow.cText16)

                                                    ScreencopyView {
                                                        id: liveWindowCapture
                                                        anchors.fill: parent
                                                        anchors.margins: 1
                                                        anchors.topMargin: 21
                                                        captureSource: (ovWindow.visible && !ovWindow.perfMode) ? winTile.waylandToplevel : null
                                                        live: ovWindow.visible && SystemState.overviewOpen && !ovWindow.perfMode && (wsCard.isActiveWs || winTile.isTileHovered)
                                                        paintCursor: false
                                                        constraintSize: Qt.size(Math.max(1, Math.round(winTile.width - 2)), Math.max(1, Math.round(winTile.height - 22)))
                                                        visible: hasContent
                                                    }

                                                    ColumnLayout {
                                                        anchors.fill: parent
                                                        anchors.margins: 6
                                                        anchors.topMargin: 23
                                                        spacing: 2
                                                        visible: !liveWindowCapture.hasContent

                                                        Text {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            text: winTile.modelData.title || winTile.modelData.class || ""
                                                            textFormat: Text.PlainText
                                                            font.family: ovWindow.fontUi; font.pixelSize: ovWindow.fs9
                                                            color: ovWindow.cTextDim
                                                            wrapMode: Text.Wrap
                                                            elide: Text.ElideRight
                                                            visible: winTile.height >= 44
                                                        }
                                                    }

                                                    Rectangle {
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                        anchors.margins: 1
                                                        height: 20
                                                        radius: Math.max(0, tileFrame.radius - 2)
                                                        color: ovWindow.cSurf95

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 5
                                                            anchors.rightMargin: winTile.isTileHovered ? 54 : 22
                                                            spacing: 4

                                                            Rectangle {
                                                                Layout.preferredWidth: 13; Layout.preferredHeight: 13
                                                                radius: ovWindow.iconKind === "plain" ? 0 : ovWindow.iconRadius(13)
                                                                color: ovWindow.iconKind === "plain" ? "transparent" : winTile.itemAccent
                                                                Text {
                                                                    anchors.fill: parent
                                                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                                    text: winTile.modelData._glyph
                                                                    textFormat: Text.PlainText
                                                                    font.family: ovWindow.fontMono
                                                                    font.pixelSize: ovWindow.iconKind === "plain" ? 10 : 7
                                                                    color: ovWindow.iconKind === "plain" ? winTile.itemAccent : "#101114"
                                                                }
                                                            }

                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: winTile.modelData.title || winTile.modelData.class || "app"
                                                                textFormat: Text.PlainText
                                                                font.family: ovWindow.fontUi; font.pixelSize: ovWindow.fs9; font.bold: true
                                                                color: ovWindow.cText
                                                                elide: Text.ElideRight
                                                            }
                                                        }
                                                    }

                                                    // Ленивая плашка DROP TO EXPAND / SPLIT
                                                    Loader {
                                                        anchors.centerIn: parent
                                                        z: 25
                                                        active: winTile.isWindowDropTarget
                                                        sourceComponent: Component {
                                                            Rectangle {
                                                                width: Math.min(tileFrame.width - 8, expBadgeTxt.implicitWidth + 14)
                                                                height: 22; radius: 6
                                                                color: "#0b0f14"
                                                                border.width: 1.5; border.color: "#00F5D4"
                                                                Text {
                                                                    id: expBadgeTxt
                                                                    anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 4
                                                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                                    text: ovWindow.ctrlPressedDuringDrag ? "DROP TO TILE // SPLIT VIEW" : "DROP TO EXPAND // FULL VIEW"
                                                                    textFormat: Text.PlainText
                                                                    font.family: ovWindow.fontMono; font.pixelSize: 8; font.bold: true
                                                                    color: "#00F5D4"
                                                                    elide: Text.ElideRight
                                                                }
                                                            }
                                                        }
                                                    }

                                                    // Spec HUD Overlay (чистый opacity без Behavior on height и без clip)
                                                    Rectangle {
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                        height: 16
                                                        opacity: (winTile.isTileHovered && !winTile.isWindowDropTarget && !winTile.isBeingDragged && winTile.height >= 54) ? 1.0 : 0.0
                                                        visible: opacity > 0.01
                                                        color: ovWindow.cHudBg
                                                        Behavior on opacity { enabled: ovWindow.fxHeavy; NumberAnimation { duration: ovWindow.dur(120) } }

                                                        Text {
                                                            anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 5
                                                            verticalAlignment: Text.AlignVCenter
                                                            text: (winTile.modelData.size ? (winTile.modelData.size[0] + "×" + winTile.modelData.size[1]) : "") + " · " + (winTile.modelData.pid || "") + (winTile.modelData.floating ? " [FLOAT]" : "") + (winTile.modelData.xwayland ? " [X11]" : "")
                                                            textFormat: Text.PlainText
                                                            font.family: ovWindow.fontMono; font.pixelSize: 8
                                                            color: "#e2e8f0"
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: winDragMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    preventStealing: true
                                                    cursorShape: draggingTile ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                    z: 15

                                                    property real pressX: 0
                                                    property real pressY: 0
                                                    property bool draggingTile: false

                                                    onEntered: {
                                                        const idx = ovWindow.indexByAddr[winTile.modelData._addrClean]
                                                        if (idx !== undefined) ovWindow.selectedWindowIdx = idx
                                                    }
                                                    onPressed: (mouse) => {
                                                        if (mouse.button === Qt.MiddleButton) { ovWindow.closeWindow(winTile.modelData.address); return }
                                                        if (mouse.button === Qt.RightButton) { if (ovWindow.draggedAddress !== "") ovWindow.pinCurrentWaypoint(); return }
                                                        pressX = mouse.x; pressY = mouse.y; draggingTile = false
                                                        containerBox.forceActiveFocus()
                                                    }
                                                    onPositionChanged: (mouse) => {
                                                        if (!(pressedButtons & Qt.LeftButton)) return
                                                        const cPt = winDragMa.mapToItem(container, mouse.x, mouse.y)
                                                        if (!draggingTile) {
                                                            if (Math.hypot(mouse.x - pressX, mouse.y - pressY) > 6) {
                                                                draggingTile = true
                                                                ovWindow.beginDrag(winTile.modelData, wsCard.wsId, "grid", cPt.x, cPt.y)
                                                            }
                                                        } else {
                                                            ovWindow.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                                                        }
                                                    }
                                                    onReleased: (mouse) => {
                                                        if (mouse.button === Qt.RightButton) return
                                                        if (draggingTile) { draggingTile = false; ovWindow.finishDrag(mouse.modifiers) }
                                                        else if (mouse.button === Qt.LeftButton) ovWindow.focusClient(winTile.modelData)
                                                    }
                                                    onCanceled: {
                                                        if (draggingTile) { draggingTile = false; ovWindow.resetDragState() }
                                                    }
                                                }

                                                // Быстрые кнопки: Float/Pin лениво в Loader + постоянный Close
                                                Row {
                                                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 2.5
                                                    spacing: 2
                                                    z: 25
                                                    visible: !winTile.isBeingDragged

                                                    Loader {
                                                        active: winTile.isTileHovered && winTile.width >= 94
                                                        visible: active
                                                        sourceComponent: Component {
                                                            Row {
                                                                spacing: 2
                                                                Rectangle {
                                                                    width: 16; height: 16; radius: 4
                                                                    color: fltMa.containsMouse ? ovWindow.accent : ovWindow.cBg82
                                                                    Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "F"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 8; font.bold: true; color: fltMa.containsMouse ? "#ffffff" : (winTile.modelData.floating ? ovWindow.cYamanote : ovWindow.cTextDim) }
                                                                    MouseArea {
                                                                        id: fltMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                        onContainsMouseChanged: winTile._btnHovered = containsMouse
                                                                        onClicked: ovWindow.applyWindowModifier(winTile.modelData.address, "togglefloating")
                                                                    }
                                                                }
                                                                Rectangle {
                                                                    visible: winTile.width >= 112
                                                                    width: 16; height: 16; radius: 4
                                                                    color: pinMa.containsMouse ? "#FF9500" : ovWindow.cBg82
                                                                    Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "P"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 8; font.bold: true; color: pinMa.containsMouse ? "#101114" : (winTile.modelData.pinned ? "#FF9500" : ovWindow.cTextDim) }
                                                                    MouseArea {
                                                                        id: pinMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                        onContainsMouseChanged: winTile._btnHovered = containsMouse
                                                                        onClicked: ovWindow.applyWindowModifier(winTile.modelData.address, "pin")
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        id: tileCloseBtn
                                                        width: 16; height: 16; radius: ovWindow.rad8
                                                        color: tileCloseMa.containsMouse ? ovWindow.cDanger : ovWindow.cBg82
                                                        Text {
                                                            anchors.fill: parent
                                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                            text: "\uf00d"; textFormat: Text.PlainText
                                                            font.family: ovWindow.fontMono; font.pixelSize: 8
                                                            color: tileCloseMa.containsMouse ? "#ffffff" : ovWindow.cTextDim
                                                        }
                                                        MouseArea {
                                                            id: tileCloseMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: (mouse) => {
                                                                if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                                    ovWindow.forceKillWindow(winTile.modelData.pid, winTile.modelData.address)
                                                                } else {
                                                                    ovWindow.closeWindow(winTile.modelData.address)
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
                        }
                    }

                    OverviewDepartureBoard_UI { host: ovWindow; containerBoxRef: containerBox; containerRef: container }
                }
            }

            // Ленивый DragGhost (0 узлов, 0 ScreencopyView и 0 SpringAnimation пока не тащим окно!)
            // ВАЖНО: без anchors.fill: parent, иначе Loader растягивает DragGhost на весь экран!
            Loader {
                x: 0
                y: 0
                z: 500
                active: ovWindow.visible && ovWindow.draggedAddress !== "" && ovWindow.draggedClientData !== null
                sourceComponent: Component {
                    OverviewDragGhost_UX { host: ovWindow }
                }
            }

            // Ленивый Quick Peek (0 ScreencopyView пока не нажат Space!)
            Loader {
                anchors.fill: parent
                z: 200
                active: ovWindow.visible && ovWindow.quickPeekActive && ovWindow.currentSelectedClient !== null
                sourceComponent: Component {
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            anchors.fill: parent
                            color: Qt.alpha("#000000", 0.45)
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                onClicked: ovWindow.quickPeekActive = false
                            }
                        }

                        Rectangle {
                            id: quickPeekOverlay
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.68)
                            height: Math.round(parent.height * 0.68)
                            radius: ovWindow.rad20
                            color: ovWindow.cBg96
                            border.width: 2
                            border.color: ovWindow.currentSelectedClient ? ovWindow.currentSelectedClient._accent : ovWindow.cYamanote

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: ovWindow.currentSelectedClient
                                            ? ("QUICK PEEK // " + (ovWindow.currentSelectedClient.title || ovWindow.currentSelectedClient.class) + "  [WS 0" + ovWindow.currentSelectedClient._wsId + "]")
                                            : ""
                                        textFormat: Text.PlainText
                                        font.family: ovWindow.fontMono; font.pixelSize: 11; font.bold: true
                                        color: ovWindow.cYamanote
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: ovWindow.currentSelectedClient && ovWindow.currentSelectedClient.size
                                            ? (ovWindow.currentSelectedClient.size[0] + "×" + ovWindow.currentSelectedClient.size[1] + " · PID " + ovWindow.currentSelectedClient.pid)
                                            : ""
                                        textFormat: Text.PlainText
                                        font.family: ovWindow.fontMono; font.pixelSize: 10
                                        color: ovWindow.cTextDim
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 22; Layout.preferredWidth: 54; radius: 6
                                        color: qpFocusMa.containsMouse ? ovWindow.cYamanote : ovWindow.cSurf90
                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "FOCUS"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true; color: qpFocusMa.containsMouse ? "#101114" : ovWindow.cText }
                                        MouseArea { id: qpFocusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ovWindow.focusClient(ovWindow.currentSelectedClient) }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 22; Layout.preferredWidth: 54; radius: 6
                                        color: qpFltMa.containsMouse ? ovWindow.accent : ovWindow.cSurf90
                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "FLOAT"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true; color: qpFltMa.containsMouse ? "#ffffff" : ovWindow.cText }
                                        MouseArea { id: qpFltMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (ovWindow.currentSelectedClient) ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "togglefloating") }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 22; Layout.preferredWidth: 54; radius: 6
                                        color: qpClsMa.containsMouse ? ovWindow.cDanger : ovWindow.cSurf90
                                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "CLOSE"; textFormat: Text.PlainText; font.family: ovWindow.fontMono; font.pixelSize: 9; font.bold: true; color: qpClsMa.containsMouse ? "#ffffff" : ovWindow.cDanger }
                                        MouseArea {
                                            id: qpClsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (ovWindow.currentSelectedClient) ovWindow.closeWindow(ovWindow.currentSelectedClient.address)
                                                ovWindow.quickPeekActive = false
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: ovWindow.rad12
                                    color: "#090a0d"
                                    clip: true

                                    ScreencopyView {
                                        anchors.fill: parent
                                        captureSource: (ovWindow.visible && ovWindow.quickPeekActive && ovWindow.currentSelectedClient)
                                            ? (ovWindow.waylandByAddr[ovWindow.currentSelectedClient._addrClean] || null)
                                            : null
                                        live: ovWindow.visible && ovWindow.quickPeekActive
                                        paintCursor: false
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
