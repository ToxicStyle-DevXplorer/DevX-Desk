import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

PanelWindow {
    id: ovWindow

    property bool instantHide: false
    visible: (SystemState.overviewOpen || container.opacity > 0.01) && !instantHide
    color: "transparent"

    WlrLayershell.namespace: "devx-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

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
    property bool animHover: true
    property bool perfMode: false

    property real nowMs: Date.now()
    property bool animShown: false

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"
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
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.90, openY: 0 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  openScale: 0.70, openY: 0 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }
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
        if (sty.id === "system" || !sty.dark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"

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
    function iconRadius(sz) {
        if (iconKind === "circle") return sz / 2
        if (iconKind === "squircle") return Math.round(sz * 0.28)
        if (iconKind === "square") return Math.max(3, Math.round(sz * 0.14))
        return 0
    }

    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) ovWindow[k] = d[k]
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ HYPRLAND И ОКОН (O(1) ПРЕДВЫЧИСЛЕННЫЕ ТАБЛИЦЫ)  =====
    // =====================================================================
    property var clientsList: []
    property var monitorsMap: ({})
    property var wsWallMap: ({})
    property string defaultWall: ""
    property int thumbRevision: 0

    property string searchQuery: ""
    property int selectedWindowIdx: 0
    property string draggedAddress: ""
    property int hoveredWsId: -1
    property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    property var filteredClients: []
    property var clientsByWs: ({})
    property var indexByAddr: ({})
    property var waylandByAddr: ({})

    function rebuildWaylandIndex() {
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

    function rebuildFilteredState() {
        const q = searchQuery.trim().toLowerCase()
        const list = []
        const byWs = { 1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: [], 8: [], 9: [] }
        const idxMap = {}

        for (let i = 0; i < clientsList.length; i++) {
            const c = clientsList[i]
            if (!c) continue
            if (q !== "" && c._searchText.indexOf(q) === -1) continue
            const idx = list.length
            list.push(c)
            idxMap[c._addrClean] = idx
            if (byWs[c._wsId]) byWs[c._wsId].push(c)
        }

        filteredClients = list
        clientsByWs = byWs
        indexByAddr = idxMap
        if (selectedWindowIdx >= list.length) {
            selectedWindowIdx = Math.max(0, list.length - 1)
        }
    }

    onSearchQueryChanged: rebuildFilteredState()

    function initOverview() {
        instantHide = false
        nowMs = Date.now()
        searchQuery = ""
        selectedWindowIdx = 0
        draggedAddress = ""
        hoveredWsId = -1
        uiCfgFile.reload()
        wsWallFile.reload()
        rebuildWaylandIndex()
        refreshHyprState()
        Qt.callLater(() => {
            animShown = true
            searchInput.forceActiveFocus()
        })
    }

    Component.onCompleted: {
        if (SystemState.overviewOpen) initOverview()
        else uiCfgFile.reload()
    }

    Connections {
        target: SystemState
        function onOverviewOpenChanged() {
            if (SystemState.overviewOpen) {
                ovWindow.initOverview()
            } else {
                ovWindow.animShown = false
                ovWindow.draggedAddress = ""
                ovWindow.hoveredWsId = -1
            }
        }
    }

    function luaStr(val) {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'"
    }

    function hyprWorkspace(wsArg) {
        const arg = luaStr(wsArg)
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local w = d.workspace; " +
            "if type(w) == 'function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + arg + ")) " +
            "elseif type(w) == 'table' then local fn = w.focus or w['goto'] or w.switch or w.open or w.set; if fn then hl.dispatch(fn(" + arg + ")) end " +
            "elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + arg + ")) end " +
            "end"
        )
    }

    function hyprFocusWindow(addr, fallbackWs) {
        const arg = luaStr(addr)
        const ws = (fallbackWs && fallbackWs > 0) ? luaStr(fallbackWs) : ""
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.focus then hl.dispatch(win.focus(" + arg + ")) " +
            "elseif d.focuswindow then hl.dispatch(d.focuswindow(" + arg + ")) " +
            (ws !== "" ? "elseif type(d.workspace) == 'function' or (getmetatable(d.workspace) and getmetatable(d.workspace).__call) then hl.dispatch(d.workspace(" + ws + ")) " : "") +
            "end end"
        )
    }

    function hyprCloseWindow(addr) {
        const arg = luaStr(addr)
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.close then hl.dispatch(win.close(" + arg + ")) " +
            "elseif d.closewindow then hl.dispatch(d.closewindow(" + arg + ")) end " +
            "end"
        )
    }

    function closeOverview() {
        SystemState.overviewOpen = false
    }

    function refreshHyprState() {
        if (!hyprQueryProc.running) hyprQueryProc.running = true
    }

    function focusClient(client) {
        if (!client) return
        const rawAddr = String(client.address || "")
        const targetWs = client._wsId || -1
        const waylandWin = waylandByAddr[client._addrClean] || null

        ovWindow.instantHide = true
        closeOverview()

        Qt.callLater(() => {
            if (rawAddr !== "") {
                const addr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr)
                ovWindow.hyprFocusWindow("address:" + addr, targetWs)
            } else if (targetWs > 0) {
                ovWindow.hyprWorkspace(targetWs)
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate()
            }
        })
    }

    function closeWindow(rawAddr) {
        if (!rawAddr) return
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr))
        hyprCloseWindow("address:" + addr)
        refreshDelayTimer.restart()
    }

    function forceKillWindow(pid, rawAddr) {
        if (pid && pid > 0) {
            Quickshell.execDetached(["kill", "-9", String(pid)])
            refreshDelayTimer.restart()
        } else if (rawAddr) {
            closeWindow(rawAddr)
        }
    }

    function switchWorkspace(wsId) {
        if (wsId < 1) return
        ovWindow.instantHide = true
        closeOverview()
        Qt.callLater(() => ovWindow.hyprWorkspace(wsId))
    }

    function moveWindowToWorkspace(rawAddr, wsId) {
        if (!rawAddr || wsId < 1) return
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr))
        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr])
        refreshDelayTimer.restart()
    }

    function isVideoPath(p) {
        return /\.(mp4|mkv|webm|mov|avi|gif)$/i.test(p || "")
    }

    function videoThumbPath(p) {
        let base = (p || "").split("/").pop().replace(/[^a-zA-Z0-9._-]/g, "_")
        return Quickshell.env("HOME") + "/.cache/devx-wall-thumbs/" + base + ".jpg"
    }

    function extractMissingVideoThumbs() {
        let paths = []
        if (isVideoPath(defaultWall)) paths.push(defaultWall)
        for (let k in wsWallMap) {
            let v = wsWallMap[k]
            if (isVideoPath(v) && paths.indexOf(v) === -1) paths.push(v)
        }
        if (paths.length === 0) return

        let thumbDir = Quickshell.env("HOME") + "/.cache/devx-wall-thumbs"
        let cmds = ["mkdir -p '" + thumbDir.replace(/'/g, "'\\''") + "'"]
        for (let vp of paths) {
            let tp = videoThumbPath(vp)
            let escV = vp.replace(/'/g, "'\\''")
            let escT = tp.replace(/'/g, "'\\''")
            cmds.push("[ -s '" + escT + "' ] || ffmpeg -loglevel error -y -ss 00:00:00.1 -i '" + escV + "' -frames:v 1 -q:v 4 '" + escT + "'")
        }
        thumbExtractProc.command = ["sh", "-c", cmds.join(" && ")]
        if (!thumbExtractProc.running) thumbExtractProc.running = true
    }

    function wallForWorkspace(wsId) {
        let rev = thumbRevision
        let p = wsWallMap[String(wsId)] || defaultWall || ""
        if (isVideoPath(p)) p = videoThumbPath(p)
        if (!p) p = Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
        return p.startsWith("file://") ? p : ("file://" + p)
    }

    function modelToArray(m) {
        if (!m) return []
        if (m.values !== undefined) return m.values
        let arr = []
        if (typeof m.count === "number" && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) arr.push(m.get(i))
        }
        return arr
    }

    function computeGlyph(clsLower) {
        if (clsLower.indexOf("kitty") !== -1 || clsLower.indexOf("alacritty") !== -1 || clsLower.indexOf("foot") !== -1 || clsLower.indexOf("wezterm") !== -1) return "\uf120"
        if (clsLower.indexOf("firefox") !== -1 || clsLower.indexOf("zen") !== -1 || clsLower.indexOf("chrom") !== -1 || clsLower.indexOf("brave") !== -1) return "\uf0ac"
        if (clsLower.indexOf("code") !== -1 || clsLower.indexOf("cursor") !== -1 || clsLower.indexOf("nvim") !== -1 || clsLower.indexOf("zed") !== -1) return "\uf121"
        if (clsLower.indexOf("telegram") !== -1 || clsLower.indexOf("discord") !== -1) return "\uf2c6"
        if (clsLower.indexOf("spotify") !== -1 || clsLower.indexOf("mpv") !== -1 || clsLower.indexOf("vlc") !== -1) return "\uf001"
        if (clsLower.indexOf("thunar") !== -1 || clsLower.indexOf("nautilus") !== -1 || clsLower.indexOf("dolphin") !== -1) return "\uf07b"
        if (clsLower.indexOf("obsidian") !== -1) return "\uf249"
        return "\uf2d0"
    }

    function computeAccent(clsLower) {
        if (clsLower.indexOf("kitty") !== -1 || clsLower.indexOf("alacritty") !== -1 || clsLower.indexOf("foot") !== -1 || clsLower.indexOf("wezterm") !== -1) return "#22c55e"
        if (clsLower.indexOf("firefox") !== -1 || clsLower.indexOf("zen") !== -1 || clsLower.indexOf("chrom") !== -1 || clsLower.indexOf("brave") !== -1) return "#38bdf8"
        if (clsLower.indexOf("code") !== -1 || clsLower.indexOf("cursor") !== -1 || clsLower.indexOf("nvim") !== -1 || clsLower.indexOf("zed") !== -1) return "#60a5fa"
        if (clsLower.indexOf("telegram") !== -1 || clsLower.indexOf("discord") !== -1) return "#818cf8"
        if (clsLower.indexOf("spotify") !== -1 || clsLower.indexOf("mpv") !== -1 || clsLower.indexOf("vlc") !== -1) return "#f472b6"
        return ""
    }

    // =====================================================================
    // ===  ПРОЦЕССЫ И ФАЙЛЫ  ==============================================
    // =====================================================================
    FileView {
        id: uiCfgFile
        path: ovWindow.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                ovWindow.applyUiCfg(JSON.parse(text().trim() || "{}"))
            } catch (e) {}
        }
    }

    FileView {
        id: wsWallFile
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        watchChanges: true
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
        id: refreshDelayTimer
        interval: 120
        onTriggered: ovWindow.refreshHyprState()
    }

    Process {
        id: thumbExtractProc
        onExited: ovWindow.thumbRevision++
    }

    Process {
        id: hyprQueryProc
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl -j clients; printf ',\"monitors\":'; hyprctl -j monitors; printf ',\"active\":'; hyprctl -j activeworkspace; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim() || "{}")
                    const mMap = {}
                    for (let m of (data.monitors || [])) {
                        mMap[m.id] = {
                            x: m.x || 0,
                            y: m.y || 0,
                            w: Math.max(1, m.width || 1920),
                            h: Math.max(1, m.height || 1080)
                        }
                    }
                    ovWindow.monitorsMap = mMap

                    const normalized = []
                    for (let c of (data.clients || [])) {
                        if (!c || !c.mapped || c.hidden || !c.workspace || c.workspace.id <= 0) continue
                        const clsLower = (c.class || "").toLowerCase()
                        const titleLower = (c.title || "").toLowerCase()
                        const wsId = c.workspace.id
                        c._wsId = wsId
                        c._addrClean = String(c.address || "").replace(/^0x/i, "").toLowerCase()
                        c._glyph = ovWindow.computeGlyph(clsLower)
                        c._accent = ovWindow.computeAccent(clsLower)
                        c._searchText = titleLower + "\n" + clsLower + "\nws " + wsId
                        normalized.push(c)
                    }
                    normalized.sort((a, b) => (a._wsId - b._wsId) || (a.focusHistoryID - b.focusHistoryID))

                    ovWindow.clientsList = normalized
                    if (data.active && data.active.id) {
                        ovWindow.activeWsId = data.active.id
                    }
                    ovWindow.rebuildFilteredState()
                } catch (e) {
                    console.warn("Overview hyprctl parse failed:", e)
                }
            }
        }
    }

    // =====================================================================
    // ===  ФОНОВЫЙ ЗАТЕМНИТЕЛЬ И ГЛАВНОЕ ОКНО В СТИЛЕ SETTINGS  ===========
    // =====================================================================
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ovWindow.cBg, ovWindow.solid ? 0.85 : (ovWindow.isDark ? 0.68 : 0.42))
        opacity: ovWindow.animShown ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(200) : 0; easing.type: ovWindow.easeStd } }

        MouseArea {
            anchors.fill: parent
            onClicked: ovWindow.closeOverview()
        }
    }

    FocusScope {
        id: containerBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 56, Math.round(1280 * ovWindow.winScale))
        height: Math.min(parent.height - 72, Math.round(780 * ovWindow.winScale))
        focus: true

        Keys.onReturnPressed: {
            if (ovWindow.filteredClients.length > 0) {
                ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx])
            }
        }
        Keys.onEnterPressed: {
            if (ovWindow.filteredClients.length > 0) {
                ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx])
            }
        }
        Keys.onEscapePressed: ovWindow.closeOverview()

        Rectangle {
            id: container
            anchors.fill: parent
            radius: ovWindow.r(32)
            color: Qt.alpha(ovWindow.cBg, ovWindow.panelAlpha)
            border.width: 1
            border.color: ovWindow.glass(ovWindow.cText, 0.08)
            clip: true

            opacity: ovWindow.animShown ? 1.0 : 0.0
            scale: (ovWindow.animShown || !ovWindow.animWindow) ? 1.0 : ovWindow.mot.openScale
            transform: Translate {
                y: (ovWindow.animShown || !ovWindow.animWindow) ? 0 : ovWindow.mot.openY
                Behavior on y { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(380) : 0; easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(220) : 0; easing.type: ovWindow.easeStd } }
            Behavior on scale { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(340) : 0; easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                // =========================================================
                // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + ПОИСК + БЫСТРЫЕ ДЕЙСТВИЯ
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 2
                    spacing: 14

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Overview"
                            color: ovWindow.cText
                            font.family: ovWindow.fontUi
                            font.pixelSize: ovWindow.fs(ovWindow.sty.title)
                            font.bold: true
                        }
                        Text {
                            text: ovWindow.filteredClients.length + (ovWindow.filteredClients.length === 1 ? " window" : " windows") + " · WS 0" + ovWindow.activeWsId + " · " + ovWindow.sty.name
                            color: ovWindow.cTextDim
                            font.family: ovWindow.fontUi
                            font.pixelSize: ovWindow.fs(12)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(42 * ovWindow.densK)
                        radius: ovWindow.r(21)
                        color: ovWindow.glass(ovWindow.cSurface, 0.72)
                        border.width: searchInput.activeFocus ? 1.5 : ovWindow.cardBorderW
                        border.color: searchInput.activeFocus ? ovWindow.accent : ovWindow.glass(ovWindow.cText, 0.08)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 14
                            spacing: 10

                            Text {
                                text: "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: ovWindow.fs(13)
                                color: searchInput.activeFocus ? ovWindow.accent : ovWindow.cTextDim
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: ovWindow.searchQuery
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(13)
                                color: ovWindow.cText
                                clip: true
                                selectByMouse: true
                                onTextChanged: ovWindow.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows by title, app or workspace (1–9)..."
                                    font.family: ovWindow.fontUi
                                    font.pixelSize: ovWindow.fs(13)
                                    color: ovWindow.cTextDim
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (ovWindow.searchQuery !== "") ovWindow.searchQuery = ""
                                    else ovWindow.closeOverview()
                                }
                                Keys.onReturnPressed: (event) => {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx])
                                    }
                                    event.accepted = true
                                }
                                Keys.onEnterPressed: (event) => {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx])
                                    }
                                    event.accepted = true
                                }
                                Keys.onDownPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                    }
                                }
                                Keys.onRightPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onLeftPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                    }
                                }
                                Keys.onPressed: (event) => {
                                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_0)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W) {
                                        if (ovWindow.filteredClients.length > 0) {
                                            ovWindow.closeWindow(ovWindow.filteredClients[ovWindow.selectedWindowIdx].address)
                                        }
                                        event.accepted = true
                                    }
                                }
                            }

                            Rectangle {
                                visible: ovWindow.searchQuery !== ""
                                width: 22; height: 22; radius: 11
                                color: clrM.containsMouse ? ovWindow.glass(ovWindow.cText, 0.14) : ovWindow.glass(ovWindow.cText, 0.06)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: ovWindow.cTextDim
                                }
                                MouseArea {
                                    id: clrM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.searchQuery = ""
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: stBtnRow.implicitWidth + 24
                        radius: ovWindow.r(18)
                        color: stBtnM.containsMouse ? ovWindow.glass(ovWindow.accent, 0.22) : ovWindow.glass(ovWindow.cSurface, 0.7)
                        scale: stBtnM.pressed ? 0.95 : ((stBtnM.containsMouse && ovWindow.hoverFx) ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(180); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                        Row {
                            id: stBtnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf1fc"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: ovWindow.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Style"
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(12)
                                font.bold: true
                                color: ovWindow.cText
                            }
                        }

                        MouseArea {
                            id: stBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ovWindow.instantHide = true
                                SystemState.openSettingsTab("appearance")
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: ovWindow.r(18)
                        color: closeMa.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.2) : ovWindow.glass(ovWindow.cSurface, 0.7)
                        scale: closeMa.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(160); easing.type: ovWindow.easeEmph } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: ovWindow.fs(13)
                            color: closeMa.containsMouse ? ovWindow.cDanger : ovWindow.cText
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.closeOverview()
                        }
                    }
                }

                // =========================================================
                // ОСНОВНАЯ ОБЛАСТЬ: СЕТКА ВОРКСПЕЙСОВ + ПАНЕЛЬ СПИСКА ОКОН
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 3
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            model: 9

                            delegate: Rectangle {
                                id: wsCard
                                readonly property int wsId: index + 1
                                readonly property bool isActiveWs: wsId === ovWindow.activeWsId
                                readonly property bool isDropTarget: ovWindow.hoveredWsId === wsId && ovWindow.draggedAddress !== ""
                                readonly property string bgWallSource: ovWindow.wallForWorkspace(wsId)
                                readonly property var wsClients: ovWindow.clientsByWs[wsId] || []
                                readonly property bool dimmedBySearch: ovWindow.searchQuery.trim() !== "" && wsClients.length === 0
                                property bool hasDraggingChild: false

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: ovWindow.r(24)
                                color: ovWindow.glass(ovWindow.cSurface, 0.58)
                                border.width: isDropTarget ? 2 : (isActiveWs ? 2 : ovWindow.cardBorderW)
                                border.color: isDropTarget ? ovWindow.cSuccess : (isActiveWs ? ovWindow.accent : ovWindow.glass(ovWindow.cText, 0.08))
                                opacity: dimmedBySearch ? 0.35 : 1.0
                                z: hasDraggingChild ? 100 : (isDropTarget ? 10 : 1)

                                onWidthChanged: wallMaskSource.scheduleUpdate()
                                onHeightChanged: wallMaskSource.scheduleUpdate()
                                onRadiusChanged: wallMaskSource.scheduleUpdate()

                                // Статическая маска (перерисовывается только при ресайзе, не каждый кадр!)
                                ShaderEffectSource {
                                    id: wallMaskSource
                                    hideSource: true
                                    live: false
                                    Component.onCompleted: scheduleUpdate()
                                    sourceItem: Rectangle {
                                        width: Math.max(1, wsCard.width - 2)
                                        height: Math.max(1, wsCard.height - 2)
                                        radius: Math.max(0, wsCard.radius - 1)
                                        color: "#ffffff"
                                    }
                                }

                                Image {
                                    id: wsBgImage
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: wsCard.bgWallSource
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize: Qt.size(384, 240)
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: wsBgImage
                                    source: wsBgImage
                                    maskEnabled: true
                                    maskSource: wallMaskSource
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                    visible: !ovWindow.perfMode && wsBgImage.status === Image.Ready
                                    opacity: ovWindow.isDark ? 0.52 : 0.38
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: Math.max(0, wsCard.radius - 1)
                                    color: ovWindow.isDark ? Qt.alpha(ovWindow.cBg, 0.28) : Qt.alpha(ovWindow.cBg, 0.22)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.switchWorkspace(wsCard.wsId)
                                }

                                DropArea {
                                    anchors.fill: parent
                                    onEntered: ovWindow.hoveredWsId = wsCard.wsId
                                    onExited: if (ovWindow.hoveredWsId === wsCard.wsId) ovWindow.hoveredWsId = -1
                                    onDropped: (drop) => {
                                        if (ovWindow.draggedAddress !== "") {
                                            ovWindow.moveWindowToWorkspace(ovWindow.draggedAddress, wsCard.wsId)
                                        }
                                        ovWindow.draggedAddress = ""
                                        ovWindow.hoveredWsId = -1
                                        drop.accept()
                                    }
                                }

                                RowLayout {
                                    id: wsCardHeader
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 10
                                    height: 24
                                    z: 5

                                    Rectangle {
                                        width: wsNumTxt.implicitWidth + 16
                                        height: 22
                                        radius: ovWindow.r(11)
                                        color: wsCard.isActiveWs ? ovWindow.accent : ovWindow.glass(ovWindow.cBg, 0.78)
                                        border.width: wsCard.isActiveWs ? 0 : ovWindow.cardBorderW
                                        border.color: ovWindow.glass(ovWindow.cText, 0.12)

                                        Text {
                                            id: wsNumTxt
                                            anchors.centerIn: parent
                                            text: "WS 0" + wsCard.wsId
                                            font.family: ovWindow.fontUi
                                            font.pixelSize: ovWindow.fs(10)
                                            font.bold: true
                                            color: wsCard.isActiveWs ? ovWindow.onAccent : ovWindow.cText
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: wsCard.wsClients.length > 0
                                        width: wsCntTxt.implicitWidth + 14
                                        height: 20
                                        radius: ovWindow.r(10)
                                        color: ovWindow.glass(ovWindow.cBg, 0.72)

                                        Text {
                                            id: wsCntTxt
                                            anchors.centerIn: parent
                                            text: wsCard.wsClients.length + (wsCard.wsClients.length === 1 ? " app" : " apps")
                                            font.family: ovWindow.fontUi
                                            font.pixelSize: ovWindow.fs(9)
                                            font.weight: Font.Medium
                                            color: ovWindow.cTextDim
                                        }
                                    }
                                }

                                Item {
                                    id: stageCanvas
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: wsCardHeader.bottom
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 10
                                    anchors.topMargin: 6
                                    z: wsCard.hasDraggingChild ? 20 : 2

                                    Text {
                                        anchors.centerIn: parent
                                        visible: wsCard.wsClients.length === 0
                                        text: "Empty"
                                        font.family: ovWindow.fontUi
                                        font.pixelSize: ovWindow.fs(11)
                                        font.weight: Font.Medium
                                        color: ovWindow.glass(ovWindow.cText, 0.28)
                                    }

                                    Repeater {
                                        model: wsCard.wsClients

                                        delegate: Item {
                                            id: winTile
                                            required property var modelData
                                            readonly property var mon: ovWindow.monitorsMap[modelData.monitor] || { x: 0, y: 0, w: 1920, h: 1080 }
                                            readonly property real relX: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[0] : 0) - mon.x) / mon.w))
                                            readonly property real relY: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[1] : 0) - mon.y) / mon.h))
                                            readonly property real relW: Math.max(0.18, Math.min(1.0 - relX, (modelData.size ? modelData.size[0] : 600) / mon.w))
                                            readonly property real relH: Math.max(0.22, Math.min(1.0 - relY, (modelData.size ? modelData.size[1] : 400) / mon.h))
                                            readonly property int homeX: Math.round(relX * stageCanvas.width) + 2
                                            readonly property int homeY: Math.round(relY * stageCanvas.height) + 2
                                            readonly property var waylandToplevel: ovWindow.waylandByAddr[modelData._addrClean] || null
                                            readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent
                                            readonly property bool isGlobalSelected: ovWindow.filteredClients.length > 0
                                                                                   && ovWindow.filteredClients[ovWindow.selectedWindowIdx]
                                                                                   && ovWindow.filteredClients[ovWindow.selectedWindowIdx]._addrClean === modelData._addrClean

                                            x: homeX
                                            y: homeY
                                            width: Math.max(46, Math.round(relW * stageCanvas.width) - 4)
                                            height: Math.max(34, Math.round(relH * stageCanvas.height) - 4)
                                            z: winDragMa.drag.active ? 50 : (isGlobalSelected || winDragMa.containsMouse ? 10 : 2)
                                            scale: winDragMa.drag.active ? 1.04 : ((winDragMa.containsMouse && ovWindow.hoverFx) ? 1.02 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: ovWindow.dur(150); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                                            Drag.active: winDragMa.drag.active
                                            Drag.hotSpot.x: width / 2
                                            Drag.hotSpot.y: height / 2

                                            Rectangle {
                                                id: tileFrame
                                                anchors.fill: parent
                                                radius: ovWindow.r(12)
                                                clip: true
                                                color: winTile.isGlobalSelected ? ovWindow.glass(ovWindow.accent, 0.22) : ovWindow.glass(ovWindow.cBg, 0.86)
                                                border.width: (winTile.isGlobalSelected || winDragMa.containsMouse) ? 1.5 : 1
                                                border.color: (winTile.isGlobalSelected || winDragMa.containsMouse) ? ovWindow.accent : ovWindow.glass(ovWindow.cText, 0.14)

                                                ScreencopyView {
                                                    id: liveWindowCapture
                                                    anchors.fill: parent
                                                    anchors.margins: 1
                                                    anchors.topMargin: 21
                                                    captureSource: winTile.waylandToplevel
                                                    live: SystemState.overviewOpen && !ovWindow.perfMode && (wsCard.isActiveWs || winDragMa.containsMouse)
                                                    paintCursor: false
                                                    constraintSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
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
                                                        text: modelData.title || modelData.class || ""
                                                        font.family: ovWindow.fontUi
                                                        font.pixelSize: ovWindow.fs(9)
                                                        color: ovWindow.cTextDim
                                                        wrapMode: Text.Wrap
                                                        elide: Text.ElideRight
                                                        visible: winTile.height >= 44
                                                    }
                                                }

                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    anchors.margins: 1
                                                    height: 20
                                                    radius: Math.max(0, tileFrame.radius - 2)
                                                    color: ovWindow.glass(ovWindow.cSurface, 0.92)

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 6
                                                        anchors.rightMargin: 22
                                                        spacing: 5

                                                        Rectangle {
                                                            width: 12; height: 12
                                                            radius: ovWindow.iconKind === "plain" ? 0 : ovWindow.iconRadius(12)
                                                            color: ovWindow.iconKind === "plain" ? "transparent" : winTile.itemAccent
                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: modelData._glyph
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: ovWindow.iconKind === "plain" ? 10 : 7
                                                                color: ovWindow.iconKind === "plain" ? winTile.itemAccent : "#ffffff"
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.title || modelData.class || "app"
                                                            font.family: ovWindow.fontUi
                                                            font.pixelSize: ovWindow.fs(9)
                                                            font.bold: true
                                                            color: ovWindow.cText
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: winDragMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                                drag.target: winTile
                                                drag.threshold: 12

                                                Connections {
                                                    target: winDragMa.drag
                                                    function onActiveChanged() {
                                                        wsCard.hasDraggingChild = winDragMa.drag.active
                                                    }
                                                }

                                                onEntered: {
                                                    const idx = ovWindow.indexByAddr[modelData._addrClean]
                                                    if (idx !== undefined) ovWindow.selectedWindowIdx = idx
                                                }
                                                onPressed: (mouse) => {
                                                    if (mouse.button === Qt.MiddleButton) {
                                                        ovWindow.closeWindow(modelData.address)
                                                        return
                                                    }
                                                    ovWindow.draggedAddress = modelData.address
                                                }
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.LeftButton) {
                                                        ovWindow.focusClient(modelData)
                                                    }
                                                }
                                                onReleased: {
                                                    if (winDragMa.drag.active) {
                                                        winTile.Drag.drop()
                                                        ovWindow.refreshHyprState()
                                                    }
                                                    wsCard.hasDraggingChild = false
                                                    winTile.x = Qt.binding(() => winTile.homeX)
                                                    winTile.y = Qt.binding(() => winTile.homeY)
                                                    ovWindow.draggedAddress = ""
                                                    ovWindow.hoveredWsId = -1
                                                }
                                            }

                                            Rectangle {
                                                id: tileCloseBtn
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 2.5
                                                width: 16
                                                height: 16
                                                radius: ovWindow.r(8)
                                                z: 25
                                                color: tileCloseMa.containsMouse ? ovWindow.cDanger : ovWindow.glass(ovWindow.cBg, 0.72)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "\uf00d"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 8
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
                                                            ovWindow.forceKillWindow(modelData.pid, modelData.address)
                                                        } else {
                                                            ovWindow.closeWindow(modelData.address)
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

                    // =====================================================
                    // ПРАВАЯ ПАНЕЛЬ: СПИСОК ОКОН (в стиле сайдбара Settings)
                    // =====================================================
                    Rectangle {
                        Layout.preferredWidth: Math.round(300 * ovWindow.densK)
                        Layout.fillHeight: true
                        radius: ovWindow.r(26)
                        color: ovWindow.glass(ovWindow.cSurface, 0.55)
                        border.width: ovWindow.cardBorderW
                        border.color: ovWindow.glass(ovWindow.cText, 0.06)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                Layout.rightMargin: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: "Active windows"
                                    color: ovWindow.cText
                                    font.family: ovWindow.fontUi
                                    font.pixelSize: ovWindow.fs(15)
                                    font.bold: true
                                }

                                Rectangle {
                                    height: 22
                                    width: cntBadge.implicitWidth + 14
                                    radius: ovWindow.r(11)
                                    color: ovWindow.glass(ovWindow.accent, 0.16)
                                    Text {
                                        id: cntBadge
                                        anchors.centerIn: parent
                                        text: ovWindow.filteredClients.length
                                        color: ovWindow.accent
                                        font.family: ovWindow.fontUi
                                        font.pixelSize: ovWindow.fs(11)
                                        font.bold: true
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: ovWindow.r(22)
                                color: ovWindow.glass(ovWindow.cBg, 0.55)
                                clip: true

                                ListView {
                                    id: windowListView
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    clip: true
                                    spacing: 3
                                    model: ovWindow.filteredClients
                                    currentIndex: ovWindow.selectedWindowIdx
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                                    }

                                    delegate: Rectangle {
                                        id: winRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === ovWindow.selectedWindowIdx
                                        readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent

                                        width: windowListView.width
                                        height: Math.round(54 * ovWindow.densK)
                                        radius: ovWindow.r(18)
                                        color: isSel
                                            ? (ovWindow.selKind === "fill" ? ovWindow.glass(ovWindow.accent, 0.28)
                                               : ((ovWindow.selKind === "indicator" || ovWindow.selKind === "outline") ? ovWindow.glass(ovWindow.cText, 0.07) : ovWindow.glass(ovWindow.accent, 0.16)))
                                            : (rowMa.containsMouse ? ovWindow.glass(ovWindow.cText, 0.05) : "transparent")
                                        border.width: (isSel && ovWindow.selKind === "outline") ? 1.5 : 0
                                        border.color: ovWindow.accent
                                        scale: (rowMa.pressed && ovWindow.hoverFx) ? 0.97 : 1.0

                                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(160); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                                        Rectangle {
                                            visible: ovWindow.selKind === "indicator"
                                            width: 3
                                            radius: 1.5
                                            height: winRow.isSel ? parent.height * 0.42 : 0
                                            anchors.left: parent.left
                                            anchors.leftMargin: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: ovWindow.accent
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 32
                                                Layout.preferredHeight: 32
                                                radius: ovWindow.iconRadius(32)
                                                color: ovWindow.iconKind === "plain" ? "transparent" : winRow.itemAccent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData._glyph
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: ovWindow.iconKind === "plain" ? 16 : 13
                                                    color: ovWindow.iconKind === "plain" ? (winRow.isSel ? ovWindow.accent : ovWindow.cTextDim) : "#ffffff"
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.title || modelData.class || "Window"
                                                    font.family: ovWindow.fontUi
                                                    font.pixelSize: ovWindow.fs(12)
                                                    font.bold: winRow.isSel
                                                    color: winRow.isSel ? (ovWindow.selKind === "fill" ? ovWindow.cText : ovWindow.accent) : ovWindow.cText
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    visible: ovWindow.density !== "compact"
                                                    text: (modelData.class || "app") + " · WS 0" + modelData._wsId
                                                    font.family: ovWindow.fontUi
                                                    font.pixelSize: ovWindow.fs(10)
                                                    color: ovWindow.cTextDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Rectangle {
                                                width: 24
                                                height: 24
                                                radius: ovWindow.r(12)
                                                color: closeWinMa.containsMouse ? Qt.alpha(ovWindow.cDanger, 0.2) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "\uf00d"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    color: closeWinMa.containsMouse ? ovWindow.cDanger : ovWindow.cTextDim
                                                }

                                                MouseArea {
                                                    id: closeWinMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: (mouse) => {
                                                        if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                            ovWindow.forceKillWindow(modelData.pid, modelData.address)
                                                        } else {
                                                            ovWindow.closeWindow(modelData.address)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: rowMa
                                            anchors.fill: parent
                                            anchors.rightMargin: 30
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: ovWindow.selectedWindowIdx = index
                                            onClicked: ovWindow.focusClient(modelData)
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
