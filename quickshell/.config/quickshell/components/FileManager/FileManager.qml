import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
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
    property bool showWindowControls: true
    property bool winMaximized: false
    property bool morphingToEditor: false
    property string _pendingSelectFilePath: ""
    function toggleWinMaximize() { winMaximized = !winMaximized; }
    function focusMainKeys() { keyScope.forceActiveFocus(); }

    function currentWindowRect() {
        const sw = root.screen ? root.screen.width : 1920;
        const sh = root.screen ? root.screen.height : 1200;
        const w = root.implicitWidth;
        const h = root.implicitHeight;
        return {
            x: Math.round((sw - w) * 0.5),
            y: Math.round((sh - h) * 0.5),
            width: w,
            height: h
        };
    }

    function morphIntoEditor(item) {
        if (!item || item.isDir) return false;
        if (!EditorService.isLikelyEditableFile(item.path, item.category)) return false;
        morphingToEditor = true;
        EditorService.openFromFileManager(item.path, currentWindowRect(), currentPath);
        open = false;
        return true;
    }

    function morphIntoStudio(studioId, item) {
        if (!item || item.isDir || !studioId) return false;
        if (studioId === "CodeEditor") return morphIntoEditor(item);
        morphingToEditor = true;
        StudioRouter.openStudioFromFileManager(studioId, item.path, currentWindowRect(), currentPath);
        open = false;
        return true;
    }

    function runHoverOption(opt, item) {
        if (!opt || !item) return;
        if (opt.action === "extract_here") {
            triggerSfx("シュッ!", false);
            showToast("Извлечение архива...", false);
            StudioRouter.extractArchiveHere(item.path);
        } else if (opt.action === "editor") {
            morphIntoEditor(item);
        } else if (opt.action === "studio") {
            morphIntoStudio(opt.id, item);
        }
    }

    function restoreFromEditor(dirPath, filePath) {
        morphingToEditor = false;
        _pendingSelectFilePath = filePath || "";
        open = true;
        nowMs = Date.now();
        uiCfgFile.reload();
        if (dirPath && dirPath !== "" && dirPath !== currentPath) {
            loadDirectory(dirPath, false);
        } else {
            loadDirectory(currentPath, false);
        }
        keyScope.forceActiveFocus();
    }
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
    property var studioPeekData: null
    property bool studioPeekLoading: false
    readonly property string studioPeekScript: homeDir + "/.config/quickshell/scripts/studio_peek.py"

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
    readonly property real fitScale: {
        const sw = root.screen ? root.screen.width : 1920;
        const sh = root.screen ? root.screen.height : 1200;
        if (root.winMaximized) {
            return Math.max(0.42, Math.min((sw * 0.96) / designW, (sh * 0.94) / designH));
        }
        return Math.max(0.42, Math.min((sw * 0.88) / designW, (sh * 0.88) / designH, root.winScale));
    }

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
        morphingToEditor = false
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
        let nextSel = filteredItems.length > 0 ? 0 : -1
        if (_pendingSelectFilePath !== "" && filteredItems.length > 0) {
            for (let i = 0; i < filteredItems.length; i++) {
                if (filteredItems[i].path === _pendingSelectFilePath) {
                    nextSel = i
                    break
                }
            }
            _pendingSelectFilePath = ""
        }
        selectedIndex = nextSel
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

    function isStudioPeekable(item) {
        if (!item || item.isDir) return false
        const r = StudioRouter.routeOptionsForFile(item.path, item.category, item.size || 0)
        for (let i = 0; i < r.options.length; i++) {
            if (r.options[i].action === "studio") return true
        }
        return false
    }

    function schedulePreview() {
        previewTimer.stop()
        if (!selectedItem) {
            previewLoading = false
            previewText = ""
            studioPeekLoading = false
            studioPeekData = null
            return
        }
        const wantsPeek = isStudioPeekable(selectedItem)
        const wantsText = (selectedItem.category === "code" || selectedItem.category === "text")
        if (!wantsPeek) {
            studioPeekLoading = false
            studioPeekData = null
        } else {
            studioPeekLoading = true
        }
        if (!wantsText) {
            previewLoading = false
            previewText = ""
        } else {
            previewLoading = true
        }
        if (wantsPeek || wantsText) previewTimer.restart()
    }

    function updatePreview() {
        previewTimer.stop()
        if (!selectedItem) {
            previewLoading = false
            previewText = ""
            studioPeekLoading = false
            studioPeekData = null
            return
        }
        const wantsPeek = isStudioPeekable(selectedItem)
        const wantsText = (selectedItem.category === "code" || selectedItem.category === "text")
        if (wantsPeek) {
            studioPeekLoading = true
            studioPeekProc.targetPath = selectedItem.path
            studioPeekProc.running = false
            studioPeekProc.running = true
        } else {
            studioPeekLoading = false
            studioPeekData = null
        }
        if (wantsText) {
            previewLoading = true
            previewProc.targetPath = selectedItem.path
            previewProc.running = false
            previewProc.running = true
        } else {
            previewLoading = false
            previewText = ""
        }
    }

    function activateItem(item) {
        if (!item) return
        if (item.isDir) {
            searchQuery = ""
            loadDirectory(item.path, true, 1)
            return
        }
        if (StudioRouter.openSmartFromFileManager(item.path, item.category, item.size || 0, currentWindowRect(), currentPath)) {
            morphingToEditor = true
            open = false
            return
        }
        if (EditorService.isLikelyEditableFile(item.path, item.category)) {
            morphIntoEditor(item)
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
            bottomBar.actionInput.text = selectedItem.name
            bottomBar.actionInput.forceActiveFocus()
            bottomBar.actionInput.selectAll()
        } else if (mode === "mkdir" || mode === "mkfile") {
            bottomBar.actionInput.text = ""
            bottomBar.actionInput.forceActiveFocus()
        } else if (mode === "trash") {
            triggerGlitchShake("危険!!")
            keyScope.forceActiveFocus()
        }
    }

    function commitAction() {
        if (actionMode === "mkdir") {
            const name = bottomBar.actionInput.text.trim()
            if (name !== "") {
                triggerShuchusenImpact("ドン!!", false)
                runShellOp(["mkdir", "-p", currentPath + "/" + name])
                showToast("Created folder: " + name, false)
            }
        } else if (actionMode === "mkfile") {
            const name = bottomBar.actionInput.text.trim()
            if (name !== "") {
                triggerShuchusenImpact("シュッ!", false)
                runShellOp(["touch", currentPath + "/" + name])
                showToast("Created file: " + name, false)
            }
        } else if (actionMode === "rename" && selectedItem) {
            const name = bottomBar.actionInput.text.trim()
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
        id: studioPeekProc
        property string targetPath: ""
        command: ["python3", root.studioPeekScript, "--peek", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.studioPeekLoading = false
                if (!root.selectedItem || root.selectedItem.path !== studioPeekProc.targetPath) return
                try {
                    const res = JSON.parse((this.text || "").trim() || "{}")
                    root.studioPeekData = (res && res.ok) ? res : null
                } catch (e) {
                    root.studioPeekData = null
                }
            }
        }
    }

    Connections {
        target: StudioRouter
        function onStatusMessageEmitted(msg, isErr) {
            if (!root.open) return
            root.showToast(msg, isErr)
            if (!isErr) root.loadDirectory(root.currentPath, false)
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
                topBar.searchInput.forceActiveFocus()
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
            scale: ((!root.animWindow || root.open || root.morphingToEditor) ? 1.0 : root.mot.openScale) * root.impactScale * root.portalZoom
            transform: Translate {
                x: root.fxHeavy ? root.shakeX : 0
                y: (!root.animWindow || root.open || root.morphingToEditor) ? 0 : root.mot.openY
                Behavior on y { NumberAnimation { duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: root.morphingToEditor ? 110 : root.dur(210); easing.type: root.easeStd } }
            Behavior on scale {
                enabled: !shuchusenImpactAnim.running && !portalLaunchAnim.running
                NumberAnimation { duration: root.dur(320); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
            }

            // Единый слой TikTok Edit × Manga (RGB лучи, видоискатели, полутона, катана-блик)
            MangaEditChrome_UI {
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
                FileManagerTopBar_UI {
                    id: topBar
                    host: root
                    keyFocusTarget: keyScope
                }

                // --- ОСНОВНАЯ ЗОНА: MANGA PANEL SPLIT (2px рамки + скошенные зазоры) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    // 1. Левая панель закладок + Док буфера обмена (Фрейм манги 01)
                    FileManagerSidebar_UI {
                        id: sidebarPane
                        host: root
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
                        border.color: topBar.searchInput.activeFocus ? root.accent : root.cMangaBorder
                        Behavior on border.color { ColorAnimation { duration: root.dur(160) } }
                        clip: true

                        // СЛОЙ TERRITORY GRID EXPANSION (расходится от строки поиска при / и Ctrl+H)
                        Canvas {
                            id: territoryGridCanvas
                            anchors.fill: parent
                            readonly property bool activePulse: root.fxHeavy && root.territoryPulse > 0.001 && root.territoryPulse < 0.999
                            readonly property bool activeAmbient: !root.perfMode && (topBar.searchInput.activeFocus || root.showHidden)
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
                                target: topBar.searchInput
                                function onActiveFocusChanged() { territoryGridCanvas.requestPaint() }
                            }
                        }

                        // Телеметрия активной территории в углу
                        Rectangle {
                            visible: !root.perfMode && (topBar.searchInput.activeFocus || root.showHidden)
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
                                text: topBar.searchInput.activeFocus ? "TERRITORY // SEARCH" : "TERRITORY // HIDDEN"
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

                    FileManagerPreview_UI {
                        id: previewPaneUi
                        host: root
                    }
                    }
                }

                // --- НИЖНЯЯ ПАНЕЛЬ ДЕЙСТВИЙ / СТАТУСА ---
                FileManagerBottomBar_UI {
                    id: bottomBar
                    host: root
                    keyFocusTarget: keyScope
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
        FileManagerListView_UX { host: root }
    }

    Component {
        id: gridViewComp
        FileManagerGridView_UX { host: root }
    }
}