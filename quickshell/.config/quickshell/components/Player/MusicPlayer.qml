pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

PanelWindow {
    id: root

    // =====================================================================
    // ===  ДВИЖОК СТИЛЯ И АНИМАЦИЙ (100% синхронизация с devx-ui.json)    ===
    // =====================================================================
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property string musicStatePath: homeDir + "/.config/quickshell/music_state.json"
    readonly property string backendScript: homeDir + "/.config/quickshell/scripts/music_backend.py"
    readonly property string fastHelperBin: homeDir + "/.config/quickshell/scripts/music_fast_helper"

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

    property int nowHour: new Date().getHours()

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.94, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.84, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.88, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.96, openY: 16 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.4,  tab: "slideX",  openScale: 0.95, openY: 18 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.95, openY: 12 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.96, openY: 14 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.1,  tab: "slideX",  openScale: 0.97, openY: 22 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 16 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 10 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.97, openY: 10 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.98, openY: 8  },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 1.8,  tab: "zoom",    openScale: 0.92, openY: 18 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0  },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0  }
    })

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["oneui"]
    readonly property string _motKey: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[_motKey] || animProfileMap["oneui"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system"))
                                       ? Theme.accentPrimary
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
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.145, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.70, 1) }
                : { bg: Qt.hsla(h, 0.42, 0.965, 1), surface: Qt.hsla(h, 0.36, 0.910, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.40, 1) }
        }
        if (sty.id === "system" && isDark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }) : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" })
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"
    readonly property color cCyan: "#05d9e8"
    readonly property color cCrimson: "#ff2a6d"
    readonly property color cGold: "#F59E0B"
    readonly property color cMangaBorder: isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.06, 0.07, 0.10, 0.16)

    // Cached derived alpha & glass colors (0 repeated Qt.alpha/glass calls across all 9 QML files)
    readonly property color cStageBg: Qt.alpha(cBg, panelAlpha)
    readonly property color cDockBg: glass(cSurface, isDark ? 0.78 : 0.88)
    readonly property color cDrawerBg: Qt.alpha(cBg, isDark ? 0.96 : 0.98)
    readonly property color cSettingsBg: Qt.alpha(cBg, isDark ? 0.94 : 0.96)
    readonly property color cDimmerBg: Qt.alpha("#000000", isDark ? 0.42 : 0.22)
    readonly property color cWashLeft: Qt.alpha(accent, isDark ? 0.09 : 0.07)
    readonly property color cWashRight: Qt.alpha(accent, isDark ? 0.06 : 0.05)
    readonly property color cDivider: Qt.alpha(cText, isDark ? 0.10 : 0.09)
    readonly property color cBubbleShadow: isDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.rgba(0.06, 0.07, 0.10, 0.32)

    readonly property color cAccent10: glass(accent, 0.10)
    readonly property color cAccent16: glass(accent, 0.16)
    readonly property color cAccent18: glass(accent, 0.18)
    readonly property color cAccent20: glass(accent, 0.20)
    readonly property color cAccent22: glass(accent, 0.22)
    readonly property color cAccent24: glass(accent, 0.24)
    readonly property color cAccent35: Qt.alpha(accent, 0.35)
    readonly property color cAccent45: Qt.alpha(accent, 0.45)
    readonly property color cAccent55: Qt.alpha(accent, 0.55)
    readonly property color cAccent65: Qt.alpha(accent, 0.65)
    readonly property color cAccent72: Qt.alpha(accent, 0.72)
    readonly property color cAccent75: Qt.alpha(accent, 0.75)

    readonly property color cText06: glass(cText, 0.06)
    readonly property color cText07: glass(cText, 0.07)
    readonly property color cText08: glass(cText, 0.08)
    readonly property color cText10: glass(cText, 0.10)
    readonly property color cText12: Qt.alpha(cText, 0.12)
    readonly property color cText18: Qt.alpha(cText, isDark ? 0.18 : 0.14)
    readonly property color cText20: Qt.alpha(cText, 0.20)
    readonly property color cText24: Qt.alpha(cText, isDark ? 0.24 : 0.18)
    readonly property color cSpineBg: Qt.alpha(cText, isDark ? 0.07 : 0.05)

    readonly property color cDim16: Qt.alpha(cTextDim, 0.16)
    readonly property color cDim22: Qt.alpha(cTextDim, 0.22)
    readonly property color cDim24: Qt.alpha(cTextDim, 0.24)
    readonly property color cDim25: Qt.alpha(cTextDim, 0.25)
    readonly property color cDim28: Qt.alpha(cTextDim, 0.28)
    readonly property color cDim30: Qt.alpha(cTextDim, 0.30)
    readonly property color cDim35: Qt.alpha(cTextDim, 0.35)
    readonly property color cDim55: Qt.alpha(cTextDim, 0.55)

    readonly property color cCrimson20: glass(cCrimson, 0.20)
    readonly property color cCrimson22: glass(cCrimson, 0.22)
    readonly property color cCrimson72: Qt.alpha(cCrimson, 0.72)
    readonly property color cCyan22: Qt.alpha(cCyan, 0.22)
    readonly property color cCyan24: glass(cCyan, 0.24)
    readonly property color cCyan72: Qt.alpha(cCyan, 0.72)
    readonly property color cDanger20: glass(cDanger, 0.20)
    readonly property color cDanger22: glass(cDanger, 0.22)

    readonly property color cSurf65: glass(cSurface, 0.65)
    readonly property color cSurf70: glass(cSurface, 0.70)
    readonly property color cSurf72: glass(cSurface, 0.72)
    readonly property color cSurf75: glass(cSurface, 0.75)
    readonly property color cSurf78: glass(cSurface, 0.78)
    readonly property color cSurf80: glass(cSurface, 0.80)
    readonly property color cSurf85: glass(cSurface, 0.85)
    readonly property color cSurf88: glass(cSurface, 0.88)
    readonly property color cSurf90: glass(cSurface, 0.90)
    readonly property color cCaseBg: glass(cSurface, isDark ? 0.92 : 0.96)

    readonly property color cBg72: glass(cBg, 0.72)
    readonly property color cBg78: Qt.alpha(cBg, 0.78)
    readonly property color cBg82: glass(cBg, 0.82)
    readonly property color cOnAccent82: Qt.alpha(onAccent, 0.82)
    readonly property color cOnAccent85: Qt.alpha(onAccent, 0.85)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : Math.max(0.84, opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.88 : (density === "comfy" ? 1.12 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    // Cached radii & integer font sizes
    readonly property int rad5: r(5)
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad16: r(16)
    readonly property int rad18: r(18)
    readonly property int rad22: r(22)
    readonly property int rad24: r(24)

    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs15: fs(15)

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0
    readonly property string tabKind: (!animTabs || perfMode || durMul <= 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0
    readonly property bool allowAnims: !perfMode && durMul > 0

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false
        return from < to ? (h >= from && h < to) : (h >= from || h < to)
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff"
    }
    function glass(c: color, alpha: real): color { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))) }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)) }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms: int): int { return perfMode ? 0 : Math.round(ms * durMul) }
    function applyUiCfg(d: var): void {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            const v = d[k]
            if (v !== undefined && v !== null && root[k] !== v) root[k] = v
        }
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {} }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ ПЛЕЕРА (ПЕРСИСТЕНТНОСТЬ В music_state.json)          ===
    // =====================================================================
    signal cavaFrame()
    signal lyricAnimTest()

    property bool open: false
    property bool windowAnimating: false
    readonly property bool hasActiveAudio: playing || currentTrackPath !== ""

    property bool stateReady: false
    property bool _initialScanDone: false
    property bool _pendingSearchFocus: false
    property bool _libUnloadKeep: false
    property bool _setUnloadKeep: false

    property var musicDirs: [homeDir + "/Music"]
    property var allTracks: []
    property var filteredTracks: []
    property var folders: []
    property var favoritesMap: ({})
    property var recentPaths: []
    property var playlists: ({})
    property var upNextQueue: []
    property var trackOffsets: ({})
    property var trackSources: ({})

    // O(1) lookup tables stored inside a readonly JS container (never emits binding loops)
    readonly property var _idxStore: ({ byPath: Object.create(null), filteredByPath: Object.create(null) })

    property string activeSection: "all"
    property string activeFolder: ""
    property string activePlaylist: ""
    property string searchQuery: ""
    property int selectedIndex: -1
    property bool gridView: false
    property bool theaterMode: false
    property bool libraryOpen: false
    property bool settingsOpen: false
    property bool newPlaylistMode: false

    // Playback state (MPRIS2 + mpv --daemon)
    property var currentTrack: null
    property string currentTrackPath: ""
    property string lastTrackPath: ""
    property bool playing: false
    property bool paused: true
    property int positionMs: 0
    property int durationMs: 0
    readonly property real trackProgress: durationMs > 0 ? Math.max(0.0, Math.min(1.0, positionMs / durationMs)) : 0.0
    property real volume: 82
    property bool muted: false
    property bool shuffle: false
    property string loopMode: "all"
    property real playbackSpeed: 1.0
    property bool pitchLock: true
    property bool reverbOn: false

    // Visual settings
    property int cavaMode: 1
    property real cavaGain: 1.15
    property real cavaSmooth: 0.45
    property real cavaBgOpacity: 0.22
    property int carrierMode: 1
    property int lyricMode: 2
    property real lyricFontScale: 1.08
    property bool shakeEnabled: false
    property bool safeImpactFlash: true
    property bool stopAudioOnClose: false

    // Lyrics data
    property bool lyricsLoading: false
    property bool typingInSubInput: false
    property string lyricsMode: "none"
    property string lyricsSource: ""
    property var lyricsAvailableSources: []
    property int lyricsFileOffsetMs: 0
    property int lyricsUserOffsetMs: 0
    property var lyricsLines: []
    property int activeLyricIndex: -1
    property bool lyricLineParity: false

    // Waveform
    property var waveformPeaks: []
    property bool waveformLoading: false
    property real waveformReveal: 1.0

    // Audio physics & CAVA (zero-GC reusable Float32Array(48) mutated in-place!)
    readonly property var cavaBars: new Float32Array(48)
    property bool cavaHasAudio: false
    property real bassEnergy: 0.0
    property real bassAvg: 0.20
    property real prevBass: 0.0
    property real beatPump: 0.0
    property real idlePhase: 0.0
    property int pauseSilentTicks: 0
    property bool dropInvertActive: false

    // Subtle micro-interaction states
    property real speechPointerY: 96.0
    property int gridCols: 2
    property real gridKickX: 0.0
    property real gridKickY: 0.0
    property real gridPulseScale: 1.0
    property real favBurstProg: 0.0
    property string toastText: ""
    property int navDir: 1
    property string _pendingStatePayload: ""
    property string _pendingCopyPayload: ""

    readonly property var cavaModeNames: ["MIRROR", "WAVE", "RADIAL", "HALFTONE", "PERIMETER"]
    readonly property var lyricModeNames: ["SLAM", "BUBBLE", "KARAOKE", "GLITCH", "CENSOR", "FADE"]
    readonly property var topBarBtns: [
        { id: "tracks"  },
        { id: "cava"    },
        { id: "lyrics"  },
        { id: "theater" },
        { id: "set"     },
        { id: "close"   }
    ]

    // Full-screen PanelWindow (edge-to-edge minimal stage)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    visible: open || rootStage.opacity > 0.01
    color: "transparent"
    WlrLayershell.namespace: "devx-musicplayer"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // =====================================================================
    // ===  ПЕРСИСТЕНТНОСТЬ + АНИМАЦИОННЫЕ ТАЙМЕРЫ                         ===
    // =====================================================================
    FileView {
        id: musicStateFile
        path: root.musicStatePath
        blockLoading: false
        onLoaded: {
            root.applyMusicState(text())
            if (!root._initialScanDone) {
                root._initialScanDone = true
                root.rescanLibrary()
            }
        }
        onLoadFailed: {
            root.stateReady = true
            if (!root._initialScanDone) {
                root._initialScanDone = true
                root.rescanLibrary()
            }
        }
    }

    Timer { id: saveStateTimer; interval: 150; repeat: false; onTriggered: root.saveStateNow() }
    Timer { id: toastTimer; interval: 2600; repeat: false; onTriggered: root.toastText = "" }
    Timer { id: winAnimTimer; interval: Math.max(180, root.dur(280)); repeat: false; onTriggered: root.windowAnimating = false }
    Timer { id: libUnloadTimer; interval: 240; repeat: false; onTriggered: { if (!root.libraryOpen) root._libUnloadKeep = false } }
    Timer { id: setUnloadTimer; interval: 240; repeat: false; onTriggered: { if (!root.settingsOpen) root._setUnloadKeep = false } }

    NumberAnimation { id: waveRevealAnim; target: root; property: "waveformReveal"; from: 0.0; to: 1.0; duration: root.dur(280); easing.type: Easing.OutExpo }
    NumberAnimation { id: favBurstAnim; target: root; property: "favBurstProg"; from: 0.0; to: 1.0; duration: root.dur(260); easing.type: Easing.OutExpo }
    ParallelAnimation {
        id: gridImpulseAnim
        NumberAnimation { target: root; property: "gridKickX"; to: 0.0; duration: root.dur(165); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridKickY"; to: 0.0; duration: root.dur(165); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridPulseScale"; to: 1.0; duration: root.dur(185); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    onOpenChanged: {
        windowAnimating = animWindow && !perfMode && durMul > 0
        if (windowAnimating) winAnimTimer.restart()
        else winAnimTimer.stop()
    }

    onLibraryOpenChanged: {
        if (libraryOpen) {
            libUnloadTimer.stop()
            _libUnloadKeep = true
        } else {
            _pendingSearchFocus = false
            if (allowAnims) libUnloadTimer.restart()
            else _libUnloadKeep = false
        }
    }

    onSettingsOpenChanged: {
        if (settingsOpen) {
            setUnloadTimer.stop()
            _setUnloadKeep = true
        } else {
            if (allowAnims) setUnloadTimer.restart()
            else _setUnloadKeep = false
        }
    }

    function applyMusicState(raw: string): void {
        stateReady = true
        try {
            const d = JSON.parse((raw || "").trim() || "{}")
            if (Array.isArray(d.musicDirs) && d.musicDirs.length > 0) musicDirs = d.musicDirs
            if (typeof d.cavaMode === "number") cavaMode = Math.max(0, Math.min(4, d.cavaMode))
            if (typeof d.cavaGain === "number") cavaGain = d.cavaGain
            if (typeof d.cavaBgOpacity === "number") cavaBgOpacity = d.cavaBgOpacity
            if (typeof d.carrierMode === "number") carrierMode = Math.max(0, Math.min(3, d.carrierMode))
            if (typeof d.lyricMode === "number") lyricMode = Math.max(0, Math.min(5, d.lyricMode))
            if (typeof d.lyricFontScale === "number") lyricFontScale = d.lyricFontScale
            if (typeof d.volume === "number") volume = Math.max(0, Math.min(130, d.volume))
            if (typeof d.muted === "boolean") muted = d.muted
            if (typeof d.shuffle === "boolean") shuffle = d.shuffle
            if (typeof d.loopMode === "string") loopMode = d.loopMode
            if (typeof d.playbackSpeed === "number") playbackSpeed = d.playbackSpeed
            if (typeof d.pitchLock === "boolean") pitchLock = d.pitchLock
            if (typeof d.reverbOn === "boolean") reverbOn = d.reverbOn
            if (typeof d.gridView === "boolean") gridView = d.gridView
            if (typeof d.shakeEnabled === "boolean") shakeEnabled = d.shakeEnabled
            if (typeof d.safeImpactFlash === "boolean") safeImpactFlash = d.safeImpactFlash
            if (typeof d.stopAudioOnClose === "boolean") stopAudioOnClose = d.stopAudioOnClose
            if (d.favoritesMap && typeof d.favoritesMap === "object") favoritesMap = d.favoritesMap
            if (Array.isArray(d.recentPaths)) recentPaths = d.recentPaths
            if (d.playlists && typeof d.playlists === "object") playlists = d.playlists
            if (d.trackOffsets && typeof d.trackOffsets === "object") trackOffsets = d.trackOffsets
            if (d.trackSources && typeof d.trackSources === "object") trackSources = d.trackSources
            if (typeof d.lastTrackPath === "string") lastTrackPath = d.lastTrackPath
        } catch (e) {}
    }

    function scheduleSaveState(): void { if (stateReady) saveStateTimer.restart() }
    function saveStateNow(): void {
        saveStateTimer.stop()
        _pendingStatePayload = JSON.stringify({
            musicDirs: musicDirs, cavaMode: cavaMode, cavaGain: cavaGain, cavaBgOpacity: cavaBgOpacity,
            carrierMode: carrierMode, lyricMode: lyricMode, lyricFontScale: lyricFontScale,
            volume: volume, muted: muted, shuffle: shuffle, loopMode: loopMode,
            playbackSpeed: playbackSpeed, pitchLock: pitchLock, reverbOn: reverbOn,
            gridView: gridView, shakeEnabled: shakeEnabled, safeImpactFlash: safeImpactFlash,
            stopAudioOnClose: stopAudioOnClose, favoritesMap: favoritesMap, recentPaths: recentPaths.slice(0, 40),
            playlists: playlists, trackOffsets: trackOffsets, trackSources: trackSources,
            lastTrackPath: currentTrackPath || lastTrackPath
        })
        if (saveStateProc.running) saveStateProc.running = false
        saveStateProc.stdinEnabled = true
        saveStateProc.running = true
    }

    function showToast(msg: string): void { toastText = msg; toastTimer.restart() }
    function triggerSfx(txt: string, danger: bool): void { if (danger && txt) showToast(txt) }

    // =====================================================================
    // ===  MPV DAEMON (MPRIS2) + C++20 FAST HELPER PROCESSES              ===
    // =====================================================================
    Process {
        id: mpvDaemon
        stdinEnabled: true
        command: ["python3", root.backendScript, "--daemon"]
        running: true
        stdout: SplitParser {
            onRead: (line) => {
                if (!line) return
                try {
                    const ev = JSON.parse(line)
                    if (ev.event === "ready") {
                        root.sendMpv({ cmd: "volume", value: root.volume })
                        root.sendMpv({ cmd: "mute", value: root.muted })
                        root.sendMpv({ cmd: "speed", value: root.playbackSpeed })
                        root.sendMpv({ cmd: "pitch_lock", value: root.pitchLock })
                        root.sendMpv({ cmd: "reverb", value: root.reverbOn })
                        root.sendMpv({ cmd: "shuffle", value: root.shuffle })
                        root.sendMpv({ cmd: "loop", value: root.loopMode })
                    } else if (ev.event === "mpris_cmd") {
                        if (ev.action === "next") root.nextTrack()
                        else if (ev.action === "prev") root.prevTrack()
                        else if (ev.action === "play_pause") root.playPause()
                        else if (ev.action === "raise") root.openPlayer()
                        else if (ev.action === "open_file" && ev.path) root.playFile(ev.path)
                        else if (ev.action === "volume" && typeof ev.value === "number") { root.volume = Math.round(ev.value); root.scheduleSaveState() }
                        else if (ev.action === "shuffle") { root.shuffle = Boolean(ev.value); root.scheduleSaveState() }
                        else if (ev.action === "loop" && ev.value) { root.loopMode = String(ev.value); root.scheduleSaveState() }
                    } else if (ev.event === "prop") {
                        if (ev.name === "time-pos" && typeof ev.data === "number") {
                            root.positionMs = Math.max(0, Math.round(ev.data * 1000))
                            root.syncActiveLyricIndex()
                        } else if (ev.name === "duration" && typeof ev.data === "number") {
                            root.durationMs = Math.max(0, Math.round(ev.data * 1000))
                        } else if (ev.name === "pause" && typeof ev.data === "boolean") {
                            root.paused = ev.data
                            root.playing = !ev.data && root.currentTrackPath !== ""
                            if (root.playing) root.pauseSilentTicks = 0
                        } else if (ev.name === "mute" && typeof ev.data === "boolean") {
                            root.muted = ev.data
                        }
                    } else if (ev.event === "eof") {
                        root.handleTrackEof()
                    } else if (ev.event === "error") {
                        root.showToast(ev.msg || "Playback error")
                    }
                } catch (e) {}
            }
        }
    }

    function sendMpv(obj: var): void {
        if (!mpvDaemon.running) mpvDaemon.running = true
        try { mpvDaemon.write(JSON.stringify(obj) + "\n") } catch (e) {}
    }

    Process {
        id: saveStateProc
        command: [root.fastHelperBin, "--save-state", root.musicStatePath]
        stdinEnabled: true
        onStarted: {
            write(root._pendingStatePayload)
            stdinEnabled = false
        }
        onExited: stdinEnabled = true
    }

    Process {
        id: copyTextProc
        command: [root.fastHelperBin, "--copy-text"]
        stdinEnabled: true
        onStarted: {
            write(root._pendingCopyPayload)
            stdinEnabled = false
        }
        onExited: stdinEnabled = true
    }

    Process {
        id: cavaProc
        running: root.open && (root.playing || root.pauseSilentTicks < 45)
        command: [root.fastHelperBin, "--cava-run", root.perfMode ? "30" : "60"]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line || !root.open) return
                const parts = line.trim().split(";")
                const bars = root.cavaBars
                let maxV = 0.0, bassSum = 0.0
                const n = Math.min(48, parts.length)
                for (let i = 0; i < n; i++) {
                    const ps = parts[i]
                    if (ps === "") continue
                    const tgt = root.playing ? (Math.max(0, Math.min(100, parseInt(ps, 10) || 0)) * 0.01) : 0.0
                    const prev = bars[i]
                    const val = tgt > prev ? (prev * 0.28 + tgt * 0.72) : (prev * 0.62 + tgt * 0.38)
                    bars[i] = val
                    if (val > maxV) maxV = val
                    if (i < 6) bassSum += val
                }
                root.cavaHasAudio = maxV > 0.015
                const newBass = bassSum / 6.0
                root.bassEnergy = newBass
                root.bassAvg = root.bassAvg * 0.94 + newBass * 0.06
                root.beatPump = Math.max(0, root.beatPump * 0.84, newBass)
                root.prevBass = newBass
                root.cavaFrame()
            }
        }
    }

    Timer {
        id: pauseDecayTimer
        interval: 45; repeat: true
        running: root.open && !root.playing && root.pauseSilentTicks < 46 && !root.perfMode
        onTriggered: {
            root.pauseSilentTicks++
            root.idlePhase = (root.idlePhase + 0.05) % (Math.PI * 2)
            const bars = root.cavaBars
            let any = false
            for (let i = 0; i < 48; i++) {
                const v = bars[i] * 0.78
                if (v > 0.008) { bars[i] = v; any = true }
                else bars[i] = 0.0
            }
            root.cavaHasAudio = any
            root.bassEnergy *= 0.75
            root.beatPump *= 0.75
            root.cavaFrame()
        }
    }

    Process {
        id: scanProc
        command: [root.fastHelperBin, "--scan"].concat(root.musicDirs)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok) {
                        const list = res.tracks || []
                        const map = Object.create(null)
                        for (let i = 0; i < list.length; i++) {
                            const t = list[i]
                            if (!t) continue
                            t._hay = ((t.title || "") + " " + (t.artist || "") + " " + (t.album || "") + " " + (t.codec || "")).toLowerCase()
                            if (t.path) map[t.path] = t
                        }
                        root._idxStore.byPath = map
                        root.allTracks = list
                        root.folders = res.folders || []
                        root.rebuildFilteredTracks()
                        if (!root.currentTrack && root.lastTrackPath !== "") {
                            const found = root.findTrackByPath(root.lastTrackPath)
                            if (found) {
                                root.currentTrack = found
                                root.currentTrackPath = found.path
                                root.durationMs = found.durationMs || 0
                                root.loadTrackAuxData(found.path)
                            }
                        } else if (!root.currentTrack && root.allTracks.length > 0) {
                            root.currentTrack = root.allTracks[0]
                            root.currentTrackPath = root.allTracks[0].path
                            root.durationMs = root.allTracks[0].durationMs || 0
                            root.loadTrackAuxData(root.allTracks[0].path)
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: lyricsProc
        property string targetPath: ""
        property string targetSrc: ""
        property bool forceOnline: false
        property string customQuery: ""
        command: {
            let cmd = ["python3", root.backendScript, "--lyrics", targetPath]
            if (targetSrc !== "") { cmd.push("--source"); cmd.push(targetSrc) }
            if (forceOnline) cmd.push("--force-online")
            if (customQuery !== "") { cmd.push("--query"); cmd.push(customQuery) }
            return cmd
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.lyricsLoading = false
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok) {
                        root.lyricsMode = res.mode || "none"
                        root.lyricsSource = res.source || ""
                        root.lyricsAvailableSources = res.availableSources || []
                        root.lyricsFileOffsetMs = res.fileOffsetMs || 0
                        root.lyricsLines = res.lines || []
                        root.activeLyricIndex = -1
                        root.syncActiveLyricIndex()
                        if (lyricsProc.customQuery !== "") {
                            root.showToast(root.lyricsMode !== "none" ? ("Lyrics loaded: " + root.lyricsSource) : "Lyrics not found online")
                        }
                    }
                } catch (e) { root.lyricsMode = "none"; root.lyricsLines = [] }
            }
        }
    }

    Process {
        id: waveProc
        property string targetPath: ""
        command: [root.fastHelperBin, "--waveform", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.waveformLoading = false
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok && Array.isArray(res.peaks)) {
                        root.waveformPeaks = res.peaks
                        if (root.allowAnims) waveRevealAnim.restart()
                        else root.waveformReveal = 1.0
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: exportProc
        property string targetPath: ""
        command: ["python3", root.backendScript, "--export-lrc", targetPath, "--offset", String(root.lyricsUserOffsetMs), "--source", root.lyricsSource]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    root.showToast(res.ok ? ("Saved " + res.outPath.split("/").pop()) : (res.error || "Export failed"))
                } catch (e) {}
            }
        }
    }

    Process {
        id: probeProc
        property string targetPath: ""
        command: ["python3", root.backendScript, "--probe", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok && res.track) root.playTrackWithRitual(res.track, 1)
                } catch (e) {}
            }
        }
    }

    // =====================================================================
    // ===  УПРАВЛЕНИЕ ВОСПРОИЗВЕДЕНИЕМ, БИБЛИОТЕКОЙ И ЛИРИКОЙ             ===
    // =====================================================================
    Component.onCompleted: {
        uiCfgFile.reload()
        musicStateFile.reload()
    }

    Component.onDestruction: {
        saveStateTimer.stop()
        toastTimer.stop()
        winAnimTimer.stop()
        libUnloadTimer.stop()
        setUnloadTimer.stop()
        pauseDecayTimer.stop()
        waveRevealAnim.stop()
        favBurstAnim.stop()
        gridImpulseAnim.stop()
        cavaProc.running = false
        scanProc.running = false
        lyricsProc.running = false
        waveProc.running = false
        exportProc.running = false
        probeProc.running = false
        saveStateProc.running = false
        copyTextProc.running = false
        mpvDaemon.running = false
    }

    function toggle(): void {
        open = !open
        if (open) {
            if (colorMode === "auto") nowHour = new Date().getHours()
            uiCfgFile.reload()
            if (allTracks.length === 0 && !scanProc.running) rescanLibrary()
            keyScope.forceActiveFocus()
        } else {
            libraryOpen = false
            settingsOpen = false
            saveStateNow()
            if (stopAudioOnClose) { sendMpv({ cmd: "stop" }); playing = false; paused = true }
        }
    }

    function openPlayer(): void { if (!open) toggle() }
    function closePlayer(): void { if (open) toggle() }
    function rescanLibrary(): void { scanProc.running = false; scanProc.running = true }

    function findTrackByPath(p: string): var {
        if (!p) return null
        return _idxStore.byPath[p] || null
    }
    function filteredIndexForPath(p: string): int {
        if (!p) return -1
        const v = _idxStore.filteredByPath[p]
        return v !== undefined ? v : -1
    }
    function isFavorite(p: string): bool { return Boolean(p && favoritesMap[p]) }

    function toggleFavorite(trk: var): void {
        const t = trk || currentTrack
        if (!t || !t.path) return
        const next = Object.assign({}, favoritesMap)
        if (next[t.path]) { delete next[t.path]; showToast("Removed from Favorites") }
        else { next[t.path] = true; showToast("Saved to Favorites ♥"); if (fxHeavy) favBurstAnim.restart() }
        favoritesMap = next
        if (activeSection === "fav") rebuildFilteredTracks()
        scheduleSaveState()
    }

    function rebuildFilteredTracks(): void {
        const q = searchQuery.trim().toLowerCase()
        let base = allTracks
        if (activeSection === "fav") {
            base = []
            for (let i = 0; i < allTracks.length; i++) if (favoritesMap[allTracks[i].path]) base.push(allTracks[i])
        } else if (activeSection === "recent") {
            base = []
            for (let i = 0; i < recentPaths.length; i++) { const tr = findTrackByPath(recentPaths[i]); if (tr) base.push(tr) }
        } else if (activeSection === "video") {
            base = []
            for (let i = 0; i < allTracks.length; i++) if (allTracks[i].hasVideo) base.push(allTracks[i])
        } else if (activeSection === "folder" && activeFolder !== "") {
            base = []
            for (let i = 0; i < allTracks.length; i++) if (allTracks[i].folder === activeFolder) base.push(allTracks[i])
        } else if (activeSection === "playlist" && activePlaylist !== "") {
            const pList = playlists[activePlaylist] || []
            base = []
            for (let j = 0; j < pList.length; j++) { const tr = findTrackByPath(pList[j]); if (tr) base.push(tr) }
        }
        if (q !== "") {
            const filtered = []
            for (let i = 0; i < base.length; i++) {
                const t = base[i]
                const hay = t._hay !== undefined ? t._hay : ((t.title || "") + " " + (t.artist || "") + " " + (t.album || "") + " " + (t.codec || "")).toLowerCase()
                if (hay.indexOf(q) !== -1) filtered.push(t)
            }
            base = filtered
        }
        const fMap = Object.create(null)
        for (let i = 0; i < base.length; i++) {
            if (base[i] && base[i].path) fMap[base[i].path] = i
        }
        _idxStore.filteredByPath = fMap
        filteredTracks = base
        if (selectedIndex >= filteredTracks.length) selectedIndex = filteredTracks.length > 0 ? 0 : -1
        else if (selectedIndex < 0 && filteredTracks.length > 0) selectedIndex = 0
    }

    function switchSection(sec: string, extra: string): void {
        activeSection = sec
        if (sec === "folder") activeFolder = extra || ""
        else if (sec === "playlist") activePlaylist = extra || ""
        rebuildFilteredTracks()
    }

    function loadTrackAuxData(path: string): void {
        lyricsUserOffsetMs = Number(trackOffsets[path] || 0)
        lyricsLines = []; lyricsMode = "none"; lyricsSource = ""; lyricsAvailableSources = []; activeLyricIndex = -1
        lyricsLoading = true
        lyricsProc.targetPath = path
        lyricsProc.targetSrc = String(trackSources[path] || "")
        lyricsProc.forceOnline = false; lyricsProc.customQuery = ""
        lyricsProc.running = false; lyricsProc.running = true

        waveformLoading = true; waveformPeaks = []
        waveProc.targetPath = path
        waveProc.running = false; waveProc.running = true
    }

    function searchLyricsOnline(queryText: string): void {
        if (!currentTrackPath) return
        lyricsLoading = true
        lyricsProc.targetPath = currentTrackPath; lyricsProc.targetSrc = ""
        lyricsProc.forceOnline = true; lyricsProc.customQuery = (queryText || "").trim()
        lyricsProc.running = false; lyricsProc.running = true
    }

    function commitPlayTrack(trk: var, dir: int): void {
        if (!trk || !trk.path) return
        navDir = dir || 1
        currentTrack = trk
        currentTrackPath = trk.path
        lastTrackPath = trk.path
        positionMs = 0
        durationMs = trk.durationMs || 0
        playing = true
        paused = false
        pauseSilentTicks = 0

        const rec = recentPaths.filter(p => p !== trk.path)
        rec.unshift(trk.path)
        recentPaths = rec.slice(0, 40)

        sendMpv({
            cmd: "load", path: trk.path,
            title: trk.title || "", artist: trk.artist || "",
            album: trk.album || "", coverPath: trk.coverPath || "",
            durationMs: trk.durationMs || 0
        })
        loadTrackAuxData(trk.path)
        if (allowAnims) waveRevealAnim.restart()
        else waveformReveal = 1.0
        scheduleSaveState()
    }

    function playTrackWithRitual(trk: var, dir: int): void {
        if (!trk || !trk.path) return
        if (root.open && !root.theaterMode && cdStage) cdStage.triggerDiscDrop(trk, dir || 1)
        else commitPlayTrack(trk, dir || 1)
    }

    function playTrackObject(trk: var, dir: int): void {
        commitPlayTrack(trk, dir || 1)
        if (root.open && cdStage) cdStage.triggerSwitchPhysics(dir || 1)
    }

    function playFilteredIndex(idx: int, dir: int): void {
        if (idx < 0 || idx >= filteredTracks.length) return
        selectedIndex = idx
        libraryOpen = false
        playTrackWithRitual(filteredTracks[idx], dir === 0 ? 1 : dir)
    }

    function playFile(path: string): void {
        if (!path) return
        const existing = findTrackByPath(path)
        if (existing) playTrackWithRitual(existing, 1)
        else { probeProc.targetPath = path; probeProc.running = false; probeProc.running = true }
    }

    function playPause(): void {
        if (!currentTrackPath) {
            if (filteredTracks.length > 0) playFilteredIndex(Math.max(0, selectedIndex), 1)
            return
        }
        if (!playing && positionMs === 0 && currentTrack) {
            playTrackWithRitual(currentTrack, 1)
            return
        }
        sendMpv({ cmd: "pause", value: !paused })
    }

    function enqueueTrack(trk: var): void {
        if (!trk || !trk.path) return
        const q = upNextQueue.slice(); q.push(trk); upNextQueue = q
        showToast("Up Next: " + trk.title)
    }

    function moveQueueItem(idx: int, delta: int): void {
        const ni = idx + delta
        if (ni < 0 || ni >= upNextQueue.length) return
        const q = upNextQueue.slice()
        const tmp = q[idx]; q[idx] = q[ni]; q[ni] = tmp
        upNextQueue = q
    }

    function handleTrackEof(): void {
        if (loopMode === "one" && currentTrack) { playTrackObject(currentTrack, 1); return }
        nextTrack()
    }

    onShuffleChanged: if (stateReady) sendMpv({ cmd: "shuffle", value: shuffle })
    onLoopModeChanged: if (stateReady) sendMpv({ cmd: "loop", value: loopMode })

    function nextTrack(): void {
        if (upNextQueue.length > 0) {
            const q = upNextQueue.slice(); const nextObj = q.shift(); upNextQueue = q
            playTrackObject(nextObj, 1); return
        }
        const list = filteredTracks.length > 0 ? filteredTracks : allTracks
        if (list.length === 0) return
        if (shuffle && list.length > 1) {
            let rIdx = Math.floor(Math.random() * list.length)
            if (list[rIdx].path === currentTrackPath) rIdx = (rIdx + 1) % list.length
            playTrackObject(list[rIdx], 1); return
        }
        let cur = (list === filteredTracks) ? filteredIndexForPath(currentTrackPath) : -1
        if (cur < 0) {
            for (let i = 0; i < list.length; i++) if (list[i].path === currentTrackPath) { cur = i; break }
        }
        if (cur + 1 < list.length) playTrackObject(list[cur + 1], 1)
        else if (loopMode === "all") playTrackObject(list[0], 1)
        else { playing = false; paused = true }
    }

    function prevTrack(): void {
        if (positionMs > 3200) { seekToMs(0); if (cdStage) cdStage.triggerSwitchPhysics(-1); return }
        const list = filteredTracks.length > 0 ? filteredTracks : allTracks
        if (list.length === 0) return
        let cur = (list === filteredTracks) ? filteredIndexForPath(currentTrackPath) : -1
        if (cur < 0) {
            for (let i = 0; i < list.length; i++) if (list[i].path === currentTrackPath) { cur = i; break }
        }
        const prevIdx = cur > 0 ? (cur - 1) : (loopMode === "all" ? list.length - 1 : 0)
        playTrackObject(list[prevIdx], -1)
    }

    function seekToMs(ms: int): void {
        const clamped = Math.max(0, Math.min(Math.max(0, durationMs), ms))
        positionMs = clamped
        sendMpv({ cmd: "seek", sec: clamped / 1000.0 })
        syncActiveLyricIndex()
    }

    function setVolume(v: real): void { volume = Math.max(0, Math.min(130, Math.round(v))); sendMpv({ cmd: "volume", value: volume }); scheduleSaveState() }
    function toggleMute(): void { muted = !muted; sendMpv({ cmd: "mute", value: muted }); scheduleSaveState() }
    function setSpeed(sp: real): void { playbackSpeed = sp; sendMpv({ cmd: "speed", value: sp }); scheduleSaveState() }
    function cycleSpeed(): void {
        const vals = [0.85, 1.0, 1.15, 1.25]
        let idx = 1
        for (let i = 0; i < vals.length; i++) if (Math.abs(playbackSpeed - vals[i]) < 0.02) { idx = i; break }
        setSpeed(vals[(idx + 1) % vals.length])
    }
    function togglePitchLock(): void { pitchLock = !pitchLock; sendMpv({ cmd: "pitch_lock", value: pitchLock }); scheduleSaveState() }
    function toggleReverb(): void { reverbOn = !reverbOn; sendMpv({ cmd: "reverb", value: reverbOn }); scheduleSaveState() }
    function cycleCava(delta: int): void { cavaMode = (cavaMode + (delta || 1) + 5) % 5; scheduleSaveState() }
    function cycleLyricAnim(delta: int): void { lyricMode = (lyricMode + (delta || 1) + 6) % 6; lyricAnimTest(); scheduleSaveState() }
    function cycleCarrier(delta: int): void { carrierMode = (carrierMode + (delta || 1) + 4) % 4; scheduleSaveState() }

    // O(log N) binary search for lyric timestamp lookup
    function _binarySearchLyric(lines: var, effMs: int): int {
        let lo = 0
        let hi = lines.length - 1
        let found = -1
        while (lo <= hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].tMs <= effMs) {
                found = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return found
    }

    function syncActiveLyricIndex(): void {
        if (lyricsMode !== "word" && lyricsMode !== "line") return
        const lines = lyricsLines || []
        if (lines.length === 0) { activeLyricIndex = -1; return }
        const eff = positionMs + lyricsFileOffsetMs + lyricsUserOffsetMs
        const found = _binarySearchLyric(lines, eff)
        if (found !== activeLyricIndex) { lyricLineParity = !lyricLineParity; activeLyricIndex = found }
    }

    function lyricAtMs(ms: int): string {
        if (lyricsMode !== "word" && lyricsMode !== "line") return ""
        const lines = lyricsLines || []
        if (lines.length === 0) return ""
        const idx = _binarySearchLyric(lines, ms + lyricsFileOffsetMs + lyricsUserOffsetMs)
        return idx >= 0 ? (lines[idx].text || "") : ""
    }

    function nudgeOffset(deltaMs: int): void {
        lyricsUserOffsetMs += deltaMs
        if (currentTrackPath !== "") {
            const next = Object.assign({}, trackOffsets)
            next[currentTrackPath] = lyricsUserOffsetMs
            trackOffsets = next
        }
        syncActiveLyricIndex()
        showToast("Sync offset: " + (lyricsUserOffsetMs >= 0 ? "+" : "") + lyricsUserOffsetMs + "ms")
        scheduleSaveState()
    }

    function switchLyricsSource(src: string): void {
        if (!currentTrackPath) return
        const next = Object.assign({}, trackSources)
        next[currentTrackPath] = src
        trackSources = next
        lyricsLoading = true
        lyricsProc.targetPath = currentTrackPath; lyricsProc.targetSrc = src
        lyricsProc.forceOnline = src.startsWith("lrclib:") || src.startsWith("ovh:")
        lyricsProc.customQuery = ""
        lyricsProc.running = false; lyricsProc.running = true
        scheduleSaveState()
    }

    function exportCurrentLrc(): void { if (!currentTrackPath) return; exportProc.targetPath = currentTrackPath; exportProc.running = false; exportProc.running = true }
    function copyCurrentLyricLine(): void {
        const lines = lyricsLines || []
        const ln = (activeLyricIndex >= 0 && activeLyricIndex < lines.length) ? lines[activeLyricIndex].text : ""
        if (!ln) { showToast("No active lyric line"); return }
        _pendingCopyPayload = String(ln)
        if (copyTextProc.running) copyTextProc.running = false
        copyTextProc.stdinEnabled = true
        copyTextProc.running = true
        showToast("Copied lyric line")
    }

    function createPlaylist(name: string): void {
        const clean = name.trim(); if (!clean) return
        const next = Object.assign({}, playlists); if (!next[clean]) next[clean] = []
        playlists = next; scheduleSaveState(); showToast("Playlist created: " + clean)
    }
    function addSelectedToPlaylist(name: string): void {
        const trk = (selectedIndex >= 0 && selectedIndex < filteredTracks.length) ? filteredTracks[selectedIndex] : currentTrack
        if (!trk || !playlists[name]) return
        const arr = playlists[name].slice(); if (arr.indexOf(trk.path) === -1) arr.push(trk.path)
        const next = Object.assign({}, playlists); next[name] = arr; playlists = next
        scheduleSaveState(); showToast("Added to " + name)
    }
    function deletePlaylist(name: string): void {
        const next = Object.assign({}, playlists); delete next[name]; playlists = next
        if (activeSection === "playlist" && activePlaylist === name) switchSection("all", "")
        scheduleSaveState()
    }
    function addMusicDir(p: string): void {
        const exp = p.startsWith("~") ? (homeDir + p.slice(1)) : p
        if (musicDirs.indexOf(exp) === -1) { musicDirs = musicDirs.concat([exp]); scheduleSaveState(); rescanLibrary() }
    }
    function removeMusicDir(p: string): void {
        if (musicDirs.length <= 1) return
        musicDirs = musicDirs.filter(x => x !== p); scheduleSaveState(); rescanLibrary()
    }
    function openSystemSettings(): void { Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "toggle"]) }

    function formatTime(ms: real): string {
        const s = Math.max(0, Math.floor((ms || 0) / 1000))
        const m = Math.floor(s / 60); const rem = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (rem < 10 ? "0" : "") + rem
    }
    function formatTimeDetailed(ms: real): string {
        const total = Math.max(0, Math.floor(ms || 0))
        const m = Math.floor(total / 60000); const s = Math.floor((total % 60000) / 1000); const cs = Math.floor((total % 1000) / 10)
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s + "." + (cs < 10 ? "0" : "") + cs
    }

    function moveSelection(dx: int, dy: int): void {
        const count = filteredTracks.length
        if (count <= 0) return
        if (selectedIndex < 0) { selectedIndex = 0; return }
        if (gridView) {
            const cols = Math.max(1, gridCols)
            const next = selectedIndex + dx + dy * cols
            if (next < 0 || next >= count) return
            selectedIndex = next
            if (fxHeavy) { gridKickX = dx * 7; gridKickY = dy * 7; gridPulseScale = 1.06; gridImpulseAnim.restart() }
        } else {
            selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + dy))
        }
    }

    function isLibrarySearchFocused(): bool {
        const lib = libraryDrawerLoader.item as MusicLibraryDrawer_UI
        return lib ? lib.searchFocused : false
    }
    function focusLibrarySearch(): void {
        const lib = libraryDrawerLoader.item as MusicLibraryDrawer_UI
        if (lib) {
            _pendingSearchFocus = false
            lib.focusSearch()
        } else {
            _pendingSearchFocus = true
        }
    }
    function clearLibraryFocus(): void {
        const lib = libraryDrawerLoader.item as MusicLibraryDrawer_UI
        if (lib) lib.clearFocus()
    }

    // =====================================================================
    // ===  FULLSCREEN MINIMALIST INTERFACE (Y2K CD DECK + LYRIC STAGE)    ===
    // =====================================================================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (e) => {
            if (root.typingInSubInput || root.isLibrarySearchFocused()) {
                if (e.key === Qt.Key_Escape) {
                    root.typingInSubInput = false; root.clearLibraryFocus(); root.newPlaylistMode = false
                    keyScope.forceActiveFocus(); e.accepted = true
                }
                return
            }

            const shift = Boolean(e.modifiers & Qt.ShiftModifier)
            if (e.key === Qt.Key_Escape) {
                if (root.settingsOpen) { root.settingsOpen = false; e.accepted = true; return }
                if (root.libraryOpen) { root.libraryOpen = false; e.accepted = true; return }
                if (root.theaterMode) { root.theaterMode = false; e.accepted = true; return }
                root.closePlayer(); e.accepted = true
            } else if (e.key === Qt.Key_Space) { root.playPause(); e.accepted = true }
            else if (e.key === Qt.Key_Slash) { root.libraryOpen = true; root.focusLibrarySearch(); e.accepted = true }
            else if (e.key === Qt.Key_B) { root.libraryOpen = !root.libraryOpen; e.accepted = true }
            else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) { if (!root.libraryOpen) root.libraryOpen = true; root.moveSelection(0, 1); e.accepted = true }
            else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) { if (!root.libraryOpen) root.libraryOpen = true; root.moveSelection(0, -1); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                if (root.libraryOpen) { root.playFilteredIndex(root.selectedIndex, 1); root.libraryOpen = false }
                else root.playPause()
                e.accepted = true
            } else if (e.key === Qt.Key_A) {
                if (root.selectedIndex >= 0 && root.selectedIndex < root.filteredTracks.length) root.enqueueTrack(root.filteredTracks[root.selectedIndex])
                e.accepted = true
            } else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) {
                if (shift || !root.libraryOpen) {
                    if (shift) root.prevTrack()
                    else root.seekToMs(root.positionMs - 5000)
                } else if (root.gridView) root.moveSelection(-1, 0)
                else root.seekToMs(root.positionMs - 5000)
                e.accepted = true
            } else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) {
                if (shift || !root.libraryOpen) {
                    if (shift) root.nextTrack()
                    else root.seekToMs(root.positionMs + 5000)
                } else if (root.gridView) root.moveSelection(1, 0)
                else root.seekToMs(root.positionMs + 5000)
                e.accepted = true
            } else if (e.key === Qt.Key_C) { root.cycleCava(shift ? -1 : 1); e.accepted = true }
            else if (e.key === Qt.Key_Y) { root.cycleLyricAnim(shift ? -1 : 1); e.accepted = true }
            else if (e.key === Qt.Key_F || e.key === Qt.Key_Tab) { root.theaterMode = !root.theaterMode; e.accepted = true }
            else if (e.key === Qt.Key_S) { root.shuffle = !root.shuffle; root.scheduleSaveState(); e.accepted = true }
            else if (e.key === Qt.Key_R) { root.loopMode = root.loopMode === "off" ? "all" : (root.loopMode === "all" ? "one" : "off"); root.scheduleSaveState(); e.accepted = true }
            else if (e.key === Qt.Key_M) { root.toggleMute(); e.accepted = true }
            else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) { root.setVolume(root.volume + 5); e.accepted = true }
            else if (e.key === Qt.Key_Minus) { root.setVolume(root.volume - 5); e.accepted = true }
            else if (e.key === Qt.Key_BracketLeft) { root.nudgeOffset(shift ? -500 : -100); e.accepted = true }
            else if (e.key === Qt.Key_BracketRight) { root.nudgeOffset(shift ? 500 : 100); e.accepted = true }
            else if (e.key === Qt.Key_D) { root.toggleFavorite(root.currentTrack); e.accepted = true }
            else if (e.key === Qt.Key_G) { root.gridView = !root.gridView; root.scheduleSaveState(); e.accepted = true }
            else if (e.key === Qt.Key_Comma) { root.settingsOpen = !root.settingsOpen; e.accepted = true }
        }

        // =============================================================
        // FULLSCREEN MINIMAL CANVAS
        // =============================================================
        Rectangle {
            id: rootStage
            anchors.fill: parent
            color: root.cStageBg
            clip: true

            layer.enabled: root.windowAnimating
            layer.smooth: true

            opacity: root.open ? 1.0 : 0.0
            scale: (root.open || !root.animWindow) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (root.open || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y { enabled: root.allowAnims; NumberAnimation { duration: root.dur(root.open ? 260 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.6 : 0 } }
            }
            Behavior on opacity { enabled: root.allowAnims; NumberAnimation { duration: root.dur(root.open ? 200 : 140); easing.type: root.easeStd } }
            Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.dur(root.open ? 260 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.6 : 0 } }

            // Soft minimal ambient accent wash (pure Rectangle gradient, zero shaders!)
            Rectangle {
                anchors.fill: parent
                visible: !root.perfMode
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.cWashLeft }
                    GradientStop { position: 0.5; color: "transparent" }
                    GradientStop { position: 1.0; color: root.cWashRight }
                }
            }

            // Full-bleed subtle background CAVA visualizer
            MusicCava_UI {
                anchors.fill: parent
                anchors.topMargin: 72
                anchors.bottomMargin: 120
                mp: root
                opacity: root.theaterMode ? 0.68 : root.cavaBgOpacity
                Behavior on opacity { enabled: root.allowAnims; NumberAnimation { duration: root.dur(260) } }
                z: 1
            }

            // Drag & Drop anywhere on the fullscreen canvas
            DropArea {
                id: dropArea
                anchors.fill: parent
                enabled: root.open
                z: 90
                onDropped: (drop) => {
                    if (drop.hasUrls && drop.urls.length > 0) {
                        for (let i = 0; i < drop.urls.length; i++) {
                            const p = decodeURIComponent(drop.urls[i].toString().replace(/^file:\/\/(localhost)?/, ""))
                            if (i === 0) root.playFile(p)
                            else { const t = root.findTrackByPath(p); if (t) root.enqueueTrack(t) }
                        }
                    }
                }
            }

            Rectangle {
                visible: dropArea.containsDrag
                anchors.centerIn: parent; z: 95
                width: 300; height: 56; radius: root.rad16
                color: root.cBg; border.width: 2; border.color: root.accent
                Text {
                    anchors.centerIn: parent; text: "DROP AUDIO TO SPIN DISC"; textFormat: Text.PlainText
                    color: root.accent; font.family: root.fontMono; font.pixelSize: root.fs12; font.bold: true; font.letterSpacing: 2
                }
            }

            // =========================================================
            // MAIN COLUMN: MINIMAL TOP BAR + HERO STAGE + FLOATING DOCK
            // =========================================================
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.max(28, Math.round(parent.width * 0.032))
                anchors.rightMargin: Math.max(28, Math.round(parent.width * 0.032))
                anchors.topMargin: 22
                anchors.bottomMargin: 24
                spacing: 14
                z: 10

                // --- 1. MINIMAL TOP BAR (48px) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    spacing: 10

                    RowLayout {
                        spacing: 10
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: root.playing ? root.accent : root.cTextDim
                        }
                        Text {
                            text: "DEVX // DECK"; textFormat: Text.PlainText
                            color: root.cText
                            font.family: root.fontMono; font.pixelSize: root.fs12; font.bold: true; font.letterSpacing: 2
                        }
                        Text {
                            text: String(Math.max(1, cdStage.playingListIndex + 1)).padStart(2, "0") + " / " + String(Math.max(1, cdStage.trackList.length)).padStart(2, "0")
                            textFormat: Text.PlainText
                            color: root.accent
                            font.family: root.fontMono; font.pixelSize: root.fs11; font.bold: true
                        }
                        Text {
                            visible: root.currentTrack !== null
                            text: root.currentTrack
                                  ? ("·  " + (root.currentTrack.codec || "AUDIO")
                                     + (root.currentTrack.bitDepth > 0 ? (" " + root.currentTrack.bitDepth + "/" + root.currentTrack.sampleRate) : "")
                                     + (root.currentTrack.bpm > 0 ? (" · " + root.currentTrack.bpm + " BPM") : ""))
                                  : ""
                            textFormat: Text.PlainText
                            color: root.cTextDim
                            font.family: root.fontMono; font.pixelSize: root.fs10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.toastText !== ""
                        text: root.toastText; textFormat: Text.PlainText
                        color: root.accent
                        font.family: root.fontMono; font.pixelSize: root.fs10; font.bold: true
                    }

                    // Static Top Bar Ghost Action Pills (zero delegate recreation on click!)
                    Repeater {
                        model: root.topBarBtns
                        delegate: Rectangle {
                            id: topPill
                            required property var modelData
                            readonly property string bid: modelData.id
                            readonly property bool isAct: (bid === "tracks" && root.libraryOpen)
                                                       || (bid === "theater" && root.theaterMode)
                                                       || (bid === "set" && root.settingsOpen)
                            readonly property string lbl: {
                                if (bid === "tracks")  return "\uf03a TRACKS"
                                if (bid === "cava")    return "CAVA · " + root.cavaModeNames[root.cavaMode]
                                if (bid === "lyrics")  return "LYR · " + root.lyricModeNames[root.lyricMode]
                                if (bid === "theater") return root.theaterMode ? "⤡ DECK" : "⤢ LYRICS"
                                if (bid === "set")     return "\uf013"
                                return "✕"
                            }
                            height: 36
                            width: Math.max(36, pTxt.implicitWidth + 24)
                            radius: root.rad18
                            color: isAct
                                   ? root.accent
                                   : (bid === "close" && pMa.containsMouse
                                      ? root.cDanger
                                      : (pMa.containsMouse ? root.cText10 : root.cSurf65))
                            border.width: 1
                            border.color: isAct ? root.accent : root.cMangaBorder
                            Behavior on color { enabled: root.allowAnims; ColorAnimation { duration: root.dur(120) } }

                            Text {
                                id: pTxt; anchors.centerIn: parent
                                text: topPill.lbl; textFormat: Text.PlainText
                                color: topPill.isAct
                                       ? root.onAccent
                                       : (topPill.bid === "close" && pMa.containsMouse ? "#ffffff" : root.cText)
                                font.family: root.fontMono; font.pixelSize: root.fs10; font.bold: topPill.isAct
                            }
                            MouseArea {
                                id: pMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => {
                                    if (topPill.bid === "tracks") { root.libraryOpen = !root.libraryOpen; if (root.libraryOpen) root.settingsOpen = false }
                                    else if (topPill.bid === "cava") root.cycleCava(m.button === Qt.RightButton ? -1 : 1)
                                    else if (topPill.bid === "lyrics") root.cycleLyricAnim(m.button === Qt.RightButton ? -1 : 1)
                                    else if (topPill.bid === "theater") root.theaterMode = !root.theaterMode
                                    else if (topPill.bid === "set") {
                                        if (m.button === Qt.RightButton) root.openSystemSettings()
                                        else { root.settingsOpen = !root.settingsOpen; if (root.settingsOpen) root.libraryOpen = false }
                                    } else if (topPill.bid === "close") root.closePlayer()
                                }
                                onWheel: (w) => {
                                    if (topPill.bid === "cava") root.cycleCava(w.angleDelta.y < 0 ? 1 : -1)
                                    else if (topPill.bid === "lyrics") root.cycleLyricAnim(w.angleDelta.y < 0 ? 1 : -1)
                                }
                            }
                        }
                    }
                }

                // --- 2. SPACIOUS FULLSCREEN HERO STAGE ---
                RowLayout {
                    id: heroStageRow
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.theaterMode ? 0 : Math.max(24, Math.round(root.width * 0.03))

                    // LEFT HALF: Y2K CD Deck + Jewel Case + Orbital Mini-Discs
                    MusicCdStage_UX {
                        id: cdStage
                        mp: root
                        Layout.fillHeight: true
                        Layout.fillWidth: false
                        Layout.preferredWidth: root.theaterMode ? 0 : Math.round(root.width * 0.48)
                        visible: !root.theaterMode
                        opacity: root.theaterMode ? 0.0 : 1.0
                        Behavior on opacity { enabled: root.allowAnims; NumberAnimation { duration: root.dur(220) } }
                    }

                    // RIGHT HALF (or FULL WIDTH in Theater Mode): Editorial Track Info + Pure Lyrics
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 16
                        Layout.bottomMargin: 12
                        spacing: 16

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: root.theaterMode ? Text.AlignHCenter : Text.AlignLeft
                                text: root.currentTrack ? root.currentTrack.title : "No Track Loaded"
                                textFormat: Text.PlainText
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: Math.round((root.theaterMode ? 34 : 32) * root.fontScale)
                                font.weight: Font.Black
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: root.theaterMode ? Text.AlignHCenter : Text.AlignLeft
                                text: root.currentTrack
                                      ? (root.currentTrack.artist + (root.currentTrack.album ? ("  —  " + root.currentTrack.album) : ""))
                                      : "Press TRACKS or / to choose music"
                                textFormat: Text.PlainText
                                color: root.cTextDim
                                font.family: root.fontUi
                                font.pixelSize: root.fs15
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.cDivider
                        }

                        MusicLyrics_UI {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            mp: root
                            theaterLarge: root.theaterMode
                        }
                    }
                }

                // --- 3. MINIMAL FLOATING BOTTOM TRANSPORT DOCK ---
                MusicBottomDock_UI {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.min(parent.width, 1080)
                    Layout.preferredHeight: 92
                    mp: root
                }
            }

            // =========================================================
            // SLIDE-OVER DIMMER
            // =========================================================
            Rectangle {
                anchors.fill: parent
                z: 40
                visible: root.libraryOpen || root.settingsOpen
                color: root.cDimmerBg
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    onClicked: { root.libraryOpen = false; root.settingsOpen = false; keyScope.forceActiveFocus() }
                }
            }

            // =========================================================
            // LAZY LEFT SLIDE-OVER DRAWER: LIBRARY + SEARCH + PLAYLISTS + QUEUE
            // =========================================================
            Loader {
                id: libraryDrawerLoader
                z: 50
                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                anchors.margins: 18
                width: Math.min(430, Math.round(parent.width * 0.36))
                active: root.open && (root.libraryOpen || root._libUnloadKeep)
                sourceComponent: Component {
                    MusicLibraryDrawer_UI {
                        anchors.fill: parent
                        mp: root
                        keyFocusTarget: keyScope
                    }
                }
                onLoaded: {
                    if (root._pendingSearchFocus) {
                        root._pendingSearchFocus = false
                        const lib = item as MusicLibraryDrawer_UI
                        if (lib) Qt.callLater(() => lib.focusSearch())
                    }
                }
            }

            // =========================================================
            // LAZY RIGHT SLIDE-OVER DRAWER: LIVE SETTINGS
            // =========================================================
            Loader {
                id: settingsDrawerLoader
                z: 50
                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                anchors.margins: 18
                width: 344
                active: root.open && (root.settingsOpen || root._setUnloadKeep)
                sourceComponent: Component {
                    MusicSettingsDrawer_UI {
                        anchors.fill: parent
                        mp: root
                    }
                }
            }
        }
    }
}
