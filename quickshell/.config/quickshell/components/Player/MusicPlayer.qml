import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // =====================================================================
    // ===  ДВИЖОК СТИЛЯ И АНИМАЦИЙ (100% синхронизация с devx-ui.json)    ===
    // =====================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    readonly property string musicStatePath: Quickshell.env("HOME") + "/.config/quickshell/music_state.json"
    readonly property string backendScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/music_backend.py"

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

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary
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
    readonly property color cMangaBorder: isDark ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(0.06, 0.07, 0.10, 0.34)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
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
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0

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
    function glass(c, alpha) { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))) }
    function r(n) { return Math.max(0, Math.round(n * rMul)) }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms) { return Math.round(ms * durMul) }
    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k]
        }
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {} }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ ПЛЕЕРА И ПЕРСИСТЕНТНОСТЬ (~/.config/quickshell/music_state.json)
    // =====================================================================
    signal cavaFrame()
    signal lyricAnimTest()

    property bool open: false
    readonly property bool hasActiveAudio: playing || currentTrackPath !== ""

    property bool stateReady: false
    property var musicDirs: [Quickshell.env("HOME") + "/Music"]
    property var allTracks: []
    property var filteredTracks: []
    property var folders: []
    property var favoritesMap: ({})
    property var recentPaths: []
    property var playlists: ({}) // { name: [path, ...] }
    property var upNextQueue: [] // array of track objects
    property var trackOffsets: ({}) // { path: ms }
    property var trackSources: ({}) // { path: sourceId }

    property string activeSection: "all" // "all" | "fav" | "recent" | "video" | "folder" | "playlist"
    property string activeFolder: ""
    property string activePlaylist: ""
    property string searchQuery: ""
    property int selectedIndex: -1
    property bool gridView: false
    property bool theaterMode: false
    property bool theaterPickerOpen: false
    property bool settingsOpen: false
    property bool newPlaylistMode: false

    // Playback state (synced from mpv --daemon events)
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
    property string loopMode: "all" // "off" | "all" | "one"
    property real playbackSpeed: 1.0
    property bool pitchLock: true
    property bool reverbOn: false

    // Visualizer & Carrier & Lyrics settings
    property int cavaMode: 0 // 0=MIRROR, 1=WAVE, 2=RADIAL, 3=HALFTONE, 4=PERIMETER
    property real cavaGain: 1.15
    property real cavaSmooth: 0.45
    property real cavaBgOpacity: 0.30
    property int carrierMode: 1 // 0=COVER, 1=VINYL, 2=CASSETTE, 3=RADAR
    property int lyricMode: 0 // 0=SLAM, 1=BUBBLE, 2=KARAOKE, 3=GLITCH, 4=CENSOR, 5=FADE
    property real lyricFontScale: 1.0
    property bool shakeEnabled: true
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

    // Audio physics & CAVA
    property var cavaBars: new Array(48).fill(0)
    property bool cavaHasAudio: false
    property real bassEnergy: 0.0
    property real bassAvg: 0.20
    property real prevBass: 0.0
    property real beatPump: 0.0
    property real idlePhase: 0.0
    property double lastKickMs: 0
    property double lastDropMs: 0
    property int pauseSilentTicks: 0

    // Manga Edit Engine animation properties
    property real shuchusenProgress: 0.0
    property real shuchusenAlpha: 0.0
    property real impactFlash: 0.0
    property real impactScale: 1.0
    property real chromaticSplit: 0.0
    property real shakeX: 0.0
    property bool dropInvertActive: false
    property bool peakLedLit: false
    property real previewTilt: 0.0
    property real previewFlyX: 0.0
    property real previewFlyScale: 1.0
    property real speechPointerY: 96.0
    property real territoryPulse: 0.0
    property string territoryLabel: "TERRITORY // SEARCH"
    property string sfxText: ""
    property real sfxProgress: 0.0
    property bool sfxDanger: false
    property real listReveal: 1.0
    property int navDir: 1
    property real odometerY: 0.0
    property int gridCols: 4
    property real gridKickX: 0.0
    property real gridKickY: 0.0
    property real gridPulseScale: 1.0
    property real favBurstProg: 0.0
    property string toastText: ""

    readonly property var cavaModeNames: ["MIRROR", "WAVE", "RADIAL", "HALFTONE", "PERIMETER"]
    readonly property var lyricModeNames: ["SLAM", "BUBBLE", "KARAOKE", "GLITCH", "CENSOR", "FADE"]
    readonly property var carrierNames: ["COVER", "VINYL", "CASSETTE", "RADAR"]

    readonly property int designW: 1180
    readonly property int designH: 740
    readonly property real fitScale: Math.max(0.42, Math.min(((root.screen ? root.screen.width : 1920) * 0.88) / designW, ((root.screen ? root.screen.height : 1200) * 0.88) / designH, root.winScale))

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.round(designW * fitScale)
    implicitHeight: Math.round(designH * fitScale)
    WlrLayershell.namespace: "devx-musicplayer"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // =====================================================================
    // ===  ПЕРСИСТЕНТНОСТЬ СОСТОЯНИЯ                                      ===
    // =====================================================================
    FileView {
        id: musicStateFile
        path: root.musicStatePath
        blockLoading: true
        onLoaded: root.applyMusicState(text())
    }

    Timer {
        id: saveStateTimer
        interval: 150
        repeat: false
        onTriggered: root.saveStateNow()
    }

    function applyMusicState(raw) {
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

    function scheduleSaveState() {
        if (!stateReady) return
        saveStateTimer.restart()
    }

    function saveStateNow() {
        saveStateTimer.stop()
        const payload = JSON.stringify({
            musicDirs: musicDirs, cavaMode: cavaMode, cavaGain: cavaGain, cavaBgOpacity: cavaBgOpacity,
            carrierMode: carrierMode, lyricMode: lyricMode, lyricFontScale: lyricFontScale,
            volume: volume, muted: muted, shuffle: shuffle, loopMode: loopMode,
            playbackSpeed: playbackSpeed, pitchLock: pitchLock, reverbOn: reverbOn,
            gridView: gridView, shakeEnabled: shakeEnabled, safeImpactFlash: safeImpactFlash,
            stopAudioOnClose: stopAudioOnClose, favoritesMap: favoritesMap, recentPaths: recentPaths.slice(0, 40),
            playlists: playlists, trackOffsets: trackOffsets, trackSources: trackSources,
            lastTrackPath: currentTrackPath || lastTrackPath
        })
        Quickshell.execDetached([
            "sh", "-c",
            "DIR=$(dirname \"$1\"); mkdir -p \"$DIR\" && TMP=\"${1}.tmp.$$\" && printf '%s' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", root.musicStatePath, payload
        ])
    }

    // =====================================================================
    // ===  АНИМАЦИОННЫЙ ДВИЖОК (MANGA EDIT + BASS PHYSICS + SFX)          ===
    // =====================================================================
    ParallelAnimation {
        id: shuchusenAnim
        NumberAnimation { target: root; property: "shuchusenProgress"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutExpo }
        SequentialAnimation {
            NumberAnimation { target: root; property: "shuchusenAlpha"; from: 0.0; to: 0.88; duration: 35; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "shuchusenAlpha"; to: 0.0; duration: 105; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            NumberAnimation { target: root; property: "chromaticSplit"; from: 0.0; to: 2.6; duration: 40; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 95; easing.type: Easing.OutExpo }
        }
    }

    SequentialAnimation {
        id: kickRecoilAnim
        NumberAnimation { target: root; property: "impactScale"; to: 1.032; duration: 38; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "impactScale"; to: 1.0; duration: 200; easing.type: Easing.OutExpo }
    }

    ParallelAnimation {
        id: dropEditAnim
        SequentialAnimation {
            PropertyAction { target: root; property: "dropInvertActive"; value: true }
            PropertyAction { target: root; property: "peakLedLit"; value: true }
            NumberAnimation { target: root; property: "chromaticSplit"; from: 0.0; to: 3.4; duration: 32; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 68; easing.type: Easing.OutExpo }
            PropertyAction { target: root; property: "dropInvertActive"; value: false }
            PauseAnimation { duration: 45 }
            PropertyAction { target: root; property: "peakLedLit"; value: false }
        }
        SequentialAnimation {
            NumberAnimation { target: root; property: "shakeX"; to: root.shakeEnabled ? 1.8 : 0.0; duration: 25 }
            NumberAnimation { target: root; property: "shakeX"; to: root.shakeEnabled ? -1.6 : 0.0; duration: 25 }
            NumberAnimation { target: root; property: "shakeX"; to: 0.0; duration: 35; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            NumberAnimation { target: root; property: "impactFlash"; to: root.safeImpactFlash ? 0.0 : 0.18; duration: 24 }
            NumberAnimation { target: root; property: "impactFlash"; to: 0.0; duration: 65 }
        }
    }

    SequentialAnimation {
        id: glitchShakeAnim
        NumberAnimation { target: root; property: "shakeX"; to: 6; duration: 34 }
        NumberAnimation { target: root; property: "shakeX"; to: -6; duration: 34 }
        NumberAnimation { target: root; property: "shakeX"; to: 3; duration: 34 }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 45; easing.type: Easing.OutQuad }
    }

    ParallelAnimation {
        id: trackCutAnim
        NumberAnimation { target: root; property: "previewTilt"; from: -2.2 * root.navDir; to: 0.0; duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.65 }
        NumberAnimation { target: root; property: "previewFlyX"; from: 28 * root.navDir; to: 0.0; duration: root.dur(235); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
        NumberAnimation { target: root; property: "previewFlyScale"; from: 0.94; to: 1.0; duration: root.dur(220); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        NumberAnimation { target: root; property: "odometerY"; from: 10 * root.navDir; to: 0.0; duration: root.dur(180); easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: waveRevealAnim
        target: root; property: "waveformReveal"; from: 0.0; to: 1.0; duration: root.dur(280); easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: territoryAnim
        target: root; property: "territoryPulse"; from: 0.001; to: 1.0; duration: root.dur(440); easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: sfxAnim
        target: root; property: "sfxProgress"; from: 0.0; to: 1.0; duration: root.dur(520); easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: listRevealAnim
        target: root; property: "listReveal"; from: 0.72; to: 1.0; duration: root.dur(210); easing.type: root.easeStd
    }

    ParallelAnimation {
        id: gridImpulseAnim
        NumberAnimation { target: root; property: "gridKickX"; to: 0.0; duration: root.dur(165); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridKickY"; to: 0.0; duration: root.dur(165); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridPulseScale"; to: 1.0; duration: root.dur(185); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    NumberAnimation {
        id: favBurstAnim
        target: root; property: "favBurstProg"; from: 0.0; to: 1.0; duration: root.dur(260); easing.type: Easing.OutExpo
    }

    Timer {
        id: toastTimer
        interval: 2600
        repeat: false
        onTriggered: root.toastText = ""
    }

    function showToast(msg) {
        toastText = msg
        toastTimer.restart()
    }

    function triggerSfx(txt, danger) {
        if (!fxHeavy) return
        sfxText = txt
        sfxDanger = Boolean(danger)
        sfxAnim.restart()
    }

    function triggerTerritory(label, sfx) {
        if (!fxHeavy) return
        territoryLabel = label || "TERRITORY // SEARCH"
        territoryAnim.restart()
        if (sfx) triggerSfx(sfx, false)
    }

    function triggerCutEdit(dir, sfx) {
        navDir = dir || 1
        if (fxHeavy) {
            shuchusenAnim.restart()
            trackCutAnim.restart()
            if (sfx) triggerSfx(sfx, false)
            mpEditChrome.triggerChromaOnly()
        }
        waveRevealAnim.restart()
    }

    // =====================================================================
    // ===  MPV EVENT-DRIVEN DAEMON + CAVA + BACKEND PROCESSES             ===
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
                        root.triggerSfx("エラー!", true)
                        if (root.fxHeavy) glitchShakeAnim.restart()
                    }
                } catch (e) {}
            }
        }
    }

    function sendMpv(obj) {
        if (!mpvDaemon.running) mpvDaemon.running = true
        try { mpvDaemon.write(JSON.stringify(obj) + "\n") } catch (e) {}
    }

    // CAVA realtime stream — STRICTLY stopped when window is closed or sleeping on pause!
    Process {
        id: cavaProc
        running: root.open && (root.playing || root.pauseSilentTicks < 45)
        command: [
            "sh", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0; " +
            "CFG=/tmp/devx-music-cava-$$.conf; " +
            "trap 'rm -f \"$CFG\"' EXIT INT TERM; " +
            "printf '[general]\\nframerate = %s\\nbars = 48\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\n' \"$1\" > \"$CFG\"; " +
            "exec cava -p \"$CFG\"",
            "sh", root.perfMode ? "30" : "60"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line || !root.open) return
                const parts = line.trim().split(";")
                const next = root.cavaBars.slice()
                let maxV = 0
                let bassSum = 0
                const n = Math.min(48, parts.length)
                for (let i = 0; i < n; i++) {
                    if (parts[i] === "") continue
                    const tgt = root.playing ? (Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)) / 100.0) : 0.0
                    const prev = next[i] || 0
                    // Fast attack, slow decay!
                    const val = tgt > prev ? (prev * 0.25 + tgt * 0.75) : (prev * 0.58 + tgt * 0.42)
                    next[i] = val
                    if (val > maxV) maxV = val
                    if (i < 6) bassSum += val
                }
                root.cavaBars = next
                root.cavaHasAudio = maxV > 0.015
                const newBass = bassSum / 6.0
                root.bassEnergy = newBass
                root.bassAvg = root.bassAvg * 0.94 + newBass * 0.06
                root.beatPump = Math.max(0, root.beatPump * 0.84, newBass)

                if (root.playing && root.fxHeavy) {
                    const now = Date.now()
                    if (newBass > 0.72 && (now - root.lastDropMs) > 380) {
                        root.lastDropMs = now
                        dropEditAnim.restart()
                        kickRecoilAnim.restart()
                    } else if ((newBass - root.prevBass) > 0.14 && newBass > root.bassAvg * 1.25 && (now - root.lastKickMs) > 200) {
                        root.lastKickMs = now
                        kickRecoilAnim.restart()
                    }
                }
                root.prevBass = newBass
                root.cavaFrame()
            }
        }
    }

    // Idle / decay tick when open and paused (stops cleanly after 2s to save CPU!)
    Timer {
        interval: 45
        repeat: true
        running: root.open && !root.playing && root.pauseSilentTicks < 46 && !root.perfMode
        onTriggered: {
            root.pauseSilentTicks++
            root.idlePhase = (root.idlePhase + 0.06) % (Math.PI * 2)
            const next = root.cavaBars.slice()
            let any = false
            for (let i = 0; i < 48; i++) {
                next[i] = (next[i] || 0) * 0.78
                if (next[i] > 0.008) any = true
                else next[i] = 0
            }
            root.cavaBars = next
            root.cavaHasAudio = any
            root.bassEnergy = root.bassEnergy * 0.75
            root.beatPump = root.beatPump * 0.75
            root.cavaFrame()
        }
    }

    // Library scanner process
    Process {
        id: scanProc
        command: ["python3", root.backendScript, "--scan"].concat(root.musicDirs)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok) {
                        root.allTracks = res.tracks || []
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
                            if (root.lyricsMode !== "none") {
                                root.showToast("Found lyrics: " + root.lyricsSource)
                                root.triggerSfx("ドン!!", false)
                            } else {
                                root.showToast("Lyrics not found online")
                                root.triggerSfx("エラー!", true)
                            }
                        }
                    }
                } catch (e) {
                    root.lyricsMode = "none"; root.lyricsLines = []
                }
            }
        }
    }

    Process {
        id: waveProc
        property string targetPath: ""
        command: ["python3", root.backendScript, "--waveform", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.waveformLoading = false
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok && Array.isArray(res.peaks)) {
                        root.waveformPeaks = res.peaks
                        waveRevealAnim.restart()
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
                    if (res.ok) { root.showToast("Exported: " + res.outPath.split("/").pop()); root.triggerSfx("コピー!", false) }
                    else { root.showToast(res.error || "Export failed"); root.triggerSfx("エラー!", true) }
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
                    if (res.ok && res.track) root.playTrackObject(res.track, 1)
                } catch (e) {}
            }
        }
    }

    // =====================================================================
    // ===  УПРАВЛЕНИЕ БИБЛИОТЕКОЙ, ВОСПРОИЗВЕДЕНИЕМ И ЛИРИКОЙ             ===
    // =====================================================================
    Component.onCompleted: {
        uiCfgFile.reload()
        musicStateFile.reload()
        applyMusicState(musicStateFile.text())
        rescanLibrary()
    }

    function toggle() {
        open = !open
        if (open) {
            nowMs = Date.now()
            uiCfgFile.reload()
            if (allTracks.length === 0) rescanLibrary()
            keyScope.forceActiveFocus()
            mpEditChrome.triggerImpact()
            triggerSfx("ドン!!", false)
        } else {
            saveStateNow()
            if (stopAudioOnClose) {
                sendMpv({ cmd: "stop" })
                playing = false; paused = true
            }
        }
    }

    function openPlayer() { if (!open) toggle() }
    function closePlayer() { if (open) toggle() }

    function rescanLibrary() {
        scanProc.running = false
        scanProc.running = true
    }

    function findTrackByPath(p) {
        for (let i = 0; i < allTracks.length; i++) if (allTracks[i].path === p) return allTracks[i]
        return null
    }

    function isFavorite(p) { return Boolean(p && favoritesMap[p]) }

    function toggleFavorite(trk) {
        const t = trk || currentTrack
        if (!t || !t.path) return
        const next = Object.assign({}, favoritesMap)
        if (next[t.path]) {
            delete next[t.path]
            showToast("Removed from Favorites")
        } else {
            next[t.path] = true
            showToast("Added to Favorites ♥")
            if (fxHeavy) favBurstAnim.restart()
            triggerSfx("キュン!", false)
        }
        favoritesMap = next
        if (activeSection === "fav") rebuildFilteredTracks()
        scheduleSaveState()
    }

    function rebuildFilteredTracks() {
        const q = searchQuery.trim().toLowerCase()
        let base = allTracks
        if (activeSection === "fav") {
            base = allTracks.filter(t => Boolean(favoritesMap[t.path]))
        } else if (activeSection === "recent") {
            base = []
            for (let i = 0; i < recentPaths.length; i++) {
                const tr = findTrackByPath(recentPaths[i])
                if (tr) base.push(tr)
            }
        } else if (activeSection === "video") {
            base = allTracks.filter(t => Boolean(t.hasVideo))
        } else if (activeSection === "folder" && activeFolder !== "") {
            base = allTracks.filter(t => t.folder === activeFolder)
        } else if (activeSection === "playlist" && activePlaylist !== "") {
            const pList = playlists[activePlaylist] || []
            base = []
            for (let j = 0; j < pList.length; j++) {
                const tr = findTrackByPath(pList[j])
                if (tr) base.push(tr)
            }
        }

        if (q !== "") {
            base = base.filter(t =>
                (t.title || "").toLowerCase().includes(q) ||
                (t.artist || "").toLowerCase().includes(q) ||
                (t.album || "").toLowerCase().includes(q) ||
                (t.codec || "").toLowerCase().includes(q)
            )
        }
        filteredTracks = base
        if (selectedIndex >= filteredTracks.length) selectedIndex = filteredTracks.length > 0 ? 0 : -1
        else if (selectedIndex < 0 && filteredTracks.length > 0) selectedIndex = 0
    }

    function switchSection(sec, extra) {
        activeSection = sec
        if (sec === "folder") activeFolder = extra || ""
        else if (sec === "playlist") activePlaylist = extra || ""
        rebuildFilteredTracks()
        if (tabKind !== "none") listRevealAnim.restart()
        triggerSfx("バサッ!", false)
    }

    function loadTrackAuxData(path) {
        lyricsUserOffsetMs = Number(trackOffsets[path] || 0)
        lyricsLines = []
        lyricsMode = "none"
        lyricsSource = ""
        lyricsAvailableSources = []
        activeLyricIndex = -1
        lyricsLoading = true
        lyricsProc.targetPath = path
        lyricsProc.targetSrc = String(trackSources[path] || "")
        lyricsProc.forceOnline = false
        lyricsProc.customQuery = ""
        lyricsProc.running = false
        lyricsProc.running = true

        waveformLoading = true
        waveformPeaks = []
        waveProc.targetPath = path
        waveProc.running = false
        waveProc.running = true
    }

    function searchLyricsOnline(queryText) {
        if (!currentTrackPath) return
        lyricsLoading = true
        lyricsProc.targetPath = currentTrackPath
        lyricsProc.targetSrc = ""
        lyricsProc.forceOnline = true
        lyricsProc.customQuery = (queryText || "").trim()
        lyricsProc.running = false
        lyricsProc.running = true
    }

    function playTrackObject(trk, dir) {
        if (!trk || !trk.path) return
        currentTrack = trk
        currentTrackPath = trk.path
        lastTrackPath = trk.path
        positionMs = 0
        durationMs = trk.durationMs || 0
        playing = true
        paused = false
        pauseSilentTicks = 0

        // Update recent list
        const rec = recentPaths.filter(p => p !== trk.path)
        rec.unshift(trk.path)
        recentPaths = rec.slice(0, 40)

        sendMpv({
            cmd: "load",
            path: trk.path,
            title: trk.title || "",
            artist: trk.artist || "",
            album: trk.album || "",
            coverPath: trk.coverPath || "",
            durationMs: trk.durationMs || 0
        })
        loadTrackAuxData(trk.path)
        triggerCutEdit(dir || 1, dir < 0 ? "ギュッ!" : (dir > 0 ? "シュッ!" : "ドン!!"))
        scheduleSaveState()
    }

    function playFilteredIndex(idx, dir) {
        if (idx < 0 || idx >= filteredTracks.length) return
        selectedIndex = idx
        playTrackObject(filteredTracks[idx], dir === undefined ? 0 : dir)
    }

    function playFile(path) {
        if (!path) return
        const existing = findTrackByPath(path)
        if (existing) playTrackObject(existing, 0)
        else {
            probeProc.targetPath = path
            probeProc.running = false
            probeProc.running = true
        }
    }

    function playPause() {
        if (!currentTrackPath) {
            if (filteredTracks.length > 0) playFilteredIndex(Math.max(0, selectedIndex), 0)
            return
        }
        const wantPause = !paused
        sendMpv({ cmd: "pause", value: wantPause })
        triggerSfx(wantPause ? "ピタッ" : "ドン!!", false)
    }

    function enqueueTrack(trk) {
        if (!trk || !trk.path) return
        const q = upNextQueue.slice()
        q.push(trk)
        upNextQueue = q
        showToast("Queued: " + trk.title)
        triggerSfx("カチッ", false)
    }

    function moveQueueItem(idx, delta) {
        const ni = idx + delta
        if (ni < 0 || ni >= upNextQueue.length) return
        const q = upNextQueue.slice()
        const tmp = q[idx]; q[idx] = q[ni]; q[ni] = tmp
        upNextQueue = q
    }

    function handleTrackEof() {
        if (loopMode === "one" && currentTrack) {
            playTrackObject(currentTrack, 0)
            return
        }
        nextTrack()
    }

    onShuffleChanged: if (stateReady) sendMpv({ cmd: "shuffle", value: shuffle })
    onLoopModeChanged: if (stateReady) sendMpv({ cmd: "loop", value: loopMode })

    function nextTrack() {
        if (upNextQueue.length > 0) {
            const q = upNextQueue.slice()
            const nextObj = q.shift()
            upNextQueue = q
            playTrackObject(nextObj, 1)
            return
        }
        const list = filteredTracks.length > 0 ? filteredTracks : allTracks
        if (list.length === 0) return
        if (shuffle && list.length > 1) {
            let rIdx = Math.floor(Math.random() * list.length)
            if (list[rIdx].path === currentTrackPath) rIdx = (rIdx + 1) % list.length
            playTrackObject(list[rIdx], 1)
            return
        }
        let cur = -1
        for (let i = 0; i < list.length; i++) if (list[i].path === currentTrackPath) { cur = i; break }
        if (cur + 1 < list.length) {
            playTrackObject(list[cur + 1], 1)
        } else if (loopMode === "all") {
            playTrackObject(list[0], 1)
        } else {
            playing = false; paused = true
        }
    }

    function prevTrack() {
        if (positionMs > 3200) {
            seekToMs(0)
            triggerSfx("ギュッ!", false)
            return
        }
        const list = filteredTracks.length > 0 ? filteredTracks : allTracks
        if (list.length === 0) return
        let cur = -1
        for (let i = 0; i < list.length; i++) if (list[i].path === currentTrackPath) { cur = i; break }
        const prevIdx = cur > 0 ? (cur - 1) : (loopMode === "all" ? list.length - 1 : 0)
        playTrackObject(list[prevIdx], -1)
    }

    function seekToMs(ms) {
        const clamped = Math.max(0, Math.min(Math.max(0, durationMs), ms))
        positionMs = clamped
        sendMpv({ cmd: "seek", sec: clamped / 1000.0 })
        syncActiveLyricIndex()
    }

    function setVolume(v) {
        volume = Math.max(0, Math.min(130, Math.round(v)))
        sendMpv({ cmd: "volume", value: volume })
        scheduleSaveState()
    }

    function toggleMute() {
        muted = !muted
        sendMpv({ cmd: "mute", value: muted })
        scheduleSaveState()
    }

    function setSpeed(sp) {
        playbackSpeed = sp
        sendMpv({ cmd: "speed", value: sp })
        scheduleSaveState()
    }

    function cycleSpeed() {
        const vals = [0.85, 1.0, 1.15, 1.25]
        let idx = 1
        for (let i = 0; i < vals.length; i++) if (Math.abs(playbackSpeed - vals[i]) < 0.02) { idx = i; break }
        setSpeed(vals[(idx + 1) % vals.length])
        triggerSfx("カチッ", false)
    }

    function togglePitchLock() {
        pitchLock = !pitchLock
        sendMpv({ cmd: "pitch_lock", value: pitchLock })
        scheduleSaveState()
    }

    function toggleReverb() {
        reverbOn = !reverbOn
        sendMpv({ cmd: "reverb", value: reverbOn })
        scheduleSaveState()
    }

    function cycleCava(delta) {
        cavaMode = (cavaMode + (delta || 1) + 5) % 5
        triggerSfx("バサッ!", false)
        scheduleSaveState()
    }

    function cycleLyricAnim(delta) {
        lyricMode = (lyricMode + (delta || 1) + 6) % 6
        lyricAnimTest()
        triggerSfx("バサッ!", false)
        scheduleSaveState()
    }

    function cycleCarrier(delta) {
        carrierMode = (carrierMode + (delta || 1) + 4) % 4
        triggerSfx("バサッ!", false)
        scheduleSaveState()
    }

    function syncActiveLyricIndex() {
        if (lyricsMode !== "word" && lyricsMode !== "line") return
        const lines = lyricsLines || []
        if (lines.length === 0) { activeLyricIndex = -1; return }
        const eff = positionMs + lyricsFileOffsetMs + lyricsUserOffsetMs
        let found = -1
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].tMs <= eff) found = i
            else break
        }
        if (found !== activeLyricIndex) {
            lyricLineParity = !lyricLineParity
            activeLyricIndex = found
        }
    }

    function lyricAtMs(ms) {
        if (lyricsMode !== "word" && lyricsMode !== "line") return ""
        const lines = lyricsLines || []
        const eff = ms + lyricsFileOffsetMs + lyricsUserOffsetMs
        let txt = ""
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].tMs <= eff) txt = lines[i].text || ""
            else break
        }
        return txt
    }

    function nudgeOffset(deltaMs) {
        lyricsUserOffsetMs += deltaMs
        if (currentTrackPath !== "") {
            const next = Object.assign({}, trackOffsets)
            next[currentTrackPath] = lyricsUserOffsetMs
            trackOffsets = next
        }
        syncActiveLyricIndex()
        showToast("Lyric offset: " + (lyricsUserOffsetMs >= 0 ? "+" : "") + lyricsUserOffsetMs + "ms")
        scheduleSaveState()
    }

    function switchLyricsSource(src) {
        if (!currentTrackPath) return
        const next = Object.assign({}, trackSources)
        next[currentTrackPath] = src
        trackSources = next
        lyricsLoading = true
        lyricsProc.targetPath = currentTrackPath
        lyricsProc.targetSrc = src
        lyricsProc.forceOnline = src.startsWith("lrclib:") || src.startsWith("ovh:")
        lyricsProc.customQuery = ""
        lyricsProc.running = false
        lyricsProc.running = true
        scheduleSaveState()
    }

    function exportCurrentLrc() {
        if (!currentTrackPath) return
        exportProc.targetPath = currentTrackPath
        exportProc.running = false
        exportProc.running = true
    }

    function copyCurrentLyricLine() {
        const lines = lyricsLines || []
        const ln = (activeLyricIndex >= 0 && activeLyricIndex < lines.length) ? lines[activeLyricIndex].text : ""
        if (!ln) { showToast("No active lyric line"); return }
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", ln])
        showToast("Copied lyric line")
        triggerSfx("コピー!", false)
    }

    function createPlaylist(name) {
        const clean = name.trim()
        if (!clean) return
        const next = Object.assign({}, playlists)
        if (!next[clean]) next[clean] = []
        playlists = next
        scheduleSaveState()
        showToast("Playlist created: " + clean)
    }

    function addSelectedToPlaylist(name) {
        const trk = (selectedIndex >= 0 && selectedIndex < filteredTracks.length) ? filteredTracks[selectedIndex] : currentTrack
        if (!trk || !playlists[name]) return
        const arr = playlists[name].slice()
        if (arr.indexOf(trk.path) === -1) arr.push(trk.path)
        const next = Object.assign({}, playlists)
        next[name] = arr
        playlists = next
        scheduleSaveState()
        showToast("Added to " + name)
    }

    function deletePlaylist(name) {
        const next = Object.assign({}, playlists)
        delete next[name]
        playlists = next
        if (activeSection === "playlist" && activePlaylist === name) switchSection("all", "")
        scheduleSaveState()
    }

    function addMusicDir(p) {
        const exp = p.startsWith("~") ? (Quickshell.env("HOME") + p.slice(1)) : p
        if (musicDirs.indexOf(exp) === -1) {
            musicDirs = musicDirs.concat([exp])
            scheduleSaveState()
            rescanLibrary()
        }
    }

    function removeMusicDir(p) {
        if (musicDirs.length <= 1) return
        musicDirs = musicDirs.filter(x => x !== p)
        scheduleSaveState()
        rescanLibrary()
    }

    function openSystemSettings() {
        Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "toggle"])
    }

    function formatTime(ms) {
        const s = Math.max(0, Math.floor((ms || 0) / 1000))
        const m = Math.floor(s / 60)
        const r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    function formatTimeDetailed(ms) {
        const total = Math.max(0, Math.floor(ms || 0))
        const m = Math.floor(total / 60000)
        const s = Math.floor((total % 60000) / 1000)
        const cs = Math.floor((total % 1000) / 10)
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s + "." + (cs < 10 ? "0" : "") + cs
    }

    function moveSelection(dx, dy) {
        const count = filteredTracks.length
        if (count <= 0) return
        if (selectedIndex < 0) { selectedIndex = 0; return }
        if (gridView) {
            const cols = Math.max(1, gridCols)
            let next = selectedIndex + dx + dy * cols
            if (next < 0 || next >= count) {
                if (fxHeavy) { gridKickX = dx * 4.5; gridKickY = dy * 4.5; gridPulseScale = 0.97; gridImpulseAnim.restart() }
                return
            }
            selectedIndex = next
            if (fxHeavy) { gridKickX = dx * 8.0; gridKickY = dy * 8.0; gridPulseScale = 1.07; gridImpulseAnim.restart() }
        } else {
            selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + dy))
        }
    }

    // =====================================================================
    // ===  ИНТЕРФЕЙС (1180×740 PHONK VELOCITY DECK × MANGA PANEL SPLIT)   ===
    // =====================================================================
    FocusScope {
        id: keyScope
        anchors.centerIn: parent
        width: root.designW
        height: root.designH
        scale: root.fitScale
        transformOrigin: Item.Center
        focus: true

        Keys.onPressed: (e) => {
            if (root.typingInSubInput) {
                if (e.key === Qt.Key_Escape) {
                    root.typingInSubInput = false
                    keyScope.forceActiveFocus()
                    e.accepted = true
                }
                return
            }
            if (searchInput.activeFocus || plInput.activeFocus) {
                if (e.key === Qt.Key_Escape) {
                    searchInput.focus = false
                    plInput.focus = false
                    root.newPlaylistMode = false
                    root.theaterPickerOpen = false
                    keyScope.forceActiveFocus()
                    e.accepted = true
                }
                return
            }

            const shift = Boolean(e.modifiers & Qt.ShiftModifier)
            if (e.key === Qt.Key_Escape) {
                if (root.settingsOpen) { root.settingsOpen = false; e.accepted = true; return }
                if (root.theaterPickerOpen) { root.theaterPickerOpen = false; e.accepted = true; return }
                if (root.searchQuery !== "") { root.searchQuery = ""; root.rebuildFilteredTracks(); e.accepted = true; return }
                if (root.theaterMode) { root.theaterMode = false; e.accepted = true; return }
                root.closePlayer()
                e.accepted = true
            } else if (e.key === Qt.Key_Space) {
                root.playPause(); e.accepted = true
            } else if (e.key === Qt.Key_Slash) {
                if (root.theaterMode) root.theaterPickerOpen = true
                root.triggerTerritory("TERRITORY // SEARCH", "領域展開!")
                searchInput.forceActiveFocus()
                e.accepted = true
            } else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) {
                root.moveSelection(0, 1); e.accepted = true
            } else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) {
                root.moveSelection(0, -1); e.accepted = true
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                root.playFilteredIndex(root.selectedIndex, 0)
                root.theaterPickerOpen = false
                e.accepted = true
            } else if (e.key === Qt.Key_A) {
                if (root.selectedIndex >= 0 && root.selectedIndex < root.filteredTracks.length) root.enqueueTrack(root.filteredTracks[root.selectedIndex])
                e.accepted = true
            } else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) {
                if (shift) root.prevTrack()
                else if (root.gridView && !root.theaterMode) root.moveSelection(-1, 0)
                else root.seekToMs(root.positionMs - 5000)
                e.accepted = true
            } else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) {
                if (shift) root.nextTrack()
                else if (root.gridView && !root.theaterMode) root.moveSelection(1, 0)
                else root.seekToMs(root.positionMs + 5000)
                e.accepted = true
            } else if (e.key === Qt.Key_C) {
                root.cycleCava(shift ? -1 : 1); e.accepted = true
            } else if (e.key === Qt.Key_Y) {
                root.cycleLyricAnim(shift ? -1 : 1); e.accepted = true
            } else if (e.key === Qt.Key_V) {
                root.cycleCarrier(shift ? -1 : 1); e.accepted = true
            } else if (e.key === Qt.Key_F || e.key === Qt.Key_Tab) {
                root.theaterMode = !root.theaterMode
                root.theaterPickerOpen = false
                root.triggerSfx("バサッ!", false)
                e.accepted = true
            } else if (e.key === Qt.Key_S) {
                root.shuffle = !root.shuffle
                if (root.shuffle) root.triggerSfx("シャッフル!", false)
                root.scheduleSaveState(); e.accepted = true
            } else if (e.key === Qt.Key_R) {
                root.loopMode = root.loopMode === "off" ? "all" : (root.loopMode === "all" ? "one" : "off")
                root.triggerSfx("ループ!", false)
                root.scheduleSaveState(); e.accepted = true
            } else if (e.key === Qt.Key_M) {
                root.toggleMute(); e.accepted = true
            } else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) {
                root.setVolume(root.volume + 5); e.accepted = true
            } else if (e.key === Qt.Key_Minus) {
                root.setVolume(root.volume - 5); e.accepted = true
            } else if (e.key === Qt.Key_BracketLeft) {
                root.nudgeOffset(shift ? -500 : -100); e.accepted = true
            } else if (e.key === Qt.Key_BracketRight) {
                root.nudgeOffset(shift ? 500 : 100); e.accepted = true
            } else if (e.key === Qt.Key_D) {
                root.toggleFavorite(root.selectedIndex >= 0 ? root.filteredTracks[root.selectedIndex] : root.currentTrack)
                e.accepted = true
            } else if (e.key === Qt.Key_G) {
                root.gridView = !root.gridView
                root.triggerSfx("バサッ!", false)
                root.scheduleSaveState(); e.accepted = true
            } else if (e.key === Qt.Key_Comma) {
                root.settingsOpen = !root.settingsOpen
                root.triggerSfx("カチッ", false)
                e.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: root.r(24)
            color: Qt.alpha(root.cBg, root.panelAlpha)
            border.width: 2
            border.color: dropArea.containsDrag
                          ? root.cCyan
                          : (root.dropInvertActive ? root.cCrimson : root.cMangaBorder)
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: root.open ? 1.0 : (root.animWindow ? root.mot.openScale : 1.0)
            transform: Translate {
                x: root.fxHeavy ? root.shakeX : 0
                y: root.open ? 0 : (root.animWindow ? root.mot.openY : 0)
                Behavior on y { enabled: root.durMul > 0; NumberAnimation { duration: root.dur(root.open ? 320 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot : 0 } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(root.open ? 210 : 160); easing.type: root.easeStd } }
            Behavior on scale { enabled: root.durMul > 0; NumberAnimation { duration: root.dur(root.open ? 320 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot : 0 } }
            Behavior on border.color { ColorAnimation { duration: 110 } }

            // Shared MangaEditChrome layer
            MangaEditChrome {
                id: mpEditChrome
                accent: root.accent
                radius: container.radius
                isDark: root.isDark
                perfMode: root.perfMode
                fxEnabled: root.fxHeavy
                durMul: root.durMul
                tagText: "DEVX // PLAYER"
                z: 85
            }

            // Chromatic split clone outlines (Cyan / Crimson)
            Rectangle {
                visible: root.fxHeavy && root.chromaticSplit > 0.1
                x: Math.round(-root.chromaticSplit); y: 0; width: parent.width; height: parent.height
                radius: parent.radius; color: "transparent"; border.width: 2; border.color: Qt.alpha(root.cCyan, 0.75); z: 88
            }
            Rectangle {
                visible: root.fxHeavy && root.chromaticSplit > 0.1
                x: Math.round(root.chromaticSplit); y: 0; width: parent.width; height: parent.height
                radius: parent.radius; color: "transparent"; border.width: 2; border.color: Qt.alpha(root.cCrimson, 0.75); z: 88
            }

            // Optional Impact Flash (disabled by default via safeImpactFlash)
            Rectangle {
                anchors.fill: parent; radius: parent.radius; z: 89
                visible: root.impactFlash > 0.01
                color: Qt.alpha(root.cText, root.impactFlash)
            }

            // Drag & Drop support (drop audio files from FileManager)
            DropArea {
                id: dropArea
                anchors.fill: parent
                z: 95
                onDropped: (drop) => {
                    if (drop.hasUrls && drop.urls.length > 0) {
                        for (let i = 0; i < drop.urls.length; i++) {
                            const p = drop.urls[i].toString().replace("file://", "")
                            if (i === 0) root.playFile(p)
                            else {
                                const t = root.findTrackByPath(p)
                                if (t) root.enqueueTrack(t)
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: dropArea.containsDrag
                anchors.centerIn: parent; z: 96
                width: 280; height: 54; radius: root.r(12)
                color: root.cBg; border.width: 2; border.color: root.cCyan
                Text {
                    anchors.centerIn: parent
                    text: "DROP TO PLAY / QUEUE"
                    color: root.cCyan; font.family: root.fontMono; font.pixelSize: root.fs(13); font.bold: true
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8
                z: 10

                // =========================================================
                // 5.1 ВЕРХНЯЯ ПАНЕЛЬ (40px)
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    spacing: 8

                    // 1. THEATER (⤢)
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: root.theaterMode ? root.accent : (thMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.75))
                        border.width: 1.5; border.color: root.theaterMode ? root.accent : root.cMangaBorder
                        Text { anchors.centerIn: parent; text: "⤢"; color: root.theaterMode ? root.onAccent : root.cText; font.pixelSize: 16; font.bold: true }
                        MouseArea { id: thMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.theaterMode = !root.theaterMode; root.triggerSfx("バサッ!", false) } }
                    }

                    // 2. Live Timecode & Meta Stamp (tnum tabular numerals!)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: root.r(12)
                        color: root.glass(root.cSurface, 0.72)
                        border.width: 1.5
                        border.color: root.dropInvertActive ? root.cCrimson : root.cMangaBorder
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                height: 22; width: volT.implicitWidth + 12; radius: root.r(5)
                                color: root.dropInvertActive ? root.cText : root.accent
                                Text {
                                    id: volT; anchors.centerIn: parent
                                    text: "VOL.01 // TRACK " + String(Math.max(1, root.selectedIndex + 1)).padStart(2, "0") + "/" + String(root.filteredTracks.length).padStart(2, "0")
                                    color: root.dropInvertActive ? root.accent : root.onAccent
                                    font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true
                                    transform: Translate { y: root.odometerY }
                                }
                            }

                            Text {
                                text: (root.currentTrack && root.currentTrack.bpm > 0 ? (root.currentTrack.bpm + " BPM") : "-- BPM")
                                      + " · " + (root.currentTrack ? ((root.currentTrack.codec || "AUD") + (root.currentTrack.bitDepth > 0 ? (" " + root.currentTrack.bitDepth + "/" + root.currentTrack.sampleRate) : "")) : "READY")
                                color: root.cTextDim
                                font.family: root.fontMono; font.pixelSize: root.fs(10); font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: root.formatTimeDetailed(root.positionMs) + " / " + root.formatTimeDetailed(root.durationMs)
                                color: root.cText
                                font.family: root.fontMono
                                font.pixelSize: root.fs(11)
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                            }

                            // PEAK LED
                            Rectangle {
                                visible: root.peakLedLit || root.bassEnergy > 0.66
                                height: 18; width: 38; radius: 4
                                color: root.cCrimson
                                Text { anchors.centerIn: parent; text: "PEAK"; color: "#ffffff"; font.family: root.fontMono; font.pixelSize: 8; font.bold: true }
                            }
                        }
                    }

                    // 3. Search Capsule (170 -> 220px + Territory Grid)
                    Rectangle {
                        id: searchCapsule
                        Layout.preferredWidth: searchInput.activeFocus ? 220 : 170
                        height: 38; radius: root.r(19)
                        color: root.glass(root.cSurface, 0.78)
                        border.width: 1.5; border.color: searchInput.activeFocus ? root.accent : root.cMangaBorder
                        Behavior on Layout.preferredWidth { enabled: !root.perfMode && root.durMul > 0; NumberAnimation { duration: root.dur(180); easing.type: Easing.OutCubic } }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 6
                            Text { text: "/"; color: searchInput.activeFocus ? root.accent : root.cTextDim; font.family: root.fontMono; font.pixelSize: root.fs(12); font.bold: true }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: root.cText; selectionColor: root.accent
                                font.family: root.fontUi; font.pixelSize: root.fs(11)
                                text: root.searchQuery
                                onActiveFocusChanged: if (activeFocus) root.triggerTerritory("TERRITORY // SEARCH", "領域展開!")
                                onTextChanged: { root.searchQuery = text; root.rebuildFilteredTracks() }
                                Text { visible: !searchInput.text; text: "Search tracks..."; color: root.cTextDim; opacity: 0.65; font: searchInput.font }
                            }
                        }
                    }

                    // 4. CAVA cycler (LMB/RMB/Wheel)
                    Rectangle {
                        height: 38; width: cavaBtnTxt.implicitWidth + 20; radius: root.r(12)
                        color: cvMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.75)
                        border.width: 1.5; border.color: cvMa.containsMouse ? root.accent : root.cMangaBorder
                        Text { id: cavaBtnTxt; anchors.centerIn: parent; text: "CAVA · " + root.cavaModeNames[root.cavaMode]; color: root.cText; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true }
                        MouseArea {
                            id: cvMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => root.cycleCava(m.button === Qt.RightButton ? -1 : 1)
                            onWheel: (w) => root.cycleCava(w.angleDelta.y < 0 ? 1 : -1)
                        }
                    }

                    // 5. LYRICS cycler (LMB/RMB/Wheel)
                    Rectangle {
                        height: 38; width: lyrBtnTxt.implicitWidth + 20; radius: root.r(12)
                        color: lyMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.75)
                        border.width: 1.5; border.color: lyMa.containsMouse ? root.accent : root.cMangaBorder
                        Text { id: lyrBtnTxt; anchors.centerIn: parent; text: "LYR · " + root.lyricModeNames[root.lyricMode]; color: root.cText; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true }
                        MouseArea {
                            id: lyMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => root.cycleLyricAnim(m.button === Qt.RightButton ? -1 : 1)
                            onWheel: (w) => root.cycleLyricAnim(w.angleDelta.y < 0 ? 1 : -1)
                        }
                    }

                    // 6. SETTINGS Drawer toggle (RMB opens DevX Settings)
                    Rectangle {
                        height: 38; width: setBtnTxt.implicitWidth + 20; radius: root.r(12)
                        color: root.settingsOpen ? root.accent : (stMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.75))
                        border.width: 1.5; border.color: root.settingsOpen ? root.accent : root.cMangaBorder
                        Text { id: setBtnTxt; anchors.centerIn: parent; text: "\uf013 SET"; color: root.settingsOpen ? root.onAccent : root.cText; font.family: root.fontMono; font.pixelSize: root.fs(10); font.bold: true }
                        MouseArea {
                            id: stMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => {
                                if (m.button === Qt.RightButton) root.openSystemSettings()
                                else { root.settingsOpen = !root.settingsOpen; root.triggerSfx("カチッ", false) }
                            }
                        }
                    }

                    // 7. CLOSE
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: clMa.containsMouse ? root.cDanger : root.glass(root.cSurface, 0.75)
                        border.width: 1.5; border.color: clMa.containsMouse ? root.cDanger : root.cMangaBorder
                        Text { anchors.centerIn: parent; text: "✕"; color: clMa.containsMouse ? "#ffffff" : root.cText; font.pixelSize: 13; font.bold: true }
                        MouseArea { id: clMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closePlayer() }
                    }
                }

                // =========================================================
                // 5.2 ОСНОВНАЯ 3-КОЛОНОЧНАЯ ЗОНА (MANGA PANEL SPLIT)
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // --- ЛЕВЫЙ ФРЕЙМ (210px, сворачивается до 0 в Theater Mode) ---
                    Rectangle {
                        id: leftPanel
                        Layout.preferredWidth: root.theaterMode ? 0 : 210
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 4
                        radius: root.r(16)
                        color: root.glass(root.cSurface, 0.76)
                        border.width: 2
                        border.color: root.cMangaBorder
                        clip: true
                        Behavior on Layout.preferredWidth { enabled: !root.perfMode && root.durMul > 0; NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot * 0.5 } }

                        // Halftone Screentone backdrop (static Canvas, hidden in perfMode)
                        Canvas {
                            anchors.fill: parent
                            visible: !root.perfMode
                            opacity: 0.045
                            property bool darkMode: root.isDark
                            onDarkModeChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.fillStyle = darkMode ? "#ffffff" : "#101114"
                                for (var y = 6; y < height; y += 12) {
                                    for (var x = (y % 24 === 6 ? 6 : 12); x < width; x += 12) {
                                        ctx.beginPath(); ctx.arc(x, y, 1.5, 0, Math.PI * 2); ctx.fill()
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Text { text: "LIBRARY"; color: root.cTextDim; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true }

                            // Core library sections
                            Repeater {
                                model: [
                                    { id: "all",    ico: "\uf001", name: "All Tracks" },
                                    { id: "fav",    ico: "\uf004", name: "Favorites" },
                                    { id: "recent", ico: "\uf017", name: "Recent" },
                                    { id: "video",  ico: "\uf03d", name: "MP4 / Clips" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: root.activeSection === modelData.id
                                    Layout.fillWidth: true; height: 30; radius: root.r(8)
                                    color: sel ? root.accent : (secMa.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; spacing: 8
                                        Text { text: modelData.ico; color: sel ? root.onAccent : root.accent; font.family: root.fontMono; font.pixelSize: root.fs(11) }
                                        Text { text: modelData.name; color: sel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: sel; Layout.fillWidth: true }
                                    }
                                    MouseArea { id: secMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.switchSection(modelData.id, "") }
                                }
                            }

                            // Playlists header + create button
                            RowLayout {
                                Layout.fillWidth: true; Layout.topMargin: 4
                                Text { text: "PLAYLISTS"; color: root.cTextDim; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true; Layout.fillWidth: true }
                                Rectangle {
                                    width: 18; height: 18; radius: 4; color: root.glass(root.accent, 0.22)
                                    Text { anchors.centerIn: parent; text: "+"; color: root.accent; font.pixelSize: 12; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.newPlaylistMode = !root.newPlaylistMode; if (root.newPlaylistMode) plInput.forceActiveFocus() } }
                                }
                            }

                            Rectangle {
                                visible: root.newPlaylistMode
                                Layout.fillWidth: true; height: 24; radius: root.r(6)
                                color: root.glass(root.cBg, 0.85); border.width: 1; border.color: root.accent
                                TextInput {
                                    id: plInput
                                    anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                                    color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(10)
                                    onAccepted: { root.createPlaylist(text); text = ""; root.newPlaylistMode = false; keyScope.forceActiveFocus() }
                                    Text { visible: !plInput.text; anchors.verticalCenter: parent.verticalCenter; text: "Playlist name..."; color: root.cTextDim; font.pixelSize: root.fs(9) }
                                }
                            }

                            // Scrollable playlists + folders
                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: sideLists.implicitHeight
                                clip: true

                                ColumnLayout {
                                    id: sideLists
                                    width: parent.width
                                    spacing: 3

                                    Repeater {
                                        model: Object.keys(root.playlists)
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool sel: root.activeSection === "playlist" && root.activePlaylist === modelData
                                            Layout.fillWidth: true; height: 26; radius: root.r(7)
                                            color: sel ? root.glass(root.accent, 0.22) : "transparent"
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 4
                                                Text { text: "♪ " + modelData; color: sel ? root.accent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(10); elide: Text.ElideRight; Layout.fillWidth: true }
                                                Text {
                                                    text: "+"; color: root.cCyan; font.pixelSize: 11; font.bold: true
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addSelectedToPlaylist(modelData) }
                                                }
                                                Text {
                                                    text: "✕"; color: root.cDanger; font.pixelSize: 9
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.deletePlaylist(modelData) }
                                                }
                                            }
                                            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: root.switchSection("playlist", modelData) }
                                        }
                                    }

                                    Text { text: "FOLDERS"; color: root.cTextDim; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true; Layout.topMargin: 6; visible: root.folders.length > 0 }

                                    Repeater {
                                        model: root.folders
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: root.activeSection === "folder" && root.activeFolder === modelData.path
                                            Layout.fillWidth: true; height: 24; radius: root.r(6)
                                            color: sel ? root.glass(root.accent, 0.20) : "transparent"
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 8; anchors.rightMargin: 6
                                                text: "\uf07b " + modelData.name
                                                color: sel ? root.accent : root.cTextDim
                                                font.family: root.fontUi; font.pixelSize: root.fs(10); elide: Text.ElideRight
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.switchSection("folder", modelData.path) }
                                        }
                                    }
                                }
                            }

                            // UP NEXT QUEUE DOCK (in place of FileManager clipboard)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(126, 30 + Math.min(3, root.upNextQueue.length) * 26)
                                radius: root.r(10)
                                color: root.glass(root.cBg, 0.72)
                                border.width: 1.5
                                border.color: root.upNextQueue.length > 0 ? root.accent : Qt.alpha(root.cTextDim, 0.24)

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 7; spacing: 3
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "UP NEXT (" + root.upNextQueue.length + ")"; color: root.accent; font.family: root.fontMono; font.pixelSize: root.fs(8); font.bold: true; Layout.fillWidth: true }
                                        Text {
                                            visible: root.upNextQueue.length > 0
                                            text: "CLR"; color: root.cDanger; font.family: root.fontMono; font.pixelSize: root.fs(8); font.bold: true
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.upNextQueue = [] }
                                        }
                                    }
                                    Repeater {
                                        model: root.upNextQueue.slice(0, 3)
                                        delegate: RowLayout {
                                            required property var modelData
                                            required property int index
                                            Layout.fillWidth: true; spacing: 4
                                            Text { text: (index + 1) + ". " + modelData.title; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(9); elide: Text.ElideRight; Layout.fillWidth: true }
                                            Text { text: "↑"; color: root.cTextDim; font.pixelSize: 9; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.moveQueueItem(index, -1) } }
                                            Text { text: "↓"; color: root.cTextDim; font.pixelSize: 9; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.moveQueueItem(index, 1) } }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Slanted manga gutter #1 (10px)
                    Canvas {
                        id: gutter1
                        visible: !root.theaterMode
                        Layout.preferredWidth: 10; Layout.fillHeight: true
                        property color col: root.peakLedLit ? root.cCrimson : root.cMangaBorder
                        onColChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = col; ctx.lineWidth = 1.5
                            ctx.beginPath(); ctx.moveTo(7, 8); ctx.lineTo(3, height - 8); ctx.stroke()
                        }
                    }

                    // --- ЦЕНТРАЛЬНЫЙ ФРЕЙМ (CAVA + LIBRARY / THEATER STAGE + SHŪCHŪSEN + SFX) ---
                    Rectangle {
                        id: centerFrame
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.r(16)
                        color: root.glass(root.cSurface, 0.72)
                        border.width: 2
                        border.color: root.cMangaBorder
                        clip: true

                        // z: 1 — CAVA Visualizer background (0.22..0.38 normal, 0.90 Theater)
                        MusicCavaCanvas {
                            anchors.fill: parent
                            anchors.margins: 6
                            mp: root
                            z: 1
                            opacity: root.theaterMode ? 0.90 : root.cavaBgOpacity
                            Behavior on opacity { NumberAnimation { duration: root.dur(240) } }
                        }

                        // z: 2 — Territory Grid Expansion Canvas
                        Canvas {
                            id: territoryCanvas
                            anchors.fill: parent
                            visible: root.fxHeavy && (searchInput.activeFocus || root.theaterPickerOpen || root.territoryPulse < 0.99) && root.territoryPulse > 0.01
                            z: 2
                            property real p: root.territoryPulse
                            onPChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                                var acc = root.accent
                                var cx = width * 0.5; var cy = 24
                                var maxR = Math.hypot(width, height)
                                var r1 = maxR * p
                                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, (1.0 - p) * 0.55)
                                ctx.lineWidth = 2
                                ctx.beginPath(); ctx.arc(cx, cy, r1, 0, Math.PI * 2); ctx.stroke()
                                ctx.beginPath(); ctx.arc(cx, cy, Math.max(0, r1 - 24), 0, Math.PI * 2); ctx.stroke()

                                // Coordinate grid 36px while search is focused
                                if (searchInput.activeFocus || root.theaterPickerOpen) {
                                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.08)
                                    ctx.lineWidth = 1
                                    for (var gx = 36; gx < width; gx += 36) { ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, height); ctx.stroke() }
                                    for (var gy = 36; gy < height; gy += 36) { ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke() }
                                }
                            }
                        }

                        // z: 5 — Track Library (Normal mode OR Theater `/` quick overlay)
                        MusicLibraryViews {
                            anchors.fill: parent
                            anchors.margins: 10
                            mp: root
                            z: 5
                            visible: !root.theaterMode || root.theaterPickerOpen
                            opacity: root.listReveal
                            transform: Translate {
                                x: (root.tabKind === "slideX") ? (1.0 - root.listReveal) * 40 * root.navDir : 0
                                y: (root.tabKind === "slideUp") ? (1.0 - root.listReveal) * 28 : 0
                            }
                        }

                        // z: 6 — DOMAIN EXPANSION: Giant Lyric Theater Stage
                        MusicLyricsView {
                            anchors.fill: parent
                            anchors.margins: 28
                            mp: root
                            theaterLarge: true
                            z: 6
                            visible: root.theaterMode && !root.theaterPickerOpen
                        }

                        // z: 40 — Shūchūsen 48 radial speedlines
                        Canvas {
                            id: shuchusenCanvas
                            anchors.fill: parent
                            visible: root.fxHeavy && root.shuchusenAlpha > 0.01
                            opacity: root.shuchusenAlpha
                            z: 40
                            property real prog: root.shuchusenProgress
                            onProgChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                                var cx = width * 0.5; var cy = height * 0.5
                                var maxR = Math.hypot(cx, cy)
                                ctx.fillStyle = root.isDark ? "rgba(255,255,255,0.84)" : "rgba(16,17,20,0.84)"
                                for (var i = 0; i < 48; i++) {
                                    var ang = (i / 48) * Math.PI * 2 + ((i * 37) % 10) * 0.004
                                    var inR = maxR * (0.54 + ((i * 19) % 10) * 0.02 - prog * 0.14)
                                    var outR = maxR * 1.05
                                    ctx.beginPath()
                                    ctx.moveTo(cx + Math.cos(ang) * inR, cy + Math.sin(ang) * inR)
                                    ctx.lineTo(cx + Math.cos(ang - 0.018) * outR, cy + Math.sin(ang - 0.018) * outR)
                                    ctx.lineTo(cx + Math.cos(ang + 0.018) * outR, cy + Math.sin(ang + 0.018) * outR)
                                    ctx.closePath(); ctx.fill()
                                }
                            }
                        }

                        // z: 50 — Katakana SFX Stamp Badge
                        Rectangle {
                            visible: root.fxHeavy && root.sfxText !== "" && root.sfxProgress < 0.99
                            z: 50
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14
                            height: 30; width: sfxT.implicitWidth + 20; radius: root.r(6)
                            rotation: -6
                            color: root.sfxDanger ? root.cDanger : root.accent
                            border.width: 2; border.color: root.cMangaBorder
                            scale: 0.78 + 0.32 * Math.sin(Math.min(1.0, root.sfxProgress * 2.2) * Math.PI * 0.5)
                            opacity: root.sfxProgress < 0.65 ? 1.0 : (1.0 - (root.sfxProgress - 0.65) / 0.35)
                            Text { id: sfxT; anchors.centerIn: parent; text: root.sfxText; color: root.sfxDanger ? "#ffffff" : root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(13); font.weight: Font.Black }
                        }
                    }

                    // Slanted manga gutter #2 + speechTailCanvas (12px)
                    Item {
                        Layout.preferredWidth: 12; Layout.fillHeight: true
                        Canvas {
                            id: speechTailCanvas
                            anchors.fill: parent
                            property real py: root.speechPointerY
                            Behavior on py { enabled: !root.perfMode && !root.reduceMotion && root.durMul > 0; SpringAnimation { spring: 4.5; damping: 0.36; mass: 0.55 } }
                            property color fillCol: root.glass(root.cSurface, 0.85)
                            property color borderCol: root.peakLedLit ? root.cCrimson : root.cMangaBorder
                            onPyChanged: requestPaint()
                            onBorderColChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                                // Diagonal gutter line
                                ctx.strokeStyle = borderCol; ctx.lineWidth = 1.5
                                ctx.beginPath(); ctx.moveTo(8, 8); ctx.lineTo(4, height - 8); ctx.stroke()
                                // Sharp manga speech tail pointing left into tracklist
                                var y0 = Math.max(28, Math.min(height - 28, py))
                                ctx.beginPath()
                                ctx.moveTo(width, y0 - 11)
                                ctx.lineTo(1, y0)
                                ctx.lineTo(width, y0 + 11)
                                ctx.closePath()
                                ctx.fillStyle = fillCol; ctx.fill()
                                ctx.strokeStyle = borderCol; ctx.lineWidth = 1.8; ctx.stroke()
                            }
                        }
                    }

                    // --- ПРАВЫЙ FLOATING FRAME (324px: CarrierDeck + LyricsView + SettingsDrawer) ---
                    Rectangle {
                        id: floatingPreviewFrame
                        Layout.preferredWidth: 324
                        Layout.fillHeight: true
                        radius: root.r(16)
                        color: root.glass(root.cSurface, 0.80)
                        border.width: 2
                        border.color: root.dropInvertActive ? root.cCrimson : root.cMangaBorder
                        clip: true

                        scale: root.impactScale * root.previewFlyScale
                        rotation: root.fxHeavy ? root.previewTilt : 0
                        transform: Translate { x: root.fxHeavy ? root.previewFlyX : 0 }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            // Top half: Physical Carrier Deck
                            MusicCarrierDeck {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 238
                                mp: root
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.cMangaBorder; opacity: 0.65 }

                            // Bottom half: Live Animated Lyrics View
                            MusicLyricsView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                mp: root
                                theaterLarge: false
                            }
                        }

                        // Sliding Settings Drawer right over the right frame!
                        MusicSettingsDrawer {
                            mp: root
                            z: 40
                        }
                    }
                }

                // =========================================================
                // 5.3 НИЖНЯЯ ТРАНСПОРТНАЯ ПАНЕЛЬ (ВСЕГДА ВИДИМАЯ! 78px)
                // =========================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 80
                    radius: root.r(14)
                    color: root.glass(root.cSurface, 0.84)
                    border.width: 2
                    border.color: root.dropInvertActive ? root.cCrimson : root.cMangaBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 4

                        // TIER 1: 160-bar Interactive Waveform Scrubber
                        MusicWaveformBar {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            mp: root
                        }

                        // TIER 2: Brutalist Manga-Stamp Transport Bar
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            spacing: 10

                            // Left: Mini cover + Title / Artist (or Toast)
                            RowLayout {
                                Layout.preferredWidth: 295
                                spacing: 8
                                Rectangle {
                                    width: 28; height: 28; radius: root.r(6)
                                    color: root.glass(root.cBg, 0.8); border.width: 1; border.color: root.cMangaBorder; clip: true
                                    Image {
                                        anchors.fill: parent
                                        source: (root.currentTrack && root.currentTrack.coverPath) ? ("file://" + root.currentTrack.coverPath) : ""
                                        fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 64; sourceSize.height: 64
                                        visible: source != "" && status === Image.Ready
                                    }
                                    Text {
                                        visible: !root.currentTrack || !root.currentTrack.coverPath
                                        anchors.centerIn: parent; text: "♪"; color: root.accent; font.pixelSize: 13; font.bold: true
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 0
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.toastText !== "" ? root.toastText : (root.currentTrack ? root.currentTrack.title : "DEVX VELOCITY DECK")
                                        color: root.toastText !== "" ? root.cCyan : root.cText
                                        font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true; elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.currentTrack ? root.currentTrack.artist : "Press Enter or double-click a track"
                                        color: root.cTextDim; font.family: root.fontMono; font.pixelSize: root.fs(9); elide: Text.ElideRight
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Center: Brutalist Manga-Stamp MPC Pad Controls
                            Row {
                                spacing: 10
                                Repeater {
                                    model: [
                                        { id: "shuf", lbl: "SHUF", w: 48, primary: false, active: root.shuffle },
                                        { id: "prev", lbl: "⏮",    w: 38, primary: false, active: false },
                                        { id: "play", lbl: root.playing ? "❚❚ PAUSE" : "▶ PLAY", w: 94, primary: true, active: root.playing },
                                        { id: "next", lbl: "⏭",    w: 38, primary: false, active: false },
                                        { id: "loop", lbl: root.loopMode === "one" ? "LOOP 1" : (root.loopMode === "all" ? "LOOP" : "OFF"), w: 54, primary: false, active: root.loopMode !== "off" }
                                    ]
                                    delegate: Item {
                                        id: padWrap
                                        required property var modelData
                                        width: modelData.w
                                        height: 30

                                        // Hard 2D offset shadow (zero blur!)
                                        Rectangle {
                                            x: padMa.pressed ? 2 : (root.hoverFx && padMa.containsMouse ? 4 : 3)
                                            y: padMa.pressed ? 2 : (root.hoverFx && padMa.containsMouse ? 4 : 3)
                                            width: parent.width; height: parent.height; radius: root.r(6)
                                            color: root.isDark ? Qt.rgba(0, 0, 0, 0.78) : Qt.rgba(0.06, 0.07, 0.10, 0.35)
                                            Behavior on x { NumberAnimation { duration: 70 } }
                                            Behavior on y { NumberAnimation { duration: 70 } }
                                        }

                                        Rectangle {
                                            x: padMa.pressed ? 2 : (root.hoverFx && padMa.containsMouse ? -1 : 0)
                                            y: padMa.pressed ? 2 : (root.hoverFx && padMa.containsMouse ? -1 : 0)
                                            width: parent.width; height: parent.height; radius: root.r(6)
                                            color: modelData.primary
                                                   ? (root.playing ? root.cBg : root.accent)
                                                   : (modelData.active ? root.accent : root.cSurface)
                                            border.width: 1.5
                                            border.color: (modelData.primary || modelData.active) ? root.accent : root.cMangaBorder
                                            Behavior on x { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
                                            Behavior on y { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.lbl
                                                color: modelData.primary
                                                       ? (root.playing ? root.accent : root.onAccent)
                                                       : (modelData.active ? root.onAccent : root.cText)
                                                font.family: root.fontMono; font.pixelSize: root.fs(10); font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: padMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.id === "play") root.playPause()
                                                else if (modelData.id === "prev") root.prevTrack()
                                                else if (modelData.id === "next") root.nextTrack()
                                                else if (modelData.id === "shuf") { root.shuffle = !root.shuffle; if (root.shuffle) root.triggerSfx("シャッフル!", false); root.scheduleSaveState() }
                                                else if (modelData.id === "loop") { root.loopMode = root.loopMode === "off" ? "all" : (root.loopMode === "all" ? "one" : "off"); root.triggerSfx("ループ!", false); root.scheduleSaveState() }
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Right: FAV (with 4-spark burst), SPEED, CARRIER, GRID, MUTE + Volume
                            RowLayout {
                                spacing: 7

                                // FAV ♥ with 4 diamond sparks
                                Item {
                                    width: 28; height: 28
                                    readonly property bool isFavNow: root.isFavorite(root.currentTrackPath)

                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            required property int index
                                            visible: root.fxHeavy && root.favBurstProg > 0.01 && root.favBurstProg < 0.99
                                            width: 5; height: 5; rotation: 45; color: root.cCrimson
                                            readonly property real ang: (index * Math.PI * 0.5) + Math.PI * 0.25
                                            x: 11 + Math.cos(ang) * 16 * root.favBurstProg
                                            y: 11 + Math.sin(ang) * 16 * root.favBurstProg
                                            opacity: 1.0 - root.favBurstProg
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent; radius: root.r(7)
                                        color: parent.isFavNow ? Qt.alpha(root.cCrimson, 0.22) : root.glass(root.cBg, 0.65)
                                        border.width: 1; border.color: parent.isFavNow ? root.cCrimson : root.cMangaBorder
                                        Text { anchors.centerIn: parent; text: "♥"; color: parent.parent.isFavNow ? root.cCrimson : root.cTextDim; font.pixelSize: 13 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFavorite(root.currentTrack) }
                                }

                                // SPEED badge
                                Rectangle {
                                    height: 26; width: spT.implicitWidth + 12; radius: root.r(6)
                                    color: Math.abs(root.playbackSpeed - 1.0) > 0.02 ? Qt.alpha(root.cCrimson, 0.24) : root.glass(root.cBg, 0.65)
                                    border.width: 1; border.color: Math.abs(root.playbackSpeed - 1.0) > 0.02 ? root.cCrimson : root.cMangaBorder
                                    Text { id: spT; anchors.centerIn: parent; text: root.playbackSpeed.toFixed(2).replace(/0$/, "") + "×"; color: root.cText; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleSpeed() }
                                }

                                // GRID/LIST toggle
                                Rectangle {
                                    width: 26; height: 26; radius: root.r(6)
                                    color: root.glass(root.cBg, 0.65); border.width: 1; border.color: root.cMangaBorder
                                    Text { anchors.centerIn: parent; text: root.gridView ? "\uf03a" : "\uf009"; color: root.cText; font.family: root.fontMono; font.pixelSize: root.fs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.gridView = !root.gridView; root.scheduleSaveState() } }
                                }

                                // MUTE
                                Rectangle {
                                    width: 26; height: 26; radius: root.r(6)
                                    color: root.muted ? Qt.alpha(root.cDanger, 0.24) : root.glass(root.cBg, 0.65)
                                    border.width: 1; border.color: root.muted ? root.cDanger : root.cMangaBorder
                                    Text { anchors.centerIn: parent; text: root.muted ? "\uf6a9" : "\uf028"; color: root.muted ? root.cDanger : root.cText; font.family: root.fontMono; font.pixelSize: root.fs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleMute() }
                                }

                                // Compact Volume Slider
                                Slider {
                                    Layout.preferredWidth: 82
                                    from: 0; to: 120; stepSize: 2; value: root.volume
                                    onMoved: root.setVolume(value)
                                }

                                // Offset indicator pill
                                Rectangle {
                                    visible: root.lyricsUserOffsetMs !== 0
                                    height: 22; width: offT.implicitWidth + 10; radius: root.r(5)
                                    color: root.glass(root.cCyan, 0.20); border.width: 1; border.color: root.cCyan
                                    Text { id: offT; anchors.centerIn: parent; text: (root.lyricsUserOffsetMs > 0 ? "+" : "") + root.lyricsUserOffsetMs + "ms"; color: root.cCyan; font.family: root.fontMono; font.pixelSize: 8; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nudgeOffset(-root.lyricsUserOffsetMs) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
