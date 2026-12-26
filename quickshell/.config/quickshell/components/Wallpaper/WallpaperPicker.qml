pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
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
    WlrLayershell.namespace: "devx-wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // =========================================================================
    // ТОЛЬКО ЭТИ ДВЕ ДИРЕКТОРИИ СКАНИРУЮТСЯ ПИКЕРОМ
    // =========================================================================
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string wallHelper: homeDir + "/.config/quickshell/scripts/wall_helper"
    readonly property string wsCachePath: homeDir + "/.cache/devx-wall-ws.json"
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"

    readonly property var wallpaperDirs: {
        const base = (SystemState.cfgWallpaperDir || (homeDir + "/Pictures/Wallpapers")).replace(/\/+$/, "");
        const live = homeDir + "/Pictures/LiveWallpapers";
        return base === live ? [base] : [base, live];
    }

    // =====================================================================
    // ===  ДВИЖОК СТИЛЯ И АНИМАЦИЙ (синхронизируется с Settings devx-ui.json)
    // =====================================================================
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

    property int nowHour: new Date().getHours()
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

    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, title: 26, dyn: false, dark: { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" }, light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      anim: "m3",      border: 0, title: 26, dyn: true,  dark: { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" }, light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      anim: "coloros", border: 0, title: 26, dyn: false, dark: { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" }, light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, title: 26, dyn: false, dark: { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" }, light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      anim: "ios",     border: 1, title: 28, dyn: false, dark: { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" }, light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, title: 26, dyn: false, dark: { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" }, light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, title: 22, dyn: false, dark: { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" }, light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      anim: "macos",   border: 1, title: 22, dyn: false, dark: { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" }, light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, title: 22, dyn: false, dark: { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" }, light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      anim: "kde",     border: 1, title: 21, dyn: false, dark: { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" }, light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      anim: "off",     border: 1, title: 22, dyn: false, dark: { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" }, light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.90, openY: 0 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.70, openY: 0 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    })

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["oneui"]
    readonly property string effectiveAnimId: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[effectiveAnimId] || animProfileMap["oneui"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1);
        if (isDark && l < 0.35 && (sty.id !== "system" || accentMode === "custom")) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue);
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) };
        }
        if (sty.id === "system" && isDark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext };
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" })
                      : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" });
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: (sty.id === "system" && isDark && !dynamicColor) ? sysBgElevated : Qt.lighter(pal.surface, isDark ? 1.18 : 0.95)
    readonly property color cAccent: accent
    readonly property color cAccentLight: Qt.lighter(accent, 1.1)
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: (sty.id === "system" && isDark && !dynamicColor) ? sysBorder : glass(pal.text, 0.14)
    readonly property color cBorderActive: (sty.id === "system" && isDark && !dynamicColor) ? sysBorderActive : Qt.alpha(accent, 0.48)
    readonly property color onAccent: onColor(accent)

    // Кэшированные полупрозрачные цвета, радиусы и кегли
    readonly property color cCard85: glass(cBgCard, 0.85)
    readonly property color cCard92: glass(cBgCard, 0.92)
    readonly property color cElev85: glass(cBgElevated, 0.85)
    readonly property color cElev90: glass(cBgElevated, 0.90)
    readonly property color cWhite08: Qt.rgba(1, 1, 1, 0.08)
    readonly property color cWhite14: Qt.rgba(1, 1, 1, 0.14)
    readonly property color cWhite22: Qt.rgba(1, 1, 1, 0.22)
    readonly property color cWhite35: Qt.rgba(1, 1, 1, 0.35)
    readonly property color cAccent16: Qt.alpha(cAccent, 0.16)
    readonly property color cAccent22: Qt.alpha(cAccent, 0.22)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property int rad5: r(5)
    readonly property int rad7: r(7)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad11: r(11)
    readonly property int rad14: r(14)
    readonly property int rad15: r(15)
    readonly property int rad16: r(16)
    readonly property int rad18: r(18)
    readonly property int rad24: r(24)

    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff";
    }
    function glass(c: color, alpha: real): color {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: int): int { return Math.round(ms * durMul); }
    function closePicker(): void { SystemState.wallpaperPickerOpen = false; }

    function applyUiCfg(d): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["devx-wallpaper-picker"] && d.componentOverrides["devx-wallpaper-picker"].enabled === true)
            ? d.componentOverrides["devx-wallpaper-picker"] : null;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null && wallWindow[k] !== rawVal) {
                wallWindow[k] = rawVal;
            }
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "devx-wallpaper-picker") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                wallWindow.applyUiCfg(Theme._rawUiCfg);
            }
        }
    }

    Timer {
        id: uiCfgReloadDebounce
        interval: 45
        onTriggered: uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: wallWindow.uiCfgPath
        blockLoading: false
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: uiCfgReloadDebounce.restart()
        onLoaded: {
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try { wallWindow.applyUiCfg(JSON.parse(raw)); } catch (e) {}
        }
    }

    // =========================================================================
    // СОСТОЯНИЕ И ДАННЫЕ
    // =========================================================================
    property var allWallpapers: []
    property var wallpapers: []
    property var filterClusters: []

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
    property var _wsByPath: ({})
    property string defaultGlobalWallpaper: ""
    property string lastSelectedWall: ""
    property string currentSystemWall: ""
    property bool pendingRestoreLastWall: true
    property bool isRestoringWallIndex: false
    property bool userNavigatedSinceOpen: false
    property bool wsCacheLoaded: false

    readonly property var activeItem: (currentIndex >= 0 && currentIndex < wallpapers.length) ? wallpapers[currentIndex] : null
    readonly property var activePalette: (activeItem && activeItem.palette) ? activeItem.palette : []
    readonly property string previewAccent: selectedAccentHex !== ""
                                            ? selectedAccentHex
                                            : (activePalette.length > 0 ? String(activePalette[0]) : wallWindow.cAccent)
    readonly property bool isActiveFavorite: Boolean(activeItem && activeItem.path && favoritePaths[activeItem.path])

    readonly property var modalContentItem: modalContentLoader.item

    function rebuildWsReverseMap(): void {
        const rev = Object.create(null);
        for (let k in wsWallpaperMap) {
            const p = wsWallpaperMap[k];
            if (p && !rev[p]) rev[p] = k;
        }
        _wsByPath = rev;
    }

    onWsWallpaperMapChanged: rebuildWsReverseMap()

    function syncHeroPreview(): void {
        const rawThumb = activeItem ? (activeItem.thumbPath || (!activeItem.isVideo ? activeItem.path : "")) : "";
        const nextThumb = (activeItem && !activeItem.broken && rawThumb) ? ("file://" + rawThumb) : "";
        const nextIsAnim = Boolean(activeItem && activeItem.isAnimated && !activeItem.broken);
        const nextAnimPath = nextIsAnim ? ("file://" + activeItem.path) : "";

        if (nextThumb === heroCurrThumb && nextAnimPath === heroCurrAnimPath) return;

        heroPrevThumb = heroCurrThumb;
        heroCurrThumb = nextThumb;
        heroCurrIsAnim = nextIsAnim;
        heroCurrAnimPath = nextAnimPath;

        if (!perfMode && !reduceMotion && durMul > 0 && heroPrevThumb !== "" && heroCurrThumb !== "") {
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

    function flashStatus(msg: string): void {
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

    Timer {
        id: searchDebounce
        interval: 60
        repeat: false
        onTriggered: wallWindow.rebuildFilteredList()
    }

    function isAchromaticHex(hex: string): bool {
        if (!hex || hex.length < 7) return false;
        const h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        const r = parseInt(h.slice(0, 2), 16) / 255.0;
        const g = parseInt(h.slice(2, 4), 16) / 255.0;
        const b = parseInt(h.slice(4, 6), 16) / 255.0;
        const maxC = Math.max(r, g, b);
        const minC = Math.min(r, g, b);
        const sat = maxC === 0 ? 0 : (maxC - minC) / maxC;
        return sat < 0.15;
    }

    readonly property int effectiveSchemeIndex: (!userOverrodeScheme && isAchromaticHex(previewAccent)) ? 4 : schemeIndex

    // =========================================================================
    // ПЕРЦЕПТИВНАЯ МАТЕМАТИКА CIELAB ДЛЯ ФИЛЬТРАЦИИ ПО ЦВЕТУ
    // =========================================================================
    function hexToLab(hex: string): var {
        if (!hex || hex.length < 7) return [0, 0, 0];
        const h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        const r = parseInt(h.slice(0, 2), 16) / 255.0;
        const g = parseInt(h.slice(2, 4), 16) / 255.0;
        const b = parseInt(h.slice(4, 6), 16) / 255.0;

        const rl = r <= 0.04045 ? r / 12.92 : Math.pow((r + 0.055) / 1.055, 2.4);
        const gl = g <= 0.04045 ? g / 12.92 : Math.pow((g + 0.055) / 1.055, 2.4);
        const bl = b <= 0.04045 ? b / 12.92 : Math.pow((b + 0.055) / 1.055, 2.4);

        const x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047;
        const y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000;
        const z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883;

        const fx = x > 0.008856 ? Math.cbrt(x) : (7.787 * x + 16.0 / 116.0);
        const fy = y > 0.008856 ? Math.cbrt(y) : (7.787 * y + 16.0 / 116.0);
        const fz = z > 0.008856 ? Math.cbrt(z) : (7.787 * z + 16.0 / 116.0);

        return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)];
    }

    function isAllowedPath(filePath: string): bool {
        if (!filePath) return false;
        const dirs = wallpaperDirs;
        for (let i = 0; i < dirs.length; i++) {
            const prefix = dirs[i] + "/";
            if (filePath.indexOf(prefix) === 0) return true;
        }
        return false;
    }

    // Однократное обогащение: предвычисленные _fileName/_lowName/_cleanName/_fileUrl и CIELAB из C++20
    function enrichWallpapers(list) {
        if (!Array.isArray(list)) return [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (!item) continue;
            if (item._fileName === undefined) {
                const p = item.path || "";
                const slash = p.lastIndexOf("/");
                const fn = slash >= 0 ? p.slice(slash + 1) : p;
                item._fileName = fn;
                item._lowName = fn.toLowerCase();
                item._cleanName = fn.replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase();
                const rawArt = (!item.broken && (item.thumbPath || item.path)) ? (item.thumbPath || item.path) : "";
                item._fileUrl = rawArt !== "" ? ("file://" + rawArt) : "";
            }
            if (!item._labPalette) {
                if (Array.isArray(item.labPalette) && item.labPalette.length > 0) {
                    item._labPalette = item.labPalette;
                } else {
                    const pal = item.palette || [];
                    const labs = new Array(pal.length);
                    for (let j = 0; j < pal.length; j++) labs[j] = hexToLab(pal[j]);
                    item._labPalette = labs;
                }
            }
        }
        return list;
    }

    function rebuildFilteredList(): void {
        const prevPath = (!pendingRestoreLastWall && activeItem && activeItem.path) ? activeItem.path : "";
        const q = searchQuery.trim().toLowerCase();
        const hasCluster = selectedClusterHex !== "";
        let targetLab = null;
        if (hasCluster) {
            for (let c = 0; c < filterClusters.length; c++) {
                if (filterClusters[c] && filterClusters[c].hex === selectedClusterHex && Array.isArray(filterClusters[c].lab)) {
                    targetLab = filterClusters[c].lab;
                    break;
                }
            }
            if (!targetLab) targetLab = hexToLab(selectedClusterHex);
        }

        const out = [];
        const src = allWallpapers;
        for (let i = 0; i < src.length; i++) {
            const item = src[i];
            if (!item || !isAllowedPath(item.path)) continue;
            if (onlyFavorites && !favoritePaths[item.path]) continue;
            if (mediaFilter === "static" && (item.isVideo || item.isAnimated)) continue;
            if (mediaFilter === "live" && !item.isVideo && !item.isAnimated) continue;
            if (q !== "" && (item._lowName || "").indexOf(q) === -1) continue;
            if (hasCluster) {
                if (item.broken) continue;
                const labs = item._labPalette || [];
                let matched = false;
                for (let j = 0; j < labs.length; j++) {
                    const dl = targetLab[0] - labs[j][0];
                    const da = targetLab[1] - labs[j][1];
                    const db = targetLab[2] - labs[j][2];
                    if (dl * dl + da * da + db * db <= 1024.0) { matched = true; break; }
                }
                if (!matched) continue;
            }
            out.push(item);
        }
        wallpapers = out;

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
    }

    function preferredRememberedWall(): string {
        if (lastSelectedWall !== "") return lastSelectedWall;
        const wsKey = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? String(Hyprland.focusedWorkspace.id) : "";
        if (wsKey !== "" && wsWallpaperMap[wsKey]) return wsWallpaperMap[wsKey];
        if (defaultGlobalWallpaper !== "") return defaultGlobalWallpaper;
        return currentSystemWall;
    }

    function restoreLastWallpaperIndex(): void {
        if (!pendingRestoreLastWall || userNavigatedSinceOpen || wallpapers.length === 0) return;
        const target = preferredRememberedWall();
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

    function cyclePalette(delta: int): void {
        const pal = activePalette || [];
        if (pal.length === 0) return;
        if (selectedAccentHex === "") {
            applySystemPalette(String(delta > 0 ? pal[0] : pal[pal.length - 1]));
            return;
        }
        const idx = pal.indexOf(selectedAccentHex);
        if (idx === -1) {
            applySystemPalette(String(pal[0]));
            return;
        }
        const next = idx + delta;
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
    onSearchQueryChanged: {
        if (searchQuery === "") {
            searchDebounce.stop();
            rebuildFilteredList();
        } else {
            searchDebounce.restart();
        }
    }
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
            const pal = activeItem.palette || [];
            if (pal.indexOf(selectedAccentHex) === -1) {
                selectedAccentHex = "";
            }
        }
    }

    Component.onCompleted: {
        indexCacheView.reload();
        currentWallView.reload();
        wsCacheView.reload();
    }

    Component.onDestruction: {
        statusFlashTimer.stop();
        deleteConfirmTimer.stop();
        rescanTimer.stop();
        searchDebounce.stop();
        saveLastWallTimer.stop();
        heroFadeAnim.stop();
        if (scanProc.running) scanProc.running = false;
        if (cropProc.running) cropProc.running = false;
        if (saveWsProc.running) saveWsProc.running = false;
        if (copyProc.running) copyProc.running = false;
    }

    onVisibleChanged: {
        if (visible) {
            if (colorMode === "auto") nowHour = new Date().getHours();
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
            Qt.callLater(function() { if (wallWindow.visible) keyScope.forceActiveFocus(); });
        } else {
            deleteConfirmTimer.stop();
            statusFlashTimer.stop();
            rescanTimer.stop();
            searchDebounce.stop();
            heroFadeAnim.stop();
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
    // НАТИВНЫЙ C++20 БЭКЕНД (ОДИН ВЫЗОВ --scan НА ОБЕ ПАПКИ, КРОП, КОРЗИНА, JSON)
    // =========================================================================
    property int scanGen: 0

    FileView {
        id: indexCacheView
        path: wallWindow.homeDir + "/.cache/devx-wall-index.json"
        blockLoading: false
        onLoaded: {
            if (wallWindow.allWallpapers.length > 0) return;
            try {
                const parsed = JSON.parse(text().trim() || "{}");
                const cachedWalls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                const cachedClusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                if (cachedWalls.length > 0) {
                    wallWindow.allWallpapers = wallWindow.enrichWallpapers(cachedWalls);
                    wallWindow.filterClusters = cachedClusters;
                    wallWindow.rebuildFilteredList();
                }
            } catch (e) {}
        }
    }

    function startScan(): void {
        scanGen += 1;
        if (scanProc.running) scanProc.running = false;
        isScanning = true;
        scanProc.runGen = scanGen;
        scanProc.stdoutBuf = "";
        scanProc.command = [wallHelper, "--scan"].concat(wallpaperDirs);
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
                const parsed = JSON.parse((scanProc.stdoutBuf || "").trim() || "{}");
                const walls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                const clusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                wallWindow.allWallpapers = wallWindow.enrichWallpapers(walls);
                wallWindow.filterClusters = clusters;
            } catch (e) {}
            wallWindow.isScanning = false;
            wallWindow.rebuildFilteredList();
        }
    }

    function cropToMonitor(item): void {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        cropProc.command = [
            wallHelper,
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
        onExited: (exitCode, exitStatus) => {
            wallWindow.isCropping = false;
        }
    }

    function requestDeleteWallpaper(item): void {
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

    function executeDeleteWallpaper(item): void {
        if (!item || !item.path) return;
        const targetPath = item.path;
        const thumbPath = item.thumbPath || "";

        Quickshell.execDetached(
            thumbPath !== "" ? [wallHelper, "--trash", targetPath, thumbPath] : [wallHelper, "--trash", targetPath]
        );

        const nextMap = Object.assign({}, wsWallpaperMap);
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
            const nextFavs = Object.assign({}, favoritePaths);
            delete nextFavs[targetPath];
            favoritePaths = nextFavs;
            stateChanged = true;
        }

        if (stateChanged) saveWsBindings();

        allWallpapers = allWallpapers.filter(w => w.path !== targetPath);
        rebuildFilteredList();
        flashStatus("DELETED // " + (item._fileName || targetPath.split("/").pop()));
        rescanTimer.restart();
    }

    function toggleFavorite(item): void {
        if (!item || !item.path) return;
        const nextFavs = Object.assign({}, favoritePaths);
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

    Process {
        id: copyProc
        stdinEnabled: true
        property string pendingText: ""
        command: [wallWindow.wallHelper, "--copy-text-stdin"]
        onRunningChanged: {
            if (running && pendingText !== "") {
                write(pendingText + "\n");
                pendingText = "";
            }
        }
    }

    function copyWallpaperPath(item): void {
        if (!item || !item.path) return;
        copyProc.pendingText = item.path;
        if (copyProc.running) copyProc.running = false;
        copyProc.running = true;
        flashStatus("PATH COPIED TO CLIPBOARD");
    }

    // =========================================================================
    // ПРИВЯЗКИ К ВОРКСПЕЙСАМ И ЗАПУСК DEVX-WALL НА ВСЮ СИСТЕМУ
    // =========================================================================
    function loadWsBindings(): void {
        wsCacheView.reload();
    }

    Process {
        id: saveWsProc
        stdinEnabled: true
        property string pendingPayload: ""
        property string queuedPayload: ""
        command: [wallWindow.wallHelper, "--save-json-stdin", wallWindow.wsCachePath]
        onRunningChanged: {
            if (running && pendingPayload !== "") {
                write(pendingPayload + "\n");
                pendingPayload = "";
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (queuedPayload !== "") {
                pendingPayload = queuedPayload;
                queuedPayload = "";
                running = true;
            }
        }
    }

    function saveWsBindings(): void {
        const payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap,
            favorites: favoritePaths,
            lastSelectedWall: lastSelectedWall
        });
        if (saveWsProc.running) {
            saveWsProc.queuedPayload = payload;
        } else {
            saveWsProc.pendingPayload = payload;
            saveWsProc.running = true;
        }
    }

    Timer {
        id: saveLastWallTimer
        interval: 160
        repeat: false
        onTriggered: if (wallWindow.wsCacheLoaded) wallWindow.saveWsBindings()
    }

    FileView {
        id: currentWallView
        path: wallWindow.homeDir + "/.cache/devx-current-wall"
        blockLoading: false
        onLoaded: {
            wallWindow.currentSystemWall = text().trim();
            if (wallWindow._lastDispatchedWall === "" && wallWindow.currentSystemWall !== "") {
                wallWindow._lastDispatchedWall = wallWindow.currentSystemWall;
            }
            wallWindow.restoreLastWallpaperIndex();
        }
    }

    FileView {
        id: wsCacheView
        path: wallWindow.wsCachePath
        blockLoading: false
        onLoaded: {
            wallWindow.wsCacheLoaded = true;
            try {
                const parsed = JSON.parse(text().trim() || "{}");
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

    property string _lastDispatchedWall: ""

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged(): void {
            if (!Hyprland.focusedWorkspace) return;
            const wsKey = String(Hyprland.focusedWorkspace.id);
            const boundPath = wallWindow.wsWallpaperMap[wsKey];
            let targetPath = "";
            if (boundPath && boundPath !== "") {
                targetPath = boundPath;
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                targetPath = wallWindow.defaultGlobalWallpaper;
            }
            if (targetPath === "" || targetPath === wallWindow._lastDispatchedWall) return;
            wallWindow.dispatchWallpaperBackend(targetPath, "0.50,0.50", true, wallWindow.currentTransition, false);
        }
    }

    function dispatchWallpaperBackend(path: string, normPos: string, skipMatugen: bool, transitionOverride: string, onlyMatugen: bool): void {
        if (!onlyMatugen && path !== "") {
            _lastDispatchedWall = path;
            currentSystemWall = path;
        }
        const script = homeDir + "/.local/bin/devx-wall";
        const scheme = matugenSchemes[effectiveSchemeIndex].value;
        const effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : previewAccent;
        const trType = transitionOverride || currentTransition;

        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + trType,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_DURATION=0.7",
            "DEVX_TRANSITION_FPS=60",
            "DEVX_MONITOR=",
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
    function applySystemPalette(hex: string): void {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        dispatchWallpaperBackend(activeItem.path, "0.50,0.50", false, "none", true);
    }

    function applyWallpaper(itemOrPath, normPos): void {
        const path = (typeof itemOrPath === "string") ? itemOrPath : (itemOrPath ? itemOrPath.path : "");
        if (!path) return;
        const nPos = normPos || "0.50,0.50";
        lastSelectedWall = path;
        saveLastWallTimer.stop();

        if (targetWorkspace > 0) {
            const nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();

            const activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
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

    function applyRandomWallpaper(): void {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length;
        }
        currentIndex = idx;
        selectedAccentHex = "";
        applyWallpaper(wallpapers[idx], "0.50,0.50");
    }

    function resolutionMeta(w: int, h: int): var {
        const maxD = Math.max(w || 0, h || 0);
        const minD = Math.min(w || 0, h || 0);
        if (maxD === 0) return { tag: "", color: wallWindow.cSubtext };
        if (maxD >= 3800 || minD >= 2100) return { tag: "4K", color: "#22C55E" };
        if (maxD >= 2500 || minD >= 1400) return { tag: "2K", color: "#38BDF8" };
        if (maxD >= 1900 && minD >= 1000) return { tag: "FHD", color: wallWindow.cText };
        return { tag: "LOW", color: "#FACC15" };
    }

    function unbindWorkspace(wsKey: string): void {
        const k = String(wsKey || "");
        if (!k) return;
        const nextMap = Object.assign({}, wsWallpaperMap);
        if (nextMap[k] !== undefined) {
            delete nextMap[k];
            wsWallpaperMap = nextMap;
            saveWsBindings();
            flashStatus("UNBOUND WS 0" + k);
        }
    }

    function workspaceForPath(p: string): string {
        return (p && _wsByPath[p]) ? _wsByPath[p] : "";
    }

    function closeSearchOrPicker(): void {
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

    // Затемнение фона (дешевле, чем анимировать PanelWindow.color на Wayland)
    Rectangle {
        anchors.fill: parent
        color: "#04060A"
        opacity: wallWindow.peekMode ? 0.12 : 0.65
        Behavior on opacity {
            enabled: !wallWindow.perfMode && !wallWindow.reduceMotion && wallWindow.durMul > 0
            NumberAnimation { duration: wallWindow.dur(150) }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: SystemState.wallpaperPickerOpen = false
        }
    }

    // =========================================================================
    // ОСНОВНОЕ ОКНО (HEADER + CD DECK, ЛЕНИВАЯ ЗАГРУЗКА ПРИ ОТКРЫТИИ)
    // =========================================================================
    Rectangle {
        id: modalBox
        readonly property real designW: 1280
        readonly property real designH: 680
        readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 36) / designW, (parent.height - 48) / designH, wallWindow.winScale || 1.0))
        anchors.centerIn: parent
        width: designW
        height: designH
        radius: wallWindow.rad24
        color: Qt.alpha(wallWindow.cBgBase, wallWindow.panelAlpha)
        border.width: 1
        border.color: wallWindow.cBorderActive

        opacity: wallWindow.peekMode ? 0.10 : 1.0
        scale: (wallWindow.peekMode ? 0.94 : 1.0) * fitScale
        transformOrigin: Item.Center

        // Транзиентный GPU-слой только на время анимации (кристально чёткий текст в покое)
        layer.enabled: modalScaleAnim.running || modalOpAnim.running
        layer.smooth: true

        Behavior on color {
            enabled: !wallWindow.perfMode && wallWindow.durMul > 0
            ColorAnimation { duration: wallWindow.dur(200) }
        }
        Behavior on scale {
            enabled: !wallWindow.perfMode && !wallWindow.reduceMotion && wallWindow.durMul > 0
            NumberAnimation {
                id: modalScaleAnim
                duration: wallWindow.dur(180)
                easing.type: wallWindow.easeStd ? wallWindow.easeStd : Easing.OutCubic
            }
        }
        Behavior on opacity {
            enabled: !wallWindow.perfMode && !wallWindow.reduceMotion && wallWindow.durMul > 0
            NumberAnimation { id: modalOpAnim; duration: wallWindow.dur(140) }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
        }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: wallWindow.closeSearchOrPicker()
            Keys.onReturnPressed: if (wallWindow.modalContentItem) wallWindow.modalContentItem.triggerDrop("0.50,0.50")
            Keys.onLeftPressed: (event) => { if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? -5 : -1); }
            Keys.onRightPressed: (event) => { if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? 5 : 1); }
            Keys.onUpPressed: if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(-1)
            Keys.onDownPressed: if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(1)

            Keys.onPressed: (event) => {
                if (wallWindow.modalContentItem && wallWindow.modalContentItem.searchFocused) return;

                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    wallWindow.peekMode = true;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Slash) {
                    wallWindow.searchOpen = true;
                    if (wallWindow.modalContentItem) wallWindow.modalContentItem.focusSearch();
                    event.accepted = true;
                } else if (event.key === Qt.Key_H) {
                    if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? -5 : -1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_L) {
                    if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? 5 : 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_K) {
                    wallWindow.cyclePalette(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_J) {
                    wallWindow.cyclePalette(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp) {
                    if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(-5);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown) {
                    if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(5);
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

            // Ленивый контейнер (0 FBO и 0 GPU-работы при закрытом пикере)
            Loader {
                id: modalContentLoader
                anchors.fill: parent
                active: wallWindow.visible
                sourceComponent: Component {
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(20 * wallWindow.densK)
                        spacing: Math.round(14 * wallWindow.densK)

                        readonly property bool searchFocused: wallpaperHeaderInst.searchInput.activeFocus
                        function focusSearch(): void { wallpaperHeaderInst.searchInput.forceActiveFocus(); }
                        function stepDeck(delta: int): void { cdDeckInst.stepWallpaper(delta); }
                        function triggerDrop(pos: string): void { cdDeckInst.triggerDiscDrop(pos); }

                        WallpaperHeader_UI {
                            id: wallpaperHeaderInst
                            wall: wallWindow
                        }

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
    }
}
