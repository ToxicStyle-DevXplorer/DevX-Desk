import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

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
    property bool animHover: true
    property bool perfMode: false

    property real nowMs: Date.now()
    property bool animShown: false

    // Системная палитра (подхватывается из matugen colors.json)
    property color sysBgBase: "#11131A"
    property color sysBgCard: "#181B24"
    property color sysAccent: "#CBA6F7"
    property color sysAccent2: "#89B4FA"
    property color sysAccent3: "#A6E3A1"
    property color sysAccent4: "#F9E2AF"
    property color sysAccent5: "#F38BA8"
    property color sysText: "#CDD6F4"
    property color sysSubtext: "#9399B2"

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

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"
    readonly property color cGold: "#f59e0b"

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
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)))
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)) }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms) { return Math.round(ms * durMul) }
    function formatBytes(b) {
        if (!b || b <= 0) return "—"
        if (b < 1024) return b + " B"
        if (b < 1048576) return (b / 1024).toFixed(1) + " KB"
        return (b / 1048576).toFixed(2) + " MB"
    }
    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k]
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ SPLIT-STAGE ПИКЕРА ЛОГОТИПОВ                         ===
    // =====================================================================
    property var allLogos: []
    property string filterMode: "all"       // "all" | "static" | "anim"
    property string sortMode: "name"        // "name" | "newest" | "size"
    property string searchQuery: ""
    property int selectedIdx: 0
    property string pendingSelectPath: ""
    property string currentMode: "static"
    property bool applying: false
    property bool confirmTrash: false

    // Визуальные режимы сцены терминала справа
    property string termBgMode: "matugen"   // "matugen" | "dark" | "light"
    property string logoFitMode: "fit"      // "fit" | "crop" | "pixel"
    property bool showCheckerboard: true

    // Live Clipboard Preview (Ctrl+Shift+V)
    property var clipPreviewItem: null

    // Реальная телеметрия системы для макета Fastfetch
    property string sysUserHost: (Quickshell.env("USER") || "devx") + "@arch"
    property string sysOs: "Arch Linux x86_64"
    property string sysKernel: "linux-cachyos"
    property string sysWm: Quickshell.env("XDG_CURRENT_DESKTOP") || "Hyprland"
    property string sysShell: "fish / zsh"
    property string sysCpu: "CPU"

    // Анимационные свойства Terminal Split-Stage
    property real stageSlideX: 0.0
    property real stageScale: 1.0
    property real applyScanY: -1.0
    property real applyImpactScale: 1.0
    property real modeBadgePulse: 1.0

    // Уведомления (Floating Toast)
    property string toastText: ""
    property bool toastIsError: false

    readonly property string logosDir: Quickshell.env("HOME") + "/.config/fastfetch/logos"
    readonly property string ffDir: Quickshell.env("HOME") + "/.config/fastfetch"
    readonly property string applyBin: Quickshell.env("HOME") + "/.local/bin/fflogo-apply"

    readonly property var filteredLogos: {
        let q = searchQuery.trim().toLowerCase()
        let arr = allLogos.filter(item => {
            if (filterMode === "anim" && !item.isAnim) return false
            if (filterMode === "static" && item.isAnim) return false
            if (q !== "" && item.name.toLowerCase().indexOf(q) === -1) return false
            return true
        })
        arr.sort((a, b) => {
            if (sortMode === "newest") return b.mtime - a.mtime
            if (sortMode === "size") return b.sizeBytes - a.sizeBytes
            return a.name.localeCompare(b.name)
        })
        return arr
    }

    readonly property var activeItem: {
        if (clipPreviewItem !== null) return clipPreviewItem
        if (selectedIdx >= 0 && selectedIdx < filteredLogos.length) return filteredLogos[selectedIdx]
        return null
    }

    readonly property string activeTargetMode: activeItem ? (activeItem.isAnim ? "anim" : "static") : currentMode
    readonly property bool willSwitchMode: activeItem !== null && activeTargetMode !== currentMode

    readonly property string activeDimsText: {
        if (!activeItem) return "—"
        const w = activeItem.isAnim ? logoStage.stageAnimImg.implicitWidth : logoStage.stageStaticImg.implicitWidth
        const h = activeItem.isAnim ? logoStage.stageAnimImg.implicitHeight : logoStage.stageStaticImg.implicitHeight
        const dimStr = (w > 0 && h > 0) ? (w + "x" + h + "px · ") : ""
        return dimStr + formatBytes(activeItem.sizeBytes)
    }

    onFilteredLogosChanged: {
        if (pendingSelectPath !== "") {
            for (let i = 0; i < filteredLogos.length; i++) {
                if (filteredLogos[i].path === pendingSelectPath) {
                    selectedIdx = i
                    pendingSelectPath = ""
                    return
                }
            }
            pendingSelectPath = ""
        }
        if (selectedIdx >= filteredLogos.length) {
            selectedIdx = Math.max(0, filteredLogos.length - 1)
        }
    }

    onSelectedIdxChanged: {
        clipPreviewItem = null
        confirmTrash = false
        triggerStageTransition()
    }

    onWillSwitchModeChanged: {
        if (fxHeavy && willSwitchMode) modePulseAnim.restart()
    }

    function showToast(msg, isErr) {
        toastText = msg
        toastIsError = Boolean(isErr)
        toastTimer.restart()
    }

    function triggerStageTransition() {
        if (!fxHeavy) return
        stageTransitionAnim.restart()
    }

    function rescanLogos(selectPathAfter) {
        if (selectPathAfter) pendingSelectPath = selectPathAfter
        scanProc.running = false
        scanProc.running = true
    }

    function applyLogo(item) {
        if (!item || applying) return
        if (clipPreviewItem !== null && item.path === clipPreviewItem.path) {
            saveClipPreviewToLogos(true)
            return
        }
        applying = true
        applyProc.targetPath = item.path
        if (fxHeavy) {
            applyScanAnim.restart()
        } else {
            applyProc.running = true
        }
    }

    function handleGlobalKey(event, fromSearchInput) {
        const ctrl = Boolean(event.modifiers & Qt.ControlModifier)
        const shift = Boolean(event.modifiers & Qt.ShiftModifier)
        const alt = Boolean(event.modifiers & Qt.AltModifier)

        if (event.key === Qt.Key_Escape) {
            if (root.confirmTrash) { root.confirmTrash = false; event.accepted = true; return true }
            if (root.clipPreviewItem !== null) { root.clipPreviewItem = null; event.accepted = true; return true }
            if (root.searchQuery !== "") { logoTopBar.searchBox.text = ""; root.searchQuery = ""; event.accepted = true; return true }
            Qt.quit()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_Slash && !fromSearchInput) {
            logoTopBar.searchBox.forceActiveFocus()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_Tab) {
            root.filterMode = root.filterMode === "all" ? "static" : (root.filterMode === "static" ? "anim" : "all")
            root.selectedIdx = 0
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_Delete && (!fromSearchInput || logoTopBar.searchBox.text === "")) {
            if (root.activeItem && root.clipPreviewItem === null) {
                if (root.confirmTrash) root.trashSelectedLogo()
                else {
                    root.confirmTrash = true
                    root.showToast("Press Delete again to confirm Trash", true)
                }
            }
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_S && ctrl) {
            if (root.clipPreviewItem !== null) root.saveClipPreviewToLogos(false)
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_C && ctrl && shift) {
            root.copyPath(false)
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_C && ctrl && alt) {
            root.copyFileUri()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_B && ctrl && shift) {
            root.copyBase64Uri()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_F && ctrl && shift) {
            root.copyFastfetchCmd()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_A && ctrl && shift) {
            root.copyApplyCmd()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_C && alt) {
            root.copyPath(true)
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_C && ctrl && (!fromSearchInput || logoTopBar.searchBox.selectedText === "")) {
            root.copyImageBinary()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_V && ctrl && shift) {
            root.previewClipboardLive()
            event.accepted = true
            return true
        } else if (event.key === Qt.Key_V && ctrl && (!fromSearchInput || logoTopBar.searchBox.text === "")) {
            root.smartPasteIntoLogos()
            event.accepted = true
            return true
        } else if (alt && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            const target = event.key - Qt.Key_1
            if (target < root.filteredLogos.length) root.selectedIdx = target
            event.accepted = true
            return true
        }
        return false
    }

    // --- 10 ОПЕРАЦИЙ БУФЕРА ОБМЕНА (wl-copy / wl-paste) ---
    function copyImageBinary() {
        if (!activeItem) return
        runClipOp([
            "sh", "-c",
            "p=\"$1\"; ext=$(printf '%s' \"$p\" | tr '[:upper:]' '[:lower:]'); " +
            "case \"$ext\" in *.png) wl-copy --type image/png < \"$p\" ;; " +
            "*) if command -v magick >/dev/null 2>&1; then magick \"$p[0]\" png:- | wl-copy --type image/png; " +
            "elif command -v ffmpeg >/dev/null 2>&1; then ffmpeg -v error -i \"$p\" -vframes 1 -f image2pipe -vcodec png - | wl-copy --type image/png; " +
            "else wl-copy --type image/png < \"$p\"; fi ;; esac && printf 'Copied PNG image to clipboard'",
            "sh", activeItem.path
        ])
    }

    function copyPath(onlyName) {
        if (!activeItem) return
        const val = onlyName ? activeItem.name : activeItem.path
        runClipOp(["sh", "-c", "printf '%s' \"$1\" | wl-copy && printf 'Copied: %s' \"$1\"", "sh", val])
    }

    function copyFileUri() {
        if (!activeItem) return
        const uri = "file://" + activeItem.path.replace(/ /g, "%20")
        runClipOp(["sh", "-c", "printf '%s\r\n' \"$1\" | wl-copy --type text/uri-list && printf 'Copied file URI (ready for Ctrl+V)'", "sh", uri])
    }

    function copyBase64Uri() {
        if (!activeItem) return
        runClipOp([
            "python3", "-c",
            "import base64, mimetypes, subprocess, sys\n" +
            "p = sys.argv[1]\n" +
            "m = mimetypes.guess_type(p)[0] or 'image/png'\n" +
            "b = base64.b64encode(open(p, 'rb').read()).decode()\n" +
            "subprocess.run(['wl-copy'], input=f'data:{m};base64,{b}'.encode(), check=True)\n" +
            "print(f'Copied Base64 URI ({len(b)//1024} KB)')",
            activeItem.path
        ])
    }

    function shellQuote(s) {
        return "'" + String(s || "").replace(/'/g, "'\\''") + "'"
    }

    function copyFastfetchCmd() {
        if (!activeItem) return
        const cmd = "fastfetch --logo " + shellQuote(activeItem.path)
        runClipOp(["sh", "-c", "printf '%s' \"$1\" | wl-copy && printf 'Copied fastfetch CLI command'", "sh", cmd])
    }

    function copyApplyCmd() {
        if (!activeItem) return
        const cmd = shellQuote(root.applyBin) + " " + shellQuote(activeItem.path)
        runClipOp(["sh", "-c", "printf '%s' \"$1\" | wl-copy && printf 'Copied fflogo-apply command'", "sh", cmd])
    }

    function copyHexColor(hexStr) {
        runClipOp(["sh", "-c", "printf '%s' \"$1\" | wl-copy && printf 'Copied color %s' \"$1\"", "sh", hexStr])
    }

    function smartPasteIntoLogos() {
        pasteProc.previewOnly = false
        pasteProc.running = false
        pasteProc.running = true
    }

    function previewClipboardLive() {
        pasteProc.previewOnly = true
        pasteProc.running = false
        pasteProc.running = true
    }

    function saveClipPreviewToLogos(applyAfter) {
        if (!clipPreviewItem) return
        saveClipProc.applyAfter = Boolean(applyAfter)
        saveClipProc.srcPath = clipPreviewItem.path
        saveClipProc.isAnim = clipPreviewItem.isAnim
        saveClipProc.running = false
        saveClipProc.running = true
    }

    function trashSelectedLogo() {
        if (!activeItem || clipPreviewItem !== null) return
        trashProc.targetPath = activeItem.path
        trashProc.running = false
        trashProc.running = true
    }

    function runClipOp(cmdArr) {
        clipOpProc.command = cmdArr
        clipOpProc.running = false
        clipOpProc.running = true
    }

    Component.onCompleted: {
        uiCfgFile.reload()
        colorsFile.reload()
        modeFile.reload()
        sysInfoProc.running = true
        scanProc.running = true
        Qt.callLater(() => { root.animShown = true })
    }

    // --- АНИМАЦИИ ---
    ParallelAnimation {
        id: stageTransitionAnim
        NumberAnimation { target: root; property: "stageSlideX"; from: 18; to: 0; duration: root.dur(190); easing.type: root.easeStd }
        NumberAnimation { target: root; property: "stageScale"; from: 0.95; to: 1.0; duration: root.dur(210); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
    }

    SequentialAnimation {
        id: modePulseAnim
        NumberAnimation { target: root; property: "modeBadgePulse"; from: 1.0; to: 1.12; duration: 95; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "modeBadgePulse"; to: 1.0; duration: 180; easing.type: Easing.OutBack }
    }

    SequentialAnimation {
        id: applyScanAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "applyScanY"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "applyImpactScale"; from: 1.0; to: 1.016; duration: 80; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "applyImpactScale"; to: 1.0; duration: 150; easing.type: Easing.OutBack }
            }
        }
        ScriptAction {
            script: {
                applyProc.running = true
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 2300
        onTriggered: root.toastText = ""
    }

    // --- ФАЙЛЫ И ПРОЦЕССЫ ---
    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {}
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}")
                let c = d.colors || d
                if (c.surface || c.bgBase || c.background) root.sysBgBase = c.surface || c.bgBase || c.background
                if (c.surface_container || c.bgCard) root.sysBgCard = c.surface_container || c.bgCard
                if (c.primary || c.accentPrimary) root.sysAccent = c.primary || c.accentPrimary
                if (c.secondary) root.sysAccent2 = c.secondary
                if (c.tertiary) root.sysAccent3 = c.tertiary
                if (c.primary_fixed_dim) root.sysAccent4 = c.primary_fixed_dim
                if (c.error) root.sysAccent5 = c.error
                if (c.on_surface || c.textPrimary) root.sysText = c.on_surface || c.textPrimary
                if (c.on_surface_variant || c.textSecondary) root.sysSubtext = c.on_surface_variant || c.textSecondary
            } catch (e) {}
        }
    }

    FileView {
        id: modeFile
        path: root.ffDir + "/.mode"
        onLoaded: root.currentMode = text().trim() || "static"
    }

    Process {
        id: sysInfoProc
        command: [
            "sh", "-c",
            "os=$(grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '\"'); " +
            "kern=$(uname -r); " +
            "host=$(hostname); " +
            "cpu=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2- | sed 's/^ *//'); " +
            "printf '%s\\n%s\\n%s\\n%s\\n' \"${os:-Arch Linux}\" \"$kern\" \"$host\" \"${cpu:-CPU}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length >= 1 && lines[0]) root.sysOs = lines[0]
                if (lines.length >= 2 && lines[1]) root.sysKernel = lines[1]
                if (lines.length >= 3 && lines[2]) root.sysUserHost = (Quickshell.env("USER") || "devx") + "@" + lines[2]
                if (lines.length >= 4 && lines[3]) root.sysCpu = lines[3].replace(/\(R\)|\(TM\)|Processor/g, "").trim()
            }
        }
    }

    Process {
        id: scanProc
        command: [
            "sh", "-c",
            "mkdir -p \"$1\" && find \"$1\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \\) -printf '%p\\t%s\\t%T@\\n' | sort",
            "sh", root.logosDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.trim() !== "")
                let arr = []
                for (let line of lines) {
                    const parts = line.split("\t")
                    const p = parts[0]
                    const sz = parts.length > 1 ? parseInt(parts[1], 10) || 0 : 0
                    const mt = parts.length > 2 ? parseFloat(parts[2]) || 0 : 0
                    const name = p.split("/").pop()
                    const isAnim = /\.gif$/i.test(name)
                    arr.push({ path: p, name: name, isAnim: isAnim, sizeBytes: sz, mtime: mt })
                }
                root.allLogos = arr
            }
        }
    }

    Process {
        id: applyProc
        property string targetPath: ""
        command: [root.applyBin, targetPath, "--no-fetch"]
        onExited: Qt.quit()
    }

    Process {
        id: clipOpProc
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = text.trim()
                if (msg !== "") root.showToast(msg, false)
            }
        }
        onExited: (code) => {
            if (code !== 0) root.showToast("Clipboard action failed", true)
        }
    }

    Process {
        id: pasteProc
        property bool previewOnly: false
        command: [
            "python3", "-c",
            "import os, shutil, subprocess, sys, time, urllib.parse\n" +
            "dest_dir, preview_only = sys.argv[1], sys.argv[2] == '1'\n" +
            "types_res = subprocess.run(['wl-paste', '--list-types'], capture_output=True, text=True)\n" +
            "types = types_res.stdout.splitlines()\n" +
            "img_map = [('image/png', '.png'), ('image/gif', '.gif'), ('image/webp', '.webp'), ('image/jpeg', '.jpg')]\n" +
            "ts = time.strftime('%Y%m%d_%H%M%S')\n" +
            "for mime, ext in img_map:\n" +
            "    if mime in types:\n" +
            "        out = f'/tmp/fflogo_clip_preview{ext}' if preview_only else os.path.join(dest_dir, f'pasted_{ts}{ext}')\n" +
            "        data = subprocess.run(['wl-paste', '--type', mime], capture_output=True).stdout\n" +
            "        if data:\n" +
            "            open(out, 'wb').write(data)\n" +
            "            print(('PREVIEW:' if preview_only else 'SAVED:') + out)\n" +
            "            sys.exit(0)\n" +
            "txt = subprocess.run(['wl-paste', '--no-newline'], capture_output=True, text=True).stdout.strip()\n" +
            "for line in txt.splitlines():\n" +
            "    line = line.strip()\n" +
            "    if line.startswith('file://'): line = urllib.parse.unquote(line[7:])\n" +
            "    if os.path.isfile(line) and line.lower().endswith(('.png', '.jpg', '.jpeg', '.webp', '.gif')):\n" +
            "        if preview_only:\n" +
            "            print('PREVIEW:' + line)\n" +
            "        else:\n" +
            "            out = os.path.join(dest_dir, os.path.basename(line))\n" +
            "            if os.path.abspath(line) != os.path.abspath(out): shutil.copy2(line, out)\n" +
            "            print('SAVED:' + out)\n" +
            "        sys.exit(0)\n" +
            "print('ERR:Clipboard does not contain an image or file path')\n",
            root.logosDir, previewOnly ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim()
                if (out.startsWith("SAVED:")) {
                    const p = out.slice(6)
                    root.clipPreviewItem = null
                    root.showToast("Saved to logos: " + p.split("/").pop(), false)
                    root.rescanLogos(p)
                } else if (out.startsWith("PREVIEW:")) {
                    const p = out.slice(8)
                    const isAnim = /\.gif$/i.test(p)
                    root.clipPreviewItem = { path: p, name: "Clipboard Preview", isAnim: isAnim, sizeBytes: 0, mtime: Date.now() / 1000 }
                    root.triggerStageTransition()
                    root.showToast("Live clipboard preview (Ctrl+S to save)", false)
                } else if (out.startsWith("ERR:")) {
                    root.showToast(out.slice(4), true)
                }
            }
        }
    }

    Process {
        id: saveClipProc
        property string srcPath: ""
        property bool isAnim: false
        property bool applyAfter: false
        command: [
            "python3", "-c",
            "import os, shutil, sys, time\n" +
            "src, dest_dir = sys.argv[1], sys.argv[2]\n" +
            "ext = os.path.splitext(src)[1] or '.png'\n" +
            "out = os.path.join(dest_dir, f'pasted_{time.strftime(\"%Y%m%d_%H%M%S\")}{ext}')\n" +
            "shutil.copy2(src, out)\n" +
            "print(out)\n",
            srcPath, root.logosDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const savedPath = text.trim()
                if (savedPath !== "") {
                    root.clipPreviewItem = null
                    if (saveClipProc.applyAfter) {
                        root.applyLogo({ path: savedPath, name: savedPath.split("/").pop(), isAnim: saveClipProc.isAnim })
                    } else {
                        root.showToast("Saved: " + savedPath.split("/").pop(), false)
                        root.rescanLogos(savedPath)
                    }
                }
            }
        }
    }

    Process {
        id: trashProc
        property string targetPath: ""
        command: [
            "python3", "-c",
            "import os, shutil, sys, time\n" +
            "src = sys.argv[1]\n" +
            "trash_files = os.path.expanduser('~/.local/share/Trash/files')\n" +
            "os.makedirs(trash_files, exist_ok=True)\n" +
            "dst = os.path.join(trash_files, f'{int(time.time())}_{os.path.basename(src)}')\n" +
            "shutil.move(src, dst)\n",
            targetPath
        ]
        onExited: (code) => {
            root.confirmTrash = false
            if (code === 0) {
                root.showToast("Moved logo to Trash", false)
                root.rescanLogos("")
            } else {
                root.showToast("Failed to move to Trash", true)
            }
        }
    }

    // =====================================================================
    // ===  ИНТЕРФЕЙС TERMINAL SPLIT-STAGE                                 ===
    // =====================================================================
    PanelWindow {
        id: pickerWin
        visible: true
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors { top: true; bottom: true; left: true; right: true }

        color: Qt.rgba(0.02, 0.03, 0.05, root.animShown ? 0.65 : 0.0)
        Behavior on color { ColorAnimation { duration: root.dur(200); easing.type: root.easeStd } }

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            readonly property real designW: 1160
            readonly property real designH: 710
            readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 48) / designW, (parent.height - 56) / designH, root.winScale))
            anchors.centerIn: parent
            width: designW
            height: designH
            scale: fitScale
            transformOrigin: Item.Center
            focus: true

            Component.onCompleted: logoTopBar.searchBox.forceActiveFocus()

            Keys.onPressed: (event) => {
                root.handleGlobalKey(event, false)
            }

            Rectangle {
                id: windowCard
                anchors.fill: parent
                radius: root.r(28)
                color: Qt.alpha(root.cBg, root.panelAlpha)
                border.width: 1
                border.color: root.glass(root.cText, root.cardBorderW > 0 ? 0.14 : 0.08)
                clip: true

                opacity: root.animShown ? 1.0 : 0.0
                scale: ((!root.animWindow || root.animShown) ? 1.0 : root.mot.openScale) * root.applyImpactScale
                transform: Translate {
                    y: (!root.animWindow || root.animShown) ? 0 : root.mot.openY
                    Behavior on y { NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                }
                Behavior on opacity { NumberAnimation { duration: root.dur(200); easing.type: root.easeStd } }
                Behavior on scale {
                    enabled: !applyScanAnim.running
                    NumberAnimation { duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
                }

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(18 * root.densK)
                    spacing: Math.round(14 * root.densK)

                    // =====================================================
                    // ===  ВЕРХНЯЯ ПАНЕЛЬ УПРАВЛЕНИЯ                      ===
                    // =====================================================
                    LogoTopBar_UI {
                        id: logoTopBar
                        host: root
                        gridCols: (logoStage && logoStage.logoGrid) ? Math.max(1, logoStage.logoGrid.cols) : 3
                    }

                    // =====================================================
                    // ===  ОСНОВНАЯ SPLIT-STAGE ЗОНА                      ===
                    // =====================================================
                    LogoSplitStage_UX { id: logoStage; host: root }
                }

                // =========================================================
                // ===  ВСПЛЫВАЮЩИЙ TOAST ДЛЯ БУФЕРА ОБМЕНА И СТАТУСА      ===
                // =========================================================
                Rectangle {
                    id: floatingToast
                    visible: opacity > 0.01
                    opacity: root.toastText !== "" ? 1.0 : 0.0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 24
                    width: Math.min(parent.width - 80, toastLbl.implicitWidth + 30)
                    height: 34
                    radius: root.r(17)
                    color: root.toastIsError ? root.cDanger : root.cSurface
                    border.width: 1.5
                    border.color: root.toastIsError ? "#ffffff" : root.accent
                    z: 60

                    transform: Translate {
                        y: root.toastText !== "" ? 0 : 12
                        Behavior on y { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph } }
                    }
                    Behavior on opacity { NumberAnimation { duration: root.dur(160) } }

                    Text {
                        id: toastLbl
                        anchors.centerIn: parent
                        width: parent.width - 24
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: root.toastText
                        font.family: root.fontUi
                        font.pixelSize: root.fs(11)
                        font.bold: true
                        color: root.toastIsError ? "#ffffff" : root.cText
                    }
                }
            }
        }
    }
}