import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"

PanelWindow {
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
    property color sysBgBase: Theme.bgBase
    property color sysBgCard: Theme.bgElevated
    property color sysAccent: Theme.accentPrimary
    property color sysText: Theme.textPrimary
    property color sysSubtext: Theme.textSecondary
    property color sysBorder: Theme.borderDefault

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

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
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
        if (sty.id === "system" || !sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cAccent: accent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: glass(pal.text, 0.14)
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#f38ba8"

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
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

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
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)))
    }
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
        onLoaded: {
            try { root.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {}
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload()
        nowMs = Date.now()
    }

    property bool overlayVisible: false
    property string helperPath: decodeURIComponent(Qt.resolvedUrl("../../scripts/yt_helper.py").toString().replace(/^file:\/\//, ""))

    property string activeTab: "recs"
    property string layoutMode: "grid"      // "row" | "grid" | "dual" | "split" | "magazine"
    property bool showSidebar: true
    property bool showPreview: true
    property bool isPinned: false
    property bool keybindsOpen: false
    property string capturingAction: ""

    property string selectedChannelId: ""
    property string qualityPreset: "1080p"
    property string cookieBrowser: "zen"
    property int currentIndex: -1
    property bool isLoading: false
    property bool isResolvingStream: false
    property bool isDownloading: false
    property string errorText: ""

    property real inlineVolume: 1.0
    property string inlineTitle: ""
    property bool inlineHasMedia: inlinePlayer.playbackState !== MediaPlayer.StoppedState

    property var mpvState: ({
        "running": false, "paused": false, "pos": 0, "dur": 0,
        "posStr": "0:00", "durStr": "0:00", "volume": 100, "speed": 1.0,
        "hasVideo": true, "title": ""
    })

    property var videosList: []
    property var subsList: []
    property var keybinds: ({
        "play": "Return",
        "pip": "P",
        "audio": "A",
        "download": "D",
        "browser": "B",
        "search": "/",
        "pin": "T",
        "toggleSidebar": "[",
        "togglePreview": "]"
    })

    readonly property var defaultKeybinds: ({
        "play": "Return",
        "pip": "P",
        "audio": "A",
        "download": "D",
        "browser": "B",
        "search": "/",
        "pin": "T",
        "toggleSidebar": "[",
        "togglePreview": "]"
    })

    readonly property var browsers: ["zen", "firefox", "brave", "chromium", "vivaldi"]
    readonly property var selectedVideo: (currentIndex >= 0 && currentIndex < videosList.length)
                                         ? videosList[currentIndex] : null

    visible: overlayVisible || mainPanel.opacity > 0.01
    color: "transparent"

    WlrLayershell.namespace: "devx-youtube"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible
                                 ? (isPinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
                                 : WlrKeyboardFocus.None

    anchors { top: true; bottom: true; left: true; right: true }

    IpcHandler {
        target: "youtube"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
        function close(): void { root.close() }
    }

    MediaPlayer {
        id: inlinePlayer
        audioOutput: AudioOutput {
            id: inlineAudio
            volume: root.inlineVolume
        }
        videoOutput: inlineVideoOut
        onErrorOccurred: (err, errStr) => {
            root.errorText = "Player: " + errStr
        }
    }

    function fmtMs(ms) {
        if (!ms || ms <= 0) return "0:00"
        var total = Math.floor(ms / 1000)
        var h = Math.floor(total / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        var pad = (n) => n < 10 ? "0" + n : "" + n
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (m + ":" + pad(s))
    }

    function open() {
        overlayVisible = true
        errorText = ""
        loadKeybinds()
        pollMpvStatus()
        if (videosList.length === 0) {
            loadRecs(false)
            loadSubsSilent()
        }
        keyScope.forceActiveFocus()
    }

    function close() {
        keybindsOpen = false
        capturingAction = ""
        overlayVisible = false
    }

    function toggle() {
        if (overlayVisible) close()
        else open()
    }

    function triggerFeedReveal() {
        feedRevealAnim.restart()
    }

    function runHelper(args, callback) {
        isLoading = true
        errorText = ""
        if (helperProc.running) helperProc.running = false
        helperProc.pendingCallback = callback
        helperProc.command = ["python3", helperPath].concat(args)
        helperProc.running = true
    }

    function loadKeybinds() {
        kbProc.command = ["python3", helperPath, "get-keybinds"]
        kbProc.running = true
    }

    function saveKeybinds(newKb) {
        keybinds = newKb
        kbSaveProc.command = ["python3", helperPath, "save-keybinds", JSON.stringify(newKb)]
        kbSaveProc.running = true
    }

    function loadSubsSilent() {
        subsProc.command = ["python3", helperPath, "subs"]
        subsProc.running = true
    }

    function loadRecs(forceRefresh) {
        activeTab = "recs"
        selectedChannelId = ""
        var args = forceRefresh ? ["recs", "--refresh"] : ["recs"]
        runHelper(args, function(data) {
            if (data.browser) cookieBrowser = data.browser
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadLocal() {
        activeTab = "local"
        selectedChannelId = ""
        runHelper(["local"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function cycleBrowser() {
        var idx = browsers.indexOf(cookieBrowser)
        var next = browsers[(idx + 1) % browsers.length]
        cookieBrowser = next
        browserProc.command = ["python3", helperPath, "set-browser", next]
        browserProc.running = true
    }

    function loadFeed() {
        activeTab = "feed"
        selectedChannelId = ""
        runHelper(["feed"], function(data) {
            subsList = data.subs || []
            if (data.browser) cookieBrowser = data.browser
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadChannel(sub) {
        activeTab = "feed"
        selectedChannelId = sub.id
        runHelper(["channel", sub.url, "25"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function runSearch(query) {
        var q = query.trim()
        if (!q) return
        activeTab = "search"
        selectedChannelId = ""
        runHelper(["search", q, "30"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadHistory() {
        activeTab = "history"
        selectedChannelId = ""
        runHelper(["history"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function clearHistory() {
        runHelper(["clear-history"], function(data) {
            videosList = []
            currentIndex = -1
        })
    }

    function addSubscription(input) {
        var val = input.trim()
        if (!val) return
        runHelper(["add-sub", val], function(data) {
            subsList = data.subs || []
            addChannelInput.text = ""
            loadFeed()
        })
    }

    function removeSubscription(chId) {
        runHelper(["remove-sub", chId], function(data) {
            subsList = data.subs || []
            if (selectedChannelId === chId) loadFeed()
        })
    }

    function downloadVideo(video) {
        if (!video || video.isLocal || isDownloading) return
        isDownloading = true
        errorText = ""
        dlProc.command = ["python3", helperPath, "download", video.url, qualityPreset]
        dlProc.running = true
    }

    // ОСНОВНОЙ ПРОИГРЫВАТЕЛЬ ВНУТРИ QUICKSHELL (в правом сайдбаре)
    function playInline(video) {
        if (!video) return
        showPreview = true
        errorText = ""
        inlineTitle = video.title
        if (!video.isLocal) {
            Quickshell.execDetached(["python3", helperPath, "add-history", JSON.stringify(video)])
        }
        // Останавливаем внешний mpv, если он играл
        if (mpvState.running) sendMpv("quit", "")

        if (video.isLocal) {
            isResolvingStream = false
            inlinePlayer.source = "file://" + video.url
            inlinePlayer.play()
        } else {
            isResolvingStream = true
            if (streamProc.running) streamProc.running = false
            streamProc.command = ["python3", helperPath, "stream-url", video.url]
            streamProc.running = true
        }
    }

    // ВНЕШНИЙ MPV (отдельный плеер: normal / pip / audio)
    function playExternalMpv(video, mode) {
        if (!video) return
        inlinePlayer.stop()
        if (!video.isLocal) {
            Quickshell.execDetached(["python3", helperPath, "add-history", JSON.stringify(video)])
        }
        Quickshell.execDetached(["python3", helperPath, "play", video.url, mode, qualityPreset, video.title])
        mpvPollDelay.restart()
        if (mode !== "audio" && !root.isPinned) {
            close()
        }
    }

    function sendMpv(action, arg) {
        mpvCmdProc.command = arg !== undefined && arg !== ""
                             ? ["python3", helperPath, "mpv-cmd", action, String(arg)]
                             : ["python3", helperPath, "mpv-cmd", action]
        mpvCmdProc.running = true
    }

    function pollMpvStatus() {
        if (!mpvStatusProc.running) {
            mpvStatusProc.command = ["python3", helperPath, "mpv-status"]
            mpvStatusProc.running = true
        }
    }

    function openInBrowser(video) {
        if (!video || video.isLocal) return
        Quickshell.execDetached(["xdg-open", video.url])
        if (!root.isPinned) close()
    }

    function eventToKeyName(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) return "Return"
        if (event.key === Qt.Key_Space) return "Space"
        if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 33) {
            return event.text.toUpperCase()
        }
        return ""
    }

    function matchesKey(event, actionName) {
        var target = (keybinds[actionName] || "").toUpperCase()
        if (!target) return false
        return eventToKeyName(event).toUpperCase() === target
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.overlayVisible
        onTriggered: root.pollMpvStatus()
    }

    Timer {
        id: mpvPollDelay
        interval: 600
        repeat: false
        onTriggered: root.pollMpvStatus()
    }

    Process {
        id: helperProc
        property var pendingCallback: null
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.error) { root.errorText = parsed.error; return }
                    if (helperProc.pendingCallback) helperProc.pendingCallback(parsed)
                } catch (e) { root.errorText = "JSON parse error" }
            }
        }
    }

    Process {
        id: streamProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isResolvingStream = false
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.error) { root.errorText = parsed.error; return }
                    if (parsed.streamUrl) {
                        inlinePlayer.source = parsed.streamUrl
                        inlinePlayer.play()
                    }
                } catch (e) { root.errorText = "Stream error" }
            }
        }
    }

    Process {
        id: mpvStatusProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed && parsed.running !== undefined) root.mpvState = parsed
                } catch (e) {}
            }
        }
    }

    Process {
        id: mpvCmdProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.status) root.mpvState = parsed.status
                    else if (parsed.running === false) root.mpvState = ({ "running": false, "paused": false, "pos": 0, "dur": 0, "posStr": "0:00", "durStr": "0:00", "volume": 100, "speed": 1.0, "hasVideo": true, "title": "" })
                } catch (e) {}
            }
        }
    }

    Process {
        id: kbProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { var p = JSON.parse(this.text); if (p.keybinds) root.keybinds = p.keybinds } catch (e) {}
            }
        }
    }
    Process { id: kbSaveProc; running: false }
    Process {
        id: subsProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { var p = JSON.parse(this.text); if (p.subs) root.subsList = p.subs } catch (e) {}
            }
        }
    }
    Process {
        id: browserProc; running: false
        stdout: StdioCollector {
            onStreamFinished: { if (root.activeTab === "recs") root.loadRecs(true) }
        }
    }
    Process {
        id: dlProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isDownloading = false
                try {
                    var p = JSON.parse(this.text)
                    if (p.error) root.errorText = p.error
                    else if (p.filename && root.activeTab === "local") root.loadLocal()
                } catch (e) { root.errorText = "Download error" }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, overlayVisible ? (root.isPinned ? 0.0 : 0.18) : 0.0)
        Behavior on color { ColorAnimation { duration: root.dur(220); easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; enabled: !root.isPinned; onClicked: root.close() }
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => {
            if (root.capturingAction !== "") {
                if (event.key === Qt.Key_Escape) { root.capturingAction = ""; event.accepted = true; return }
                var kname = root.eventToKeyName(event)
                if (kname !== "") {
                    var updated = Object.assign({}, root.keybinds)
                    updated[root.capturingAction] = kname
                    root.saveKeybinds(updated)
                    root.capturingAction = ""
                }
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_Escape) {
                if (root.keybindsOpen) root.keybindsOpen = false
                else root.close()
                event.accepted = true
                return
            }

            if (searchInput.activeFocus || addChannelInput.activeFocus || root.keybindsOpen) return

            if (event.key === Qt.Key_Space && (root.inlineHasMedia || root.mpvState.running)) {
                if (!root.inlineHasMedia && root.mpvState.running) root.sendMpv("toggle-pause", "")
                else if (inlinePlayer.playbackState === MediaPlayer.PlayingState) inlinePlayer.pause()
                else inlinePlayer.play()
                event.accepted = true
                return
            }
            if (root.matchesKey(event, "search")) { searchInput.forceActiveFocus(); event.accepted = true }
            else if (event.key === Qt.Key_Down) {
                var cols = (root.layoutMode === "grid") ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                if (root.currentIndex + cols < root.videosList.length) root.currentIndex += cols
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                var colsU = (root.layoutMode === "grid") ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                if (root.currentIndex - colsU >= 0) root.currentIndex -= colsU
                event.accepted = true
            } else if (event.key === Qt.Key_Right && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex + 1 < root.videosList.length) root.currentIndex++
                event.accepted = true
            } else if (event.key === Qt.Key_Left && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex > 0) root.currentIndex--
                event.accepted = true
            } else if (root.matchesKey(event, "play")) { root.playInline(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "pip")) { root.playExternalMpv(root.selectedVideo, "pip"); event.accepted = true }
            else if (root.matchesKey(event, "audio")) { root.playExternalMpv(root.selectedVideo, "audio"); event.accepted = true }
            else if (root.matchesKey(event, "download")) { root.downloadVideo(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "browser")) { root.openInBrowser(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "pin")) { root.isPinned = !root.isPinned; event.accepted = true }
            else if (root.matchesKey(event, "toggleSidebar")) { root.showSidebar = !root.showSidebar; event.accepted = true }
            else if (root.matchesKey(event, "togglePreview")) { root.showPreview = !root.showPreview; event.accepted = true }
        }

        Rectangle {
            id: mainPanel
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, Math.round(1280 * root.winScale))
            height: Math.min(parent.height - 32, Math.round(770 * root.winScale))
            radius: root.r(22)
            color: Qt.alpha(root.cBgBase, root.panelAlpha)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, root.isPinned ? 0.55 : 0.28)
            clip: true
            Behavior on color { ColorAnimation { duration: root.dur(220) } }

            opacity: root.overlayVisible ? 1.0 : 0.0
            scale: (root.animWindow && !root.overlayVisible) ? root.mot.openScale : 1.0
            transform: Translate {
                y: (root.animWindow && !root.overlayVisible) ? root.mot.openY : 0
                Behavior on y { NumberAnimation { duration: root.dur(300); easing.type: root.easeStd } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(220); easing.type: root.easeStd } }
            Behavior on scale { NumberAnimation { duration: root.dur(320); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.fill: parent; radius: root.r(22)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.08) }
                    GradientStop { position: 0.45; color: "transparent" }
                }
            }

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.leftMargin: 32; anchors.rightMargin: 32; height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.30) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(14 * root.densK)
                spacing: Math.round(10 * root.densK)

                // 1. ВЕРХНЯЯ ШАПКА
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 36; height: 36; radius: root.r(18)
                        color: hamMouse.containsMouse ? Qt.alpha(root.cBgCard, 0.5) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰍜"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(16); color: root.cText }
                        MouseArea { id: hamMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.showSidebar = !root.showSidebar }
                    }

                    RowLayout {
                        spacing: 6
                        Rectangle {
                            width: 26; height: 18; radius: root.r(5); color: root.cAccent
                            Text { anchors.centerIn: parent; text: "󰐊"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cBgBase }
                        }
                        Text { text: "YouTube"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(14); font.bold: true; color: root.cText }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 38
                        Layout.preferredWidth: searchInput.activeFocus ? 440 : 350
                        radius: root.r(19)
                        color: Qt.alpha(root.cBgBase, 0.42)
                        border.width: 1
                        border.color: searchInput.activeFocus ? root.cAccent : Qt.alpha(root.cBorder, 0.42)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(220); easing.type: Easing.OutCubic } }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 6; spacing: 8
                            TextInput {
                                id: searchInput; Layout.fillWidth: true
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: root.cText; clip: true; selectByMouse: true
                                Text { anchors.fill: parent; text: "Search (" + root.keybinds.search + ")"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: root.cSubtext; visible: !searchInput.text && !searchInput.activeFocus; verticalAlignment: Text.AlignVCenter }
                                Keys.onReturnPressed: { root.runSearch(searchInput.text); keyScope.forceActiveFocus() }
                                Keys.onEscapePressed: keyScope.forceActiveFocus()
                            }
                            Rectangle {
                                width: 42; height: 28; radius: root.r(14); color: Qt.alpha(root.cBgCard, 0.55)
                                Text { anchors.centerIn: parent; text: "󰍉"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(14); color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.runSearch(searchInput.text); keyScope.forceActiveFocus() } }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 34; height: 34; radius: root.r(10)
                        color: root.showPreview ? Qt.alpha(root.cAccent, 0.16) : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: root.showPreview ? Qt.alpha(root.cAccent, 0.45) : Qt.alpha(root.cBorder, 0.38)
                        Text { anchors.centerIn: parent; text: "󰞘"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(14); color: root.showPreview ? root.cAccent : root.cSubtext }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPreview = !root.showPreview }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: root.r(10)
                        color: root.isPinned ? root.cAccent : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: root.isPinned ? root.cAccent : Qt.alpha(root.cBorder, 0.38)
                        Text { anchors.centerIn: parent; text: "󰐃"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(14); color: root.isPinned ? root.onAccent : root.cSubtext }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.isPinned = !root.isPinned }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: root.r(10)
                        color: root.keybindsOpen ? root.cAccent : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: root.keybindsOpen ? root.cAccent : Qt.alpha(root.cBorder, 0.38)
                        Text { anchors.centerIn: parent; text: "󰌌"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(14); color: root.keybindsOpen ? root.onAccent : root.cSubtext }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.keybindsOpen = !root.keybindsOpen }
                    }

                    Rectangle {
                        height: 34; width: brCookieTxt.implicitWidth + 16; radius: root.r(10)
                        color: brCookieMouse.containsMouse ? Qt.alpha(root.cAccent, 0.16) : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                        Text { id: brCookieTxt; anchors.centerIn: parent; text: "󰖟 " + root.cookieBrowser.toUpperCase(); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); font.bold: true; color: root.cSubtext }
                        MouseArea { id: brCookieMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleBrowser() }
                    }

                    Rectangle {
                        height: 34; width: qualityText.implicitWidth + 16; radius: root.r(10)
                        color: qualMouse.containsMouse ? Qt.alpha(root.cAccent, 0.16) : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                        Text { id: qualityText; anchors.centerIn: parent; text: "󰿎 " + root.qualityPreset.toUpperCase(); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); font.bold: true; color: root.cAccent }
                        MouseArea {
                            id: qualMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.qualityPreset === "1080p") root.qualityPreset = "720p"
                                else if (root.qualityPreset === "720p") root.qualityPreset = "best"
                                else root.qualityPreset = "1080p"
                            }
                        }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: root.r(10)
                        color: closeMouse.containsMouse ? Qt.alpha("#f38ba8", 0.22) : Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: closeMouse.containsMouse ? "#f38ba8" : Qt.alpha(root.cBorder, 0.38)
                        Text { anchors.centerIn: parent; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(15); color: closeMouse.containsMouse ? "#f38ba8" : root.cSubtext }
                        MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
                    }
                }

                // 2. ПАНЕЛЬ 5 ВИЗУАЛЬНЫХ ФИДОВ
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "row",      label: "ROW" },
                            { id: "grid",     label: "GRID" },
                            { id: "dual",     label: "DUAL 2-COL" },
                            { id: "split",    label: "SPLIT 2-IMG" },
                            { id: "magazine", label: "MAGAZINE 2-IMG" }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true; height: 30; radius: root.r(9)
                            property bool isActive: root.layoutMode === modelData.id
                            color: isActive ? root.cAccent : (modeMouse.containsMouse ? Qt.alpha(root.cAccent, 0.14) : Qt.alpha(root.cBgBase, 0.38))
                            border.width: 1; border.color: isActive ? root.cAccent : Qt.alpha(root.cBorder, 0.38)
                            scale: modeMouse.pressed ? 0.96 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(100) } }
                            Text { anchors.centerIn: parent; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); font.bold: true; color: parent.isActive ? root.onAccent : root.cText }
                            MouseArea {
                                id: modeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (root.layoutMode !== modelData.id) { root.layoutMode = modelData.id; root.triggerFeedReveal() } }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.activeTab === "recs" || root.activeTab === "local"
                        width: 34; height: 30; radius: root.r(9)
                        color: refMouse.containsMouse ? Qt.alpha(root.cAccent, 0.18) : Qt.alpha(root.cBgBase, 0.38)
                        border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13); color: root.cAccent }
                        MouseArea { id: refMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activeTab === "local" ? root.loadLocal() : root.loadRecs(true) }
                    }

                    Rectangle {
                        visible: root.activeTab === "history" && root.videosList.length > 0
                        height: 30; width: clrTxt.implicitWidth + 18; radius: root.r(9)
                        color: clrMouse.containsMouse ? Qt.alpha("#f38ba8", 0.24) : Qt.alpha(root.cBgBase, 0.38)
                        border.width: 1; border.color: clrMouse.containsMouse ? "#f38ba8" : Qt.alpha(root.cBorder, 0.38)
                        Text { id: clrTxt; anchors.centerIn: parent; text: "󰃢 Clear"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); font.bold: true; color: "#f38ba8" }
                        MouseArea { id: clrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clearHistory() }
                    }
                }

                // 3. ЦЕНТРАЛЬНАЯ ЗОНА
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.showSidebar || root.showPreview ? 10 : 0

                    // ЛЕВАЯ НАВИГАЦИЯ
                    Rectangle {
                        Layout.preferredWidth: root.showSidebar ? 200 : 0
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 1
                        radius: root.r(15)
                        color: Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                        clip: true
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(220); easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: Math.round(10 * root.densK); spacing: Math.round(4 * root.densK)

                            Repeater {
                                model: [
                                    { tab: "recs",    label: "Home",          icon: "󰋜" },
                                    { tab: "feed",    label: "Subscriptions", icon: "󰑫" },
                                    { tab: "history", label: "History",       icon: "󰋚" },
                                    { tab: "local",   label: "Downloads MP4", icon: "󰈔" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 36; radius: root.r(10)
                                    property bool isActive: root.activeTab === modelData.tab && root.selectedChannelId === ""
                                    color: isActive ? root.cAccent : (srcMouse.containsMouse ? Qt.alpha(root.cAccent, 0.14) : "transparent")
                                    Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                        Text { text: modelData.icon; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(15); color: parent.parent.isActive ? root.onAccent : root.cAccent }
                                        Text { Layout.fillWidth: true; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); font.bold: parent.parent.isActive; color: parent.parent.isActive ? root.onAccent : root.cText; elide: Text.ElideRight }
                                    }
                                    MouseArea {
                                        id: srcMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.tab === "recs") root.loadRecs(false)
                                            else if (modelData.tab === "feed") root.loadFeed()
                                            else if (modelData.tab === "history") root.loadHistory()
                                            else root.loadLocal()
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; Layout.topMargin: 4; Layout.bottomMargin: 4; color: Qt.alpha(root.cBorder, 0.35) }
                            Text { text: "CHANNELS"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cSubtext }

                            ListView {
                                id: subsView; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; model: root.subsList
                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 4; contentItem: Rectangle { radius: root.r(2); color: Qt.alpha(root.cSubtext, 0.45) } }
                                delegate: Rectangle {
                                    width: subsView.width; height: 32; radius: root.r(10)
                                    property bool isActive: root.selectedChannelId === modelData.id
                                    color: isActive ? root.cAccent : (subMouse.containsMouse ? Qt.alpha(root.cAccent, 0.14) : "transparent")
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                        Text { text: "󰀄"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13); color: parent.parent.isActive ? root.onAccent : root.cSubtext }
                                        Text { Layout.fillWidth: true; text: modelData.name; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: parent.parent.isActive; color: parent.parent.isActive ? root.onAccent : root.cText; elide: Text.ElideRight }
                                        Text {
                                            visible: subMouse.containsMouse; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: parent.parent.isActive ? root.onAccent : "#f38ba8"
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: (e) => { e.accepted = true; root.removeSubscription(modelData.id) } }
                                        }
                                    }
                                    MouseArea { id: subMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.loadChannel(modelData) }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; height: 34; radius: root.r(10)
                                color: Qt.alpha(root.cBgBase, 0.38); border.width: 1
                                border.color: addChannelInput.activeFocus ? root.cAccent : Qt.alpha(root.cBorder, 0.38)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                    Text { text: "󰐕"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13); color: root.cAccent }
                                    TextInput {
                                        id: addChannelInput; Layout.fillWidth: true; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText; clip: true
                                        Text { anchors.fill: parent; text: "@handle or URL"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); color: root.cSubtext; visible: !addChannelInput.text && !addChannelInput.activeFocus; verticalAlignment: Text.AlignVCenter }
                                        Keys.onReturnPressed: { root.addSubscription(addChannelInput.text); keyScope.forceActiveFocus() }
                                    }
                                }
                            }
                        }
                    }

                    // ЦЕНТРАЛЬНАЯ ЛЕНТА
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(15)
                        color: Qt.alpha(root.cBgCard, 0.32); border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38); clip: true

                        ColumnLayout {
                            anchors.centerIn: parent; visible: root.isLoading || root.videosList.length === 0; spacing: 8
                            Text { Layout.alignment: Qt.AlignHCenter; text: root.isLoading ? "󰦖" : "󰗃"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(30); color: root.cAccent }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.isLoading ? "Fetching videos..." : (root.activeTab === "local" ? "No local MP4 files in ~/Videos/YouTube" : "No videos found")
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: root.cSubtext
                            }
                        }

                        Item {
                            id: feedContainer
                            anchors.fill: parent; anchors.margins: 8
                            visible: !root.isLoading && root.videosList.length > 0
                            property real revealY: 0
                            transform: Translate { y: feedContainer.revealY }

                            ParallelAnimation {
                                id: feedRevealAnim
                                NumberAnimation { target: feedContainer; property: "opacity"; from: 0.0; to: 1.0; duration: root.dur(220); easing.type: Easing.OutCubic }
                                NumberAnimation { target: feedContainer; property: "revealY"; from: 12; to: 0; duration: root.dur(260); easing.type: Easing.OutCubic }
                                NumberAnimation { target: feedContainer; property: "scale"; from: 0.97; to: 1.0; duration: root.dur(290); easing.type: Easing.OutBack; easing.overshoot: 1.08 }
                            }

                            GridView {
                                id: videoGridView
                                anchors.fill: parent
                                model: root.videosList
                                currentIndex: root.currentIndex
                                clip: true
                                cacheBuffer: 320

                                readonly property int cols: root.layoutMode === "grid" ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                                cellWidth: Math.floor(width / cols)
                                cellHeight: {
                                    if (root.layoutMode === "row") return 76
                                    if (root.layoutMode === "grid") return 190
                                    if (root.layoutMode === "dual") return 245
                                    if (root.layoutMode === "split") return 210
                                    return 152
                                }

                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 4; contentItem: Rectangle { radius: root.r(2); color: Qt.alpha(root.cSubtext, 0.45) } }

                                delegate: Item {
                                    width: videoGridView.cellWidth
                                    height: videoGridView.cellHeight
                                    property bool isSelected: index === root.currentIndex

                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: 4; radius: root.r(12)
                                        color: parent.isSelected ? root.cAccent : (itemMouse.containsMouse ? Qt.alpha(root.cAccent, 0.14) : Qt.alpha(root.cBgBase, 0.24))
                                        border.width: 1; border.color: parent.isSelected ? root.cAccent : Qt.alpha(root.cBorder, 0.25)
                                        scale: itemMouse.pressed ? 0.98 : ((root.hoverFx && itemMouse.containsMouse && !parent.isSelected) ? 1.012 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(160); easing.type: Easing.OutBack } }

                                        // ROW
                                        RowLayout {
                                            visible: root.layoutMode === "row"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 10
                                            Rectangle {
                                                width: 102; height: 58; radius: root.r(8); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4; width: d1.implicitWidth + 8; height: 16; radius: root.r(6); color: Qt.alpha(root.cBgBase, 0.85); Text { id: d1; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cText } }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 4
                                                Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); font.bold: isSelected; color: isSelected ? root.onAccent : root.cText; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                                Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); color: isSelected ? Qt.alpha(root.onAccent, 0.82) : root.cSubtext; elide: Text.ElideRight }
                                            }
                                        }

                                        // GRID & DUAL 2-COL
                                        ColumnLayout {
                                            visible: root.layoutMode === "grid" || root.layoutMode === "dual"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 7
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(9); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 5; width: d2.implicitWidth + 8; height: 16; radius: root.r(6); color: Qt.alpha(root.cBgBase, 0.85); Text { id: d2; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cText } }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Rectangle {
                                                    width: 26; height: 26; radius: root.r(13); Layout.alignment: Qt.AlignTop
                                                    color: isSelected ? Qt.alpha(root.cBgBase, 0.22) : Qt.alpha(root.cAccent, 0.22)
                                                    Text { anchors.centerIn: parent; text: (modelData.channel && modelData.channel.length > 0) ? modelData.channel[0].toUpperCase() : "Y"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true; color: isSelected ? root.onAccent : root.cAccent }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true; color: isSelected ? root.onAccent : root.cText; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                                    Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); color: isSelected ? Qt.alpha(root.onAccent, 0.82) : root.cSubtext; elide: Text.ElideRight }
                                                }
                                            }
                                        }

                                        // SPLIT 2-IMG
                                        ColumnLayout {
                                            visible: root.layoutMode === "split"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 7
                                            RowLayout {
                                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(8); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                    Image { anchors.fill: parent; source: modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(8); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                    Image { anchors.fill: parent; source: modelData.thumbAlt || modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                                    Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4; width: d3.implicitWidth + 8; height: 16; radius: root.r(6); color: Qt.alpha(root.cBgBase, 0.85); Text { id: d3; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cText } }
                                                }
                                            }
                                            Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true; color: isSelected ? root.onAccent : root.cText; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                            Text { Layout.fillWidth: true; text: modelData.channel; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); color: isSelected ? Qt.alpha(root.onAccent, 0.82) : root.cSubtext; elide: Text.ElideRight }
                                        }

                                        // MAGAZINE 2-IMG
                                        RowLayout {
                                            visible: root.layoutMode === "magazine"
                                            anchors.fill: parent; anchors.margins: 10; spacing: 10
                                            Rectangle {
                                                width: 195; Layout.fillHeight: true; radius: root.r(9); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 5; width: d4.implicitWidth + 8; height: 16; radius: root.r(6); color: Qt.alpha(root.cBgBase, 0.85); Text { id: d4; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cText } }
                                            }
                                            Rectangle {
                                                width: 120; Layout.fillHeight: true; radius: root.r(9); color: Qt.alpha(root.cBgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbAlt || modelData.thumbnail; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: root.dur(180) } } }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13); font.bold: true; color: isSelected ? root.onAccent : root.cText; elide: Text.ElideRight; maximumLineCount: 3; wrapMode: Text.WordWrap }
                                                Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); color: isSelected ? Qt.alpha(root.onAccent, 0.85) : root.cAccent; elide: Text.ElideRight }
                                                Item { Layout.fillHeight: true }
                                            }
                                        }

                                        MouseArea {
                                            id: itemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.currentIndex = index
                                            onDoubleClicked: root.playInline(modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ПРАВЫЙ МИКРО-САЙДБАР: ВИДЕО ВМЕСТО ФОТО + КОНТРОЛЛЕРЫ ПОД ВИДЕО
                    Rectangle {
                        Layout.preferredWidth: root.showPreview ? 320 : 0
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 1
                        radius: root.r(15)
                        color: Qt.alpha(root.cBgCard, 0.32)
                        border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                        clip: true
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: Math.round(12 * root.densK); spacing: Math.round(8 * root.densK)

                            // 1. 16:9 ЭКРАН: ФОТО ИЛИ ВСТРОЕННОЕ ВИДЕО QML
                            Rectangle {
                                Layout.fillWidth: true
                                height: 168
                                radius: root.r(11)
                                color: Qt.alpha(root.cBgBase, 0.55)
                                border.width: 1
                                border.color: root.inlineHasMedia ? root.cAccent : Qt.alpha(root.cBorder, 0.35)
                                clip: true

                                // Обложка, пока встроенное видео не играет
                                Image {
                                    anchors.fill: parent
                                    visible: !root.inlineHasMedia
                                    source: root.selectedVideo ? root.selectedVideo.thumbnail : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    opacity: status === Image.Ready ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: root.dur(200) } }
                                }

                                // Встроенный видеоплеер Quickshell
                                VideoOutput {
                                    id: inlineVideoOut
                                    anchors.fill: parent
                                    fillMode: VideoOutput.PreserveAspectCrop
                                    visible: root.inlineHasMedia
                                }

                                // Индикатор загрузки потока
                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.isResolvingStream
                                    color: Qt.alpha(root.cBgBase, 0.65)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰦖 Loading stream..."
                                        font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true; color: root.cAccent
                                    }
                                }

                                // Клик по видео ставит на паузу / играет
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.inlineHasMedia) {
                                            if (inlinePlayer.playbackState === MediaPlayer.PlayingState) inlinePlayer.pause()
                                            else inlinePlayer.play()
                                        } else if (root.selectedVideo) {
                                            root.playInline(root.selectedVideo)
                                        }
                                    }
                                }
                            }

                            // 2. МИКРО-КОНТРОЛЛЕРЫ ПОД ВИДЕО (работают и для QML-плеера, и для внешнего mpv)
                            Rectangle {
                                id: playerCtrlCard
                                visible: root.inlineHasMedia || root.mpvState.running
                                Layout.fillWidth: true
                                height: ctrlCol.implicitHeight + 14
                                radius: root.r(11)
                                color: Qt.alpha(root.cBgBase, 0.48)
                                border.width: 1
                                border.color: Qt.alpha(root.cAccent, 0.40)
                                readonly property bool useMpv: !root.inlineHasMedia && root.mpvState.running

                                ColumnLayout {
                                    id: ctrlCol
                                    anchors.fill: parent; anchors.margins: 7; spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: playerCtrlCard.useMpv ? (root.mpvState.hasVideo ? "󰐊 MPV" : "󰋋 MPV BG") : "󰐊 QML PLAYER"
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cAccent
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: playerCtrlCard.useMpv
                                                  ? ((root.mpvState.posStr || "0:00") + " / " + (root.mpvState.durStr || "0:00"))
                                                  : (root.fmtMs(inlinePlayer.position) + " / " + root.fmtMs(inlinePlayer.duration))
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); color: root.cSubtext
                                        }
                                    }

                                    // Кликабельный прогресс-бар
                                    Rectangle {
                                        Layout.fillWidth: true; height: 5; radius: root.r(2.5); color: Qt.alpha(root.cBorder, 0.4)
                                        Rectangle {
                                            height: 5; radius: root.r(2.5); color: root.cAccent
                                            width: {
                                                if (playerCtrlCard.useMpv) {
                                                    return (root.mpvState.dur > 0) ? parent.width * Math.min(1.0, root.mpvState.pos / root.mpvState.dur) : 0
                                                }
                                                return (inlinePlayer.duration > 0) ? parent.width * Math.min(1.0, inlinePlayer.position / inlinePlayer.duration) : 0
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                var ratio = Math.max(0, Math.min(1, mouse.x / width))
                                                if (playerCtrlCard.useMpv && root.mpvState.dur > 0) {
                                                    root.sendMpv("seek-abs", ratio * root.mpvState.dur)
                                                } else if (inlinePlayer.duration > 0) {
                                                    inlinePlayer.position = Math.floor(ratio * inlinePlayer.duration)
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 4
                                        // -10s
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: root.r(6); color: Qt.alpha(root.cBgCard, 0.55)
                                            Text { anchors.centerIn: parent; text: "󰒮"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: playerCtrlCard.useMpv ? root.sendMpv("seek", "-10") : (inlinePlayer.position = Math.max(0, inlinePlayer.position - 10000))
                                            }
                                        }
                                        // Play/Pause
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: root.r(6); color: root.cAccent
                                            Text {
                                                anchors.centerIn: parent
                                                text: playerCtrlCard.useMpv
                                                      ? (root.mpvState.paused ? "󰐊" : "󰏤")
                                                      : (inlinePlayer.playbackState === MediaPlayer.PlayingState ? "󰏤" : "󰐊")
                                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cBgBase
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (playerCtrlCard.useMpv) root.sendMpv("toggle-pause", "")
                                                    else if (inlinePlayer.playbackState === MediaPlayer.PlayingState) inlinePlayer.pause()
                                                    else inlinePlayer.play()
                                                }
                                            }
                                        }
                                        // +10s
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: root.r(6); color: Qt.alpha(root.cBgCard, 0.55)
                                            Text { anchors.centerIn: parent; text: "󰒭"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: playerCtrlCard.useMpv ? root.sendMpv("seek", "10") : (inlinePlayer.position = Math.min(inlinePlayer.duration, inlinePlayer.position + 10000))
                                            }
                                        }
                                        // Speed cycle 1x / 1.5x / 2x
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: root.r(6); color: Qt.alpha(root.cBgCard, 0.55)
                                            Text {
                                                anchors.centerIn: parent
                                                text: (playerCtrlCard.useMpv ? root.mpvState.speed : inlinePlayer.playbackRate).toFixed(1) + "x"
                                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); font.bold: true; color: root.cAccent
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (playerCtrlCard.useMpv) {
                                                        var nextS = root.mpvState.speed < 1.4 ? "1.5" : (root.mpvState.speed < 1.9 ? "2.0" : "1.0")
                                                        root.sendMpv("speed", nextS)
                                                    } else {
                                                        inlinePlayer.playbackRate = inlinePlayer.playbackRate < 1.4 ? 1.5 : (inlinePlayer.playbackRate < 1.9 ? 2.0 : 1.0)
                                                    }
                                                }
                                            }
                                        }
                                        // Stop
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: root.r(6); color: Qt.alpha("#f38ba8", 0.22); border.width: 1; border.color: "#f38ba8"
                                            Text { anchors.centerIn: parent; text: "󰓛"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: "#f38ba8" }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    inlinePlayer.stop()
                                                    if (root.mpvState.running) root.sendMpv("quit", "")
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.selectedVideo !== null || root.inlineHasMedia
                                Layout.fillWidth: true
                                text: root.inlineHasMedia ? root.inlineTitle : (root.selectedVideo ? root.selectedVideo.title : "")
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); font.bold: true; color: root.cText; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                            }
                            Text {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; text: root.selectedVideo ? root.selectedVideo.channel : ""
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cAccent; elide: Text.ElideRight
                            }

                            Text {
                                visible: root.errorText !== ""
                                Layout.fillWidth: true; text: "󰅙 " + root.errorText
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); color: "#f38ba8"; wrapMode: Text.WordWrap
                            }

                            Item { Layout.fillHeight: true }

                            // ГЛАВНАЯ КНОПКА: СМОТРЕТЬ ВНУТРИ QUICKSHELL
                            Rectangle {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; height: 36; radius: root.r(11); color: root.cAccent
                                Text { anchors.centerIn: parent; text: "󰐊  WATCH HERE"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); font.bold: true; color: root.cBgBase }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.playInline(root.selectedVideo) }
                            }

                            // ОТДЕЛЬНЫЕ КНОПКИ ВНЕШНЕГО MPV
                            RowLayout {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: root.r(10)
                                    color: mpvMouse.containsMouse ? Qt.alpha(root.cAccent, 0.18) : Qt.alpha(root.cBgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰐊 MPV"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                    MouseArea { id: mpvMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "normal") }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: root.r(10)
                                    color: pipMouse.containsMouse ? Qt.alpha(root.cAccent, 0.18) : Qt.alpha(root.cBgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰖲 PiP"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                    MouseArea { id: pipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "pip") }
                                }
                            }

                            RowLayout {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: root.r(10)
                                    color: audMouse.containsMouse ? Qt.alpha(root.cAccent, 0.18) : Qt.alpha(root.cBgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰋋 Audio"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                    MouseArea { id: audMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "audio") }
                                }
                                Rectangle {
                                    visible: root.selectedVideo && !root.selectedVideo.isLocal
                                    Layout.fillWidth: true; height: 32; radius: root.r(10)
                                    color: dlMouse.containsMouse ? Qt.alpha(root.cAccent, 0.18) : Qt.alpha(root.cBgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(root.cAccent, 0.35)
                                    Text { anchors.centerIn: parent; text: root.isDownloading ? "󰦖 ..." : "󰇚 MP4"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true; color: root.cAccent }
                                    MouseArea { id: dlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.downloadVideo(root.selectedVideo) }
                                }
                            }
                        }
                    }
                }
            }

            // МОДАЛЬНОЕ МЕНЮ КЕЙБИНДОВ
            Rectangle {
                anchors.fill: parent; visible: root.keybindsOpen; radius: root.r(22); color: Qt.alpha(root.cBgBase, 0.72)
                MouseArea { anchors.fill: parent; onClicked: { root.capturingAction = ""; root.keybindsOpen = false } }

                Rectangle {
                    anchors.centerIn: parent; width: 420; height: 440; radius: root.r(18)
                    color: Qt.alpha(root.cBgCard, 0.85); border.width: 1; border.color: Qt.alpha(root.cAccent, 0.38)
                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰌌  KEYBINDS"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13); font.bold: true; color: root.cText }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                height: 26; width: rstTxt.implicitWidth + 14; radius: root.r(8); color: Qt.alpha(root.cBgBase, 0.55); border.width: 1; border.color: Qt.alpha(root.cBorder, 0.38)
                                Text { id: rstTxt; anchors.centerIn: parent; text: "Reset"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); color: root.cSubtext }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveKeybinds(Object.assign({}, root.defaultKeybinds)) }
                            }
                            Rectangle {
                                width: 26; height: 26; radius: root.r(8); color: Qt.alpha("#f38ba8", 0.2)
                                Text { anchors.centerIn: parent; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: "#f38ba8" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.capturingAction = ""; root.keybindsOpen = false } }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6; clip: true
                            model: [
                                { key: "play",          label: "Watch Inline (Sidebar)" },
                                { key: "pip",           label: "External MPV (PiP)" },
                                { key: "audio",         label: "External MPV (Audio)" },
                                { key: "download",      label: "Download MP4" },
                                { key: "browser",       label: "Open in Browser" },
                                { key: "search",        label: "Focus Search" },
                                { key: "pin",           label: "Pin Overlay" },
                                { key: "toggleSidebar", label: "Toggle Left Panel" },
                                { key: "togglePreview", label: "Toggle Preview Panel" }
                            ]
                            delegate: Rectangle {
                                width: ListView.view.width; height: 34; radius: root.r(10)
                                property bool isCap: root.capturingAction === modelData.key
                                color: isCap ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cBgBase, 0.45)
                                border.width: 1; border.color: isCap ? root.cAccent : Qt.alpha(root.cBorder, 0.35)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    Text { Layout.fillWidth: true; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                    Rectangle {
                                        height: 22; width: kbVal.implicitWidth + 14; radius: root.r(6); color: isCap ? root.cAccent : Qt.alpha(root.cBgCard, 0.7)
                                        Text { id: kbVal; anchors.centerIn: parent; text: isCap ? "Press key..." : (root.keybinds[modelData.key] || ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10); font.bold: true; color: isCap ? root.onAccent : root.cAccent }
                                    }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.capturingAction = modelData.key }
                            }
                        }
                    }
                }
            }
        }
    }
}
