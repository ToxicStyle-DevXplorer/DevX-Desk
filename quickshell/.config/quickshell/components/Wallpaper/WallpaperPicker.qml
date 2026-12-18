import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

PanelWindow {
    id: wallWindow
    property alias keyScope: keyScope

    visible: SystemState.wallpaperPickerOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: peekMode ? "#14000000" : "#A604060A"
    Behavior on color { ColorAnimation { duration: wallWindow.dur(150) } }

    // =========================================================================
    // ТОЛЬКО ЭТИ ДВЕ ДИРЕКТОРИИ СКАНИРУЮТСЯ ПИКЕРОМ
    // =========================================================================
    readonly property var wallpaperDirs: {
        let base = SystemState.cfgWallpaperDir || (Quickshell.env("HOME") + "/Pictures/Wallpapers");
        let live = Quickshell.env("HOME") + "/Pictures/LiveWallpapers";
        return base === live ? [base] : [base, live];
    }

    // =========================================================================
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
    property color sysBgCard: Theme.bgCard
    property color sysBgElevated: Theme.bgElevated
    property color sysAccent: Theme.accentPrimary
    property color sysText: Theme.textPrimary
    property color sysSubtext: Theme.textSecondary
    property color sysBorder: Theme.borderDefault
    property color sysBorderActive: Theme.borderActive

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
        if (sty.id === "system" && isDark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext }
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }) : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" })
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: (sty.id === "system" && isDark && !dynamicColor) ? sysBgElevated : Qt.lighter(pal.surface, isDark ? 1.18 : 0.95)
    readonly property color cAccent: accent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: (sty.id === "system" && isDark && !dynamicColor) ? sysBorder : glass(pal.text, 0.14)
    readonly property color cBorderActive: (sty.id === "system" && isDark && !dynamicColor) ? sysBorderActive : Qt.alpha(accent, 0.48)
    readonly property color onAccent: onColor(accent)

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
            if (d[k] !== undefined && d[k] !== null) wallWindow[k] = d[k]
        }
    }

    FileView {
        id: uiCfgFile
        path: wallWindow.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { wallWindow.applyUiCfg(JSON.parse(text().trim() || "{}")) } catch (e) {}
        }
    }

    // СОСТОЯНИЕ И ДАННЫЕ
    // =========================================================================
    property var allWallpapers: []
    property var wallpapers: []
    property var filterClusters: []
    property var pendingWallpapers: []
    property var pendingClusters: []
    property int scanQueueIndex: 0

    property int currentIndex: 0
    property int hoveredIndex: -1
    property string selectedClusterHex: ""
    property string searchQuery: ""
    property bool searchOpen: false
    property bool peekMode: false
    property bool isScanning: false
    property bool isCropping: false

    // Состояние удаления, избранного и фильтрации
    property bool confirmDelete: false
    property string deleteTargetPath: ""
    property var favoritePaths: ({})
    property bool onlyFavorites: false
    property string mediaFilter: "all" // "all" | "static" | "live"
    property string statusFlashText: ""

    // Состояние плавного перехода в Hero Preview
    property string heroPrevThumb: ""
    property string heroCurrThumb: ""
    property string heroCurrAnimPath: ""
    property bool heroCurrIsAnim: false
    property real heroTransitionProgress: 1.0

    // Выбор акцента и параметров Matugen ("" = AUTO по первому цвету обоев)
    property string selectedAccentHex: ""
    readonly property var matugenSchemes: [
        { label: "FIDELITY",   value: "scheme-fidelity" },
        { label: "VIBRANT",    value: "scheme-vibrant" },
        { label: "EXPRESSIVE", value: "scheme-expressive" },
        { label: "TONAL",      value: "scheme-tonal-spot" },
        { label: "MONOCHROME", value: "scheme-monochrome" }
    ]
    property int schemeIndex: 0
    property bool userOverrodeScheme: false
    property string matugenMode: "dark"

    // Информация о мониторе и воркспейсах
    readonly property string monitorName: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
                                          ? Hyprland.focusedMonitor.name
                                          : ((wallWindow.screen && wallWindow.screen.name) ? wallWindow.screen.name : "")
    readonly property int monitorWidth: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.width > 0)
                                        ? Hyprland.focusedMonitor.width
                                        : ((wallWindow.screen && wallWindow.screen.width > 0)
                                           ? Math.round(wallWindow.screen.width * (wallWindow.screen.devicePixelRatio || 1))
                                           : 1920)
    readonly property int monitorHeight: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.height > 0)
                                         ? Hyprland.focusedMonitor.height
                                         : ((wallWindow.screen && wallWindow.screen.height > 0)
                                            ? Math.round(wallWindow.screen.height * (wallWindow.screen.devicePixelRatio || 1))
                                            : 1200)

    readonly property var transitionEffects: ["grow", "wipe", "fade", "outer", "wave"]
    property int transitionIndex: 0
    readonly property string currentTransition: transitionEffects[transitionIndex]
    property int targetWorkspace: 0
    property var wsWallpaperMap: ({})
    property string defaultGlobalWallpaper: ""
    property string lastSelectedWall: ""
    property string currentSystemWall: ""
    property bool pendingRestoreLastWall: true
    property bool isRestoringWallIndex: false
    property bool userNavigatedSinceOpen: false
    property bool wsCacheLoaded: false

    readonly property string analyzerScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/wall_analyzer.py"
    readonly property var activeItem: (currentIndex >= 0 && currentIndex < wallpapers.length) ? wallpapers[currentIndex] : null
    readonly property var activePalette: (activeItem && activeItem.palette) ? activeItem.palette : []
    readonly property string previewAccent: selectedAccentHex !== ""
                                            ? selectedAccentHex
                                            : (activePalette.length > 0 ? String(activePalette[0]) : wallWindow.cAccent)
    readonly property bool isActiveFavorite: Boolean(activeItem && activeItem.path && favoritePaths[activeItem.path])

    function syncHeroPreview() {
        let rawThumb = activeItem ? (activeItem.thumbPath || (!activeItem.isVideo ? activeItem.path : "")) : "";
        let nextThumb = (activeItem && !activeItem.broken && rawThumb)
                        ? ("file://" + rawThumb)
                        : "";
        let nextIsAnim = Boolean(activeItem && activeItem.isAnimated && !activeItem.broken);
        let nextAnimPath = nextIsAnim ? ("file://" + activeItem.path) : "";

        if (nextThumb === heroCurrThumb && nextAnimPath === heroCurrAnimPath) return;

        heroPrevThumb = heroCurrThumb;
        heroCurrThumb = nextThumb;
        heroCurrIsAnim = nextIsAnim;
        heroCurrAnimPath = nextAnimPath;

        if (heroPrevThumb !== "" && heroCurrThumb !== "") {
            heroFadeAnim.stop();
            heroTransitionProgress = 0.0;
            heroFadeAnim.start();
        } else {
            heroTransitionProgress = 1.0;
        }
    }

    onActiveItemChanged: syncHeroPreview()

    NumberAnimation {
        id: heroFadeAnim
        target: wallWindow
        property: "heroTransitionProgress"
        from: 0.0
        to: 1.0
        duration: wallWindow.dur(220)
        easing.type: Easing.OutCubic
    }

    function flashStatus(msg) {
        statusFlashText = msg;
        statusFlashTimer.restart();
    }

    Timer {
        id: statusFlashTimer
        interval: 1800
        onTriggered: wallWindow.statusFlashText = ""
    }

    Timer {
        id: deleteConfirmTimer
        interval: 3500
        onTriggered: {
            wallWindow.confirmDelete = false;
            wallWindow.deleteTargetPath = "";
        }
    }

    Timer {
        id: rescanTimer
        interval: 250
        onTriggered: wallWindow.startScan()
    }

    function isAchromaticHex(hex) {
        if (!hex || hex.length < 7) return false;
        let h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        let r = parseInt(h.slice(0, 2), 16) / 255.0;
        let g = parseInt(h.slice(2, 4), 16) / 255.0;
        let b = parseInt(h.slice(4, 6), 16) / 255.0;
        let maxC = Math.max(r, g, b);
        let minC = Math.min(r, g, b);
        let sat = maxC === 0 ? 0 : (maxC - minC) / maxC;
        return sat < 0.15;
    }

    readonly property int effectiveSchemeIndex: (!userOverrodeScheme && isAchromaticHex(previewAccent)) ? 4 : schemeIndex

    // =========================================================================
    // ПЕРЦЕПТИВНАЯ МАТЕМАТИКА CIELAB ДЛЯ ФИЛЬТРАЦИИ ПО ЦВЕТУ
    // =========================================================================
    function hexToLab(hex) {
        if (!hex || hex.length < 7) return [0, 0, 0];
        let h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        let r = parseInt(h.slice(0, 2), 16) / 255.0;
        let g = parseInt(h.slice(2, 4), 16) / 255.0;
        let b = parseInt(h.slice(4, 6), 16) / 255.0;

        let rl = r <= 0.04045 ? r / 12.92 : Math.pow((r + 0.055) / 1.055, 2.4);
        let gl = g <= 0.04045 ? g / 12.92 : Math.pow((g + 0.055) / 1.055, 2.4);
        let bl = b <= 0.04045 ? b / 12.92 : Math.pow((b + 0.055) / 1.055, 2.4);

        let x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047;
        let y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000;
        let z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883;

        let fx = x > 0.008856 ? Math.cbrt(x) : (7.787 * x + 16.0 / 116.0);
        let fy = y > 0.008856 ? Math.cbrt(y) : (7.787 * y + 16.0 / 116.0);
        let fz = z > 0.008856 ? Math.cbrt(z) : (7.787 * z + 16.0 / 116.0);

        return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)];
    }

    function labDistance(lab1, lab2) {
        let dl = lab1[0] - lab2[0];
        let da = lab1[1] - lab2[1];
        let db = lab1[2] - lab2[2];
        return Math.sqrt(dl * dl + da * da + db * db);
    }

    function isAllowedPath(filePath) {
        if (!filePath) return false;
        for (let i = 0; i < wallpaperDirs.length; i++) {
            let dir = wallpaperDirs[i].replace(/\/+$/, "");
            let prefix = dir + "/";
            if (filePath.indexOf(prefix) === 0) return true;
        }
        return false;
    }

    function enrichWallpapersWithLab(list) {
        if (!Array.isArray(list)) return [];
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            if (item && !item._labPalette) {
                let pal = item.palette || [];
                let labs = new Array(pal.length);
                for (let j = 0; j < pal.length; j++) labs[j] = hexToLab(pal[j]);
                item._labPalette = labs;
            }
        }
        return list;
    }

    function rebuildFilteredList() {
        let prevPath = (!pendingRestoreLastWall && activeItem && activeItem.path) ? activeItem.path : "";
        let q = searchQuery.trim().toLowerCase();
        let hasCluster = selectedClusterHex !== "";
        let targetLab = hasCluster ? hexToLab(selectedClusterHex) : null;

        wallpapers = allWallpapers.filter(item => {
            if (!isAllowedPath(item.path)) return false;
            if (onlyFavorites && !favoritePaths[item.path]) return false;
            if (mediaFilter === "static" && (item.isVideo || item.isAnimated)) return false;
            if (mediaFilter === "live" && !item.isVideo && !item.isAnimated) return false;
            if (q !== "") {
                let fname = (item.path || "").split("/").pop().toLowerCase();
                if (fname.indexOf(q) === -1) return false;
            }
            if (hasCluster) {
                if (item.broken) return false;
                let labs = item._labPalette || [];
                let matched = false;
                for (let i = 0; i < labs.length; i++) {
                    if (labDistance(targetLab, labs[i]) <= 32.0) { matched = true; break; }
                }
                if (!matched) return false;
            }
            return true;
        });

        if (pendingRestoreLastWall) {
            restoreLastWallpaperIndex();
        } else if (prevPath !== "") {
            let foundIdx = -1;
            for (let k = 0; k < wallpapers.length; k++) {
                if (wallpapers[k] && wallpapers[k].path === prevPath) {
                    foundIdx = k;
                    break;
                }
            }
            if (foundIdx >= 0 && foundIdx !== currentIndex) {
                isRestoringWallIndex = true;
                currentIndex = foundIdx;
                isRestoringWallIndex = false;
            }
        }

        if (currentIndex >= wallpapers.length) currentIndex = Math.max(0, wallpapers.length - 1);
        syncHeroPreview();
        if (typeof wallpaperGridPaneInst !== "undefined" && wallpaperGridPaneInst && wallpaperGridPaneInst.grid) wallpaperGridPaneInst.grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    function preferredRememberedWall() {
        if (lastSelectedWall !== "") return lastSelectedWall;
        let wsKey = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? String(Hyprland.focusedWorkspace.id) : "";
        if (wsKey !== "" && wsWallpaperMap[wsKey]) return wsWallpaperMap[wsKey];
        if (defaultGlobalWallpaper !== "") return defaultGlobalWallpaper;
        return currentSystemWall;
    }

    function restoreLastWallpaperIndex() {
        if (!pendingRestoreLastWall || userNavigatedSinceOpen || wallpapers.length === 0) return;
        let target = preferredRememberedWall();
        if (!target) return;
        let idx = -1;
        for (let i = 0; i < wallpapers.length; i++) {
            if (wallpapers[i] && wallpapers[i].path === target) {
                idx = i;
                break;
            }
        }
        if (idx >= 0) {
            pendingRestoreLastWall = false;
            if (currentIndex !== idx) {
                isRestoringWallIndex = true;
                currentIndex = idx;
                isRestoringWallIndex = false;
            }
            syncHeroPreview();
        }
    }

    function cyclePalette(delta) {
        let pal = activePalette || [];
        if (pal.length === 0) return;
        if (selectedAccentHex === "") {
            applySystemPalette(String(delta > 0 ? pal[0] : pal[pal.length - 1]));
            return;
        }
        let idx = pal.indexOf(selectedAccentHex);
        if (idx === -1) {
            applySystemPalette(String(pal[0]));
            return;
        }
        let next = idx + delta;
        if (next < 0 || next >= pal.length) {
            applySystemPalette("");
        } else {
            applySystemPalette(String(pal[next]));
        }
    }

    onSelectedClusterHexChanged: {
        selectedAccentHex = "";
        rebuildFilteredList();
    }
    onSearchQueryChanged: rebuildFilteredList()
    onOnlyFavoritesChanged: rebuildFilteredList()
    onMediaFilterChanged: rebuildFilteredList()

    onCurrentIndexChanged: {
        confirmDelete = false;
        deleteTargetPath = "";
        if (!isRestoringWallIndex) {
            userNavigatedSinceOpen = true;
            pendingRestoreLastWall = false;
            if (activeItem && activeItem.path) {
                lastSelectedWall = activeItem.path;
                if (wsCacheLoaded) saveLastWallTimer.restart();
            }
        }
        if (activeItem && selectedAccentHex !== "") {
            let pal = activeItem.palette || [];
            if (pal.indexOf(selectedAccentHex) === -1) {
                selectedAccentHex = "";
            }
        }
        if (typeof wallpaperGridPaneInst !== "undefined" && wallpaperGridPaneInst && wallpaperGridPaneInst.grid) wallpaperGridPaneInst.grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        nowMs = Date.now();
        indexCacheView.reload();
        currentWallView.reload();
        wsCacheView.reload();
    }

    onVisibleChanged: {
        if (visible) {
            peekMode = false;
            confirmDelete = false;
            deleteTargetPath = "";
            selectedAccentHex = "";
            userOverrodeScheme = false;
            userNavigatedSinceOpen = false;
            pendingRestoreLastWall = true;
            if (allWallpapers.length === 0) indexCacheView.reload();
            currentWallView.reload();
            loadWsBindings();
            restoreLastWallpaperIndex();
            startScan();
            keyScope.forceActiveFocus();
        } else {
            if (saveLastWallTimer.running) {
                saveLastWallTimer.stop();
                saveWsBindings();
            }
            hoveredIndex = -1;
            peekMode = false;
            confirmDelete = false;
            searchOpen = false;
        }
    }

    // =========================================================================
    // ВНЕШНИЙ PYTHON-АНАЛИЗАТОР (СКАНИРУЕТ ПО ОЧЕРЕДИ ТОЛЬКО 2 ПАПКИ), КРОП И УДАЛЕНИЕ
    // =========================================================================
    property int scanGen: 0

    function saveIndexCache(walls, clusters) {
        let payload = JSON.stringify({ wallpapers: walls, filterClusters: clusters }, (k, v) => k === "_labPalette" ? undefined : v);
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && TMP=\"$HOME/.cache/devx-wall-index.json.tmp.$$\" && printf '%s' \"$1\" > \"$TMP\" && mv -f \"$TMP\" \"$HOME/.cache/devx-wall-index.json\"", "sh", payload]);
    }

    FileView {
        id: indexCacheView
        path: Quickshell.env("HOME") + "/.cache/devx-wall-index.json"
        blockLoading: false
        onLoaded: {
            if (wallWindow.allWallpapers.length > 0) return;
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                let cachedWalls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                let cachedClusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                if (cachedWalls.length > 0) {
                    wallWindow.allWallpapers = wallWindow.enrichWallpapersWithLab(cachedWalls);
                    wallWindow.filterClusters = cachedClusters;
                    wallWindow.rebuildFilteredList();
                }
            } catch (e) {}
        }
    }

    function startScan() {
        scanGen += 1;
        scanProc.running = false;
        isScanning = true;
        pendingWallpapers = [];
        pendingClusters = [];
        scanQueueIndex = 0;
        Qt.callLater(scanNextDir);
    }

    function scanNextDir() {
        if (scanQueueIndex >= wallpaperDirs.length) {
            let seenPaths = {};
            let mergedWalls = [];
            for (let i = 0; i < pendingWallpapers.length; i++) {
                let item = pendingWallpapers[i];
                if (item && item.path && isAllowedPath(item.path) && !seenPaths[item.path]) {
                    seenPaths[item.path] = true;
                    mergedWalls.push(item);
                }
            }
            let seenHex = {};
            let mergedClusters = [];
            for (let j = 0; j < pendingClusters.length; j++) {
                let c = pendingClusters[j];
                if (c && c.hex && !seenHex[c.hex]) {
                    seenHex[c.hex] = true;
                    mergedClusters.push(c);
                }
            }
            allWallpapers = enrichWallpapersWithLab(mergedWalls);
            filterClusters = mergedClusters;
            isScanning = false;
            rebuildFilteredList();
            saveIndexCache(mergedWalls, mergedClusters);
            return;
        }
        if (scanProc.running) return;
        let targetDir = wallpaperDirs[scanQueueIndex].replace(/\/+$/, "");
        scanProc.runGen = scanGen;
        scanProc.stdoutBuf = "";
        scanProc.command = ["python3", analyzerScript, targetDir];
        scanProc.running = true;
    }

    Process {
        id: scanProc
        property int runGen: 0
        property string stdoutBuf: ""
        stdout: StdioCollector { onStreamFinished: scanProc.stdoutBuf = text }
        onExited: (exitCode, exitStatus) => {
            if (scanProc.runGen !== wallWindow.scanGen) return;
            try {
                let parsed = JSON.parse((scanProc.stdoutBuf || "").trim() || "{}");
                wallWindow.pendingWallpapers = wallWindow.pendingWallpapers.concat(Array.isArray(parsed.wallpapers) ? parsed.wallpapers : []);
                wallWindow.pendingClusters = wallWindow.pendingClusters.concat(Array.isArray(parsed.filterClusters) ? parsed.filterClusters : []);
            } catch (e) {}
            wallWindow.scanQueueIndex += 1;
            Qt.callLater(wallWindow.scanNextDir);
        }
    }

    function cropToMonitor(item) {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        cropProc.command = [
            "python3",
            analyzerScript,
            "--crop",
            item.path,
            String(monitorWidth),
            String(monitorHeight)
        ];
        cropProc.running = true;
    }

    Process {
        id: cropProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isCropping = false;
                if (text.trim() !== "") {
                    wallWindow.startScan();
                }
            }
        }
    }

    function requestDeleteWallpaper(item) {
        if (!item || !item.path) return;
        if (confirmDelete && deleteTargetPath === item.path) {
            deleteConfirmTimer.stop();
            confirmDelete = false;
            deleteTargetPath = "";
            executeDeleteWallpaper(item);
        } else {
            deleteTargetPath = item.path;
            confirmDelete = true;
            deleteConfirmTimer.restart();
        }
    }

    function executeDeleteWallpaper(item) {
        if (!item || !item.path) return;
        let targetPath = item.path;
        let thumbPath = item.thumbPath || "";

        Quickshell.execDetached([
            "sh",
            "-c",
            "if command -v gio >/dev/null 2>&1; then gio trash \"$1\" 2>/dev/null || rm -f \"$1\"; else rm -f \"$1\"; fi; [ -n \"$2\" ] && rm -f \"$2\"",
            "sh",
            targetPath,
            thumbPath
        ]);

        let nextMap = Object.assign({}, wsWallpaperMap);
        let stateChanged = false;
        for (let k in nextMap) {
            if (nextMap[k] === targetPath) {
                delete nextMap[k];
                stateChanged = true;
            }
        }
        if (stateChanged) wsWallpaperMap = nextMap;

        if (defaultGlobalWallpaper === targetPath) {
            defaultGlobalWallpaper = "";
            stateChanged = true;
        }

        if (favoritePaths[targetPath]) {
            let nextFavs = Object.assign({}, favoritePaths);
            delete nextFavs[targetPath];
            favoritePaths = nextFavs;
            stateChanged = true;
        }

        if (stateChanged) saveWsBindings();

        allWallpapers = allWallpapers.filter(w => w.path !== targetPath);
        rebuildFilteredList();
        flashStatus("DELETED // " + targetPath.split("/").pop());
        rescanTimer.restart();
    }

    function toggleFavorite(item) {
        if (!item || !item.path) return;
        let nextFavs = Object.assign({}, favoritePaths);
        if (nextFavs[item.path]) {
            delete nextFavs[item.path];
            flashStatus("REMOVED FROM FAVORITES");
        } else {
            nextFavs[item.path] = true;
            flashStatus("ADDED TO FAVORITES ★");
        }
        favoritePaths = nextFavs;
        saveWsBindings();
        if (onlyFavorites) rebuildFilteredList();
    }

    function copyWallpaperPath(item) {
        if (!item || !item.path) return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", item.path]);
        flashStatus("PATH COPIED TO CLIPBOARD");
    }

    // =========================================================================
    // ПРИВЯЗКИ К ВОРКСПЕЙСАМ И ЗАПУСК DEVX-WALL НА ВСЮ СИСТЕМУ
    // =========================================================================
    function loadWsBindings() {
        wsCacheView.reload();
    }

    function saveWsBindings() {
        let payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap,
            favorites: favoritePaths,
            lastSelectedWall: lastSelectedWall
        });
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && TMP=\"$HOME/.cache/devx-wall-ws.json.tmp.$$\" && printf '%s' \"$1\" > \"$TMP\" && mv -f \"$TMP\" \"$HOME/.cache/devx-wall-ws.json\"", "sh", payload]);
    }

    Timer {
        id: saveLastWallTimer
        interval: 160
        repeat: false
        onTriggered: if (wallWindow.wsCacheLoaded) wallWindow.saveWsBindings()
    }

    FileView {
        id: currentWallView
        path: Quickshell.env("HOME") + "/.cache/devx-current-wall"
        blockLoading: false
        onLoaded: {
            wallWindow.currentSystemWall = text().trim();
            wallWindow.restoreLastWallpaperIndex();
        }
    }

    FileView {
        id: wsCacheView
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        blockLoading: false
        onLoaded: {
            wallWindow.wsCacheLoaded = true;
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                wallWindow.defaultGlobalWallpaper = parsed.defaultWall || "";
                wallWindow.wsWallpaperMap = parsed.workspaces || {};
                wallWindow.favoritePaths = parsed.favorites || {};
                if (typeof parsed.lastSelectedWall === "string" && parsed.lastSelectedWall !== "" && !wallWindow.userNavigatedSinceOpen) {
                    wallWindow.lastSelectedWall = parsed.lastSelectedWall;
                }
                wallWindow.rebuildFilteredList();
                wallWindow.restoreLastWallpaperIndex();
            } catch (e) {
                wallWindow.wsWallpaperMap = {};
                wallWindow.favoritePaths = {};
            }
        }
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (!Hyprland.focusedWorkspace) return;
            let wsKey = String(Hyprland.focusedWorkspace.id);
            let boundPath = wallWindow.wsWallpaperMap[wsKey];
            if (boundPath && boundPath !== "") {
                wallWindow.dispatchWallpaperBackend(boundPath, "0.50,0.50", true, currentTransition, false);
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                wallWindow.dispatchWallpaperBackend(wallWindow.defaultGlobalWallpaper, "0.50,0.50", true, currentTransition, false);
            }
        }
    }

    function dispatchWallpaperBackend(path, normPos, skipMatugen, transitionOverride, onlyMatugen) {
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        let scheme = matugenSchemes[effectiveSchemeIndex].value;
        let effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : previewAccent;
        let trType = transitionOverride || currentTransition;

        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + trType,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_DURATION=0.7",
            "DEVX_TRANSITION_FPS=60",
            "DEVX_MONITOR=" + monitorName,
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            "DEVX_ONLY_MATUGEN=" + (onlyMatugen ? "1" : "0"),
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ]);
    }

    // Мгновенное применение выбранного цвета палитры без перезапуска видеообоев
    function applySystemPalette(hex) {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        dispatchWallpaperBackend(activeItem.path, "0.50,0.50", false, "none", true);
    }

    function applyWallpaper(itemOrPath, normPos) {
        let path = (typeof itemOrPath === "string") ? itemOrPath : (itemOrPath ? itemOrPath.path : "");
        if (!path) return;
        let nPos = normPos || "0.50,0.50";
        lastSelectedWall = path;
        saveLastWallTimer.stop();

        if (targetWorkspace > 0) {
            let nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();

            let activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
            if (activeWs === targetWorkspace) {
                dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
        }

        SystemState.wallpaperPickerOpen = false;
    }

    function applyRandomWallpaper() {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length;
        }
        currentIndex = idx;
        selectedAccentHex = "";
        applyWallpaper(wallpapers[idx], "0.50,0.50");
    }

    function resolutionMeta(w, h) {
        let maxD = Math.max(w || 0, h || 0);
        let minD = Math.min(w || 0, h || 0);
        if (maxD === 0) return { tag: "", color: wallWindow.cSubtext };
        if (maxD >= 3800 || minD >= 2100) return { tag: "4K", color: "#22C55E" };
        if (maxD >= 2500 || minD >= 1400) return { tag: "2K", color: "#38BDF8" };
        if (maxD >= 1900 && minD >= 1000) return { tag: "FHD", color: wallWindow.cText };
        return { tag: "LOW", color: "#FACC15" };
    }

    function unbindWorkspace(wsKey) {
        let k = String(wsKey || "");
        if (!k) return;
        let nextMap = Object.assign({}, wsWallpaperMap);
        if (nextMap[k] !== undefined) {
            delete nextMap[k];
            wsWallpaperMap = nextMap;
            saveWsBindings();
            flashStatus("UNBOUND WS 0" + k);
        }
    }

    function workspaceForPath(p) {
        for (let k in wsWallpaperMap) {
            if (wsWallpaperMap[k] === p) return k;
        }
        return "";
    }

    function closeSearchOrPicker() {
        if (confirmDelete) {
            deleteConfirmTimer.stop();
            confirmDelete = false;
            deleteTargetPath = "";
            return;
        }
        if (searchOpen || searchQuery !== "") {
            searchOpen = false;
            searchQuery = "";
            keyScope.forceActiveFocus();
        } else {
            SystemState.wallpaperPickerOpen = false;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.wallpaperPickerOpen = false
    }

    // =========================================================================
    // ОСНОВНОЕ ОКНО (SPLIT HERO + GALLERY В СТИЛЕ DEVX-DESK)
    // =========================================================================
    Rectangle {
        id: modalBox
        readonly property real designW: 1280
        readonly property real designH: 680
        readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 36) / designW, (parent.height - 48) / designH, wallWindow.winScale || 1.0))
        anchors.centerIn: parent
        width: designW
        height: designH
        radius: wallWindow.r(24)
        color: Qt.alpha(wallWindow.cBgBase, wallWindow.panelAlpha)
        border.width: 1
        border.color: wallWindow.cBorderActive
        Behavior on color { ColorAnimation { duration: wallWindow.dur(200) } }
        opacity: wallWindow.peekMode ? 0.10 : 1.0
        scale: (wallWindow.peekMode ? 0.94 : 1.0) * fitScale
        transformOrigin: Item.Center
        Behavior on scale { NumberAnimation { duration: (typeof wallWindow.dur === "function") ? wallWindow.dur(180) : 180; easing.type: wallWindow.easeStd ? wallWindow.easeStd : Easing.OutCubic } }

        Behavior on opacity { NumberAnimation { duration: wallWindow.dur(140) } }

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: wallWindow.closeSearchOrPicker()
            Keys.onReturnPressed: cdDeckInst.triggerDiscDrop("0.50,0.50")
            Keys.onLeftPressed: (event) => cdDeckInst.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? -5 : -1)
            Keys.onRightPressed: (event) => cdDeckInst.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? 5 : 1)
            Keys.onUpPressed: cdDeckInst.stepWallpaper(-1)
            Keys.onDownPressed: cdDeckInst.stepWallpaper(1)

            Keys.onPressed: (event) => {
                if (wallpaperHeaderInst.searchInput.activeFocus) return;

                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    wallWindow.peekMode = true;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Slash) {
                    wallWindow.searchOpen = true;
                    wallpaperHeaderInst.searchInput.forceActiveFocus();
                    event.accepted = true;
                } else if (event.key === Qt.Key_H) {
                    cdDeckInst.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? -5 : -1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_L) {
                    cdDeckInst.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? 5 : 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_K) {
                    wallWindow.cyclePalette(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_J) {
                    wallWindow.cyclePalette(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp) {
                    cdDeckInst.stepWallpaper(-5);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown) {
                    cdDeckInst.stepWallpaper(5);
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    wallWindow.applyRandomWallpaper();
                    event.accepted = true;
                } else if (event.key === Qt.Key_T) {
                    wallWindow.transitionIndex = (wallWindow.transitionIndex + 1) % wallWindow.transitionEffects.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_C) {
                    wallWindow.cropToMonitor(wallWindow.activeItem);
                    event.accepted = true;
                } else if (event.key === Qt.Key_A) {
                    wallWindow.applySystemPalette("");
                    event.accepted = true;
                } else if (event.key === Qt.Key_F) {
                    wallWindow.toggleFavorite(wallWindow.activeItem);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Y) {
                    wallWindow.copyWallpaperPath(wallWindow.activeItem);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) {
                    wallWindow.requestDeleteWallpaper(wallWindow.activeItem);
                    event.accepted = true;
                }
            }

            Keys.onReleased: (event) => {
                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    wallWindow.peekMode = false;
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(20 * wallWindow.densK)
                spacing: Math.round(14 * wallWindow.densK)

                // =============================================================
                // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + ПАЛИТРА + ФИЛЬТРЫ + ПОИСК/RANDOM
                // =============================================================
                WallpaperHeader_UI {
                    id: wallpaperHeaderInst
                    wall: wallWindow 
                }

                // =============================================================
                // ОСНОВНАЯ ОБЛАСТЬ: СЛЕВА HERO PREVIEW, СПРАВА СЕТКА ОБОЕВ
                // =============================================================
                WallpaperCdDeck_UX {
                    id: cdDeckInst
                    wall: wallWindow
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }
        }
    }
}
