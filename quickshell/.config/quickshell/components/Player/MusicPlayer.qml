pragma ComponentBehavior: Bound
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
    // ===  ЕДИНЫЙ СТИЛЬ DEVX-DESK ЧЕРЕЗ ЖИВОЙ СИНГЛТОН Theme              ===
    // =====================================================================
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string musicStatePath: homeDir + "/.config/quickshell/music_state.json"
    readonly property string backendScript: homeDir + "/.config/quickshell/scripts/music_backend.py"
    readonly property string fastHelperBin: homeDir + "/.config/quickshell/scripts/music_fast_helper"

    property var st: Theme.resolveStyle("devx-musicplayer")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "devx-musicplayer") root.st = Theme.resolveStyle("devx-musicplayer");
        }
    }
    readonly property bool isDark: st.isDark
    readonly property bool perfMode: Theme.uiPerfMode
    readonly property bool reduceMotion: Theme.uiReduceMotion
    readonly property bool animWindow: Theme.uiAnimWindow
    readonly property bool animHover: Theme.uiAnimHover
    readonly property real fontScale: st.fontScale
    readonly property real durMul: st.durMul
    readonly property int easeStd: st.easeStd
    readonly property int easeEmph: st.easeEmph
    readonly property real overshoot: st.overshoot
    readonly property bool hoverFx: Theme.uiAnimHover && !Theme.uiPerfMode && st.durMul > 0.01
    readonly property bool fxHeavy: st.fxEnabled
    readonly property bool allowAnims: st.allowAnims
    readonly property real densK: 1.0
    readonly property string selKind: Theme.uiSelStyle
    readonly property string fontUi: st.fontDisplay
    readonly property string fontMono: st.fontMono

    // Единая палитра Theme + персональный оверрайд devx-musicplayer
    readonly property color cBg: st.bg
    readonly property color cSurface: st.card
    readonly property color cElevated: st.elevated
    readonly property color cText: st.text
    readonly property color cTextDim: st.textDim
    readonly property color accent: st.accent
    readonly property color onAccent: st.onAccent
    readonly property color cDanger: st.danger
    readonly property color cSuccess: st.success
    readonly property color cCyan: st.info
    readonly property color cCrimson: st.isDark ? "#ff2a6d" : "#e11d48"
    readonly property color cGold: st.warning
    readonly property color cMangaBorder: st.border

    // Кэшированные поверхности и прозрачности
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.38 : 0.20)
    readonly property color cStageBg: Qt.alpha(cBg, st.solid ? 1.0 : Math.max(0.92, st.alpha))
    readonly property color cDockBg: cSurface
    readonly property color cDrawerBg: Qt.alpha(cBg, st.solid ? 1.0 : 0.97)
    readonly property color cSettingsBg: Qt.alpha(cBg, st.solid ? 1.0 : 0.97)
    readonly property color cDimmerBg: Qt.alpha("#000000", isDark ? 0.42 : 0.20)
    readonly property color cWashLeft: Qt.alpha(accent, isDark ? 0.07 : 0.05)
    readonly property color cWashRight: Qt.alpha(accent, isDark ? 0.05 : 0.03)
    readonly property color cDivider: st.borderSubtle
    readonly property color cBubbleShadow: isDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.rgba(0.06, 0.07, 0.10, 0.28)

    readonly property color cAccent10: Qt.alpha(accent, 0.10)
    readonly property color cAccent16: Qt.alpha(accent, 0.16)
    readonly property color cAccent18: Qt.alpha(accent, 0.18)
    readonly property color cAccent20: Qt.alpha(accent, 0.20)
    readonly property color cAccent22: Qt.alpha(accent, 0.22)
    readonly property color cAccent24: Qt.alpha(accent, 0.24)
    readonly property color cAccent35: Qt.alpha(accent, 0.35)
    readonly property color cAccent45: Qt.alpha(accent, 0.45)
    readonly property color cAccent55: Qt.alpha(accent, 0.55)
    readonly property color cAccent65: Qt.alpha(accent, 0.65)
    readonly property color cAccent72: Qt.alpha(accent, 0.72)
    readonly property color cAccent75: Qt.alpha(accent, 0.75)

    readonly property color cText06: Qt.alpha(cText, 0.06)
    readonly property color cText07: Qt.alpha(cText, 0.07)
    readonly property color cText08: Qt.alpha(cText, 0.08)
    readonly property color cText10: Qt.alpha(cText, 0.10)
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

    readonly property color cCrimson20: Qt.alpha(cCrimson, 0.20)
    readonly property color cCrimson22: Qt.alpha(cCrimson, 0.22)
    readonly property color cCrimson72: Qt.alpha(cCrimson, 0.72)
    readonly property color cCyan22: Qt.alpha(cCyan, 0.22)
    readonly property color cCyan24: Qt.alpha(cCyan, 0.24)
    readonly property color cCyan72: Qt.alpha(cCyan, 0.72)
    readonly property color cDanger20: Qt.alpha(cDanger, 0.20)
    readonly property color cDanger22: Qt.alpha(cDanger, 0.22)

    readonly property color cSurf65: cElevated
    readonly property color cSurf70: cElevated
    readonly property color cSurf72: cElevated
    readonly property color cSurf75: cElevated
    readonly property color cSurf78: cElevated
    readonly property color cSurf80: cElevated
    readonly property color cSurf85: cSurface
    readonly property color cSurf88: cSurface
    readonly property color cSurf90: cElevated
    readonly property color cCaseBg: cSurface

    readonly property color cBg72: Qt.alpha(cBg, 0.78)
    readonly property color cBg78: Qt.alpha(cBg, 0.84)
    readonly property color cBg82: cElevated
    readonly property color cOnAccent82: Qt.alpha(onAccent, 0.82)
    readonly property color cOnAccent85: Qt.alpha(onAccent, 0.85)

    // Кэшированные радиусы и целочисленные шрифты из Theme + оверрайд
    readonly property int rad5: st.rad(5)
    readonly property int rad6: st.rad(6)
    readonly property int rad8: st.rad(8)
    readonly property int rad10: st.rad(10)
    readonly property int rad12: st.rad(12)
    readonly property int rad14: st.rad(14)
    readonly property int rad16: st.rad(16)
    readonly property int rad18: st.rad(18)
    readonly property int rad22: st.rad(20)
    readonly property int rad24: st.rad(14)

    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs15: fs(14)
    readonly property int fs16: fs(16)

    function r(n: real): int { return st.rad(n) }
    function fs(n: real): int { return st.fs(n) }
    function dur(ms: int): int { return Theme.uiPerfMode ? 0 : st.dur(ms) }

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
    property real cavaBgOpacity: 0.20
    property int carrierMode: 1
    property int lyricMode: 2
    property real lyricFontScale: 1.05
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

    // Audio physics & CAVA (zero-GC reusable Float32Array(48))
    readonly property var cavaBars: new Float32Array(48)
    property bool cavaHasAudio: false
    property real bassEnergy: 0.0
    property real bassAvg: 0.20
    property real prevBass: 0.0
    property real beatPump: 0.0
    property real idlePhase: 0.0
    property int pauseSilentTicks: 0
    property bool dropInvertActive: false

    // Micro-interaction states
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
        { id: "set"     }
    ]

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    visible: open || winBox.opacity > 0.01
    color: "transparent"
    WlrLayershell.namespace: "devx-musicplayer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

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
    Timer { id: winAnimTimer; interval: Math.max(180, root.dur(260)); repeat: false; onTriggered: root.windowAnimating = false }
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
        if (open && Theme.uiIsManga) {
            const mc = mangaLoader.item as MangaEditChrome_UI
            if (mc) mc.triggerImpact()
        }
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
            if (allTracks.length === 0 && !scanProc.running) rescanLibrary()
            Qt.callLater(() => { if (root.open) keyScope.forceActiveFocus() })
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
    // ===  ЕДИНЫЙ ОКНО-ОВЕРЛЕЙ DEVX-DESK (Theme + WindowControls + Manga)  ===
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

        // Click-outside dimmed backdrop (exact match to AudioMixer/Network/DevPorts)
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
            visible: opacity > 0.001
            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                onClicked: root.closePlayer()
            }
        }

        // Full-Screen Adaptive Overlay Window Frame (20px outer margins, native 1:1 Text.QtRendering)
        Rectangle {
            id: winBox
            width: Math.round(Math.max(840, parent.width - 40))
            height: Math.round(Math.max(540, parent.height - 40))
            anchors.centerIn: parent
            radius: root.rad22
            color: root.cStageBg
            border.width: 1
            border.color: root.cMangaBorder
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: (root.open || !root.animWindow) ? 1.0 : Theme.uiOpenScale
            transform: Translate {
                y: (root.open || !root.animWindow) ? 0 : Theme.uiOpenY
                Behavior on y { enabled: root.allowAnims; NumberAnimation { duration: root.dur(root.open ? 220 : 150); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.5 : 0 } }
            }
            Behavior on opacity { enabled: root.allowAnims; NumberAnimation { id: winOpacityAnim; duration: root.dur(root.open ? 180 : 130); easing.type: root.easeStd } }
            Behavior on scale { enabled: root.allowAnims; NumberAnimation { id: winScaleAnim; duration: root.dur(root.open ? 220 : 150); easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot * 0.5 : 0 } }
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            // Absorb clicks inside the window so backdrop doesn't dismiss it
            MouseArea { anchors.fill: parent; hoverEnabled: false }

            // Unified MangaEditChrome_UI frame when Theme.uiIsManga is active
            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.open && Theme.uiIsManga
                asynchronous: true
                z: 1
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        visible: true
                        fxEnabled: root.open && Theme.uiFxEnabled
                        accent: root.accent
                        radius: root.rad22
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // MUSIC PLAYER"
                    }
                }
            }

            // Soft subtle ambient accent wash
            Rectangle {
                anchors.fill: parent
                visible: !root.perfMode
                z: 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.cWashLeft }
                    GradientStop { position: 0.5; color: "transparent" }
                    GradientStop { position: 1.0; color: root.cWashRight }
                }
            }

            // Background CAVA visualizer inside window frame
            MusicCava_UI {
                anchors.fill: parent
                anchors.topMargin: 60
                anchors.bottomMargin: 108
                mp: root
                opacity: root.theaterMode ? 0.62 : root.cavaBgOpacity
                Behavior on opacity { enabled: root.allowAnims; NumberAnimation { duration: root.dur(240) } }
                z: 2
            }

            // Drag & Drop audio onto window
            DropArea {
                id: dropArea
                anchors.fill: parent
                enabled: root.open
                z: 3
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
                width: 300; height: 52; radius: root.rad14
                color: root.cBg; border.width: 2; border.color: root.accent
                Text {
                    anchors.centerIn: parent; text: "DROP AUDIO TO SPIN DISC"; textFormat: Text.PlainText
                    color: root.accent; font.family: root.fontMono; font.pixelSize: root.fs12; font.bold: true; font.letterSpacing: 2
                }
            }

            // =========================================================
            // MAIN COLUMN: UNIFIED HEADER + HERO STAGE + TRANSPORT DOCK
            // =========================================================
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12
                z: 10

                // --- 1. UNIFIED DEVX HEADER (WindowControls_UI + Title + Compact Controls) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 10

                    WindowControls_UI {
                        windowClass: "devx-musicplayer"
                        windowTitle: "Music Player"
                        onCloseRequested: root.closePlayer()
                        onMinimizeRequested: root.closePlayer()
                    }

                    Column {
                        spacing: 1
                        Row {
                            spacing: 7
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 3.5
                                color: root.playing ? root.accent : root.cTextDim
                            }
                            Text {
                                text: "Music Player"; textFormat: Text.PlainText
                                font.family: root.fontUi; font.pixelSize: root.fs16; font.bold: true
                                color: root.cText
                            }
                        }
                        Text {
                            text: String(Math.max(1, cdStage.playingListIndex + 1)).padStart(2, "0") + "/" + String(Math.max(1, cdStage.trackList.length)).padStart(2, "0")
                                  + (root.currentTrack
                                     ? (" · " + (root.currentTrack.codec || "AUDIO")
                                        + (root.currentTrack.bitDepth > 0 ? (" " + root.currentTrack.bitDepth + "/" + root.currentTrack.sampleRate) : "")
                                        + (root.currentTrack.bpm > 0 ? (" · " + root.currentTrack.bpm + " BPM") : ""))
                                     : " · LOCAL DECK")
                            textFormat: Text.PlainText
                            font.family: root.fontMono; font.pixelSize: root.fs9
                            color: root.cTextDim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.toastText !== ""
                        text: root.toastText; textFormat: Text.PlainText
                        color: root.accent
                        font.family: root.fontMono; font.pixelSize: root.fs10; font.bold: true
                    }

                    // Unified Compact Header Action Buttons (proper Layout.preferredWidth/Height!)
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
                                return "\uf013"
                            }
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: Math.max(30, pTxt.implicitWidth + 18)
                            radius: root.rad8
                            color: isAct
                                   ? root.accent
                                   : (pMa.containsMouse ? root.cText10 : root.cElevated)
                            border.width: 1
                            border.color: isAct ? root.accent : root.cMangaBorder
                            Behavior on color { enabled: root.allowAnims; ColorAnimation { duration: root.dur(120) } }

                            Text {
                                id: pTxt
                                anchors.centerIn: parent
                                text: topPill.lbl; textFormat: Text.PlainText
                                color: topPill.isAct ? root.onAccent : root.cText
                                font.family: root.fontMono; font.pixelSize: root.fs9; font.bold: topPill.isAct
                            }
                            MouseArea {
                                id: pMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => {
                                    if (topPill.bid === "tracks") {
                                        root.libraryOpen = !root.libraryOpen
                                        if (root.libraryOpen) root.settingsOpen = false
                                    } else if (topPill.bid === "cava") {
                                        root.cycleCava(m.button === Qt.RightButton ? -1 : 1)
                                    } else if (topPill.bid === "lyrics") {
                                        root.cycleLyricAnim(m.button === Qt.RightButton ? -1 : 1)
                                    } else if (topPill.bid === "theater") {
                                        root.theaterMode = !root.theaterMode
                                    } else if (topPill.bid === "set") {
                                        if (m.button === Qt.RightButton) root.openSystemSettings()
                                        else {
                                            root.settingsOpen = !root.settingsOpen
                                            if (root.settingsOpen) root.libraryOpen = false
                                        }
                                    }
                                }
                                onWheel: (w) => {
                                    if (topPill.bid === "cava") root.cycleCava(w.angleDelta.y < 0 ? 1 : -1)
                                    else if (topPill.bid === "lyrics") root.cycleLyricAnim(w.angleDelta.y < 0 ? 1 : -1)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: root.cDivider
                }

                // --- 2. HERO STAGE (CD DECK + EDITORIAL LYRICS) ---
                RowLayout {
                    id: heroStageRow
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.theaterMode ? 0 : 20

                    MusicCdStage_UX {
                        id: cdStage
                        mp: root
                        Layout.fillHeight: true
                        Layout.fillWidth: false
                        Layout.preferredWidth: root.theaterMode ? 0 : Math.round(winBox.width * 0.46)
                        visible: !root.theaterMode
                        opacity: root.theaterMode ? 0.0 : 1.0
                        Behavior on opacity { enabled: root.allowAnims; NumberAnimation { duration: root.dur(220) } }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 6
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: root.theaterMode ? Text.AlignHCenter : Text.AlignLeft
                                text: root.currentTrack ? root.currentTrack.title : "No Track Loaded"
                                textFormat: Text.PlainText
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: Math.round((root.theaterMode ? 30 : 24) * root.fontScale)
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

                // --- 3. UNIFIED TRANSPORT DOCK ---
                MusicBottomDock_UI {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 88
                    mp: root
                }
            }

            // =========================================================
            // SLIDE-OVER DIMMER (inside winBox)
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
                anchors.margins: 12
                width: Math.min(410, Math.round(parent.width * 0.40))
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
                anchors.margins: 12
                width: 336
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
