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

    // IPC регистрируется в shell.qml для ленивой загрузки (экономия RAM)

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
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)))
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)) }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms) { return Math.round(ms * durMul) }
    function pad2(n) {
        const v = Math.max(0, Math.floor(n))
        return v < 10 ? "0" + v : "" + v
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

    FileView {
        id: fmStateFile
        path: root.fmStatePath
        blockLoading: true
        onLoaded: root.applyFmState(text())
    }

    Timer {
        id: saveFmStateTimer
        interval: 90
        repeat: false
        onTriggered: root.saveFmStateNow()
    }

    // =====================================================================
    // ===  MANGA EDIT ENGINE — SHŪCHŪSEN, FLOATING FRAME & TERRITORY GRID
    // =====================================================================
    property real shuchusenProgress: 0.0
    property real shuchusenAlpha: 0.0
    property real impactFlash: 0.0
    property real impactScale: 1.0
    property real chromaticSplit: 0.0
    property real shakeX: 0.0
    property real portalZoom: 1.0

    // Manga Panel Split & Floating Frame свойства
    property real previewTilt: 0.0
    property real previewFlyX: 0.0
    property real previewFlyScale: 1.0
    property real speechPointerY: 60.0
    property bool hadSelectedItem: false

    // Territory Grid Expansion свойства (/ и Ctrl+H)
    property real territoryPulse: 0.0
    property string territoryLabel: "TERRITORY // SEARCH"
    property int hiddenStrobeSeq: 0

    property string sfxText: ""
    property real sfxProgress: 0.0
    property bool sfxDanger: false

    // 1. Shūchūsen Impact (130ms радиальные линии скорости + 60ms ч/б вспышка + отдача 1.028)
    ParallelAnimation {
        id: shuchusenImpactAnim

        SequentialAnimation {
            NumberAnimation { target: root; property: "shuchusenAlpha"; from: 0.0; to: 0.92; duration: 24; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "shuchusenAlpha"; to: 0.0; duration: 115; easing.type: Easing.OutExpo }
        }

        NumberAnimation { target: root; property: "shuchusenProgress"; from: 0.0; to: 1.0; duration: 135; easing.type: Easing.OutExpo }

        NumberAnimation { target: root; property: "impactFlash"; from: 0.0; to: 0.0; duration: 0 }

        SequentialAnimation {
            NumberAnimation { target: root; property: "impactScale"; from: 1.0; to: 1.028; duration: 42; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "impactScale"; to: 1.0; duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        }

        SequentialAnimation {
            NumberAnimation { target: root; property: "chromaticSplit"; from: 0.0; to: 2.8; duration: 25; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 85; easing.type: Easing.OutExpo }
        }
    }

    // 2. Katakana SFX Popup (ドン!! / シュッ! / バサッ! / コピー! / 領域展開)
    NumberAnimation {
        id: sfxPopupAnim
        target: root
        property: "sfxProgress"
        from: 0.0
        to: 1.0
        duration: 360
        easing.type: Easing.OutExpo
    }

    // 3. Manga Glitch Shake (на ошибках и подтверждении Trash)
    SequentialAnimation {
        id: glitchShakeAnim
        NumberAnimation { target: root; property: "chromaticSplit"; to: 3.5; duration: 20 }
        NumberAnimation { target: root; property: "shakeX"; to: -6; duration: 30; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 5; duration: 30; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -3; duration: 30; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 35; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "chromaticSplit"; to: 0.0; duration: 55 }
    }

    // 4. Whip-Zoom Portal при переходе в Yazi / Thunar
    SequentialAnimation {
        id: portalLaunchAnim
        property var launchCmd: []
        ParallelAnimation {
            NumberAnimation { target: root; property: "portalZoom"; from: 1.0; to: 1.07; duration: 135; easing.type: Easing.OutExpo }
            NumberAnimation { target: root; property: "impactFlash"; from: 0.0; to: 0.0; duration: 0 }
        }
        ScriptAction {
            script: {
                if (portalLaunchAnim.launchCmd.length > 0) Quickshell.execDetached(portalLaunchAnim.launchCmd)
                root.portalZoom = 1.0
                root.open = false
            }
        }
    }

    // 5. Floating Frame Fly-In для правой колонки Preview (rotation: -2.2° -> 0°, OutBack)
    ParallelAnimation {
        id: floatingFrameAnim
        property bool isFirstAppear: false
        NumberAnimation {
            target: root
            property: "previewTilt"
            from: -2.2
            to: 0.0
            duration: 280
            easing.type: Easing.OutBack
            easing.overshoot: 1.75
        }
        NumberAnimation {
            target: root
            property: "previewFlyX"
            from: floatingFrameAnim.isFirstAppear ? 46.0 : 14.0
            to: 0.0
            duration: 260
            easing.type: Easing.OutBack
            easing.overshoot: 1.45
        }
        NumberAnimation {
            target: root
            property: "previewFlyScale"
            from: floatingFrameAnim.isFirstAppear ? 0.91 : 0.965
            to: 1.0
            duration: 260
            easing.type: Easing.OutBack
            easing.overshoot: 1.5
        }
    }

    // 6. Territory Grid Expansion Pulse (/ и Ctrl+H)
    NumberAnimation {
        id: territoryPulseAnim
        target: root
        property: "territoryPulse"
        from: 0.001
        to: 1.0
        duration: 440
        easing.type: Easing.OutExpo
    }

    function triggerSfx(label, isDanger) {
        if (!fxHeavy) return
        sfxText = label
        sfxDanger = Boolean(isDanger)
        sfxProgress = 0.0
        sfxPopupAnim.restart()
    }

    function triggerShuchusenImpact(sfxLabel, isDanger) {
        if (sfxLabel) triggerSfx(sfxLabel, isDanger)
        if (!fxHeavy) return
        shuchusenImpactAnim.restart()
    }

    function triggerGlitchShake(sfxLabel) {
        if (sfxLabel) triggerSfx(sfxLabel, true)
        if (!fxHeavy) return
        glitchShakeAnim.restart()
    }

    function triggerTerritoryExpansion(modeLabel, sfxLabel) {
        territoryLabel = modeLabel
        if (sfxLabel) triggerSfx(sfxLabel, false)
        if (!fxHeavy) return
        territoryPulse = 0.001
        territoryPulseAnim.restart()
    }

    function launchExternalWithPortal(cmdArray, sfxLabel) {
        if (!fxHeavy) {
            Quickshell.execDetached(cmdArray)
            root.open = false
            return
        }
        triggerSfx(sfxLabel || "ドン!!", false)
        portalLaunchAnim.launchCmd = cmdArray
        portalLaunchAnim.restart()
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ И ЛОГИКА ФАЙЛОВОГО МЕНЕДЖЕРА + БУФЕР ОБМЕНА          ===
    // =====================================================================
    property bool open: false
    property string currentPath: Quickshell.env("HOME")
    property string parentPath: ""
    property bool showHidden: false
    property string sortBy: "name" // "name" | "size" | "mtime"
    property bool gridView: false
    property string searchQuery: ""

    readonly property string fmStatePath: Quickshell.env("HOME") + "/.config/quickshell/filemanager_state.json"
    property bool fmStateReady: false
    property bool initialFallbackPending: true
    property int gridCols: 4
    property real gridKickX: 0.0
    property real gridKickY: 0.0
    property real gridPulseScale: 1.0

    property var allItems: []
    property var filteredItems: []
    property int selectedIndex: -1
    property var selectedItem: (selectedIndex >= 0 && selectedIndex < filteredItems.length) ? filteredItems[selectedIndex] : null

    property var selectedPaths: []
    property string previewText: ""
    property bool previewLoading: false

    property var clipboardPaths: []
    property string clipboardMode: "" // "copy" | "cut"

    property string actionMode: "" // "" | "mkdir" | "mkfile" | "rename" | "trash"
    property string statusError: ""
    property string statusToast: ""

    property real listReveal: 1.0
    property bool pendingReveal: false
    property int navDir: 1

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string scriptPath: homeDir + "/.config/quickshell/scripts/file_manager.py"

    readonly property var bookmarks: [
        { name: "Home",      icon: "\uf015", path: homeDir },
        { name: "Desktop",   icon: "\uf108", path: homeDir + "/Desktop" },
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

    readonly property int designW: 1180
    readonly property int designH: 740
    readonly property real fitScale: Math.max(0.42, Math.min(((root.screen ? root.screen.width : 1920) * 0.88) / designW, ((root.screen ? root.screen.height : 1200) * 0.88) / designH, root.winScale))

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.round(designW * fitScale)
    implicitHeight: Math.round(designH * fitScale)
    WlrLayershell.namespace: "devx-filemanager"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Component.onCompleted: {
        uiCfgFile.reload()
        fmStateFile.reload()
        applyFmState(fmStateFile.text())
        loadDirectory(currentPath, false)
    }

    function applyFmState(raw) {
        const wasReady = fmStateReady
        fmStateReady = true
        let changed = false
        try {
            const d = JSON.parse((raw || "").trim() || "{}")
            if (typeof d.showHidden === "boolean" && root.showHidden !== d.showHidden) {
                root.showHidden = d.showHidden
                changed = true
            }
            if (typeof d.gridView === "boolean") root.gridView = d.gridView
            if (typeof d.sortBy === "string" && (d.sortBy === "name" || d.sortBy === "mtime" || d.sortBy === "size")) {
                if (root.sortBy !== d.sortBy) {
                    root.sortBy = d.sortBy
                    changed = true
                }
            }
            if (typeof d.currentPath === "string" && d.currentPath.trim() !== "" && root.currentPath !== d.currentPath.trim()) {
                root.currentPath = d.currentPath.trim()
                changed = true
            }
        } catch (e) {}
        if (wasReady && changed) {
            loadDirectory(root.currentPath, false)
        }
    }

    function scheduleSaveFmState() {
        if (!fmStateReady) return
        saveFmStateTimer.restart()
    }

    function saveFmStateNow() {
        saveFmStateTimer.stop()
        const payload = JSON.stringify({
            currentPath: root.currentPath || root.homeDir,
            showHidden: root.showHidden,
            gridView: root.gridView,
            sortBy: root.sortBy
        })
        Quickshell.execDetached([
            "sh", "-c",
            "DIR=$(dirname \"$1\"); mkdir -p \"$DIR\" && TMP=\"${1}.tmp.$$\" && printf '%s' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", root.fmStatePath, payload
        ])
    }

    onOpenChanged: {
        if (!root.open && root.fmStateReady) root.saveFmStateNow()
    }

    onCurrentPathChanged: scheduleSaveFmState()
    onGridViewChanged: scheduleSaveFmState()
    onSortByChanged: scheduleSaveFmState()

    onShowHiddenChanged: {
        scheduleSaveFmState()
        if (root.showHidden) root.hiddenStrobeSeq++
        if (root.open) {
            root.triggerTerritoryExpansion(root.showHidden ? "TERRITORY // HIDDEN ON" : "TERRITORY // HIDDEN OFF", "ビシッ!")
        }
    }

    Timer {
        id: statusToastTimer
        interval: 2400
        onTriggered: {
            root.statusToast = ""
            root.statusError = ""
        }
    }

    function showToast(msg, isErr) {
        if (isErr) {
            statusError = msg
            statusToast = ""
        } else {
            statusToast = msg
            statusError = ""
        }
        statusToastTimer.restart()
    }

    function isPathMarked(path) {
        return selectedPaths.indexOf(path) !== -1
    }

    function isPathInCutBuffer(path) {
        return clipboardMode === "cut" && clipboardPaths.indexOf(path) !== -1
    }

    function toggleMarkItem(item) {
        if (!item) return
        let next = selectedPaths.slice()
        const idx = next.indexOf(item.path)
        if (idx === -1) next.push(item.path)
        else next.splice(idx, 1)
        selectedPaths = next
    }

    function selectAllFiltered() {
        let next = []
        for (let i = 0; i < filteredItems.length; i++) next.push(filteredItems[i].path)
        selectedPaths = next
        showToast("Selected " + next.length + " items", false)
    }

    function getTargetPaths() {
        if (selectedPaths.length > 0) return selectedPaths.slice()
        if (selectedItem) return [selectedItem.path]
        return []
    }

    function triggerReveal(dir) {
        navDir = dir || 1
        if (tabKind === "none" && !fxHeavy) {
            listReveal = 1.0
        } else {
            listReveal = 0.72
            revealAnim.restart()
        }
    }

    function toggle() {
        open = !open
        if (open) {
            nowMs = Date.now()
            uiCfgFile.reload()
            loadDirectory(currentPath, false)
            keyScope.forceActiveFocus()
        }
    }

    function loadDirectory(path, animate, dir) {
        if (animate === undefined) animate = true
        statusError = ""
        actionMode = ""
        selectedPaths = []
        navDir = dir || (path === parentPath ? -1 : 1)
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
            triggerReveal(navDir)
            if (root.open) triggerSfx("シュッ!", false)
        }
    }

    onSelectedIndexChanged: {
        const hasItem = selectedIndex >= 0 && selectedIndex < filteredItems.length
        if (fxHeavy && hasItem) {
            floatingFrameAnim.isFirstAppear = !hadSelectedItem
            floatingFrameAnim.restart()
        }
        hadSelectedItem = hasItem
    }

    ParallelAnimation {
        id: gridImpulseAnim
        NumberAnimation { target: root; property: "gridKickX"; to: 0.0; duration: root.dur(170); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridKickY"; to: 0.0; duration: root.dur(170); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "gridPulseScale"; to: 1.0; duration: root.dur(190); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    function triggerGridImpulse(dx, dy, hitEdge) {
        if (perfMode || durMul <= 0) return
        gridImpulseAnim.stop()
        const k = hitEdge ? 4.5 : 8.5
        gridKickX = dx * k
        gridKickY = dy * k
        gridPulseScale = hitEdge ? 0.97 : 1.075
        gridImpulseAnim.start()
    }

    function moveSelection(dx, dy) {
        const count = filteredItems.length
        if (count <= 0) return
        if (selectedIndex < 0) {
            selectedIndex = 0
            schedulePreview()
            return
        }
        if (gridView) {
            const cols = Math.max(1, gridCols)
            let next = selectedIndex
            if (dx !== 0) {
                next = selectedIndex + dx
            } else if (dy !== 0) {
                const curRow = Math.floor(selectedIndex / cols)
                const lastRow = Math.floor((count - 1) / cols)
                if (dy > 0) {
                    if (curRow < lastRow) next = Math.min(count - 1, selectedIndex + cols)
                    else { triggerGridImpulse(0, 1, true); return }
                } else {
                    if (curRow > 0) next = Math.max(0, selectedIndex - cols)
                    else { triggerGridImpulse(0, -1, true); return }
                }
            }
            if (next < 0 || next >= count) {
                triggerGridImpulse(dx, dy, true)
                return
            }
            if (next !== selectedIndex) {
                selectedIndex = next
                schedulePreview()
                triggerGridImpulse(dx, dy, false)
            }
        } else {
            if (dx < 0) {
                if (parentPath !== "") loadDirectory(parentPath, true, -1)
                return
            }
            if (dx > 0) {
                if (selectedItem && selectedItem.isDir) activateItem(selectedItem)
                return
            }
            const next = Math.max(0, Math.min(count - 1, selectedIndex + dy))
            if (next !== selectedIndex) {
                selectedIndex = next
                schedulePreview()
            }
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
            loadDirectory(item.path, true, 1)
        } else {
            triggerShuchusenImpact("ドン!!", false)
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

    function categoryColor(item) {
        if (!item) return root.cTextDim
        switch (item.category) {
            case "dir":     return root.accent
            case "code":    return "#38BDF8"
            case "image":   return "#F472B6"
            case "video":   return "#A78BFA"
            case "audio":   return "#34D399"
            case "archive": return root.cGold
            case "pdf":     return root.cDanger
            default:        return root.cTextDim
        }
    }

    function runShellOp(cmdArray) {
        opProc.command = cmdArray
        opProc.running = false
        opProc.running = true
    }

    function startAction(mode) {
        if ((mode === "rename" || mode === "trash") && getTargetPaths().length === 0) return
        actionMode = mode
        if (mode === "rename" && selectedItem) {
            actionInput.text = selectedItem.name
            actionInput.forceActiveFocus()
            actionInput.selectAll()
        } else if (mode === "mkdir" || mode === "mkfile") {
            actionInput.text = ""
            actionInput.forceActiveFocus()
        } else if (mode === "trash") {
            triggerGlitchShake("危険!!")
            keyScope.forceActiveFocus()
        }
    }

    function commitAction() {
        if (actionMode === "mkdir") {
            const name = actionInput.text.trim()
            if (name !== "") {
                triggerShuchusenImpact("ドン!!", false)
                runShellOp(["mkdir", "-p", currentPath + "/" + name])
                showToast("Created folder: " + name, false)
            }
        } else if (actionMode === "mkfile") {
            const name = actionInput.text.trim()
            if (name !== "") {
                triggerShuchusenImpact("シュッ!", false)
                runShellOp(["touch", currentPath + "/" + name])
                showToast("Created file: " + name, false)
            }
        } else if (actionMode === "rename" && selectedItem) {
            const name = actionInput.text.trim()
            if (name !== "" && name !== selectedItem.name) {
                triggerSfx("シュッ!", false)
                runShellOp(["mv", "-n", selectedItem.path, currentPath + "/" + name])
                showToast("Renamed to: " + name, false)
            }
        } else if (actionMode === "trash") {
            const targets = getTargetPaths()
            if (targets.length > 0) {
                triggerShuchusenImpact("ドン!!", true)
                let pyCode = "import subprocess, sys\nfor p in sys.argv[2:]: subprocess.run(['python3', sys.argv[1], '--trash', p], check=True)\n"
                runShellOp(["python3", "-c", pyCode, root.scriptPath].concat(targets))
                showToast("Moved " + targets.length + " item(s) to Trash", false)
                selectedPaths = []
            }
        }
        actionMode = ""
        keyScope.forceActiveFocus()
    }

    // --- КОПИПАСТА И БУФЕР ОБМЕНА ---
    function copyOrCutTargets(mode) {
        const targets = getTargetPaths()
        if (targets.length === 0) return
        clipboardPaths = targets
        clipboardMode = mode

        let uris = []
        for (let i = 0; i < targets.length; i++) {
            uris.push("file://" + targets[i].replace(/ /g, "%20"))
        }
        const uriPayload = uris.join("\r\n") + "\r\n"
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" | wl-copy --type text/uri-list",
            "sh", uriPayload
        ])

        triggerSfx(mode === "cut" ? "カット!" : "コピー!", false)
        showToast((mode === "cut" ? "Cut " : "Copied ") + targets.length + " item(s) + URI", false)
    }

    function pasteClipboard(asSymlink) {
        if (clipboardPaths.length === 0) {
            pasteFromSystemClipboard()
            return
        }
        const mode = asSymlink ? "link" : clipboardMode
        const pyTransfer = [
            "import os, shutil, sys",
            "mode, dest_dir, sources = sys.argv[1], sys.argv[2], sys.argv[3:]",
            "def unique_dest(d, name):",
            "    cand = os.path.join(d, name)",
            "    if not os.path.exists(cand) and not os.path.islink(cand): return cand",
            "    stem, ext = os.path.splitext(name)",
            "    if os.path.isdir(os.path.join(d, name)) and not ext: stem, ext = name, ''",
            "    n = 1",
            "    while True:",
            "        suffix = '_copy' if n == 1 else f'_copy{n}'",
            "        cand = os.path.join(d, f'{stem}{suffix}{ext}')",
            "        if not os.path.exists(cand) and not os.path.islink(cand): return cand",
            "        n += 1",
            "for src in sources:",
            "    if not os.path.exists(src) and not os.path.islink(src): continue",
            "    base = os.path.basename(src.rstrip('/'))",
            "    if mode == 'cut':",
            "        dst = unique_dest(dest_dir, base)",
            "        shutil.move(src, dst)",
            "    elif mode == 'link':",
            "        dst = unique_dest(dest_dir, base)",
            "        os.symlink(src, dst)",
            "    else:",
            "        dst = unique_dest(dest_dir, base)",
            "        if os.path.isdir(src) and not os.path.islink(src): shutil.copytree(src, dst, symlinks=True)",
            "        else: shutil.copy2(src, dst)"
        ].join("\n")

        triggerShuchusenImpact("ペースト!", false)
        runShellOp(["python3", "-c", pyTransfer, mode, root.currentPath].concat(clipboardPaths))
        showToast((mode === "cut" ? "Moved " : (mode === "link" ? "Linked " : "Pasted ")) + clipboardPaths.length + " item(s)", false)

        if (clipboardMode === "cut" && !asSymlink) {
            clipboardPaths = []
            clipboardMode = ""
        }
    }

    function duplicateSelected() {
        const targets = getTargetPaths()
        if (targets.length === 0) return
        const oldPaths = clipboardPaths
        const oldMode = clipboardMode
        clipboardPaths = targets
        clipboardMode = "copy"
        pasteClipboard(false)
        clipboardPaths = oldPaths
        clipboardMode = oldMode
    }

    function copyPathToSystem(onlyName) {
        if (!selectedItem) return
        const val = onlyName ? selectedItem.name : selectedItem.path
        Quickshell.execDetached(["wl-copy", "--", val])
        triggerSfx("コピー!", false)
        showToast("Copied " + (onlyName ? "name: " : "path: ") + val, false)
    }

    function copyContentToSystem() {
        if (!selectedItem || selectedItem.isDir) return
        if (selectedItem.category === "image") {
            Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", selectedItem.path])
            triggerShuchusenImpact("コピー!", false)
            showToast("Copied PNG image to clipboard", false)
        } else {
            Quickshell.execDetached(["sh", "-c", "wl-copy < \"$1\"", "sh", selectedItem.path])
            triggerSfx("コピー!", false)
            showToast("Copied file content to clipboard", false)
        }
    }

    function pasteFromSystemClipboard() {
        pasteSysProc.targetDir = root.currentPath
        pasteSysProc.running = false
        pasteSysProc.running = true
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
        from: 0.72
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
                        if (root.initialFallbackPending && root.currentPath !== root.homeDir) {
                            root.initialFallbackPending = false
                            root.currentPath = root.homeDir
                            root.saveFmStateNow()
                            root.loadDirectory(root.homeDir, false)
                            return
                        }
                        root.showToast(res.error, true)
                        root.triggerGlitchShake("エラー!")
                        root.pendingReveal = false
                        root.listReveal = 1.0
                        return
                    }
                    root.initialFallbackPending = false
                    root.currentPath = res.path
                    root.parentPath = res.parent
                    root.allItems = res.items
                    root.applyFilter()
                } catch (e) {
                    root.showToast("Parse error", true)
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
            if (exitCode !== 0) {
                root.showToast("Operation failed (" + exitCode + ")", true)
                root.triggerGlitchShake("エラー!")
            }
            root.loadDirectory(root.currentPath, false)
        }
    }

    Process {
        id: pasteSysProc
        property string targetDir: root.currentPath
        command: [
            "sh", "-c",
            "ts=$(date +%Y%m%d_%H%M%S); types=$(wl-paste --list-types 2>/dev/null || true); " +
            "if printf '%s' \"$types\" | grep -q 'image/png'; then " +
            "  out=\"$1/pasted_${ts}.png\"; wl-paste --type image/png > \"$out\" && printf 'Saved %s' \"$(basename \"$out\")\"; " +
            "else " +
            "  out=\"$1/pasted_${ts}.txt\"; wl-paste --no-newline > \"$out\" && printf 'Saved %s' \"$(basename \"$out\")\"; " +
            "fi",
            "sh", targetDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = text.trim()
                if (msg !== "") {
                    root.triggerShuchusenImpact("ペースト!", false)
                    root.showToast(msg, false)
                }
                root.loadDirectory(root.currentPath, false)
            }
        }
    }

// =====================================================================
    // ===  ИНТЕРФЕЙС                                                      ===
    // =====================================================================
    FocusScope {
        id: keyScope
        anchors.centerIn: parent
        width: root.designW
        height: root.designH
        scale: root.fitScale
        transformOrigin: Item.Center
        focus: true

        Keys.onPressed: (event) => {
            const ctrl = Boolean(event.modifiers & Qt.ControlModifier)
            const shift = Boolean(event.modifiers & Qt.ShiftModifier)
            const alt = Boolean(event.modifiers & Qt.AltModifier)

            if (event.key === Qt.Key_Escape) {
                if (root.actionMode !== "") { root.actionMode = ""; event.accepted = true; return }
                if (root.selectedPaths.length > 0) { root.selectedPaths = []; event.accepted = true; return }
                if (root.searchQuery !== "") { root.searchQuery = ""; root.applyFilter(); event.accepted = true; return }
                root.open = false
                event.accepted = true
            } else if (event.key === Qt.Key_Slash) {
                searchInput.forceActiveFocus()
                event.accepted = true
            } else if (event.key === Qt.Key_Backspace && root.parentPath !== "") {
                root.loadDirectory(root.parentPath, true, -1)
                event.accepted = true
            } else if (event.key === Qt.Key_H && ctrl) {
                root.showHidden = !root.showHidden
                root.loadDirectory(root.currentPath, false)
                event.accepted = true
            } else if (event.key === Qt.Key_R && ctrl || event.key === Qt.Key_F5) {
                root.loadDirectory(root.currentPath, true, 1)
                event.accepted = true
            } else if (event.key === Qt.Key_A && ctrl) {
                root.selectAllFiltered()
                event.accepted = true
            } else if (event.key === Qt.Key_Space && root.selectedItem) {
                root.toggleMarkItem(root.selectedItem)
                if (root.selectedIndex < root.filteredItems.length - 1) {
                    root.selectedIndex++
                    root.schedulePreview()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.actionMode === "trash") root.commitAction()
                else root.activateItem(root.selectedItem)
                event.accepted = true
            } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_J && !ctrl && !alt)) {
                root.moveSelection(0, 1)
                event.accepted = true
            } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_K && !ctrl && !alt)) {
                root.moveSelection(0, -1)
                event.accepted = true
            } else if (event.key === Qt.Key_Right || (event.key === Qt.Key_L && !ctrl && !alt)) {
                root.moveSelection(1, 0)
                event.accepted = true
            } else if (event.key === Qt.Key_Left || (event.key === Qt.Key_H && !ctrl && !alt)) {
                root.moveSelection(-1, 0)
                event.accepted = true
            } else if (event.key === Qt.Key_Home) {
                if (root.filteredItems.length > 0) { root.selectedIndex = 0; root.schedulePreview() }
                event.accepted = true
            } else if (event.key === Qt.Key_End) {
                if (root.filteredItems.length > 0) { root.selectedIndex = root.filteredItems.length - 1; root.schedulePreview() }
                event.accepted = true
            } else if (event.key === Qt.Key_F2) {
                root.startAction("rename")
                event.accepted = true
            } else if (event.key === Qt.Key_Delete) {
                root.startAction("trash")
                event.accepted = true
            } else if (event.key === Qt.Key_N && ctrl && shift) {
                root.startAction("mkdir")
                event.accepted = true
            } else if (event.key === Qt.Key_N && ctrl) {
                root.startAction("mkfile")
                event.accepted = true
            } else if (event.key === Qt.Key_D && ctrl) {
                root.duplicateSelected()
                event.accepted = true
            } else if (event.key === Qt.Key_C && ctrl && shift) {
                root.copyPathToSystem(false)
                event.accepted = true
            } else if (event.key === Qt.Key_C && ctrl && alt) {
                root.copyContentToSystem()
                event.accepted = true
            } else if (event.key === Qt.Key_C && alt) {
                root.copyPathToSystem(true)
                event.accepted = true
            } else if (event.key === Qt.Key_C && ctrl) {
                root.copyOrCutTargets("copy")
                event.accepted = true
            } else if (event.key === Qt.Key_X && ctrl) {
                root.copyOrCutTargets("cut")
                event.accepted = true
            } else if (event.key === Qt.Key_V && ctrl && shift) {
                root.pasteFromSystemClipboard()
                event.accepted = true
            } else if (event.key === Qt.Key_L && ctrl && shift) {
                root.pasteClipboard(true)
                event.accepted = true
            } else if (event.key === Qt.Key_V && ctrl) {
                root.pasteClipboard(false)
                event.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: root.r(28)
            color: Qt.alpha(root.cBg, root.panelAlpha)
            border.width: 2
            border.color: root.cMangaBorder
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: ((!root.animWindow || root.open) ? 1.0 : root.mot.openScale) * root.impactScale * root.portalZoom
            transform: Translate {
                x: root.fxHeavy ? root.shakeX : 0
                y: (!root.animWindow || root.open) ? 0 : root.mot.openY
                Behavior on y { NumberAnimation { duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: root.dur(210); easing.type: root.easeStd } }
            Behavior on scale {
                enabled: !shuchusenImpactAnim.running && !portalLaunchAnim.running
                NumberAnimation { duration: root.dur(320); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
            }

            // Единый слой TikTok Edit × Manga (RGB лучи, видоискатели, полутона, катана-блик)
            MangaEditChrome {
                id: fmEditChrome
                accent: root.accent
                radius: container.radius
                isDark: root.isDark
                perfMode: root.perfMode
                fxEnabled: root.fxHeavy
                durMul: root.durMul
                tagText: "DEVX // FILES"
                z: 88
                Connections {
                    target: root
                    function onOpenChanged() {
                        if (root.open) fmEditChrome.triggerImpact();
                    }
                }
            }

            // Хроматические рамки-клоны (Cyan / Crimson) во время Shūchūsen Impact / Glitch
            Rectangle {
                visible: root.fxHeavy && root.chromaticSplit > 0.1
                x: Math.round(-root.chromaticSplit)
                y: 0
                width: parent.width
                height: parent.height
                radius: parent.radius
                color: "transparent"
                border.width: 2
                border.color: Qt.alpha(root.cCyan, 0.72)
                z: 90
            }
            Rectangle {
                visible: root.fxHeavy && root.chromaticSplit > 0.1
                x: Math.round(root.chromaticSplit)
                y: 0
                width: parent.width
                height: parent.height
                radius: parent.radius
                color: "transparent"
                border.width: 2
                border.color: Qt.alpha(root.cCrimson, 0.72)
                z: 90
            }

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
                        border.color: upMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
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
                            onClicked: if (root.parentPath !== "") root.loadDirectory(root.parentPath, true, -1)
                        }
                    }

                    // Интерактивные хлебные крошки пути + колонтитул манги VOL.01 // P.XX
                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.08)
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Row {
                                Layout.fillWidth: true
                                spacing: 2
                                clip: true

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
                                                 : (modelData.path === root.currentPath ? root.glass(root.accent, 0.14) : "transparent")
                                            scale: segMouse.pressed ? 0.94 : ((root.hoverFx && segMouse.containsMouse) ? 1.03 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                            Text {
                                                id: segText
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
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
                                                    root.loadDirectory(modelData.path, true, -1)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: mangaVolTxt.implicitWidth + 14
                                height: 22
                                radius: root.r(10)
                                color: root.glass(root.accent, 0.12)
                                border.width: 1
                                border.color: root.glass(root.accent, 0.35)

                                Text {
                                    id: mangaVolTxt
                                    anchors.centerIn: parent
                                    text: "VOL.01 // P." + root.pad2(Math.max(0, root.selectedIndex + 1)) + "/" + root.pad2(root.filteredItems.length)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                    color: root.accent
                                }
                            }
                        }
                    }

                    // Поиск / фильтр (триггер Territory Grid Expansion при activeFocus)
                    Rectangle {
                        id: searchCapsule
                        Layout.preferredWidth: (searchInput.activeFocus || root.searchQuery !== "") ? 245 : 195
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.72)
                        border.width: searchInput.activeFocus ? 2 : 1
                        border.color: searchInput.activeFocus ? root.accent : root.glass(root.cText, 0.08)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(210); easing.type: root.easeStd } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 6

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
                                onActiveFocusChanged: {
                                    if (activeFocus) {
                                        root.triggerTerritoryExpansion("TERRITORY // SEARCH", "領域展開!")
                                    }
                                }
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

                            Rectangle {
                                visible: root.searchQuery !== ""
                                width: 20; height: 20; radius: 10
                                color: clrSearchM.containsMouse ? root.glass(root.accent, 0.25) : root.glass(root.cText, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    color: clrSearchM.containsMouse ? root.accent : root.cTextDim
                                }
                                MouseArea {
                                    id: clrSearchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = ""
                                        root.searchQuery = ""
                                        root.applyFilter()
                                        keyScope.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }

                    // Сортировка
                    Rectangle {
                        width: 72; height: 38; radius: root.r(19)
                        color: sortMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: sortMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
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
                                root.triggerSfx("シュッ!", false)
                                root.loadDirectory(root.currentPath, false)
                            }
                        }
                    }

                    // Скрытые файлы (триггер Territory Grid Expansion + строб hidden-файлов)
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65))
                        border.width: 1
                        border.color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08))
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
                        border.color: viewMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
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
                                root.triggerReveal(1)
                                root.triggerSfx("バサッ!", false)
                            }
                        }
                    }

                    // Открыть в Yazi (Kitty) с портальным зумом
                    Rectangle {
                        height: 38; width: yaziRow.implicitWidth + 24; radius: root.r(19)
                        color: yaziMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: yaziMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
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
                            onClicked: root.launchExternalWithPortal(["kitty", "-e", "yazi", root.currentPath], "ドン!!")
                        }
                    }

                    // Открыть в Thunar с портальным зумом
                    Rectangle {
                        height: 38; width: thunarRow.implicitWidth + 24; radius: root.r(19)
                        color: thunarMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: thunarMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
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
                            onClicked: root.launchExternalWithPortal(["thunar", root.currentPath], "シュッ!")
                        }
                    }

                    // Кнопка закрытия окна
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: closeMouse.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: closeMouse.containsMouse ? root.cDanger : root.glass(root.cText, 0.08)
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

                // --- ОСНОВНАЯ ЗОНА: MANGA PANEL SPLIT (2px рамки + скошенные зазоры) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    // 1. Левая панель закладок + Док буфера обмена (Фрейм манги 01)
                    Rectangle {
                        id: placesPane
                        Layout.preferredWidth: 210
                        Layout.fillHeight: true
                        radius: root.r(18)
                        color: root.glass(root.cSurface, 0.52)
                        border.width: 2
                        border.color: root.cMangaBorder
                        clip: true

                        // Манга-скринтон (растровые точки на фоне левого фрейма)
                        Canvas {
                            anchors.fill: parent
                            visible: !root.perfMode
                            opacity: 0.045
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const tc = root.cText
                                ctx.fillStyle = Qt.rgba(tc.r, tc.g, tc.b, 1.0).toString()
                                for (let y = 6; y < height; y += 9) {
                                    const shift = ((y / 9) % 2) * 4
                                    for (let x = 6 + shift; x < width; x += 9) {
                                        ctx.beginPath()
                                        ctx.arc(x, y, 1.15, 0, Math.PI * 2)
                                        ctx.fill()
                                    }
                                }
                            }
                            Connections {
                                target: root
                                function onCTextChanged() { parent.requestPaint() }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 10
                                Layout.rightMargin: 8
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4

                                Text {
                                    text: "PLACES"
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    visible: root.selectedPaths.length > 0
                                    text: "MARKED: " + root.selectedPaths.length
                                    color: root.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                }
                            }

                            Repeater {
                                model: root.bookmarks
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: Math.round(35 * root.densK)
                                    radius: root.r(15)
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
                                            root.loadDirectory(modelData.path, true, 1)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Интерактивный док буфера обмена (Copy/Cut + Paste Here)
                            Rectangle {
                                visible: root.clipboardPaths.length > 0
                                Layout.fillWidth: true
                                height: 82
                                radius: root.r(15)
                                color: root.clipboardMode === "cut" ? root.glass(root.cGold, 0.15) : root.glass(root.accent, 0.15)
                                border.width: 1
                                border.color: root.clipboardMode === "cut" ? root.glass(root.cGold, 0.55) : root.glass(root.accent, 0.55)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.clipboardMode === "cut" ? "ゴゴゴ CUT (" + root.clipboardPaths.length + ")" : "COPY (" + root.clipboardPaths.length + ")"
                                            color: root.clipboardMode === "cut" ? root.cGold : root.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "\uf00d"
                                            color: root.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.clipboardPaths = []
                                                    root.clipboardMode = ""
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.clipboardPaths.length === 1
                                              ? root.clipboardPaths[0].split("/").pop()
                                              : (root.clipboardPaths[0].split("/").pop() + " +" + (root.clipboardPaths.length - 1))
                                        elide: Text.ElideRight
                                        color: root.cText
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(11)
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 24
                                        radius: root.r(8)
                                        color: pasteDockM.containsMouse ? root.accent : root.glass(root.accent, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "PASTE HERE (Ctrl+V)"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: pasteDockM.containsMouse ? root.onAccent : root.accent
                                        }
                                        MouseArea {
                                            id: pasteDockM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.pasteClipboard(false)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Скошенный межпанельный зазор 1
                    Canvas {
                        id: gutterCanvas1
                        Layout.preferredWidth: 10
                        Layout.fillHeight: true
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            const bc = root.cMangaBorder
                            const ac = root.accent
                            ctx.strokeStyle = Qt.rgba(bc.r, bc.g, bc.b, 0.55).toString()
                            ctx.lineWidth = 1.5
                            ctx.beginPath()
                            ctx.moveTo(width - 2, 14)
                            ctx.lineTo(2, height - 14)
                            ctx.stroke()
                            ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.7).toString()
                            ctx.fillRect(width * 0.5 - 1.5, 10, 3, 14)
                            ctx.fillRect(width * 0.5 - 1.5, height - 24, 3, 14)
                        }
                        Connections {
                            target: root
                            function onIsDarkChanged() { gutterCanvas1.requestPaint() }
                            function onAccentChanged() { gutterCanvas1.requestPaint() }
                        }
                    }

                    // 2. Центр: Список / Сетка файлов + TERRITORY GRID + SHŪCHŪSEN (Фрейм манги 02)
                    Rectangle {
                        id: centerPanelFrame
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.r(18)
                        color: root.glass(root.cSurface, 0.44)
                        border.width: 2
                        border.color: searchInput.activeFocus ? root.accent : root.cMangaBorder
                        Behavior on border.color { ColorAnimation { duration: root.dur(160) } }
                        clip: true

                        // СЛОЙ TERRITORY GRID EXPANSION (расходится от строки поиска при / и Ctrl+H)
                        Canvas {
                            id: territoryGridCanvas
                            anchors.fill: parent
                            readonly property bool activePulse: root.fxHeavy && root.territoryPulse > 0.001 && root.territoryPulse < 0.999
                            readonly property bool activeAmbient: !root.perfMode && (searchInput.activeFocus || root.showHidden)
                            visible: activePulse || activeAmbient
                            z: 2

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const ac = root.accent
                                const p = root.territoryPulse
                                const pulsing = p > 0.001 && p < 0.999
                                const originX = Math.max(40, width - 95)
                                const originY = 0
                                const maxRadius = Math.hypot(width, height) * 1.1
                                const waveR = pulsing ? (p * maxRadius) : maxRadius

                                // Координатная сетка (36px)
                                const gridAlpha = pulsing ? (0.28 * (1.0 - p * 0.65)) : 0.065
                                ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, gridAlpha).toString()
                                ctx.lineWidth = 1
                                const step = 36

                                ctx.beginPath()
                                for (let x = step; x < width; x += step) {
                                    ctx.moveTo(x, 0)
                                    ctx.lineTo(x, height)
                                }
                                for (let y = step; y < height; y += step) {
                                    ctx.moveTo(0, y)
                                    ctx.lineTo(width, y)
                                }
                                ctx.stroke()

                                // Перекрестия в узлах сетки
                                ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, gridAlpha * 1.6).toString()
                                for (let gx = step; gx < width; gx += step * 2) {
                                    for (let gy = step; gy < height; gy += step * 2) {
                                        ctx.fillRect(gx - 2, gy - 0.5, 5, 1)
                                        ctx.fillRect(gx - 0.5, gy - 2, 1, 5)
                                    }
                                }

                                // Ударная волна расширения территории от строки поиска
                                if (pulsing) {
                                    const ringAlpha = (1.0 - p) * 0.85
                                    ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, ringAlpha).toString()
                                    ctx.lineWidth = 3.0 * (1.0 - p * 0.5)
                                    ctx.beginPath()
                                    ctx.arc(originX, originY, waveR, 0, Math.PI * 2)
                                    ctx.stroke()

                                    // Внутренний эхо-контур волны
                                    if (waveR > 48) {
                                        ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, ringAlpha * 0.45).toString()
                                        ctx.lineWidth = 1.2
                                        ctx.beginPath()
                                        ctx.arc(originX, originY, waveR - 36, 0, Math.PI * 2)
                                        ctx.stroke()
                                    }
                                }
                            }

                            Connections {
                                target: root
                                function onTerritoryPulseChanged() { territoryGridCanvas.requestPaint() }
                                function onAccentChanged() { territoryGridCanvas.requestPaint() }
                                function onShowHiddenChanged() { territoryGridCanvas.requestPaint() }
                            }
                            Connections {
                                target: searchInput
                                function onActiveFocusChanged() { territoryGridCanvas.requestPaint() }
                            }
                        }

                        // Телеметрия активной территории в углу
                        Rectangle {
                            visible: !root.perfMode && (searchInput.activeFocus || root.showHidden)
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 10
                            width: terrTagTxt.implicitWidth + 14
                            height: 20
                            radius: root.r(6)
                            color: root.glass(root.cBg, 0.82)
                            border.width: 1
                            border.color: root.glass(root.accent, 0.55)
                            z: 30

                            Text {
                                id: terrTagTxt
                                anchors.centerIn: parent
                                text: searchInput.activeFocus ? "TERRITORY // SEARCH" : "TERRITORY // HIDDEN"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(8)
                                font.bold: true
                                color: root.accent
                            }
                        }

                        Item {
                            anchors.fill: parent
                            z: 5
                            opacity: (root.tabKind === "none" && !root.fxHeavy) ? 1.0 : root.listReveal
                            scale: root.tabKind === "zoom" ? (0.95 + 0.05 * root.listReveal) : 1.0
                            transform: Translate {
                                x: (root.tabKind === "slideX" || root.fxHeavy) ? Math.round((1.0 - root.listReveal) * 20 * root.navDir) : 0
                                y: root.tabKind === "slideUp" ? Math.round((1.0 - root.listReveal) * 10) : 0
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

                        // СЛОЙ SHŪCHŪSEN (集中線 — 48 радиальных линий скорости по периметру)
                        Canvas {
                            id: shuchusenCanvas
                            anchors.fill: parent
                            visible: root.fxHeavy && root.shuchusenAlpha > 0.01
                            opacity: root.shuchusenAlpha
                            z: 40

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const cx = width * 0.5
                                const cy = height * 0.5
                                const maxR = Math.hypot(cx, cy)
                                const lineCount = 48
                                const prog = root.shuchusenProgress
                                const tc = root.isDark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0.05, 0.05, 0.08, 0.85)
                                ctx.fillStyle = tc.toString()

                                for (let i = 0; i < lineCount; i++) {
                                    const baseAngle = (i / lineCount) * Math.PI * 2
                                    const jitter = ((i * 37) % 10) * 0.004
                                    const ang = baseAngle + jitter
                                    const innerFactor = 0.52 + ((i * 19) % 10) * 0.022
                                    const innerR = maxR * (innerFactor - prog * 0.14)
                                    const outerR = maxR * 1.05
                                    const halfSpread = 0.005 + ((i * 13) % 5) * 0.0022

                                    ctx.beginPath()
                                    ctx.moveTo(cx + Math.cos(ang) * innerR, cy + Math.sin(ang) * innerR)
                                    ctx.lineTo(cx + Math.cos(ang - halfSpread) * outerR, cy + Math.sin(ang - halfSpread) * outerR)
                                    ctx.lineTo(cx + Math.cos(ang + halfSpread) * outerR, cy + Math.sin(ang + halfSpread) * outerR)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                            }

                            Connections {
                                target: root
                                function onShuchusenProgressChanged() { shuchusenCanvas.requestPaint() }
                            }
                        }

                        // ВСПЛЫВАЮЩИЙ KATAKANA SFX BADGE
                        Rectangle {
                            id: katakanaSfxBadge
                            visible: root.fxHeavy && root.sfxProgress > 0.001 && root.sfxProgress < 0.999 && root.sfxText !== ""
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 18
                            width: sfxLbl.implicitWidth + 24
                            height: 36
                            radius: root.r(8)
                            color: root.sfxDanger ? root.cDanger : (root.isDark ? "#ffffff" : "#101114")
                            border.width: 2
                            border.color: root.sfxDanger ? "#ffffff" : root.accent
                            rotation: -4.5
                            scale: root.sfxProgress < 0.25
                                   ? (0.65 + (root.sfxProgress / 0.25) * 0.45)
                                   : (1.10 - ((root.sfxProgress - 0.25) / 0.75) * 0.12)
                            opacity: root.sfxProgress > 0.65 ? (1.0 - (root.sfxProgress - 0.65) / 0.35) : 1.0
                            z: 50

                            Text {
                                id: sfxLbl
                                anchors.centerIn: parent
                                text: root.sfxText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(15)
                                font.bold: true
                                color: root.sfxDanger ? "#ffffff" : (root.isDark ? "#101114" : "#ffffff")
                            }
                        }
                    }

                    // Скошенный межпанельный зазор 2 (появляется вместе с Preview)
                    Canvas {
                        id: gutterCanvas2
                        Layout.preferredWidth: 10
                        Layout.fillHeight: true
                        visible: previewPane.visible
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            const bc = root.cMangaBorder
                            const ac = root.accent
                            ctx.strokeStyle = Qt.rgba(bc.r, bc.g, bc.b, 0.55).toString()
                            ctx.lineWidth = 1.5
                            ctx.beginPath()
                            ctx.moveTo(2, 14)
                            ctx.lineTo(width - 2, height - 14)
                            ctx.stroke()
                            ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.7).toString()
                            ctx.fillRect(width * 0.5 - 1.5, 10, 3, 14)
                            ctx.fillRect(width * 0.5 - 1.5, height - 24, 3, 14)
                        }
                        Connections {
                            target: root
                            function onIsDarkChanged() { gutterCanvas2.requestPaint() }
                            function onAccentChanged() { gutterCanvas2.requestPaint() }
                        }
                    }

                    // 3. Правая панель предпросмотра: FLOATING MANGA FRAME (-2.2° -> 0°, OutBack)
                    Item {
                        id: previewPane
                        Layout.preferredWidth: root.selectedItem !== null ? 324 : 0
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 4
                        clip: false
                        z: 15

                        Behavior on Layout.preferredWidth {
                            NumberAnimation {
                                duration: root.dur(270)
                                easing.type: root.easeEmph
                                easing.overshoot: Math.min(1.35, root.overshoot)
                            }
                        }

                        Rectangle {
                            id: floatingPreviewFrame
                            anchors.fill: parent
                            radius: root.r(18)
                            color: root.glass(root.cSurface, 0.72)
                            border.width: 2
                            border.color: root.cMangaBorder
                            clip: true

                            x: root.fxHeavy ? root.previewFlyX : 0
                            scale: root.fxHeavy ? root.previewFlyScale : 1.0
                            rotation: root.fxHeavy ? root.previewTilt : 0
                            opacity: root.selectedItem !== null ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: root.dur(170) } }

                            // Указатель-хвостик реплики манги на левой границе Preview
                            Canvas {
                                id: speechTailCanvas
                                x: 0
                                y: Math.max(24, Math.min(parent.height - 44, root.speechPointerY))
                                width: 10
                                height: 18
                                visible: !root.gridView && root.selectedItem !== null
                                z: 10
                                Behavior on y {
                                    enabled: root.fxHeavy
                                    SpringAnimation { spring: 4.5; damping: 0.36 }
                                }
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    const ac = root.accent
                                    ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.9).toString()
                                    ctx.beginPath()
                                    ctx.moveTo(0, 9)
                                    ctx.lineTo(10, 1)
                                    ctx.lineTo(10, 17)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                                Connections {
                                    target: root
                                    function onAccentChanged() { speechTailCanvas.requestPaint() }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                Text {
                                    Layout.fillWidth: true
                                    text: root.selectedItem ? root.selectedItem.name : ""
                                    wrapMode: Text.WrapAnywhere
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    color: root.cText
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(14)
                                    font.bold: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.maximumWidth: catBadgeTxt.implicitWidth + 16
                                        Layout.preferredHeight: 22
                                        radius: root.r(8)
                                        color: root.glass(root.categoryColor(root.selectedItem), 0.18)
                                        Text {
                                            id: catBadgeTxt
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight
                                            text: root.selectedItem ? (root.selectedItem.category.toUpperCase() + " · " + root.selectedItem.sizeText) : ""
                                            color: root.categoryColor(root.selectedItem)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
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

                                // Карточка телеметрии для папок / медиа / архивов / PDF
                                Rectangle {
                                    visible: root.selectedItem !== null && root.selectedItem.category !== "image" && root.selectedItem.category !== "code" && root.selectedItem.category !== "text"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: root.r(14)
                                    color: root.glass(root.cBg, 0.52)
                                    border.width: 1
                                    border.color: root.glass(root.cText, 0.06)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 28
                                        spacing: 10

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: root.selectedItem ? root.iconFor(root.selectedItem) : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 42
                                            color: root.categoryColor(root.selectedItem)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: root.selectedItem ? root.selectedItem.path : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            color: root.cTextDim
                                            wrapMode: Text.WrapAnywhere
                                            maximumLineCount: 3
                                            elide: Text.ElideMiddle
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: root.r(10)
                                                color: cpPathM.containsMouse ? root.glass(root.accent, 0.22) : root.glass(root.cSurface, 0.85)
                                                border.width: 1; border.color: root.glass(root.accent, 0.4)
                                                Text { id: cpPathLbl; anchors.centerIn: parent; text: "Copy Path"; elide: Text.ElideRight; font.family: root.fontUi; font.pixelSize: root.fs(10); color: root.accent; font.bold: true }
                                                MouseArea { id: cpPathM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyPathToSystem(false) }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: root.r(10)
                                                color: cpNameM.containsMouse ? root.glass(root.accent, 0.22) : root.glass(root.cSurface, 0.85)
                                                border.width: 1; border.color: root.glass(root.cText, 0.1)
                                                Text { id: cpNameLbl; anchors.centerIn: parent; text: "Copy Name"; elide: Text.ElideRight; font.family: root.fontUi; font.pixelSize: root.fs(10); color: root.cText }
                                                MouseArea { id: cpNameM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyPathToSystem(true) }
                                            }
                                        }
                                    }
                                }

                                // Быстрые действия над файлом и буфером (6 кнопок)
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 3
                                    columnSpacing: 6
                                    rowSpacing: 6

                                    Repeater {
                                        model: [
                                            { label: "New Dir",  action: "mkdir",  danger: false },
                                            { label: "New File", action: "mkfile", danger: false },
                                            { label: "Rename",   action: "rename", danger: false },
                                            { label: "Copy",     action: "copy",   danger: false },
                                            { label: "Clone",    action: "clone",  danger: false },
                                            { label: "Trash",    action: "trash",  danger: true  }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            height: 32; radius: root.r(11)
                                            color: actMouse.containsMouse
                                                   ? root.glass(modelData.danger ? root.cDanger : root.accent, 0.18)
                                                   : root.glass(root.cBg, 0.55)
                                            border.width: 1
                                            border.color: actMouse.containsMouse
                                                          ? (modelData.danger ? root.cDanger : root.accent)
                                                          : root.glass(root.cText, 0.08)
                                            scale: actMouse.pressed ? 0.94 : ((root.hoverFx && actMouse.containsMouse) ? 1.03 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on border.color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.label
                                                color: (modelData.danger && actMouse.containsMouse) ? root.cDanger : root.cText
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(10)
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: actMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.action === "copy") root.copyOrCutTargets("copy")
                                                    else if (modelData.action === "clone") root.duplicateSelected()
                                                    else root.startAction(modelData.action)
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
                    visible: root.actionMode !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.actionMode !== "" ? 40 : 0
                    height: 40
                    radius: root.r(16)
                    color: root.glass(root.cSurface, 0.65)
                    border.width: 2
                    border.color: root.actionMode !== ""
                                  ? (root.actionMode === "trash" ? root.cDanger : root.accent)
                                  : (root.statusError !== "" ? root.cDanger : (root.statusToast !== "" ? root.cSuccess : root.cMangaBorder))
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
                                  : (root.statusToast !== "" ? ("◆ " + root.statusToast)
                                  : (root.filteredItems.length + " items · Space: Mark · Ctrl+C/X/V: URI · Ctrl+Shift+C: Path · Ctrl+D: Clone · Ctrl+Shift+V: Paste Clip"))
                            color: root.statusError !== "" ? root.cDanger : (root.statusToast !== "" ? root.cSuccess : root.cTextDim)
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: root.statusError !== "" || root.statusToast !== ""
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.actionMode === "mkdir" || root.actionMode === "mkfile" || root.actionMode === "rename"
                            text: root.actionMode === "mkdir" ? "New folder:" : (root.actionMode === "mkfile" ? "New file:" : "Rename to:")
                            color: root.accent
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: true
                        }
                        TextInput {
                            id: actionInput
                            visible: root.actionMode === "mkdir" || root.actionMode === "mkfile" || root.actionMode === "rename"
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
                                text: root.selectedPaths.length > 1
                                      ? ("Move " + root.selectedPaths.length + " marked items to Trash?")
                                      : (root.selectedItem ? ("Move '" + root.selectedItem.name + "' to Trash?") : "")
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

            // 60ms MONOCHROME IMPACT FRAME OVERLAY (поверх всего окна)
            Rectangle {
                anchors.fill: parent
                color: root.isDark ? "#ffffff" : "#000000"
                opacity: root.impactFlash
                visible: false
                z: 100
            }
        }
    }

    // =====================================================================
    // ===  ЛЕНИВЫЕ КОМПОНЕНТЫ СПИСКА И СЕТКИ + MANGA CLONE AFTERIMAGE      ===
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

            onCurrentIndexChanged: {
                if (currentIndex >= 0) {
                    positionViewAtIndex(currentIndex, ListView.Contain)
                    if (currentItem) root.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
                }
            }
            onContentYChanged: {
                if (currentItem) root.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: listHighlightHost
                x: 0
                y: 0
                width: fileList.width
                height: fileList.height
                visible: root.selectedIndex >= 0
                readonly property real targetY: fileList.currentItem ? fileList.currentItem.y : 0
                readonly property real rowH: Math.round(38 * root.densK)

                // Клон-шлейф #3 (дальний малиновый контур, высокий damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCrimson
                    scale: 0.975
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.abs(y - listHighlightHost.targetY) / 44.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 }
                    }
                }

                // Клон-шлейф #2 (средний циановый контур, средний damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCyan
                    scale: 0.988
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.abs(y - listHighlightHost.targetY) / 34.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 }
                    }
                }

                // Клон-шлейф #1 (ближний акцентный контур, быстрый damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: root.glass(root.accent, 0.10)
                    border.width: 2
                    border.color: root.accent
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.abs(y - listHighlightHost.targetY) / 24.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 }
                    }
                }

                // Ведущая плашка выделения
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                    border.width: root.selKind === "outline" ? 1 : 0
                    border.color: root.accent
                    Behavior on y {
                        enabled: !root.perfMode && root.durMul > 0
                        SpringAnimation { spring: 5.8; damping: 0.31; mass: 0.50 }
                    }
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
                id: rowDelegate
                required property var modelData
                required property int index
                width: fileList.width
                height: Math.round(38 * root.densK)
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isMarked: root.isPathMarked(modelData.path)
                readonly property bool isCut: root.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)
                readonly property color selDim: (isSel && root.selKind === "fill") ? root.onAccent : root.cTextDim

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? root.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && root.fxHeavy) hiddenStrobeAnim.restart()
                }
                NumberAnimation { id: hiddenStrobeAnim; target: rowDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(12)
                    color: isMarked
                           ? root.glass(root.accent, 0.12)
                           : ((!isSel && rowMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: root.glass(root.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 18
                    radius: 1.5
                    color: (isSel && root.selKind === "fill") ? root.onAccent : root.categoryColor(modelData)
                    opacity: isSel ? 1.0 : 0.75
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 13
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        visible: isMarked
                        text: "◆"
                        color: (isSel && root.selKind === "fill") ? root.onAccent : root.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(10)
                    }

                    Text {
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : root.categoryColor(modelData)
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
                        opacity: modelData.hidden ? 0.72 : 1.0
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
                    onClicked: (mouse) => {
                        if (mouse.modifiers & Qt.ControlModifier) {
                            root.toggleMarkItem(modelData)
                        }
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
            readonly property int cols: Math.max(1, Math.floor(width / 116))
            cellWidth: Math.floor(width / cols)
            cellHeight: 100
            cacheBuffer: 280
            model: root.filteredItems
            currentIndex: root.selectedIndex
            clip: true

            onColsChanged: root.gridCols = cols
            Component.onCompleted: {
                root.gridCols = cols
                if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)
            }

            NumberAnimation {
                id: gridScrollAnim
                target: fileGrid
                property: "contentY"
                duration: root.dur(145)
                easing.type: Easing.OutCubic
            }

            onCurrentIndexChanged: {
                if (currentIndex < 0) return
                if (root.perfMode || root.durMul <= 0) {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                    return
                }
                const row = Math.floor(currentIndex / Math.max(1, cols))
                const rowTop = row * cellHeight
                const rowBottom = rowTop + cellHeight
                const maxY = Math.max(0, contentHeight - height)
                let targetY = -1
                if (rowTop < contentY) {
                    targetY = Math.max(0, rowTop - 6)
                } else if (rowBottom > contentY + height) {
                    targetY = Math.min(maxY, rowBottom - height + 6)
                }
                if (targetY >= 0 && Math.abs(targetY - contentY) > 1) {
                    gridScrollAnim.stop()
                    gridScrollAnim.to = targetY
                    gridScrollAnim.start()
                } else {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                }
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: gridHighlightHost
                x: 0
                y: 0
                width: fileGrid.width
                height: fileGrid.height
                visible: root.selectedIndex >= 0
                readonly property real targetX: fileGrid.currentItem ? fileGrid.currentItem.x : 0
                readonly property real targetY: fileGrid.currentItem ? fileGrid.currentItem.y : 0

                // Клон-шлейф #3 (малиновый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCrimson
                    scale: 0.96
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 60.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                }

                // Клон-шлейф #2 (циановый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCyan
                    scale: 0.98
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 48.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                }

                // Клон-шлейф #1 (акцентный контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: root.glass(root.accent, 0.10)
                    border.width: 2
                    border.color: root.accent
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 36.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                }

                // Ведущая карточка выделения
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                    border.width: root.selKind === "outline" ? 1 : 0
                    border.color: root.accent
                    scale: root.gridPulseScale
                    transformOrigin: Item.Center
                    transform: Translate { x: root.gridKickX; y: root.gridKickY }
                    Behavior on x { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                    Behavior on y { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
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
                id: gridDelegate
                required property var modelData
                required property int index
                width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isMarked: root.isPathMarked(modelData.path)
                readonly property bool isCut: root.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? root.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && root.fxHeavy) gridStrobeAnim.restart()
                }
                NumberAnimation { id: gridStrobeAnim; target: gridDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp
                scale: (!root.perfMode && root.durMul > 0 && isSel) ? 1.035 : ((root.hoverFx && gridMouse.containsMouse) ? 1.02 : 1.0)
                transformOrigin: Item.Center
                Behavior on scale { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 6.5; damping: 0.45; mass: 0.45 } }

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(16)
                    color: isMarked
                           ? root.glass(root.accent, 0.12)
                           : ((!isSel && gridMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: root.glass(root.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                Text {
                    visible: isMarked
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 7
                    text: "◆"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: root.fs(10)
                    color: (isSel && root.selKind === "fill") ? root.onAccent : root.accent
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : root.categoryColor(modelData)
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
                        opacity: modelData.hidden ? 0.72 : 1.0
                    }
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.modifiers & Qt.ControlModifier) {
                            root.toggleMarkItem(modelData)
                        }
                        root.selectedIndex = index
                        root.schedulePreview()
                    }
                    onDoubleClicked: root.activateItem(modelData)
                }
            }
        }
    }
}