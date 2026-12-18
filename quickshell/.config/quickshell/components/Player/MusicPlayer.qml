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
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.94, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.84, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.88, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.96, openY: 16 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.4,  tab: "slideX",  openScale: 0.95, openY: 18 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.95, openY: 12 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.96, openY: 14 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.1,  tab: "slideX",  openScale: 0.97, openY: 22 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 16 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 10 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.97, openY: 10 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.98, openY: 8  },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 1.8,  tab: "zoom",    openScale: 0.92, openY: 18 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0  },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0  }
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

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : Math.max(0.84, opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.88 : (density === "comfy" ? 1.12 : 1.0)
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
    // ===  СОСТОЯНИЕ ПЛЕЕРА (ПЕРСИСТЕНТНОСТЬ В music_state.json)          ===
    // =====================================================================
    signal cavaFrame()
    signal lyricAnimTest()

    property bool open: false
    property bool windowAnimating: false
    readonly property bool hasActiveAudio: playing || currentTrackPath !== ""

    property bool stateReady: false
    property var musicDirs: [Quickshell.env("HOME") + "/Music"]
    property var allTracks: []
    property var filteredTracks: []
    property var folders: []
    property var favoritesMap: ({})
    property var recentPaths: []
    property var playlists: ({})
    property var upNextQueue: []
    property var trackOffsets: ({})
    property var trackSources: ({})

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
    property int cavaMode: 1 // default SUB-BASS WAVE — clean minimal ambient
    property real cavaGain: 1.15
    property real cavaSmooth: 0.45
    property real cavaBgOpacity: 0.22
    property int carrierMode: 1
    property int lyricMode: 2 // default KARAOKE SWEEP (user can switch to all 6!)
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

    // Audio physics & CAVA
    property var cavaBars: new Array(48).fill(0)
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

    readonly property var cavaModeNames: ["MIRROR", "WAVE", "RADIAL", "HALFTONE", "PERIMETER"]
    readonly property var lyricModeNames: ["SLAM", "BUBBLE", "KARAOKE", "GLITCH", "CENSOR", "FADE"]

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
        blockLoading: true
        onLoaded: root.applyMusicState(text())
    }

    Timer { id: saveStateTimer; interval: 150; repeat: false; onTriggered: root.saveStateNow() }
    Timer { id: toastTimer; interval: 2600; repeat: false; onTriggered: root.toastText = "" }
    Timer { id: winAnimTimer; interval: Math.max(180, root.dur(280)); repeat: false; onTriggered: root.windowAnimating = false }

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

    function scheduleSaveState() { if (stateReady) saveStateTimer.restart() }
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

    function showToast(msg) { toastText = msg; toastTimer.restart() }
    function triggerSfx(txt, danger) { /* subtle minimal mode: surface feedback in status toast when error */ if (danger && txt) showToast(txt) }

    // =====================================================================
    // ===  MPV EVENT-DRIVEN DAEMON + MPRIS2 + CAVA + BACKEND              ===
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

    function sendMpv(obj) {
        if (!mpvDaemon.running) mpvDaemon.running = true
        try { mpvDaemon.write(JSON.stringify(obj) + "\n") } catch (e) {}
    }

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
                let maxV = 0, bassSum = 0
                const n = Math.min(48, parts.length)
                for (let i = 0; i < n; i++) {
                    if (parts[i] === "") continue
                    const tgt = root.playing ? (Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)) / 100.0) : 0.0
                    const prev = next[i] || 0
                    const val = tgt > prev ? (prev * 0.28 + tgt * 0.72) : (prev * 0.62 + tgt * 0.38)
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
                root.prevBass = newBass
                root.cavaFrame()
            }
        }
    }

    Timer {
        interval: 45; repeat: true
        running: root.open && !root.playing && root.pauseSilentTicks < 46 && !root.perfMode
        onTriggered: {
            root.pauseSilentTicks++
            root.idlePhase = (root.idlePhase + 0.05) % (Math.PI * 2)
            const next = root.cavaBars.slice()
            let any = false
            for (let i = 0; i < 48; i++) {
                next[i] = (next[i] || 0) * 0.78
                if (next[i] > 0.008) any = true
                else next[i] = 0
            }
            root.cavaBars = next; root.cavaHasAudio = any
            root.bassEnergy *= 0.75; root.beatPump *= 0.75
            root.cavaFrame()
        }
    }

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
        command: ["python3", root.backendScript, "--waveform", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.waveformLoading = false
                try {
                    const res = JSON.parse(text.trim() || "{}")
                    if (res.ok && Array.isArray(res.peaks)) { root.waveformPeaks = res.peaks; waveRevealAnim.restart() }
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
        } else {
            libraryOpen = false
            settingsOpen = false
            saveStateNow()
            if (stopAudioOnClose) { sendMpv({ cmd: "stop" }); playing = false; paused = true }
        }
    }

    function openPlayer() { if (!open) toggle() }
    function closePlayer() { if (open) toggle() }
    function rescanLibrary() { scanProc.running = false; scanProc.running = true }
    function findTrackByPath(p) { for (let i = 0; i < allTracks.length; i++) if (allTracks[i].path === p) return allTracks[i]; return null }
    function isFavorite(p) { return Boolean(p && favoritesMap[p]) }

    function toggleFavorite(trk) {
        const t = trk || currentTrack
        if (!t || !t.path) return
        const next = Object.assign({}, favoritesMap)
        if (next[t.path]) { delete next[t.path]; showToast("Removed from Favorites") }
        else { next[t.path] = true; showToast("Saved to Favorites ♥"); if (fxHeavy) favBurstAnim.restart() }
        favoritesMap = next
        if (activeSection === "fav") rebuildFilteredTracks()
        scheduleSaveState()
    }

    function rebuildFilteredTracks() {
        const q = searchQuery.trim().toLowerCase()
        let base = allTracks
        if (activeSection === "fav") base = allTracks.filter(t => Boolean(favoritesMap[t.path]))
        else if (activeSection === "recent") {
            base = []
            for (let i = 0; i < recentPaths.length; i++) { const tr = findTrackByPath(recentPaths[i]); if (tr) base.push(tr) }
        } else if (activeSection === "video") base = allTracks.filter(t => Boolean(t.hasVideo))
        else if (activeSection === "folder" && activeFolder !== "") base = allTracks.filter(t => t.folder === activeFolder)
        else if (activeSection === "playlist" && activePlaylist !== "") {
            const pList = playlists[activePlaylist] || []
            base = []
            for (let j = 0; j < pList.length; j++) { const tr = findTrackByPath(pList[j]); if (tr) base.push(tr) }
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
    }

    function loadTrackAuxData(path) {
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

    function searchLyricsOnline(queryText) {
        if (!currentTrackPath) return
        lyricsLoading = true
        lyricsProc.targetPath = currentTrackPath; lyricsProc.targetSrc = ""
        lyricsProc.forceOnline = true; lyricsProc.customQuery = (queryText || "").trim()
        lyricsProc.running = false; lyricsProc.running = true
    }

    // Immediate audio commit (invoked directly on Next/Prev OR at midpoint of CD Drop ritual!)
    function commitPlayTrack(trk, dir) {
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
        waveRevealAnim.restart()
        scheduleSaveState()
    }

    // Triggers WallpaperPicker's 3-phase Disc Insert ritual when picking a track from UI
    function playTrackWithRitual(trk, dir) {
        if (!trk || !trk.path) return
        if (root.open && !root.theaterMode && cdStage) cdStage.triggerDiscDrop(trk, dir || 1)
        else commitPlayTrack(trk, dir || 1)
    }

    // Fast track step (Next / Prev) with WallpaperPicker's 180° scratch spin + tray swap + orbital glide!
    function playTrackObject(trk, dir) {
        commitPlayTrack(trk, dir || 1)
        if (root.open && cdStage) cdStage.triggerSwitchPhysics(dir || 1)
    }

    function playFilteredIndex(idx, dir) {
        if (idx < 0 || idx >= filteredTracks.length) return
        selectedIndex = idx
        libraryOpen = false
        playTrackWithRitual(filteredTracks[idx], dir === undefined ? 1 : dir)
    }

    function playFile(path) {
        if (!path) return
        const existing = findTrackByPath(path)
        if (existing) playTrackWithRitual(existing, 1)
        else { probeProc.targetPath = path; probeProc.running = false; probeProc.running = true }
    }

    function playPause() {
        if (!currentTrackPath) {
            if (filteredTracks.length > 0) playFilteredIndex(Math.max(0, selectedIndex), 1)
            return
        }
        // If track was restored at startup (not yet loaded in mpv), run Disc Insert ritual to play it!
        if (!playing && positionMs === 0 && currentTrack) {
            playTrackWithRitual(currentTrack, 1)
            return
        }
        sendMpv({ cmd: "pause", value: !paused })
    }

    function enqueueTrack(trk) {
        if (!trk || !trk.path) return
        const q = upNextQueue.slice(); q.push(trk); upNextQueue = q
        showToast("Up Next: " + trk.title)
    }

    function moveQueueItem(idx, delta) {
        const ni = idx + delta
        if (ni < 0 || ni >= upNextQueue.length) return
        const q = upNextQueue.slice()
        const tmp = q[idx]; q[idx] = q[ni]; q[ni] = tmp
        upNextQueue = q
    }

    function handleTrackEof() {
        if (loopMode === "one" && currentTrack) { playTrackObject(currentTrack, 1); return }
        nextTrack()
    }

    onShuffleChanged: if (stateReady) sendMpv({ cmd: "shuffle", value: shuffle })
    onLoopModeChanged: if (stateReady) sendMpv({ cmd: "loop", value: loopMode })

    function nextTrack() {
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
        let cur = -1
        for (let i = 0; i < list.length; i++) if (list[i].path === currentTrackPath) { cur = i; break }
        if (cur + 1 < list.length) playTrackObject(list[cur + 1], 1)
        else if (loopMode === "all") playTrackObject(list[0], 1)
        else { playing = false; paused = true }
    }

    function prevTrack() {
        if (positionMs > 3200) { seekToMs(0); if (cdStage) cdStage.triggerSwitchPhysics(-1); return }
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

    function setVolume(v) { volume = Math.max(0, Math.min(130, Math.round(v))); sendMpv({ cmd: "volume", value: volume }); scheduleSaveState() }
    function toggleMute() { muted = !muted; sendMpv({ cmd: "mute", value: muted }); scheduleSaveState() }
    function setSpeed(sp) { playbackSpeed = sp; sendMpv({ cmd: "speed", value: sp }); scheduleSaveState() }
    function cycleSpeed() {
        const vals = [0.85, 1.0, 1.15, 1.25]
        let idx = 1
        for (let i = 0; i < vals.length; i++) if (Math.abs(playbackSpeed - vals[i]) < 0.02) { idx = i; break }
        setSpeed(vals[(idx + 1) % vals.length])
    }
    function togglePitchLock() { pitchLock = !pitchLock; sendMpv({ cmd: "pitch_lock", value: pitchLock }); scheduleSaveState() }
    function toggleReverb() { reverbOn = !reverbOn; sendMpv({ cmd: "reverb", value: reverbOn }); scheduleSaveState() }
    function cycleCava(delta) { cavaMode = (cavaMode + (delta || 1) + 5) % 5; scheduleSaveState() }
    function cycleLyricAnim(delta) { lyricMode = (lyricMode + (delta || 1) + 6) % 6; lyricAnimTest(); scheduleSaveState() }
    function cycleCarrier(delta) { carrierMode = (carrierMode + (delta || 1) + 4) % 4; scheduleSaveState() }

    function syncActiveLyricIndex() {
        if (lyricsMode !== "word" && lyricsMode !== "line") return
        const lines = lyricsLines || []
        if (lines.length === 0) { activeLyricIndex = -1; return }
        const eff = positionMs + lyricsFileOffsetMs + lyricsUserOffsetMs
        let found = -1
        for (let i = 0; i < lines.length; i++) { if (lines[i].tMs <= eff) found = i; else break }
        if (found !== activeLyricIndex) { lyricLineParity = !lyricLineParity; activeLyricIndex = found }
    }

    function lyricAtMs(ms) {
        if (lyricsMode !== "word" && lyricsMode !== "line") return ""
        const lines = lyricsLines || []
        const eff = ms + lyricsFileOffsetMs + lyricsUserOffsetMs
        let txt = ""
        for (let i = 0; i < lines.length; i++) { if (lines[i].tMs <= eff) txt = lines[i].text || ""; else break }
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
        showToast("Sync offset: " + (lyricsUserOffsetMs >= 0 ? "+" : "") + lyricsUserOffsetMs + "ms")
        scheduleSaveState()
    }

    function switchLyricsSource(src) {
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

    function exportCurrentLrc() { if (!currentTrackPath) return; exportProc.targetPath = currentTrackPath; exportProc.running = false; exportProc.running = true }
    function copyCurrentLyricLine() {
        const lines = lyricsLines || []
        const ln = (activeLyricIndex >= 0 && activeLyricIndex < lines.length) ? lines[activeLyricIndex].text : ""
        if (!ln) { showToast("No active lyric line"); return }
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", ln])
        showToast("Copied lyric line")
    }

    function createPlaylist(name) {
        const clean = name.trim(); if (!clean) return
        const next = Object.assign({}, playlists); if (!next[clean]) next[clean] = []
        playlists = next; scheduleSaveState(); showToast("Playlist created: " + clean)
    }
    function addSelectedToPlaylist(name) {
        const trk = (selectedIndex >= 0 && selectedIndex < filteredTracks.length) ? filteredTracks[selectedIndex] : currentTrack
        if (!trk || !playlists[name]) return
        const arr = playlists[name].slice(); if (arr.indexOf(trk.path) === -1) arr.push(trk.path)
        const next = Object.assign({}, playlists); next[name] = arr; playlists = next
        scheduleSaveState(); showToast("Added to " + name)
    }
    function deletePlaylist(name) {
        const next = Object.assign({}, playlists); delete next[name]; playlists = next
        if (activeSection === "playlist" && activePlaylist === name) switchSection("all", "")
        scheduleSaveState()
    }
    function addMusicDir(p) {
        const exp = p.startsWith("~") ? (Quickshell.env("HOME") + p.slice(1)) : p
        if (musicDirs.indexOf(exp) === -1) { musicDirs = musicDirs.concat([exp]); scheduleSaveState(); rescanLibrary() }
    }
    function removeMusicDir(p) {
        if (musicDirs.length <= 1) return
        musicDirs = musicDirs.filter(x => x !== p); scheduleSaveState(); rescanLibrary()
    }
    function openSystemSettings() { Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "toggle"]) }

    function formatTime(ms) {
        const s = Math.max(0, Math.floor((ms || 0) / 1000))
        const m = Math.floor(s / 60); const r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }
    function formatTimeDetailed(ms) {
        const total = Math.max(0, Math.floor(ms || 0))
        const m = Math.floor(total / 60000); const s = Math.floor((total % 60000) / 1000); const cs = Math.floor((total % 1000) / 10)
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s + "." + (cs < 10 ? "0" : "") + cs
    }

    function moveSelection(dx, dy) {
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

    // =====================================================================
    // ===  FULLSCREEN MINIMALIST INTERFACE (Y2K CD DECK + LYRIC STAGE)    ===
    // =====================================================================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (e) => {
            if (root.typingInSubInput || searchInput.activeFocus || plInput.activeFocus) {
                if (e.key === Qt.Key_Escape) {
                    root.typingInSubInput = false; searchInput.focus = false; plInput.focus = false; root.newPlaylistMode = false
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
            else if (e.key === Qt.Key_Slash) { root.libraryOpen = true; searchInput.forceActiveFocus(); e.accepted = true }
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
            color: Qt.alpha(root.cBg, root.panelAlpha)
            clip: true

            layer.enabled: root.windowAnimating
            layer.smooth: true

            opacity: root.open ? 1.0 : 0.0
            scale: (root.open || !root.animWindow) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (root.open || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y { enabled: root.durMul > 0; NumberAnimation { duration: root.dur(root.open ? 260 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.6 : 0 } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(root.open ? 200 : 140); easing.type: root.easeStd } }
            Behavior on scale { enabled: root.durMul > 0; NumberAnimation { duration: root.dur(root.open ? 260 : 160); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.6 : 0 } }

            // Soft minimal ambient accent wash (pure Rectangle gradient, zero shaders!)
            Rectangle {
                anchors.fill: parent
                visible: !root.perfMode
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.alpha(root.accent, root.isDark ? 0.09 : 0.07) }
                    GradientStop { position: 0.5; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha(root.accent, root.isDark ? 0.06 : 0.05) }
                }
            }

            // Full-bleed subtle background CAVA visualizer
            MusicCavaCanvas {
                anchors.fill: parent
                anchors.topMargin: 72
                anchors.bottomMargin: 120
                mp: root
                opacity: root.theaterMode ? 0.68 : root.cavaBgOpacity
                Behavior on opacity { NumberAnimation { duration: root.dur(260) } }
                z: 1
            }

            // Drag & Drop anywhere on the fullscreen canvas
            DropArea {
                id: dropArea
                anchors.fill: parent
                z: 90
                onDropped: (drop) => {
                    if (drop.hasUrls && drop.urls.length > 0) {
                        for (let i = 0; i < drop.urls.length; i++) {
                            const p = drop.urls[i].toString().replace("file://", "")
                            if (i === 0) root.playFile(p)
                            else { const t = root.findTrackByPath(p); if (t) root.enqueueTrack(t) }
                        }
                    }
                }
            }

            Rectangle {
                visible: dropArea.containsDrag
                anchors.centerIn: parent; z: 95
                width: 300; height: 56; radius: root.r(16)
                color: root.cBg; border.width: 2; border.color: root.accent
                Text { anchors.centerIn: parent; text: "DROP AUDIO TO SPIN DISC"; color: root.accent; font.family: root.fontMono; font.pixelSize: root.fs(12); font.bold: true; font.letterSpacing: 2 }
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

                    // Status dot + Track index + Format stamp
                    RowLayout {
                        spacing: 10
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: root.playing ? root.accent : root.cTextDim
                        }
                        Text {
                            text: "DEVX // DECK"
                            color: root.cText
                            font.family: root.fontMono; font.pixelSize: root.fs(12); font.bold: true; font.letterSpacing: 2
                        }
                        Text {
                            text: String(Math.max(1, cdStage.playingListIndex + 1)).padStart(2, "0") + " / " + String(Math.max(1, cdStage.trackList.length)).padStart(2, "0")
                            color: root.accent
                            font.family: root.fontMono; font.pixelSize: root.fs(11); font.bold: true
                        }
                        Text {
                            visible: root.currentTrack !== null
                            text: root.currentTrack
                                  ? ("·  " + (root.currentTrack.codec || "AUDIO")
                                     + (root.currentTrack.bitDepth > 0 ? (" " + root.currentTrack.bitDepth + "/" + root.currentTrack.sampleRate) : "")
                                     + (root.currentTrack.bpm > 0 ? (" · " + root.currentTrack.bpm + " BPM") : ""))
                                  : ""
                            color: root.cTextDim
                            font.family: root.fontMono; font.pixelSize: root.fs(10)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Clean toast message in center-right if active
                    Text {
                        visible: root.toastText !== ""
                        text: root.toastText
                        color: root.accent
                        font.family: root.fontMono; font.pixelSize: root.fs(10); font.bold: true
                    }

                    // Minimal Ghost Action Pills
                    Repeater {
                        model: [
                            { id: "tracks",  lbl: "\uf03a TRACKS", active: root.libraryOpen },
                            { id: "cava",    lbl: "CAVA · " + root.cavaModeNames[root.cavaMode], active: false },
                            { id: "lyrics",  lbl: "LYR · " + root.lyricModeNames[root.lyricMode], active: false },
                            { id: "theater", lbl: root.theaterMode ? "⤡ DECK" : "⤢ LYRICS", active: root.theaterMode },
                            { id: "set",     lbl: "\uf013", active: root.settingsOpen },
                            { id: "close",   lbl: "✕", active: false }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            height: 36
                            width: Math.max(36, pTxt.implicitWidth + 24)
                            radius: root.r(18)
                            color: modelData.active
                                   ? root.accent
                                   : (modelData.id === "close" && pMa.containsMouse
                                      ? root.cDanger
                                      : (pMa.containsMouse ? root.glass(root.cText, 0.10) : root.glass(root.cSurface, 0.65)))
                            border.width: 1
                            border.color: modelData.active ? root.accent : root.cMangaBorder
                            Behavior on color { ColorAnimation { duration: root.dur(120) } }

                            Text {
                                id: pTxt; anchors.centerIn: parent
                                text: modelData.lbl
                                color: modelData.active
                                       ? root.onAccent
                                       : (modelData.id === "close" && pMa.containsMouse ? "#ffffff" : root.cText)
                                font.family: root.fontMono; font.pixelSize: root.fs(10); font.bold: modelData.active
                            }
                            MouseArea {
                                id: pMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => {
                                    if (modelData.id === "tracks") { root.libraryOpen = !root.libraryOpen; if (root.libraryOpen) root.settingsOpen = false }
                                    else if (modelData.id === "cava") root.cycleCava(m.button === Qt.RightButton ? -1 : 1)
                                    else if (modelData.id === "lyrics") root.cycleLyricAnim(m.button === Qt.RightButton ? -1 : 1)
                                    else if (modelData.id === "theater") root.theaterMode = !root.theaterMode
                                    else if (modelData.id === "set") {
                                        if (m.button === Qt.RightButton) root.openSystemSettings()
                                        else { root.settingsOpen = !root.settingsOpen; if (root.settingsOpen) root.libraryOpen = false }
                                    } else if (modelData.id === "close") root.closePlayer()
                                }
                                onWheel: (w) => {
                                    if (modelData.id === "cava") root.cycleCava(w.angleDelta.y < 0 ? 1 : -1)
                                    else if (modelData.id === "lyrics") root.cycleLyricAnim(w.angleDelta.y < 0 ? 1 : -1)
                                }
                            }
                        }
                    }
                }

                // --- 2. SPACIOUS FULLSCREEN HERO STAGE ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.theaterMode ? 0 : Math.max(24, Math.round(parent.width * 0.035))

                    // LEFT HALF: WallpaperPicker-style Y2K CD Deck + Jewel Case + Orbital Mini-Discs
                    MusicCdStage {
                        id: cdStage
                        mp: root
                        Layout.fillHeight: true
                        Layout.preferredWidth: root.theaterMode ? 0 : Math.round(parent.width * 0.50)
                        visible: !root.theaterMode
                        opacity: root.theaterMode ? 0.0 : 1.0
                        Behavior on opacity { NumberAnimation { duration: root.dur(220) } }
                    }

                    // RIGHT HALF (or FULL WIDTH in Theater Mode): Editorial Track Info + Pure Lyrics
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 16
                        Layout.bottomMargin: 12
                        spacing: 16

                        // Editorial Track Header
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: root.theaterMode ? Text.AlignHCenter : Text.AlignLeft
                                text: root.currentTrack ? root.currentTrack.title : "No Track Loaded"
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
                                color: root.cTextDim
                                font.family: root.fontUi
                                font.pixelSize: root.fs(15)
                                elide: Text.ElideRight
                            }
                        }

                        // Thin minimalist divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Qt.alpha(root.cText, root.isDark ? 0.10 : 0.09)
                        }

                        // Pure Animated Lyrics Stage (no heavy box!)
                        MusicLyricsView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            mp: root
                            theaterLarge: root.theaterMode
                        }
                    }
                }

                // --- 3. MINIMAL FLOATING BOTTOM TRANSPORT DOCK ---
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.min(parent.width, 1080)
                    Layout.preferredHeight: 92
                    radius: root.r(24)
                    color: root.glass(root.cSurface, root.isDark ? 0.78 : 0.88)
                    border.width: 1
                    border.color: root.cMangaBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 8

                        // Tier 1: Timecodes + 160-bar Interactive Waveform Scrubber
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            spacing: 14

                            Text {
                                text: root.formatTimeDetailed(root.positionMs)
                                color: root.cText
                                font.family: root.fontMono; font.pixelSize: root.fs(11); font.bold: true
                                font.features: ({ "tnum": 1 })
                                Layout.preferredWidth: 64
                            }

                            MusicWaveformBar {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                mp: root
                            }

                            Text {
                                text: root.formatTimeDetailed(root.durationMs)
                                color: root.cTextDim
                                font.family: root.fontMono; font.pixelSize: root.fs(11)
                                font.features: ({ "tnum": 1 })
                                horizontalAlignment: Text.AlignRight
                                Layout.preferredWidth: 64
                            }
                        }

                        // Tier 2: Minimalist Transport & Right Utilities
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            spacing: 12

                            // Left: subtle queue badge (opens library drawer)
                            Rectangle {
                                height: 28; width: qTxt.implicitWidth + 18; radius: root.r(14)
                                color: qMa.containsMouse ? root.glass(root.accent, 0.16) : "transparent"
                                border.width: 1; border.color: root.upNextQueue.length > 0 ? root.accent : root.cMangaBorder
                                Text {
                                    id: qTxt; anchors.centerIn: parent
                                    text: root.upNextQueue.length > 0 ? ("UP NEXT · " + root.upNextQueue.length) : ("QUEUE · " + root.filteredTracks.length)
                                    color: root.upNextQueue.length > 0 ? root.accent : root.cTextDim
                                    font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true
                                }
                                MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.libraryOpen = !root.libraryOpen }
                            }

                            Item { Layout.fillWidth: true }

                            // Center: Minimalist Transport Controls
                            Row {
                                spacing: 14
                                Repeater {
                                    model: [
                                        { id: "shuf", lbl: "\uf074", w: 34, primary: false, active: root.shuffle },
                                        { id: "prev", lbl: "\uf048", w: 38, primary: false, active: false },
                                        { id: "play", lbl: root.playing ? "❚❚" : "▶", w: 54, primary: true, active: root.playing },
                                        { id: "next", lbl: "\uf051", w: 38, primary: false, active: false },
                                        { id: "loop", lbl: root.loopMode === "one" ? "1" : "\uf01e", w: 34, primary: false, active: root.loopMode !== "off" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: modelData.w; height: 34; radius: 17
                                        color: modelData.primary
                                               ? root.accent
                                               : (modelData.active
                                                  ? root.glass(root.accent, 0.20)
                                                  : (tMa.containsMouse ? root.glass(root.cText, 0.08) : "transparent"))
                                        border.width: modelData.primary ? 0 : (modelData.active ? 1 : 0)
                                        border.color: root.accent
                                        scale: tMa.pressed ? 0.90 : (root.hoverFx && tMa.containsMouse ? 1.07 : 1.0)
                                        Behavior on scale { enabled: root.fxHeavy; NumberAnimation { duration: root.dur(120); easing.type: Easing.OutBack } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.lbl
                                            color: modelData.primary ? root.onAccent : (modelData.active ? root.accent : root.cText)
                                            font.family: root.fontMono
                                            font.pixelSize: modelData.primary ? 15 : 13
                                            font.bold: modelData.primary || modelData.active
                                        }

                                        MouseArea {
                                            id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.id === "play") root.playPause()
                                                else if (modelData.id === "prev") root.prevTrack()
                                                else if (modelData.id === "next") root.nextTrack()
                                                else if (modelData.id === "shuf") { root.shuffle = !root.shuffle; root.scheduleSaveState() }
                                                else if (modelData.id === "loop") { root.loopMode = root.loopMode === "off" ? "all" : (root.loopMode === "all" ? "one" : "off"); root.scheduleSaveState() }
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Right: FAV + SPEED + MUTE + Volume
                            RowLayout {
                                spacing: 10

                                Item {
                                    width: 30; height: 30
                                    readonly property bool isFavNow: root.isFavorite(root.currentTrackPath)
                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            required property int index
                                            visible: root.fxHeavy && root.favBurstProg > 0.01 && root.favBurstProg < 0.99
                                            width: 5; height: 5; rotation: 45; color: root.cCrimson
                                            readonly property real ang: (index * Math.PI * 0.5) + Math.PI * 0.25
                                            x: 12 + Math.cos(ang) * 16 * root.favBurstProg
                                            y: 12 + Math.sin(ang) * 16 * root.favBurstProg
                                            opacity: 1.0 - root.favBurstProg
                                        }
                                    }
                                    Text {
                                        anchors.centerIn: parent; text: "♥"
                                        color: parent.isFavNow ? root.cCrimson : root.cTextDim; font.pixelSize: 15
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFavorite(root.currentTrack) }
                                }

                                Rectangle {
                                    height: 26; width: spdT.implicitWidth + 14; radius: 13
                                    color: Math.abs(root.playbackSpeed - 1.0) > 0.02 ? root.glass(root.accent, 0.20) : "transparent"
                                    border.width: 1; border.color: Math.abs(root.playbackSpeed - 1.0) > 0.02 ? root.accent : root.cMangaBorder
                                    Text { id: spdT; anchors.centerIn: parent; text: root.playbackSpeed.toFixed(2).replace(/0$/, "") + "×"; color: root.cText; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleSpeed() }
                                }

                                Text {
                                    text: root.muted ? "\uf6a9" : "\uf028"
                                    color: root.muted ? root.cDanger : root.cTextDim
                                    font.family: root.fontMono; font.pixelSize: 13
                                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleMute() }
                                }

                                Slider {
                                    Layout.preferredWidth: 92
                                    from: 0; to: 120; stepSize: 2; value: root.volume
                                    onMoved: root.setVolume(value)
                                }
                            }
                        }
                    }
                }
            }

            // =========================================================
            // SLIDE-OVER DIMMER (click outside drawer to dismiss cleanly)
            // =========================================================
            Rectangle {
                anchors.fill: parent
                z: 40
                visible: root.libraryOpen || root.settingsOpen
                color: Qt.alpha("#000000", root.isDark ? 0.42 : 0.22)
                MouseArea {
                    anchors.fill: parent
                    onClicked: { root.libraryOpen = false; root.settingsOpen = false; keyScope.forceActiveFocus() }
                }
            }

            // =========================================================
            // LEFT SLIDE-OVER DRAWER: LIBRARY + SEARCH + PLAYLISTS + QUEUE
            // =========================================================
            Rectangle {
                id: libraryDrawer
                z: 50
                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                anchors.margins: 18
                width: Math.min(430, Math.round(parent.width * 0.36))
                radius: root.r(22)
                color: Qt.alpha(root.cBg, root.isDark ? 0.96 : 0.98)
                border.width: 1.5; border.color: root.cMangaBorder
                visible: root.libraryOpen || opacity > 0.01
                opacity: root.libraryOpen ? 1.0 : 0.0
                transform: Translate {
                    x: root.libraryOpen ? 0 : -40
                    Behavior on x { enabled: root.fxHeavy; NumberAnimation { duration: root.dur(220); easing.type: root.easeEmph; easing.overshoot: root.overshoot * 0.5 } }
                }
                Behavior on opacity { NumberAnimation { duration: root.dur(170) } }

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 16; spacing: 10

                    // Drawer Header + Search + Grid toggle
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; height: 36; radius: root.r(18)
                            color: root.glass(root.cSurface, 0.9); border.width: 1; border.color: searchInput.activeFocus ? root.accent : root.cMangaBorder
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 6
                                Text { text: "/"; color: root.accent; font.family: root.fontMono; font.pixelSize: 12; font.bold: true }
                                TextInput {
                                    id: searchInput; Layout.fillWidth: true
                                    color: root.cText; selectionColor: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12)
                                    text: root.searchQuery
                                    onTextChanged: { root.searchQuery = text; root.rebuildFilteredTracks() }
                                    Text { visible: !searchInput.text; text: "Search tracks, artists..."; color: root.cTextDim; opacity: 0.65; font: searchInput.font }
                                }
                            }
                        }
                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: root.glass(root.cSurface, 0.85); border.width: 1; border.color: root.cMangaBorder
                            Text { anchors.centerIn: parent; text: root.gridView ? "\uf03a" : "\uf009"; color: root.cText; font.family: root.fontMono; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.gridView = !root.gridView; root.scheduleSaveState() } }
                        }
                    }

                    // Filter chips (All, Favorites, Recent, MP4, Playlists)
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [
                                { id: "all", lbl: "All" },
                                { id: "fav", lbl: "♥ Fav" },
                                { id: "recent", lbl: "Recent" },
                                { id: "video", lbl: "MP4" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: root.activeSection === modelData.id
                                height: 26; width: fT.implicitWidth + 16; radius: 13
                                color: sel ? root.accent : root.glass(root.cSurface, 0.78)
                                border.width: 1; border.color: sel ? root.accent : root.cMangaBorder
                                Text { id: fT; anchors.centerIn: parent; text: modelData.lbl; color: sel ? root.onAccent : root.cText; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: sel }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.switchSection(modelData.id, "") }
                            }
                        }
                        Rectangle {
                            height: 26; width: 26; radius: 13; color: root.glass(root.accent, 0.18); border.width: 1; border.color: root.accent
                            Text { anchors.centerIn: parent; text: "+"; color: root.accent; font.pixelSize: 13; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.newPlaylistMode = !root.newPlaylistMode; if (root.newPlaylistMode) plInput.forceActiveFocus() } }
                        }
                    }

                    // Optional new playlist input
                    Rectangle {
                        visible: root.newPlaylistMode
                        Layout.fillWidth: true; height: 28; radius: root.r(8)
                        color: root.glass(root.cSurface, 0.9); border.width: 1; border.color: root.accent
                        TextInput {
                            id: plInput; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                            color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11)
                            onAccepted: { root.createPlaylist(text); text = ""; root.newPlaylistMode = false; keyScope.forceActiveFocus() }
                            Text { visible: !plInput.text; anchors.verticalCenter: parent.verticalCenter; text: "New playlist name + Enter..."; color: root.cTextDim; font.pixelSize: root.fs(10) }
                        }
                    }

                    // User playlists row (only visible if user created any)
                    Flow {
                        visible: Object.keys(root.playlists).length > 0
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: Object.keys(root.playlists)
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool sel: root.activeSection === "playlist" && root.activePlaylist === modelData
                                height: 24; width: plRow.implicitWidth + 14; radius: 12
                                color: sel ? root.glass(root.accent, 0.24) : root.glass(root.cSurface, 0.72)
                                border.width: 1; border.color: sel ? root.accent : root.cMangaBorder
                                Row {
                                    id: plRow; anchors.centerIn: parent; spacing: 6
                                    Text { text: "♪ " + modelData; color: sel ? root.accent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(10) }
                                    Text { text: "+"; color: root.cCyan; font.pixelSize: 10; font.bold: true; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addSelectedToPlaylist(modelData) } }
                                    Text { text: "✕"; color: root.cDanger; font.pixelSize: 9; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.deletePlaylist(modelData) } }
                                }
                                MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: root.switchSection("playlist", modelData) }
                            }
                        }
                    }

                    // Track List / Grid
                    MusicLibraryViews {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        mp: root
                    }

                    // Compact UP NEXT Queue Dock
                    Rectangle {
                        visible: root.upNextQueue.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(116, 30 + Math.min(3, root.upNextQueue.length) * 24)
                        radius: root.r(12)
                        color: root.glass(root.cSurface, 0.85)
                        border.width: 1; border.color: root.accent
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 8; spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "UP NEXT (" + root.upNextQueue.length + ")"; color: root.accent; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true; Layout.fillWidth: true }
                                Text { text: "CLEAR"; color: root.cDanger; font.family: root.fontMono; font.pixelSize: root.fs(9); font.bold: true; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.upNextQueue = [] } }
                            }
                            Repeater {
                                model: root.upNextQueue.slice(0, 3)
                                delegate: RowLayout {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true; spacing: 6
                                    Text { text: (index + 1) + ". " + modelData.title; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(10); elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: "↑"; color: root.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.moveQueueItem(index, -1) } }
                                    Text { text: "↓"; color: root.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.moveQueueItem(index, 1) } }
                                }
                            }
                        }
                    }
                }
            }

            // =========================================================
            // RIGHT SLIDE-OVER DRAWER: LIVE SETTINGS
            // =========================================================
            Item {
                z: 50
                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                anchors.margins: 18
                width: 344
                MusicSettingsDrawer {
                    mp: root
                }
            }
        }
    }
}
