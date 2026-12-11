import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

PanelWindow {
    id: root

    IpcHandler {
        target: "filemanager"
        function toggle(): void { root.toggle() }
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
    readonly property string tabKind: (!animTabs || perfMode || durMul <= 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)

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
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k]
        }
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.applyUiCfg(JSON.parse(text().trim() || "{}"))
            } catch (e) {}
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ И ЛОГИКА ФАЙЛОВОГО МЕНЕДЖЕРА  =======================
    // =====================================================================
    property bool open: false
    property string currentPath: Quickshell.env("HOME")
    property string parentPath: ""
    property bool showHidden: false
    property string sortBy: "name" // "name" | "size" | "mtime"
    property bool gridView: false
    property string searchQuery: ""

    property var allItems: []
    property var filteredItems: []
    property int selectedIndex: -1
    property var selectedItem: (selectedIndex >= 0 && selectedIndex < filteredItems.length) ? filteredItems[selectedIndex] : null

    property string previewText: ""
    property bool previewLoading: false

    // Внутренний буфер обмена файлами
    property string clipboardPath: ""
    property string clipboardMode: "" // "copy" | "cut"

    // Режим нижнего инлайн-инпута: "" | "mkdir" | "rename" | "trash"
    property string actionMode: ""
    property string statusError: ""

    // Анимация переключения каталогов и вида
    property real listReveal: 1.0
    property bool pendingReveal: false

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string scriptPath: homeDir + "/.config/quickshell/scripts/file_manager.py"

    readonly property var bookmarks: [
        { name: "Home",      icon: "\uf015", path: homeDir },
        { name: "DevX-Desk", icon: "\uf121", path: homeDir + "/Projects/DevX-Desk" },
        { name: ".config",   icon: "\uf013", path: homeDir + "/.config" },
        { name: "Downloads", icon: "\uf019", path: homeDir + "/Downloads" },
        { name: "Pictures",  icon: "\uf03e", path: homeDir + "/Pictures" },
        { name: "Documents", icon: "\uf15c", path: homeDir + "/Documents" },
        { name: "Tmp",       icon: "\uf07c", path: "/tmp" }
    ]

    readonly property var pathSegs: {
        let p = root.currentPath || ""
        let segs = []
        if (p === homeDir || p.startsWith(homeDir + "/")) {
            segs.push({ label: "~", path: homeDir })
            const rest = p.slice(homeDir.length).split("/").filter(s => s.length > 0)
            let acc = homeDir
            for (let i = 0; i < rest.length; i++) {
                acc += "/" + rest[i]
                segs.push({ label: rest[i], path: acc })
            }
        } else {
            segs.push({ label: "/", path: "/" })
            const rest = p.split("/").filter(s => s.length > 0)
            let acc = ""
            for (let i = 0; i < rest.length; i++) {
                acc += "/" + rest[i]
                segs.push({ label: rest[i], path: acc })
            }
        }
        return segs
    }

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.min((root.screen ? root.screen.width : 1920) * 0.82 * winScale, 1280)
    implicitHeight: Math.min((root.screen ? root.screen.height : 1200) * 0.82 * winScale, 820)
    WlrLayershell.namespace: "devx-filemanager"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Предзагрузка домашней папки в фоне для мгновенного первого открытия
    Component.onCompleted: loadDirectory(currentPath, false)

    function triggerReveal() {
        if (tabKind === "none") {
            listReveal = 1.0
        } else {
            listReveal = 0.0
            revealAnim.restart()
        }
    }

    function toggle() {
        open = !open
        if (open) {
            nowMs = Date.now()
            loadDirectory(currentPath, false)
            keyScope.forceActiveFocus()
        }
    }

    function loadDirectory(path, animate) {
        if (animate === undefined) animate = true
        statusError = ""
        actionMode = ""
        pendingReveal = animate && root.open
        listProc.targetPath = path
        listProc.running = false
        listProc.running = true
    }

    function applyFilter() {
        const q = searchQuery.trim().toLowerCase()
        if (q === "") {
            filteredItems = allItems
        } else {
            filteredItems = allItems.filter(item => item.name.toLowerCase().includes(q))
        }
        selectedIndex = filteredItems.length > 0 ? 0 : -1
        schedulePreview()
        if (pendingReveal) {
            pendingReveal = false
            triggerReveal()
        }
    }

    function schedulePreview() {
        previewTimer.stop()
        if (!selectedItem || (selectedItem.category !== "code" && selectedItem.category !== "text")) {
            previewLoading = false
            previewText = ""
            return
        }
        previewLoading = true
        previewTimer.restart()
    }

    function updatePreview() {
        previewTimer.stop()
        if (!selectedItem || (selectedItem.category !== "code" && selectedItem.category !== "text")) {
            previewLoading = false
            previewText = ""
            return
        }
        previewLoading = true
        previewProc.targetPath = selectedItem.path
        previewProc.running = false
        previewProc.running = true
    }

    function activateItem(item) {
        if (!item) return
        if (item.isDir) {
            searchQuery = ""
            loadDirectory(item.path, true)
        } else {
            Quickshell.execDetached(["xdg-open", item.path])
        }
    }

    function iconFor(item) {
        switch (item.category) {
            case "dir":     return "\uf07b"
            case "image":   return "\uf03e"
            case "video":   return "\uf03d"
            case "audio":   return "\uf001"
            case "archive": return "\uf1c6"
            case "code":    return "\uf121"
            case "pdf":     return "\uf1c1"
            case "text":    return "\uf15c"
            default:        return "\uf15b"
        }
    }

    function runShellOp(cmdArray) {
        opProc.command = cmdArray
        opProc.running = false
        opProc.running = true
    }

    function startAction(mode) {
        if ((mode === "rename" || mode === "trash") && !selectedItem) return
        actionMode = mode
        if (mode === "rename") {
            actionInput.text = selectedItem.name
            actionInput.forceActiveFocus()
            actionInput.selectAll()
        } else if (mode === "mkdir") {
            actionInput.text = ""
            actionInput.forceActiveFocus()
        } else if (mode === "trash") {
            keyScope.forceActiveFocus()
        }
    }

    function commitAction() {
        if (actionMode === "mkdir") {
            const name = actionInput.text.trim()
            if (name !== "") runShellOp(["mkdir", "-p", currentPath + "/" + name])
        } else if (actionMode === "rename" && selectedItem) {
            const name = actionInput.text.trim()
            if (name !== "" && name !== selectedItem.name) {
                runShellOp(["mv", selectedItem.path, currentPath + "/" + name])
            }
        } else if (actionMode === "trash" && selectedItem) {
            runShellOp(["python3", root.scriptPath, "--trash", selectedItem.path])
        }
        actionMode = ""
        keyScope.forceActiveFocus()
    }

    function pasteClipboard() {
        if (clipboardPath === "") return
        const baseName = clipboardPath.split("/").pop()
        const dest = currentPath + "/" + baseName
        if (clipboardMode === "copy") {
            runShellOp(["cp", "-r", clipboardPath, dest])
        } else if (clipboardMode === "cut") {
            runShellOp(["mv", clipboardPath, dest])
            clipboardPath = ""
            clipboardMode = ""
        }
    }

    Timer {
        id: previewTimer
        interval: 80
        repeat: false
        onTriggered: root.updatePreview()
    }

    NumberAnimation {
        id: revealAnim
        target: root
        property: "listReveal"
        from: 0.0
        to: 1.0
        duration: root.dur(210)
        easing.type: root.easeStd
    }

    // --- Процессы ---
    Process {
        id: listProc
        property string targetPath: root.currentPath
        command: {
            let cmd = ["python3", root.scriptPath, "--list", targetPath, "--sort", root.sortBy]
            if (root.showHidden) cmd.push("--hidden")
            return cmd
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(this.text)
                    if (res.error) {
                        root.statusError = res.error
                        root.pendingReveal = false
                        root.listReveal = 1.0
                        return
                    }
                    root.currentPath = res.path
                    root.parentPath = res.parent
                    root.allItems = res.items
                    root.applyFilter()
                } catch (e) {
                    root.statusError = "Parse error"
                    root.pendingReveal = false
                    root.listReveal = 1.0
                }
            }
        }
    }

    Process {
        id: previewProc
        property string targetPath: ""
        command: ["python3", root.scriptPath, "--preview", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.previewLoading = false
                try {
                    const res = JSON.parse(this.text)
                    root.previewText = res.ok ? res.content : (res.error || "")
                } catch (e) {
                    root.previewText = ""
                }
            }
        }
    }

    Process {
        id: opProc
        onExited: (exitCode) => {
            if (exitCode !== 0) root.statusError = "Operation failed (" + exitCode + ")"
            root.loadDirectory(root.currentPath, false)
        }
    }

    // =====================================================================
    // ===  ИНТЕРФЕЙС  =====================================================
    // =====================================================================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.actionMode !== "") { root.actionMode = ""; event.accepted = true; return }
                if (root.searchQuery !== "") { root.searchQuery = ""; root.applyFilter(); event.accepted = true; return }
                root.open = false
                event.accepted = true
            } else if (event.key === Qt.Key_Slash) {
                searchInput.forceActiveFocus()
                event.accepted = true
            } else if (event.key === Qt.Key_Backspace && root.parentPath !== "") {
                root.loadDirectory(root.parentPath, true)
                event.accepted = true
            } else if (event.key === Qt.Key_H && (event.modifiers & Qt.ControlModifier)) {
                root.showHidden = !root.showHidden
                root.loadDirectory(root.currentPath, false)
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.actionMode === "trash") root.commitAction()
                else root.activateItem(root.selectedItem)
                event.accepted = true
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                if (root.selectedIndex < root.filteredItems.length - 1) {
                    root.selectedIndex++
                    root.schedulePreview()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                if (root.selectedIndex > 0) {
                    root.selectedIndex--
                    root.schedulePreview()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_F2) {
                root.startAction("rename")
                event.accepted = true
            } else if (event.key === Qt.Key_Delete) {
                root.startAction("trash")
                event.accepted = true
            } else if (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier) && root.selectedItem) {
                root.clipboardPath = root.selectedItem.path
                root.clipboardMode = "copy"
                event.accepted = true
            } else if (event.key === Qt.Key_X && (event.modifiers & Qt.ControlModifier) && root.selectedItem) {
                root.clipboardPath = root.selectedItem.path
                root.clipboardMode = "cut"
                event.accepted = true
            } else if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {
                root.pasteClipboard()
                event.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: root.r(28)
            color: Qt.alpha(root.cBg, root.panelAlpha)
            border.width: 1
            border.color: root.glass(root.cText, root.cardBorderW > 0 ? 0.11 : 0.07)
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: (!root.animWindow || root.open) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (!root.animWindow || root.open) ? 0 : root.mot.openY
                Behavior on y { NumberAnimation { duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(210); easing.type: root.easeStd } }
            Behavior on scale { NumberAnimation { duration: root.dur(320); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

            MouseArea {
                anchors.fill: parent
                onClicked: keyScope.forceActiveFocus()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(16 * root.densK)
                spacing: Math.round(12 * root.densK)

                // --- ВЕРХНЯЯ ПАНЕЛЬ ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Кнопка Назад / Вверх
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: upMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: upMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                        scale: upMouse.pressed ? 0.92 : ((root.hoverFx && upMouse.containsMouse && root.parentPath !== "") ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf062"
                            color: root.parentPath !== "" ? root.cText : root.cTextDim
                            opacity: root.parentPath !== "" ? 1.0 : 0.45
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: upMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: root.parentPath !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: if (root.parentPath !== "") root.loadDirectory(root.parentPath, true)
                        }
                    }

                    // Интерактивные хлебные крошки пути
                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.06)
                        clip: true

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            spacing: 2

                            Repeater {
                                model: root.pathSegs
                                delegate: Row {
                                    required property var modelData
                                    required property int index
                                    spacing: 2

                                    Text {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "›"
                                        color: root.cTextDim
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(13)
                                    }

                                    Rectangle {
                                        height: 26
                                        width: segText.implicitWidth + 16
                                        radius: root.r(13)
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: segMouse.containsMouse ? root.glass(root.accent, 0.18)
                                             : (modelData.path === root.currentPath ? root.glass(root.accent, 0.12) : "transparent")
                                        scale: segMouse.pressed ? 0.94 : ((root.hoverFx && segMouse.containsMouse) ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        Text {
                                            id: segText
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: (segMouse.containsMouse || modelData.path === root.currentPath) ? root.accent : root.cText
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(12)
                                            font.bold: modelData.path === root.currentPath
                                            Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                        }

                                        MouseArea {
                                            id: segMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.searchQuery = ""
                                                root.loadDirectory(modelData.path, true)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Поиск / фильтр
                    Rectangle {
                        Layout.preferredWidth: searchInput.activeFocus ? 245 : 195
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.72)
                        border.width: searchInput.activeFocus ? 1.5 : 1
                        border.color: searchInput.activeFocus ? root.accent : root.glass(root.cText, 0.08)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(210); easing.type: root.easeStd } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 7

                            Text {
                                text: "\uf002"
                                color: searchInput.activeFocus ? root.accent : root.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(12)
                            }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                                clip: true
                                text: root.searchQuery
                                onTextChanged: {
                                    root.searchQuery = text
                                    root.applyFilter()
                                }
                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Delete) {
                                        root.startAction("trash")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_F2) {
                                        root.startAction("rename")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Down) {
                                        if (root.selectedIndex < root.filteredItems.length - 1) {
                                            root.selectedIndex++
                                            root.schedulePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Up) {
                                        if (root.selectedIndex > 0) {
                                            root.selectedIndex--
                                            root.schedulePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (root.actionMode === "trash") root.commitAction()
                                        else root.activateItem(root.selectedItem)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Escape) {
                                        if (root.actionMode !== "") {
                                            root.actionMode = ""
                                        } else if (root.searchQuery !== "") {
                                            searchInput.text = ""
                                            root.searchQuery = ""
                                            root.applyFilter()
                                        }
                                        keyScope.forceActiveFocus()
                                        event.accepted = true
                                    }
                                }

                                Text {
                                    visible: searchInput.text === "" && !searchInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filter (/)"
                                    color: root.cTextDim
                                    opacity: 0.7
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                }
                            }
                        }
                    }

                    // Сортировка
                    Rectangle {
                        width: 72; height: 38; radius: root.r(19)
                        color: sortMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: sortMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                        scale: sortMouse.pressed ? 0.94 : ((root.hoverFx && sortMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.sortBy.toUpperCase()
                            color: sortMouse.containsMouse ? root.accent : root.cText
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            id: sortMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.sortBy = root.sortBy === "name" ? "mtime" : (root.sortBy === "mtime" ? "size" : "name")
                                root.loadDirectory(root.currentPath, false)
                            }
                        }
                    }

                    // Скрытые файлы
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65))
                        border.width: 1
                        border.color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06))
                        scale: hidMouse.pressed ? 0.92 : ((root.hoverFx && hidMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.showHidden ? "\uf06e" : "\uf070"
                            color: root.showHidden ? root.onAccent : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: hidMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showHidden = !root.showHidden
                                root.loadDirectory(root.currentPath, false)
                            }
                        }
                    }

                    // Grid / List
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: viewMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: viewMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                        scale: viewMouse.pressed ? 0.92 : ((root.hoverFx && viewMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.gridView ? "\uf03a" : "\uf009"
                            color: viewMouse.containsMouse ? root.accent : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: viewMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.gridView = !root.gridView
                                root.triggerReveal()
                            }
                        }
                    }

                    // Открыть в Yazi (Kitty)
                    Rectangle {
                        height: 38; width: yaziRow.implicitWidth + 24; radius: root.r(19)
                        color: yaziMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: yaziMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                        scale: yaziMouse.pressed ? 0.94 : ((root.hoverFx && yaziMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Row {
                            id: yaziRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf120"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12) }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Yazi"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                        }
                        MouseArea {
                            id: yaziMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["kitty", "-e", "yazi", root.currentPath])
                                root.open = false
                            }
                        }
                    }

                    // Открыть в Thunar
                    Rectangle {
                        height: 38; width: thunarRow.implicitWidth + 24; radius: root.r(19)
                        color: thunarMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: thunarMouse.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                        scale: thunarMouse.pressed ? 0.94 : ((root.hoverFx && thunarMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Row {
                            id: thunarRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf07c"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12) }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Thunar"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                        }
                        MouseArea {
                            id: thunarMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["thunar", root.currentPath])
                                root.open = false
                            }
                        }
                    }

                    // Кнопка закрытия окна
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: closeMouse.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: closeMouse.containsMouse ? root.cDanger : root.glass(root.cText, 0.06)
                        scale: closeMouse.pressed ? 0.92 : ((root.hoverFx && closeMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            color: closeMouse.containsMouse ? root.cDanger : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.open = false
                        }
                    }
                }

                // --- ОСНОВНАЯ ЗОНА (3 колонки) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Math.round(12 * root.densK)

                    // 1. Левая панель закладок
                    Rectangle {
                        Layout.preferredWidth: 200
                        Layout.fillHeight: true
                        radius: root.r(22)
                        color: root.glass(root.cSurface, 0.50)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.06)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            Text {
                                text: "PLACES"
                                color: root.cTextDim
                                font.family: root.fontUi
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                Layout.leftMargin: 10
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4
                            }

                            Repeater {
                                model: root.bookmarks
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: Math.round(36 * root.densK)
                                    radius: root.r(16)
                                    readonly property bool active: root.currentPath === modelData.path
                                    color: active ? (root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16))
                                                  : (bmMouse.containsMouse ? root.glass(root.cText, 0.06) : "transparent")
                                    border.width: (active && root.selKind === "outline") ? 1 : 0
                                    border.color: root.accent
                                    scale: bmMouse.pressed ? 0.96 : ((root.hoverFx && bmMouse.containsMouse && !active) ? 1.02 : 1.0)
                                    Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                    Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10
                                        Text {
                                            text: modelData.icon
                                            color: active ? (root.selKind === "fill" ? root.onAccent : root.accent) : root.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(13)
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            elide: Text.ElideRight
                                            color: active ? (root.selKind === "fill" ? root.onAccent : root.accent) : root.cText
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(12)
                                            font.bold: active
                                        }
                                    }
                                    MouseArea {
                                        id: bmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.searchQuery = ""
                                            root.loadDirectory(modelData.path, true)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Индикатор буфера (Copy/Cut)
                            Rectangle {
                                visible: root.clipboardPath !== ""
                                Layout.fillWidth: true
                                height: 52
                                radius: root.r(14)
                                color: root.glass(root.accent, 0.14)
                                border.width: 1
                                border.color: root.glass(root.accent, 0.45)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 2
                                    Text {
                                        text: root.clipboardMode === "cut" ? "CUT READY · Ctrl+V" : "COPY READY · Ctrl+V"
                                        color: root.accent
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(9)
                                        font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.clipboardPath.split("/").pop()
                                        elide: Text.ElideRight
                                        color: root.cText
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(11)
                                    }
                                }
                            }
                        }
                    }

                    // 2. Центр: Список / Сетка файлов (ленивый Loader)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.r(22)
                        color: root.glass(root.cSurface, 0.42)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.06)
                        clip: true

                        Item {
                            anchors.fill: parent
                            opacity: root.tabKind === "none" ? 1.0 : root.listReveal
                            scale: root.tabKind === "zoom" ? (0.95 + 0.05 * root.listReveal) : 1.0
                            transform: Translate {
                                x: root.tabKind === "slideX" ? (1.0 - root.listReveal) * 18 : 0
                                y: root.tabKind === "slideUp" ? (1.0 - root.listReveal) * 10 : 0
                            }

                            // Пустая папка
                            Column {
                                visible: root.filteredItems.length === 0
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "\uf115"
                                    color: root.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 34
                                    opacity: 0.55
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.searchQuery !== "" ? "No matches found" : "Folder is empty"
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(13)
                                }
                            }

                            Loader {
                                id: listLoader
                                anchors.fill: parent
                                anchors.margins: 8
                                active: !root.gridView && root.filteredItems.length > 0
                                sourceComponent: listViewComp
                            }

                            Loader {
                                id: gridLoader
                                anchors.fill: parent
                                anchors.margins: 10
                                active: root.gridView && root.filteredItems.length > 0
                                sourceComponent: gridViewComp
                            }
                        }
                    }

                    // 3. Правая панель предпросмотра
                    Rectangle {
                        Layout.preferredWidth: root.selectedItem !== null ? 310 : 0
                        Layout.fillHeight: true
                        radius: root.r(22)
                        color: root.glass(root.cSurface, 0.55)
                        border.width: root.selectedItem !== null ? 1 : 0
                        border.color: root.glass(root.cText, 0.06)
                        opacity: root.selectedItem !== null ? 1.0 : 0.0
                        visible: Layout.preferredWidth > 4
                        clip: true

                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(220); easing.type: root.easeStd } }
                        Behavior on opacity { NumberAnimation { duration: root.dur(180) } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                text: root.selectedItem ? root.selectedItem.name : ""
                                elide: Text.ElideMiddle
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(14)
                                font.bold: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: root.selectedItem ? (root.selectedItem.category.toUpperCase() + " · " + root.selectedItem.sizeText) : ""
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                }
                                Rectangle {
                                    visible: root.selectedItem !== null && (root.selectedItem.category === "code" || root.selectedItem.category === "text")
                                    width: zedLbl.implicitWidth + 18; height: 24; radius: root.r(12)
                                    color: zedMouse.containsMouse ? root.accent : root.glass(root.accent, 0.16)
                                    scale: zedMouse.pressed ? 0.94 : ((root.hoverFx && zedMouse.containsMouse) ? 1.04 : 1.0)
                                    Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                    Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                    Text {
                                        id: zedLbl
                                        anchors.centerIn: parent
                                        text: "Zed ↗"
                                        color: zedMouse.containsMouse ? root.onAccent : root.accent
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: zedMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.selectedItem) Quickshell.execDetached(["zeditor", root.selectedItem.path])
                                    }
                                }
                            }

                            // Превью картинки
                            Rectangle {
                                visible: root.selectedItem !== null && root.selectedItem.category === "image"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: root.r(14)
                                color: root.glass(root.cBg, 0.55)
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    sourceSize.width: 512
                                    sourceSize.height: 512
                                    source: (root.selectedItem && root.selectedItem.category === "image") ? ("file://" + root.selectedItem.path) : ""
                                    opacity: status === Image.Ready ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: root.dur(200) } }
                                }
                            }

                            // Превью текста / кода
                            ScrollView {
                                visible: root.selectedItem !== null && (root.selectedItem.category === "code" || root.selectedItem.category === "text")
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                TextArea {
                                    readOnly: true
                                    text: root.previewLoading ? "Loading..." : root.previewText
                                    color: root.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    wrapMode: Text.WrapAnywhere
                                    background: Rectangle {
                                        color: root.glass(root.cBg, 0.55)
                                        radius: root.r(14)
                                    }
                                }
                            }

                            Item {
                                visible: root.selectedItem !== null && root.selectedItem.category !== "image" && root.selectedItem.category !== "code" && root.selectedItem.category !== "text"
                                Layout.fillHeight: true
                            }

                            // Быстрые действия над файлом
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: [
                                        { label: "New Dir", action: "mkdir",  danger: false },
                                        { label: "Rename",  action: "rename", danger: false },
                                        { label: "Copy",    action: "copy",   danger: false },
                                        { label: "Trash",   action: "trash",  danger: true  }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        height: 34; radius: root.r(12)
                                        color: actMouse.containsMouse
                                               ? root.glass(modelData.danger ? root.cDanger : root.accent, 0.18)
                                               : root.glass(root.cBg, 0.52)
                                        border.width: 1
                                        border.color: actMouse.containsMouse
                                                      ? (modelData.danger ? root.cDanger : root.accent)
                                                      : root.glass(root.cText, 0.06)
                                        scale: actMouse.pressed ? 0.94 : ((root.hoverFx && actMouse.containsMouse) ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                        Behavior on border.color { ColorAnimation { duration: root.dur(130) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: (modelData.danger && actMouse.containsMouse) ? root.cDanger : root.cText
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(11)
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            id: actMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.action === "copy" && root.selectedItem) {
                                                    root.clipboardPath = root.selectedItem.path
                                                    root.clipboardMode = "copy"
                                                } else {
                                                    root.startAction(modelData.action)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- НИЖНЯЯ ПАНЕЛЬ ДЕЙСТВИЙ / СТАТУСА ---
                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: root.r(16)
                    color: root.glass(root.cSurface, 0.62)
                    border.width: 1
                    border.color: root.actionMode !== "" ? (root.actionMode === "trash" ? root.cDanger : root.accent) : root.glass(root.cText, 0.06)
                    Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            visible: root.actionMode === ""
                            Layout.fillWidth: true
                            text: root.statusError !== "" ? ("Error: " + root.statusError)
                                  : (root.filteredItems.length + " items · Enter: Open · /: Search · F2: Rename · Del: Trash · Ctrl+H: Hidden")
                            color: root.statusError !== "" ? root.cDanger : root.cTextDim
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.actionMode === "mkdir" || root.actionMode === "rename"
                            text: root.actionMode === "mkdir" ? "New folder:" : "Rename to:"
                            color: root.accent
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: true
                        }
                        TextInput {
                            id: actionInput
                            visible: root.actionMode === "mkdir" || root.actionMode === "rename"
                            Layout.fillWidth: true
                            color: root.cText
                            font.family: root.fontUi
                            font.pixelSize: root.fs(12)
                            Keys.onReturnPressed: root.commitAction()
                            Keys.onEscapePressed: { root.actionMode = ""; keyScope.forceActiveFocus() }
                        }

                        RowLayout {
                            visible: root.actionMode === "trash"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.selectedItem ? ("Move '" + root.selectedItem.name + "' to Trash?") : ""
                                color: root.cDanger
                                font.family: root.fontUi
                                font.pixelSize: root.fs(11)
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 98; height: 26; radius: root.r(13)
                                color: confirmTrashMouse.containsMouse ? root.cDanger : root.glass(root.cDanger, 0.22)
                                scale: confirmTrashMouse.pressed ? 0.94 : ((root.hoverFx && confirmTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Confirm ↵"
                                    color: confirmTrashMouse.containsMouse ? "#ffffff" : root.cDanger
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    id: confirmTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitAction()
                                }
                            }

                            Rectangle {
                                width: 80; height: 26; radius: root.r(13)
                                color: cancelTrashMouse.containsMouse ? root.glass(root.cText, 0.12) : "transparent"
                                border.width: 1
                                border.color: root.glass(root.cText, 0.15)
                                scale: cancelTrashMouse.pressed ? 0.94 : ((root.hoverFx && cancelTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                }
                                MouseArea {
                                    id: cancelTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.actionMode = ""; keyScope.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // ===  ЛЕНИВЫЕ КОМПОНЕНТЫ СПИСКА И СЕТКИ  ==============================
    // =====================================================================
    Component {
        id: listViewComp
        ListView {
            id: fileList
            spacing: 3
            cacheBuffer: 280
            model: root.filteredItems
            currentIndex: root.selectedIndex
            clip: true
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

            highlightFollowsCurrentItem: false
            highlight: Rectangle {
                width: fileList.width
                height: Math.round(38 * root.densK)
                radius: root.r(12)
                color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                border.width: root.selKind === "outline" ? 1 : 0
                border.color: root.accent
                y: fileList.currentItem ? fileList.currentItem.y : 0
                visible: root.selectedIndex >= 0
                Behavior on y {
                    enabled: !root.perfMode && root.durMul > 0
                    SpringAnimation { spring: 4.5; damping: 0.34; mass: 0.6 }
                }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    radius: 2
                    color: root.glass(root.accent, 0.45)
                }
            }

            delegate: Item {
                required property var modelData
                required property int index
                width: fileList.width
                height: Math.round(38 * root.densK)
                readonly property bool isSel: index === root.selectedIndex
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)
                readonly property color selDim: (isSel && root.selKind === "fill") ? root.onAccent : root.cTextDim

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(12)
                    color: (!isSel && rowMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : (modelData.isDir ? root.accent : root.cTextDim)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(15)
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.name + (modelData.isSymlink ? " →" : "")
                        elide: Text.ElideRight
                        color: selTxt
                        font.family: root.fontUi
                        font.pixelSize: root.fs(13)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        opacity: modelData.hidden ? 0.65 : 1.0
                    }
                    Text {
                        text: modelData.sizeText
                        color: selDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(11)
                        opacity: isSel ? 0.9 : 0.75
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selectedIndex = index
                        root.schedulePreview()
                    }
                    onDoubleClicked: root.activateItem(modelData)
                }
            }
        }
    }

    Component {
        id: gridViewComp
        GridView {
            id: fileGrid
            cellWidth: 120
            cellHeight: 100
            cacheBuffer: 280
            model: root.filteredItems
            currentIndex: root.selectedIndex
            clip: true
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)

            highlightFollowsCurrentItem: false
            highlight: Rectangle {
                width: 112
                height: 92
                radius: root.r(16)
                color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                border.width: root.selKind === "outline" ? 1 : 0
                border.color: root.accent
                x: fileGrid.currentItem ? fileGrid.currentItem.x : 0
                y: fileGrid.currentItem ? fileGrid.currentItem.y : 0
                visible: root.selectedIndex >= 0
                Behavior on x { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 4.5; damping: 0.34; mass: 0.6 } }
                Behavior on y { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 4.5; damping: 0.34; mass: 0.6 } }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    radius: 2
                    color: root.glass(root.accent, 0.45)
                }
            }

            delegate: Item {
                required property var modelData
                required property int index
                width: 112; height: 92
                readonly property bool isSel: index === root.selectedIndex
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(16)
                    color: (!isSel && gridMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : (modelData.isDir ? root.accent : root.cTextDim)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 28
                        scale: (root.hoverFx && gridMouse.containsMouse) ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.name
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WrapAnywhere
                        color: selTxt
                        font.family: root.fontUi
                        font.pixelSize: root.fs(11)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                    }
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selectedIndex = index
                        root.schedulePreview()
                    }
                    onDoubleClicked: root.activateItem(modelData)
                }
            }
        }
    }
}
